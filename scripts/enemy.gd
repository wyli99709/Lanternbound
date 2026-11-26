extends "res://scripts/actor.gd"

const Hit = preload("res://scripts/hit.gd")
const BossWisp = preload("res://scripts/boss_wisp.gd")
const SoulDrain = preload("res://scripts/soul_drain.gd")
const DECK_EDGE_INSET := 10.0
const WISP_THRESHOLD_RATIO := 0.20
const WISP_HEAL_RATIO := 0.05
const WISP_TIMEOUT := 20.0
const WISP_OFFSETS := [Vector2(-220, -48), Vector2(-145, -84), Vector2(145, -84), Vector2(220, -48)]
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
var dying := false
var death_time := 0.0
var death_previous_hp := 0.0
var death_display_hp := 0.0
var death_bar_alpha := 1.0
var display_hp: float = 0.0
var bar_hit_age := 1.0
var bar_trail_start := 0.0
var guard_deck := Rect2()
var jump_cooldown := 0.0
var wisp_waves: Array[Dictionary] = []
var wisp_thresholds_triggered := 0

func _ready() -> void:
	config = DB.enemies[enemy_type]
	group = config.art_group
	max_hp = int(config.hp) if hp <= 1 else hp
	hp = max_hp
	display_hp = hp
	if group == "moth":
		build_actor(Vector2(48,48),Vector2.ZERO,4,16)
		home_y = position.y
		phase_time = 1
	else:
		build_actor(Vector2(config.body_size[0],config.body_size[1]),Vector2(config.body_center[0],config.body_center[1]),4,16)
		if group == "boss":
			phase_time = config.entry_wait

func _physics_process(delta: float) -> void:
	# 死亡表演期间仍需刷新血条，直到扣到 0 并淡出。
	if dying:
		update_death(delta)
		return
	if dead or not is_instance_valid(arena.player) or arena.player.dead:
		return
	if group == "boss":
		update_wisp_waves(delta)
	animate(delta)
	mark_time = maxf(0, mark_time-delta)
	stagger = maxf(0,stagger-delta)
	jump_cooldown = maxf(0.0, jump_cooldown-delta)
	if is_instance_valid(arena.combat_hud_fx):
		bar_hit_age += delta
		display_hp = lerpf(bar_trail_start, float(hp), smoothstep(0.42, 0.85, bar_hit_age))
	else:
		display_hp = move_toward(display_hp,float(hp),delta*maxf(40.0,float(max_hp)*3.0))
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
	var on_deck := on_guard_deck()
	var dy: float = arena.player.position.y-position.y
	if group == "melee" and jump_cooldown <= 0.0 and (absf(dx) > 42.0 or absf(dy) > 45.0):
		var player_grounded: bool = arena.player.is_on_floor()
		var needs_jump: bool = player_grounded and ((on_deck and dy > 48.0) or (is_on_floor() and dy < -70.0 and absf(dx) > 50.0))
		if needs_jump:
			facing = 1 if dx >= 0.0 else -1
			velocity.y = -560.0
			velocity.x = facing * minf(float(config.move_speed) * 1.35, 260.0)
			jump_cooldown = 0.85
			# Ground enemies share walk and attack frames. Keep the jump motion
			# physical without requesting a missing enemy sprite frame.
			pose("walk_a")
			return
	if phase == "wait":
		pose("idle")
		if phase_time <= 0:
			facing = 1 if dx>=0 else -1
			if group=="boss":
				move_name = "sweep" if absf(dx)<=config.sweep_choice_distance else "charge"
				begin_windup(config[move_name])
			elif absf(dx) <= config.attack_distance and (not on_deck or absf(arena.player.position.y-position.y)<110.0):
				begin_windup(config)
			else:
				var speed := float(config.move_speed)
				if on_deck:
					var limit := guard_deck.end.x-DECK_EDGE_INSET if facing>0 else guard_deck.position.x+DECK_EDGE_INSET
					speed = minf(speed,maxf(0.0,(limit-position.x)*facing/delta))
				velocity.x = facing*speed
				if speed>0:
					pose("walk_a" if int(clock*7)%2==0 else "walk_b")
	elif phase == "windup":
		pose(move_name+"_windup" if group=="boss" else ("idle" if group=="melee" else "attack"))
		if phase_time <= 0:
			phase = "active"
			if group == "boss":
				GameAudio.play_sfx(&"boss_cast")
			if group == "boss" and move_name == "charge":
				GameAudio.play_sfx(&"boss_charge")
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
			if target.take_damage(int(a.damage),facing):
				GameAudio.play_sfx(&"boss_hit" if group == "boss" else &"mob_hit")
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

func on_guard_deck() -> bool:
	return guard_deck.has_area() and is_on_floor() and absf(position.y-guard_deck.position.y)<2.0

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
	if flash>0 and group != "boss":
		visual.scale *= Vector2(1.035,0.97)

func begin_windup(a: Dictionary) -> void:
	phase = "windup"
	phase_time = a.windup
	moves_seen[move_name] = int(moves_seen.get(move_name,0))+1

func check_wisp_thresholds() -> void:
	if group != "boss" or hp <= 0:
		return
	var threshold: float = float(max_hp) * WISP_THRESHOLD_RATIO
	while wisp_thresholds_triggered < 5 and hp <= max_hp - threshold * (wisp_thresholds_triggered + 1):
		wisp_thresholds_triggered += 1
		summon_wisp_wave()

func summon_wisp_wave() -> void:
	var wave: Dictionary = {"wisps": [], "time_left": WISP_TIMEOUT, "state": "waiting", "effects": []}
	for index in WISP_OFFSETS.size():
		var wisp := BossWisp.new()
		wisp.boss = self
		wisp.arena = arena
		wisp.seed = float(index) * 0.47 + float(wisp_thresholds_triggered) * 0.83
		wisp.origin = global_position + WISP_OFFSETS[index]
		arena.actors.add_child(wisp)
		wave["wisps"].append(wisp)
	wisp_waves.append(wave)
	arena.message("竹甲守卫召出四盏魂火 · 20 秒内击破")

func update_wisp_waves(delta: float) -> void:
	for wave_index in range(wisp_waves.size() - 1, -1, -1):
		var wave: Dictionary = wisp_waves[wave_index]
		var survivors: Array = []
		for wisp in wave["wisps"]:
			if is_instance_valid(wisp) and not wisp.dead and not wisp.draining:
				survivors.append(wisp)
		wave["wisps"] = survivors
		if wave["state"] == "waiting":
			if survivors.is_empty():
				wisp_waves.remove_at(wave_index)
				continue
			wave["time_left"] = float(wave["time_left"]) - delta
			if wave["time_left"] <= 0.0:
				begin_wisp_drain(wave)
			wisp_waves[wave_index] = wave
		elif wave["state"] in ["draining", "resolved"] and wave["effects"].is_empty():
			wisp_waves.remove_at(wave_index)

func on_boss_wisp_killed(wisp) -> void:
	for wave in wisp_waves:
		var survivors: Array = wave["wisps"]
		survivors.erase(wisp)
		wave["wisps"] = survivors

func begin_wisp_drain(wave: Dictionary) -> void:
	var sides := {-1: [], 1: []}
	for wisp in wave["wisps"]:
		if not is_instance_valid(wisp) or wisp.dead or wisp.draining:
			continue
		var drain_side := -1 if wisp.global_position.x < global_position.x else 1
		sides[drain_side].append(wisp.global_position)
		wisp.begin_drain()
	wave["state"] = "draining"
	wave["wisps"] = []
	var effects: Array = []
	for drain_side in [-1, 1]:
		var positions: Array[Vector2] = []
		for point in sides[drain_side]:
			positions.append(point)
		if positions.is_empty():
			continue
		var effect: SoulDrain = SoulDrain.new()
		effect.setup(global_position, positions, drain_side)
		effect.soul_landed.connect(_on_wisp_soul_landed)
		effect.finished.connect(_on_wisp_drain_finished)
		arena.add_child(effect)
		effects.append(effect)
	wave["effects"] = effects
	if effects.is_empty():
		wave["state"] = "resolved"

func _on_wisp_soul_landed() -> void:
	if dead:
		return
	var heal_amount := maxi(1, roundi(float(max_hp) * WISP_THRESHOLD_RATIO * WISP_HEAL_RATIO))
	hp = mini(max_hp, hp + heal_amount)
	display_hp = maxf(display_hp, float(hp))
	bar_hit_age = 1.0
	arena.popup(global_position + Vector2(0, -210), "+" + str(heal_amount), Color("72deb0"))
	queue_redraw()

func _on_wisp_drain_finished(effect) -> void:
	for wave in wisp_waves:
		var effects: Array = wave["effects"]
		effects.erase(effect)
		wave["effects"] = effects

func clear_wisp_waves() -> void:
	for wave in wisp_waves:
		for wisp in wave["wisps"]:
			if is_instance_valid(wisp):
				wisp.queue_free()
		for effect in wave["effects"]:
			if is_instance_valid(effect):
				effect.queue_free()
	wisp_waves.clear()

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

func update_death(delta: float) -> void:
	death_time += delta
	death_display_hp = lerpf(death_previous_hp,0.0,clampf(death_time/0.16,0.0,1.0))
	if death_time>0.16:
		death_bar_alpha = clampf(1.0-(death_time-0.16)/0.22,0.0,1.0)
	queue_redraw()

## 致命一击后不要立刻删节点：先把血条从最后一击前的血量扣到 0，
## 再让血条淡出，同时身体向受击方向倒地并淡出。
func start_death(previous_hp: int, direction: int, knock: float) -> void:
	clear_wisp_waves()
	dead = true
	dying = true
	death_time = 0.0
	death_previous_hp = maxf(float(previous_hp),1.0)
	death_display_hp = float(previous_hp)
	death_bar_alpha = 1.0
	hurtbox.set_deferred("collision_layer",0)
	attack = null
	phase = "dead"
	velocity.x = float(direction)*minf(knock*0.55,120.0)
	var fall_direction := float(direction) if direction!=0 else float(facing)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(visual,"rotation",fall_direction*0.58,0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual,"position:y",24.0,0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(visual,"modulate:a",0.0,0.34).set_delay(0.16)
	tween.chain().tween_callback(queue_free)
	queue_redraw()

func take_damage(amount: int, direction: int=1, knock: float=0, burst: bool=false) -> void:
	if dead:
		return
	var previous_hp: int = int(hp)
	hp = maxi(0,hp-amount)
	if hp < previous_hp and is_instance_valid(arena.combat_hud_fx):
		bar_trail_start = maxf(display_hp, float(previous_hp))
		display_hp = bar_trail_start
		bar_hit_age = 0.0
	flash = 0.09
	check_wisp_thresholds()
	if not is_instance_valid(arena.combat_hud_fx):
		arena.popup(global_position+Vector2(0,-105 if group!="moth" else -38),str(amount)+( " · 灯印" if burst else ""),Color("f6a04d") if burst else Color("f5e9c7"))
	if group!="boss":
		velocity.x = direction*knock
		stagger = 0.12
		# 台边的重击可以把傀儡推出落脚面，落地后继续正常追击。
		if hp>0 and knock>=55.0 and direction!=0 and on_guard_deck():
			var edge := guard_deck.end.x if direction>0 else guard_deck.position.x
			if absf(position.x-edge)<=32.0:
				velocity.x = direction*420.0
				stagger = 0.20
	if hp<=0:
		start_death(previous_hp,direction,knock)
		arena.enemy_defeated(self)

func _draw() -> void:
	var segmented := true
	if dying:
		if segmented:
			draw_segmented_bar(death_display_hp, death_display_hp, death_bar_alpha)
		else:
			draw_death_bar()
		return
	if dead:
		return
	var y = -250 if group=="boss" else (-130 if group=="melee" else -55)
	var width = 120 if group=="boss" else 52
	if segmented:
		draw_segmented_bar(float(hp), display_hp)
	else:
		draw_style_box(bar_style(Color(0.05,0.16,0.13,0.8)),Rect2(-width/2,y,width,5))
		draw_rect(Rect2(-width/2,y,width*float(display_hp)/max_hp,5),Color("e5b970"))
		draw_rect(Rect2(-width/2,y,width*float(hp)/max_hp,5),Color("d96a55"))
	if group=="melee" and phase=="active":
		var start := -1.15 if facing>0 else PI-1.15
		var finish := 1.15 if facing>0 else PI+1.15
		draw_arc(Vector2(24*facing,-52),62,start,finish,24,Color(1,0.86,0.52,0.75),5,true)
		draw_arc(Vector2(24*facing,-52),52,start+0.12,finish-0.12,20,Color(1,0.95,0.78,0.45),2,true)

func draw_segmented_bar(value: float, trail_value: float, opacity := 1.0) -> void:
	if opacity <= 0.0:
		return
	var bar_size := Vector2(120, 10) if group == "boss" else Vector2(76, 7)
	var height := -252.0 if group == "boss" else (-64.0 if group == "moth" else -139.0)
	var rect := Rect2(Vector2(-bar_size.x * 0.5, height), bar_size)
	var inner := rect.grow(-1.0)
	var filled := roundf(inner.size.x * clampf(value / max_hp, 0.0, 1.0))
	var trailing := roundf(inner.size.x * clampf(trail_value / max_hp, 0.0, 1.0))
	draw_rect(rect, Color(Color("544161"), opacity))
	draw_rect(inner, Color(Color("151221"), opacity))
	if trailing > filled:
		var lost_color := Color("fff4ed") if bar_hit_age < 0.07 else Color("ffc8ab")
		draw_rect(Rect2(inner.position + Vector2(filled, 0), Vector2(trailing - filled, inner.size.y)), Color(lost_color, opacity))
	if filled > 0:
		draw_rect(Rect2(inner.position, Vector2(filled, inner.size.y)), Color(Color("e04351"), opacity))
		draw_rect(Rect2(inner.position, Vector2(filled, 1)), Color(Color("ffadb4"), opacity))
		draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 1), Vector2(filled, 1)), Color(Color("b52a38"), opacity))
	for cell in range(1, 10):
		var divider := roundf(inner.size.x * cell / 10.0)
		draw_rect(Rect2(inner.position + Vector2(divider, 0), Vector2(1, inner.size.y)), Color(Color("170d19"), opacity))

func draw_death_bar() -> void:
	if death_bar_alpha<=0.0:
		return
	var y = (-250 if group=="boss" else (-130 if group=="melee" else -55)) + visual.position.y
	var width = 120 if group=="boss" else 52
	var back := Color(0.05,0.16,0.13,0.8*death_bar_alpha)
	var fill := Color("d96a55")
	fill.a = death_bar_alpha
	draw_style_box(bar_style(back),Rect2(-width/2,y,width,5))
	draw_rect(Rect2(-width/2,y,width*clampf(death_display_hp/maxf(1.0,float(max_hp)),0.0,1.0),5),fill)

func bar_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	return style
