extends CharacterBody2D

const Art = preload("res://scripts/sea_art.gd")
const Attack = preload("res://scripts/sea_attack.gd")
const Motion = preload("res://scripts/dragon_motion.gd")
const DragonFx = preload("res://scripts/dragon_vfx.gd")
const CastFx = preload("res://scripts/dragon_cast_fx.gd")
const CastLayout = preload("res://scripts/dragon_cast_layout.gd")
var arena
var kind = "crab"
var group = "melee"
var hp = 132
var max_hp = 132
var dead = false
var mark_time = 0.0
var bursts = 0
var facing = -1
var config = {"xp":32,"sand":6}
var sprite: Sprite2D
var clock = 0.0
var timer = 0.8
var state = "idle"
var move_name = ""
var moves_seen: Dictionary = {}
var cooldowns: Dictionary = {}
var last_move = ""
var recent_damage = 0.0
var locked = Vector2.ZERO
var fired = false
var flash = 0.0
var home_y = 620.0
var phase = 1
var reward_id = ""
var spawned_frame = 0
var idle_clock = 0.0
var action_clock = 0.0
var windup_duration = 0.85
var counter_stagger = false
var cast_fx
var cast_serial = 0

func _ready() -> void:
	spawned_frame = Engine.get_physics_frames()
	home_y = position.y
	if kind=="shrimp":
		hp = 96
		config = {"xp":34,"sand":7}
	elif kind=="caster":
		hp = 110
		config = {"xp":38,"sand":8}
	elif kind=="dragon":
		hp = 2600
		group = "boss"
	max_hp = hp
	collision_layer = 4
	collision_mask = 1
	var body = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(90,160) if kind=="dragon" else Vector2(40,80)
	body.shape = shape
	body.position.y = -shape.size.y/2
	add_child(body)
	var hurtbox = Area2D.new()
	hurtbox.collision_layer = 16
	hurtbox.collision_mask = 0
	var hurt_shape = CollisionShape2D.new()
	hurt_shape.shape = shape.duplicate()
	hurt_shape.position.y = body.position.y
	hurtbox.add_child(hurt_shape)
	add_child(hurtbox)
	sprite = Sprite2D.new()
	sprite.texture = Art.texture(kind)
	sprite.offset.y = -sprite.texture.get_height()*0.5
	var height = {"crab":100.0,"shrimp":128.0,"caster":132.0,"dragon":235.0}[kind]
	sprite.scale = Vector2.ONE*height/sprite.texture.get_height()
	add_child(sprite)
	update_visual(0)
	if kind=="dragon":
		cast_fx = CastFx.new()
		cast_fx.subject = self
		add_child(cast_fx)

func _physics_process(delta: float) -> void:
	if dead or arena.player.dead: return
	clock+=delta
	action_clock+=delta
	timer-=delta
	mark_time = maxf(0,mark_time-delta)
	flash = maxf(0,flash-delta)
	recent_damage = maxf(0,recent_damage-delta*50)
	for key in cooldowns: cooldowns[key] = maxf(0,cooldowns[key]-delta)
	if kind=="dragon" and hp<max_hp/2 and phase==1:
		phase = 2
		arena.message("逆鳞亮起，海流骤急。")
	var hero = arena.player
	var dx = hero.position.x-position.x
	if state=="idle":
		facing = 1 if dx>0 else -1
		velocity.x = 0
		if kind=="crab":
			if absf(dx)>100: velocity.x = facing*70
			elif timer<=0: begin_move("claw",0.65)
		elif kind=="shrimp":
			if absf(dx)<235: velocity.x = -facing*155
			elif absf(dx)>390: velocity.x = facing*90
			if timer<=0 and absf(dx)<580: begin_move("spear",0.65)
		elif kind=="caster":
			if absf(dx)<170: velocity.x = -facing*65
			if timer<=0: begin_move("column",0.8)
		elif timer<=0:
			choose_boss_move(dx)
		elif absf(dx)<180:
			velocity.x = -facing*115
	elif state=="windup":
		velocity.x = 0
		if timer<=0: execute_move()
	elif state=="dive":
		velocity.x = 0
		if timer<=0:
			position.x = locked.x
			state = "recover"
			timer = 1.0
			action_clock = 0
			sprite.modulate.a = 1
			DragonFx.burst(arena.shots,position,"emerge",Vector2.UP,0.85)
	elif state=="recover":
		velocity.x = move_toward(velocity.x,0,delta*600)
		if timer<=0:
			state = "idle"
			timer = 0.35 if phase==2 else 0.6
	if velocity.x!=0 and not safe_step(int(sign(velocity.x))): velocity.x = 0
	velocity.y = minf(velocity.y+1800*delta,1000)
	move_and_slide()
	position.x = clampf(position.x,arena.bounds.x+60,arena.bounds.y-60)
	update_visual(delta)
	if is_instance_valid(cast_fx): cast_fx.refresh()
	queue_redraw()

func update_visual(delta: float) -> void:
	sprite.flip_h = facing>0
	if kind=="dragon":
		idle_clock += delta
		var progress = clampf(1-timer/maxf(0.001,windup_duration),0,1)
		Motion.apply(sprite,move_name,state,progress,action_clock,idle_clock,facing,counter_stagger)
	else:
		sprite.position.y = sin(clock*3)*2
		sprite.rotation = sin(clock*8)*0.035 if velocity.x!=0 else (sin(clock*14)*0.045 if state=="windup" else 0.0)
	sprite.modulate = Color(1,0.65,0.5) if flash>0 else Color.WHITE

func mouth_offset() -> Vector2:
	return sprite.get_meta("mouth",Vector2(facing*72,-110))

func safe_step(side: int) -> bool:
	var from = position+Vector2(side*52,-16)
	var ray = PhysicsRayQueryParameters2D.create(from,from+Vector2(0,75),1)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func choose_boss_move(dx: float) -> void:
	var pool: Array = ["pearl","columns","wave","jet"]
	if absf(dx)<200 or recent_damage>110: pool.append_array(["dive","dive","wave"])
	if arena.player.position.y<position.y-80: pool.append_array(["jet","columns"])
	var available: Array = []
	for candidate in pool:
		if candidate!=last_move and cooldowns.get(candidate,0)<=0: available.append(candidate)
	if available.is_empty():
		timer = 0.4
		return
	var chosen: String = available.pick_random()
	begin_move(chosen,0.85 if phase==1 else 0.7)

func begin_move(name_: String, delay: float) -> void:
	cast_serial += 1
	state = "windup"
	action_clock = 0
	windup_duration = delay
	counter_stagger = false
	move_name = name_
	last_move = name_
	moves_seen[name_] = int(moves_seen.get(name_,0))+1
	timer = delay
	locked = arena.player.position+Vector2(0,-70)
	facing = 1 if locked.x>position.x else -1
	if kind=="dragon":
		cooldowns[name_] = 5.0 if name_ in ["columns","dive"] else 3.0
	if name_ in ["column","columns"]:
		var floor_y = arena.surface_y(locked.x)
		make_attack("column",Vector2(locked.x,floor_y),Vector2.LEFT,delay+0.45,0.6,18 if kind!="dragon" else 24)
		if phase==2 and name_=="columns":
			# Only two fixed zones; the remainder of the arena always stays open.
			var other = clampf(locked.x+240*facing,arena.bounds.x+100,arena.bounds.y-100)
			make_attack("column",Vector2(other,620),Vector2.LEFT,delay+0.75,0.6,24)
	elif name_=="jet":
		# Predict the release pose; the projectile rebinds to the actual mouth
		# on activation. Its far endpoint remains 650px from the body root.
		var mouth = Motion.mouth_for("breath",4,facing)
		var jet = make_attack("jet",position+mouth,Vector2(facing,0),delay,0.48,26)
		jet.length = 650-absf(mouth.x)
	elif name_=="dive":
		locked = Vector2(clampf(arena.player.position.x+(-360 if arena.player.position.x>arena.boss_camera_x else 360),arena.boss_left+80,arena.boss_right-80),620)

func execute_move() -> void:
	state = "recover"
	action_clock = 0
	timer = 1.1 if kind=="dragon" else 0.8
	if kind=="dragon":
		update_visual(0)
		if move_name in ["wave","jet"]: arena.shake = maxf(arena.shake,1.1)
	if move_name=="claw":
		if absf(arena.player.position.x-position.x)<135 and absf(arena.player.position.y-position.y)<95 and sign(arena.player.position.x-position.x)==facing:
			if arena.player.take_damage(16,facing):
				GameAudio.play_sfx(&"mob_hit")
	elif move_name=="spear":
		make_attack("spear",position+Vector2(0,-85),(locked-position-Vector2(0,-85)).normalized(),0,2.5,14)
		timer = 1.0
	elif move_name=="pearl":
		var origin = position+CastLayout.release_socket(facing)
		make_attack("pearl",origin,(locked-origin).normalized(),0,4,22)
		timer = 1.5
	elif move_name=="wave":
		make_attack("wave",position+Vector2(facing*75,-20),Vector2(facing,0),0,3,23)
	elif move_name=="dive":
		GameAudio.play_sfx(&"dragon_dive_cast")
		state = "dive"
		timer = 0.6
		DragonFx.burst(arena.shots,position,"dive",Vector2.UP,0.85)
		var path = DragonFx.burst(arena.shots,position,"path")
		path.endpoint = locked-position

func make_attack(type: String, pos: Vector2, dir: Vector2, delay: float, life: float, amount: int) -> Node2D:
	var shot = Attack.new()
	shot.arena = arena
	shot.owner_actor = self
	shot.kind = type
	shot.position = pos
	shot.direction = dir
	shot.warning = delay
	shot.duration = life
	shot.damage = amount
	shot.boss_attack = kind=="dragon"
	shot.cast_serial = cast_serial
	if type=="pearl": shot.speed = 265
	if type=="wave": shot.speed = 360
	arena.shots.add_child(shot)
	return shot

func take_damage(amount: int, direction: int=1, knock: float=0, burst: bool=false) -> bool:
	if dead or state=="dive": return false
	# Crab turns only before a move. Its flank and post-claw recovery are exposed.
	if kind=="crab" and state!="recover" and direction==-facing and not burst: amount = maxi(1,roundi(amount*0.65))
	if kind=="dragon" and state=="recover": amount = roundi(amount*1.2)
	hp = maxi(0,hp-amount)
	recent_damage+=amount
	flash = 0.12
	if kind!="dragon": velocity.x = direction*knock
	arena.popup(position+Vector2(-20,-140),str(amount),Color("fff2bb"))
	if hp<=0:
		dead = true
		if is_instance_valid(cast_fx): cast_fx.hide()
		collision_layer = 0
		arena.enemy_defeated(self)
		var tween = create_tween()
		tween.tween_property(sprite,"modulate:a",0,0.35)
		tween.tween_callback(queue_free)
	return true

func countered() -> void:
	take_damage(180,0,0,true)
	if dead: return
	cast_serial += 1
	state = "recover"
	timer = 2.3
	action_clock = 0
	counter_stagger = true
	DragonFx.burst(arena.shots,position+Vector2(0,-105),"counter",Vector2.UP,1.0,1.0)
	arena.shake = 3

func _draw() -> void:
	if dead: return
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.2))
	draw_circle(Vector2.ZERO,48 if kind=="dragon" else 35,Color(0.01,0.07,0.1,0.3))
	draw_set_transform(Vector2.ZERO)
	if hp<max_hp and kind!="dragon":
		draw_rect(Rect2(-30,-150,60,5),Color("142f39"))
		draw_rect(Rect2(-30,-150,60*float(hp)/max_hp,5),Color("96d7cd"))
