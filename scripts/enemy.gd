extends "res://scripts/actor.gd"

const Hit = preload("res://scripts/hit.gd")
var config: Dictionary
@export var enemy_type = "wood_puppet"
var max_hp = 44
var mark_time = 0.0
var bursts = 0
var phase = "wait"
var phase_time = 0.8
var move_name = "sweep"
var attack
var stagger = 0.0
var charge_start = 0.0
var home_y = 500.0
var moves_seen: Dictionary = {}

func _ready() -> void:
	config = DB.enemies[enemy_type]
	group = config.art_group
	max_hp = int(config.hp) if hp <= 1 else hp
	hp = max_hp
	if group == "moth":
		build_actor(Vector2(48,48),Vector2.ZERO,4,16)
		home_y = position.y
		phase_time = 1
	else:
		build_actor(Vector2(config.body_size[0],config.body_size[1]),Vector2(config.body_center[0],config.body_center[1]),4,16)
		if group == "boss":
			phase_time = config.entry_wait

func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(arena.player) or arena.player.dead:
		return
	animate(delta)
	mark_time = maxf(0, mark_time-delta)
	stagger = maxf(0,stagger-delta)
	phase_time -= delta
	if group == "moth":
		moth_ai(delta)
	else:
		ground_ai(delta)
		animate_melee(delta)
	move_and_slide()
	if position.x < arena.bounds.x+26:
		position.x = arena.bounds.x+26
	if position.x > arena.bounds.y-26:
		position.x = arena.bounds.y-26
	queue_redraw()

func ground_ai(delta: float) -> void:
	velocity.y = minf(velocity.y+1800*delta,1100)
	velocity.x = move_toward(velocity.x,0,delta*800)
	if stagger > 0:
		return
	var dx = arena.player.position.x-position.x
	if phase == "wait":
		pose("idle")
		if phase_time <= 0:
			facing = 1 if dx>=0 else -1
			if group=="boss":
				move_name = "sweep" if absf(dx)<=config.sweep_choice_distance else "charge"
				begin_windup(config[move_name])
			elif absf(dx) <= config.attack_distance:
				begin_windup(config)
			else:
				velocity.x = facing*config.move_speed
				pose("walk_a" if int(clock*7)%2==0 else "walk_b")
	elif phase == "windup":
		pose(move_name+"_windup" if group=="boss" else ("idle" if group=="melee" else "attack"))
		if phase_time <= 0:
			phase = "active"
			var a = config[move_name] if group=="boss" else config
			phase_time = a.active
			charge_start = position.x
			attack = Hit.new(Vector2(a.hitbox_size[0],a.hitbox_size[1]),8)
	elif phase == "active":
		var a = config[move_name] if group=="boss" else config
		pose(move_name if group=="boss" else "attack")
		if group=="boss" and move_name=="charge":
			velocity.x = a.speed*facing
			if absf(position.x-charge_start)>=a.max_distance or is_on_wall():
				phase_time = 0
		var center = global_position+Vector2(a.hitbox_offset[0]*facing,a.hitbox_offset[1])
		for target in attack.targets(self,center):
			target.take_damage(int(a.damage),facing)
		if phase_time <= 0:
			phase = "recover"
			phase_time = a.recovery
			attack = null
			velocity.x = 0
	elif phase == "recover":
		pose("idle")
		if phase_time <= 0:
			phase = "wait"
			phase_time = config.get("decision_wait",0.12)

## 竹木傀的整帧表演：走路做起伏和前后摇，攻击做蓄力后仰、
## 出招前压并在身前画一道竹棍弧光。Boss 与灯蛾不走这里。
func animate_melee(delta: float) -> void:
	if group != "melee":
		return
	var sx := 1.0
	var sy := 1.0
	var rot := 0.0
	var offset := Vector2.ZERO
	if phase == "wait":
		if absf(velocity.x) > 1.0:
			var step := sin(clock*8.0)
			offset.y = -absf(step)*2.4
			rot = 0.035*facing
			sy = 1.0+step*0.012
			sx = 1.0-step*0.008
		else:
			offset.y = sin(clock*2.6)*0.8
	elif phase == "windup":
		var u := 1.0-clampf(phase_time/maxf(float(config.windup),0.001),0.0,1.0)
		rot = -0.11*facing*u
		offset.x = -7.0*facing*u
		sy = 1.0-0.05*u
		sx = 1.0+0.03*u
	elif phase == "active":
		rot = 0.20*facing
		offset.x = 11.0*facing
		sy = 1.04
		sx = 0.97
	elif phase == "recover":
		var u := clampf(phase_time/maxf(float(config.recovery),0.001),0.0,1.0)
		rot = 0.20*facing*u
		offset.x = 11.0*facing*u
	visual.position = offset
	visual.rotation = rot
	visual.scale = Vector2(art_scale*facing*sx,art_scale*sy)

func begin_windup(a: Dictionary) -> void:
	phase = "windup"
	phase_time = a.windup
	moves_seen[move_name] = int(moves_seen.get(move_name,0))+1

func moth_ai(delta: float) -> void:
	var dx = arena.player.position.x-position.x
	facing = 1 if dx>=0 else -1
	velocity.x = 0
	velocity.y = (home_y+sin(clock*2.5)*config.hover_amplitude-position.y)*5
	if phase == "wait":
		pose("fly_up" if int(clock*6)%2==0 else "fly_down")
		if absf(dx) > config.desired_horizontal_distance+20:
			velocity.x = facing*config.move_speed
		elif absf(dx) < 155:
			velocity.x = -facing*config.move_speed*0.45
		if phase_time<=0 and arena.projectile_count(self)<config.projectile_limit:
			phase = "windup"
			phase_time = config.windup
	else:
		pose("cast")
		if phase_time<=0:
			arena.spawn_projectile(self)
			phase = "wait"
			phase_time = config.attack_interval-config.windup
	if flash>0:
		pose("hurt")

func take_damage(amount: int, direction: int=1, knock: float=0, burst: bool=false) -> void:
	if dead:
		return
	hp = maxi(0,hp-amount)
	flash = 0.09
	arena.popup(global_position+Vector2(0,-105 if group!="moth" else -38),str(amount)+( " · 灯印" if burst else ""),Color("f6a04d") if burst else Color("f5e9c7"))
	if group!="boss":
		velocity.x = direction*knock
		stagger = 0.12
	if hp<=0:
		attack = null
		phase = "dead"
		die_visual()
		arena.enemy_defeated(self)

func _draw() -> void:
	if dead:
		return
	var y = -250 if group=="boss" else (-130 if group=="melee" else -55)
	var width = 120 if group=="boss" else 52
	draw_style_box(bar_style(Color(0.05,0.16,0.13,0.8)),Rect2(-width/2,y,width,5))
	draw_rect(Rect2(-width/2,y,width*float(hp)/max_hp,5),Color("d96a55"))
	if mark_time>0:
		var icon = DB.texture("assets/ui/lamp_mark.png")
		draw_texture_rect(icon,Rect2(-20,y-45,40,40),false,Color(1,0.85,0.3))
	if group=="melee" and phase=="active":
		var start := -1.15 if facing>0 else PI-1.15
		var finish := 1.15 if facing>0 else PI+1.15
		draw_arc(Vector2(24*facing,-52),62,start,finish,24,Color(1,0.86,0.52,0.75),5,true)
		draw_arc(Vector2(24*facing,-52),52,start+0.12,finish-0.12,20,Color(1,0.95,0.78,0.45),2,true)
	if phase=="windup":
		var w = 80.0
		if group=="boss":
			w = 300 if move_name=="charge" else 220
		var left = 0.0 if facing>0 else -w
		draw_rect(Rect2(left,-12,w,12),Color(0.85,0.3,0.16,0.55+sin(clock*15)*0.1))
		draw_line(Vector2(left,0),Vector2(left+w,0),Color("f6a04d"),3)
		draw_circle(Vector2(0,y-14),6+sin(clock*15)*2,Color("f6a04d"))

func bar_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	return style
