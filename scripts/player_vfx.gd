extends Node2D

const Brush = preload("res://scripts/brush_trail.gd")
const Motion = preload("res://scripts/player_combat_motion.gd")
const Events = preload("res://scripts/vfx_art.gd")
const Ornament = preload("res://scripts/combat_ornaments.gd")
const Sunfall = preload("res://scripts/sunfall_effect.gd")
const AMBER := Color("f68b2d")
const GOLD := Color("ffd984")
const IVORY := Color("fff3cd")
const JADE := Color("3dbaa9")
const FOAM := Color("cdfcf0")
const SHADE := Color("177c79")
const SWEEPS := [
	Vector4(-65.0,27.0,107.0,61.0),
	Vector4(56.0,-65.0,112.0,68.0),
	Vector4(-111.0,60.0,128.0,82.0),
	Vector4(-42.0,57.0,106.0,65.0),
]

var hero
var front := Node2D.new()
var back := Node2D.new()
var sparks: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []
var dash_path := PackedVector2Array()
var dash_fading := 0.0
var dash_moving := false
var dash_face := 1.0
var ghost_clock := 0.0
var last_position := Vector2.ZERO
var was_drawing := false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	name = "HeroCombatEffects"
	back.z_index = -2
	front.z_index = 3
	add_child(back)
	add_child(front)
	back.draw.connect(draw_layer.bind(back,false))
	front.draw.connect(draw_layer.bind(front,true))
	last_position = hero.global_position

func _physics_process(delta: float) -> void:
	if hero.dead or not hero.is_physics_processing():
		if was_drawing or not ghosts.is_empty():
			reset()
		return
	update_view(delta)

func reset() -> void:
	for ghost in ghosts:
		ghost.sprite.queue_free()
	ghosts.clear()
	sparks.clear()
	dash_path.clear()
	dash_fading = 0.0
	dash_moving = false
	ghost_clock = 0.0
	was_drawing = false
	last_position = hero.global_position
	back.queue_redraw()
	front.queue_redraw()

func update_view(delta: float) -> void:
	var moved: Vector2 = hero.global_position - last_position
	var moving: bool = hero.state == "dash" and hero.action_time < hero.action.move_duration \
		and moved.length() < 55.0 and moved.x * hero.facing > 1.5 and absf(hero.velocity.x) > 80.0
	var active: bool = hero.action.has("active") and hero.action_time >= hero.action.active[0] \
		and hero.action_time <= hero.action.active[1]
	if moving:
		if not dash_moving:
			dash_path = PackedVector2Array([last_position + Vector2(0.0,-66.0)])
			dash_face = hero.facing
			ghost_clock = 0.0
			Events.emit(hero.arena,hero.arena.to_local(last_position + Vector2(-20.0 * dash_face,-26.0)),
				"dash_release",hero.facing,1.15)
		dash_path.append(hero.global_position + Vector2(0.0,-66.0))
		dash_fading = 0.18
		ghost_clock -= delta
		if ghost_clock <= 0.0:
			add_ghost()
			ghost_clock = 0.045
		emit_sparks(hero.global_position + Vector2(-30.0 * hero.facing,-48.0),
			Vector2(-hero.facing * 160.0,-28.0),AMBER,4)
	else:
		dash_fading = maxf(0.0,dash_fading - delta)
		if dash_moving and hero.is_on_floor():
			emit_sparks(hero.global_position + Vector2(25.0 * hero.facing,-10.0),
				Vector2(hero.facing * 95.0,-70.0),GOLD,15)
			Events.emit(hero.arena,hero.arena.to_local(hero.global_position + Vector2(24.0 * dash_face,-19.0)),
				"dash_brake",hero.facing,0.8)
	dash_moving = moving
	last_position = hero.global_position
	if active and hero.state == "tidal_spin":
		var angle: float = hero.combat_angle
		for prong in 2:
			var turn := angle + float(prong) * PI
			var flank := Vector2(cos(turn) * 168.0 * hero.facing,-78.0 + sin(turn) * 39.0)
			emit_sparks(to_global(flank),Vector2(-sin(turn) * hero.facing * 162.0,-78.0),
				JADE if prong == 0 else GOLD,3)
	elif active and hero.state in ["attack","air"]:
		emit_sparks(hero.held_weapon.staff_tip(),Vector2(hero.facing * 96.0,-46.0),GOLD,3)
	for i in range(ghosts.size() - 1,-1,-1):
		var ghost := ghosts[i]
		ghost.age += delta
		if ghost.age >= 0.15:
			ghost.sprite.queue_free()
			ghosts.remove_at(i)
		else:
			ghost.sprite.modulate.a = 0.21 * pow(1.0 - ghost.age / 0.15,1.55)
	for i in range(sparks.size() - 1,-1,-1):
		var spark := sparks[i]
		spark.age += delta
		if spark.age >= spark.life:
			sparks.remove_at(i)
		else:
			spark.velocity.y += 140.0 * delta
			spark.position += spark.velocity * delta
	var drawing: bool = hero.state != "idle" or hero.wheel_catch_remaining > 0.0 \
		or not sparks.is_empty() or dash_fading > 0.0
	if drawing or was_drawing:
		back.queue_redraw()
		front.queue_redraw()
	was_drawing = drawing

func add_ghost() -> void:
	if ghosts.size() >= 4:
		return
	var ghost := Sprite2D.new()
	ghost.texture = hero.sprite.texture
	ghost.centered = false
	ghost.top_level = true
	ghost.z_index = -1
	ghost.modulate = Color(1.0,0.57,0.23,0.21)
	add_child(ghost)
	ghost.global_transform = hero.sprite.global_transform
	ghosts.append({"sprite":ghost,"age":0.0})

func emit_sparks(origin: Vector2, velocity: Vector2, pigment: Color, count: int) -> void:
	for i in mini(count,90 - sparks.size()):
		var drift := velocity * rng.randf_range(0.38,1.24)
		drift += Vector2(rng.randf_range(-74,74),rng.randf_range(-70,28))
		sparks.append({"position":origin + Vector2(rng.randf_range(-8,8),rng.randf_range(-7,7)),
			"velocity":drift,"age":0.0,"life":rng.randf_range(0.13,0.36),
			"size":rng.randf_range(2.0,7.0),"pigment":pigment.lerp(IVORY,rng.randf_range(0.15,0.82))})

func draw_layer(layer: Node2D, near: bool) -> void:
	if hero.dead:
		return
	var time: float = hero.action_time
	var state: String = hero.state
	var face: float = hero.facing
	if near:
		for spark in sparks:
			var location := to_local(spark.position)
			var life: float = 1.0 - spark.age / spark.life
			if spark.size > 5.0:
				layer.draw_line(location,location - spark.velocity.normalized() * (3.0 + life * 11.0),
					Color(spark.pigment,life * 0.48),1.1,true)
			Brush.glint(layer,location,spark.size * (0.18 + life * 0.82),
				spark.velocity.angle(),spark.pigment,0.87 * life)
	else:
		draw_dash_wake(layer)
	if state == "sunfall":
		Sunfall.draw_attached(layer, hero, near)
	elif state == "lantern_wheel" and near and hero.held_weapon.combat_frame.has("palm"):
		draw_cast(layer,time)
	elif state == "idle" and hero.wheel_catch_remaining > 0.0 and near \
			and hero.held_weapon.combat_frame.has("palm"):
		var palm := to_local(hero.held_weapon.casting_palm())
		var remaining: float = hero.wheel_catch_remaining / hero.WHEEL_CATCH_DURATION
		Brush.halo(layer,palm,Vector2(24.0,19.0) * remaining,-remaining * TAU,1.6,GOLD,remaining)
		Brush.glint(layer,palm,18.0 * remaining,0.15,IVORY,remaining * 0.85)
	elif hero.action.has("active"):
		var start: float = hero.action.active[0]
		var end: float = hero.action.active[1]
		var progress := clampf((time - start) / (end - start),0.0,1.0)
		var recovery := clampf((time - end) / (float(hero.action.duration) - end),0.0,1.0)
		if state == "tidal_spin":
			draw_spin(layer,near,time,start,progress,recovery,face)
		elif near and state == "dash":
			draw_dash(layer,time,start,progress,recovery,face)
		elif near and state in ["attack","air"]:
			draw_cut(layer,time,start,progress,recovery,face)

func draw_cut(layer: Node2D, time: float, start: float, progress: float, recovery: float, face: float) -> void:
	var index: int = 3 if hero.state == "air" else hero.combo
	if time < start - 0.024:
		if time > start * 0.52:
			var loading := smoothstep(start * 0.52,start,time)
			var tip := to_local(hero.held_weapon.staff_tip())
			Brush.glint(layer,tip,(9.0 if index == 2 else 6.0) * (0.6 + loading),0.36,GOLD,loading)
		return
	var form: Vector4 = SWEEPS[index]
	var turn := deg_to_rad(form.y - form.x)
	var fraction := 0.04 + 0.91 * progress + recovery * 0.32
	var extent := lerpf(0.24,0.93,smoothstep(0.0,0.67,progress)) * (1.0 - recovery * 0.40)
	var strength := pow(1.0 - recovery,1.25) * smoothstep(start - 0.024,start + 0.022,time)
	var center := Vector2(14.0 * face,-80.0)
	var path := PackedVector2Array()
	var fringe := PackedVector2Array()
	var echo := PackedVector2Array()
	for i in 29:
		var u := float(i) / 28.0
		var angle := deg_to_rad(form.x) + (fraction - extent * (1.0 - u)) * turn
		var breadth := 1.0 + recovery * 0.07
		path.append(center + Vector2(cos(angle) * form.z * face,sin(angle) * form.w) * breadth)
		fringe.append(center + Vector2(cos(angle + 0.06) * (form.z + 14.0) * face,
			sin(angle + 0.06) * (form.w + 12.0)) * breadth)
		echo.append(center + Vector2(cos(angle - turn * 0.08) * (form.z - 12.0) * face,
			sin(angle - turn * 0.08) * (form.w - 8.0)) * breadth)
	var staff_tip := to_local(hero.held_weapon.staff_tip()) + Vector2(15.0 * face,-1.0)
	if hero.is_on_floor():
		staff_tip.y = minf(staff_tip.y,-14.0)
	var following := smoothstep(0.05,0.54,progress) * (1.0 - recovery * 0.75)
	var bend := (staff_tip - path[-1]).limit_length(54.0) * following
	for i in path.size():
		var shift := bend * smoothstep(0.2,1.0,float(i) / float(path.size() - 1))
		path[i] += shift
		fringe[i] += shift
		echo[i] += shift
	var width := (31.0 if index == 2 else 23.0) * (1.0 - recovery * 0.54) \
		* lerpf(0.56,1.0,smoothstep(0.0,0.46,progress))
	Brush.stroke(layer,path,width * 0.95,Color("ba5c27"),GOLD,strength * 0.32)
	Brush.paint(layer,echo,width * 0.53,Brush.Ink.TIDE,time + 0.13,strength * 0.58)
	Brush.paint(layer,path,width,Brush.Ink.GOLD,time,strength,Color(1.12,1.04,0.92))
	Brush.paint(layer,fringe,12.0,Brush.Ink.FILIGREE,time,strength * 0.86)
	Brush.stroke(layer,fringe,3.2,AMBER,IVORY,strength * 0.72)
	Brush.glint(layer,path[-1],(23.0 if index == 2 else 15.0) * (1.0 - recovery),turn,IVORY,strength)
	if index == 2 and recovery > 0.0 and hero.is_on_floor():
		Brush.halo(layer,Vector2(71.0 * face,-12.0),Vector2(34.0 + recovery * 49.0,10.0 + recovery * 9.0),
			time * 8.0,1.45,GOLD,sin(PI * recovery) * 0.62)

func draw_spin(layer: Node2D, near: bool, time: float, start: float,
		progress: float, recovery: float, face: float) -> void:
	var angle: float = hero.combat_angle
	var charge := smoothstep(0.018,start,time)
	var opened := smoothstep(0.0,0.47,progress)
	var breaking := smoothstep(0.08,0.94,recovery)
	if not near:
		var seal_power := charge * pow(1.0 - recovery,1.03)
		var seal_size := Vector2(102.0 + 54.0 * opened,21.0 + 11.0 * opened)
		Ornament.draw_ring(layer,Ornament.Part.SEAL,Vector2(0.0,-23.0),seal_size,
			0.018 * face,-time * 8.1 * face,charge,breaking,Color(1.13,1.06,0.80,seal_power * 0.91))
	if time < start:
		if near:
			var tip := to_local(hero.held_weapon.staff_tip())
			Brush.glint(layer,tip,10.0 + charge * 18.0,time * 9.5,FOAM,charge)
	if time < start - 0.039:
		return
	var energy := smoothstep(start - 0.039,start + 0.035,time) * pow(1.0 - recovery,1.43)
	var radius := lerpf(81.0,177.0,smoothstep(0.0,0.53,progress)) * (1.0 + recovery * 0.10)
	draw_spin_orbits(layer,near,angle,face,opened,recovery,breaking,energy)
	var extent := lerpf(0.97,3.54,smoothstep(0.0,0.59,progress)) * (1.0 - recovery * 0.61)
	for strand in 2:
		var phase := angle + (PI + 0.22) * strand + recovery * (0.53 + strand * 0.5)
		var path := PackedVector2Array()
		var start_u := 0.0
		var width := (32.0 - strand * 8.5) * lerpf(1.0,0.38,recovery)
		var opacity := energy * (1.0 if near else 0.65) * (1.0 - strand * 0.16)
		for i in 41:
			var u := float(i) / 40.0
			var turn := phase - extent * (1.0 - u)
			var depth := sin(turn)
			if (depth >= 0.0) != near:
				paint_spin_section(layer,path,width,strand,time,opacity,Vector2(start_u,u - 0.025))
				path.clear()
				continue
			if path.is_empty():
				start_u = u
			var wave := sin(turn * 3.0 - time * 29.0) * 5.1
			var lift := sin(u * PI * 0.86) * (11.0 + strand * 9.0) * (1.0 - recovery)
			path.append(Vector2(cos(turn) * (radius - strand * 12.0 + wave) * face,
				-75.0 - strand * 8.0 + depth * (37.0 + strand * 7.0) + wave - lift + recovery * 26.0))
		paint_spin_section(layer,path,width,strand,time,opacity,Vector2(start_u,1.0))
		if (sin(phase) >= 0.0) == near and energy > 0.06:
			var core := FOAM if strand == 0 else GOLD
			Brush.glint(layer,path[-1],(19.0 - strand * 5.0) * energy,phase + 0.18,core,energy * 0.86)

func draw_spin_orbits(layer: Node2D, near: bool, angle: float, face: float, opened: float,
		recovery: float, breaking: float, energy: float) -> void:
	var half := 1 if near else -1
	var reveal := lerpf(0.28,1.03,opened)
	var gold_tilt := (0.29 + sin(angle * 0.72) * 0.096) * face
	var wind_tilt := (-0.39 + cos(angle * 0.62) * 0.10) * face
	var gold_radii := Vector2(102.0 + opened * 88.0,32.0 + opened * 34.0)
	var wind_radii := Vector2(87.0 + opened * 77.0,28.0 + opened * 28.0)
	Ornament.draw_ring(layer,Ornament.Part.SEAL,Vector2(0.0,-75.0 + recovery * 21.0),gold_radii,
		gold_tilt,(0.48 - angle * 0.66) * face,reveal,breaking,
		Color(1.15,1.03,0.84,energy * (0.87 if near else 0.89)),half)
	Ornament.draw_ring(layer,Ornament.Part.WIND,Vector2(0.0,-107.0 + recovery * 18.0),wind_radii,
		wind_tilt,angle * 0.88 * face,reveal,breaking * 0.82,
		Color(1.03,1.02,1.16,energy * (0.77 if near else 0.87)),half)
	for i in 8:
		var turn := angle * 0.83 + i * TAU / 8.0 + recovery * (0.48 + (i % 3) * 0.11)
		var depth := sin(turn)
		if (depth >= 0.0) != near:
			continue
		var visible := smoothstep(0.08 + (i % 3) * 0.10,0.44 + (i % 3) * 0.07,opened)
		var spread := 1.0 + breaking * (0.16 + (i % 4) * 0.038)
		var position := Vector2(cos(turn) * (gold_radii.x - 4.0) * face,depth * (49.0 + (i % 3) * 8.0))
		position = position.rotated(gold_tilt) * spread + Vector2(0.0,-81.0 + recovery * 17.0)
		var watery := i % 2 == 0
		var size := (Vector2(43.0,20.0) if watery else Vector2(30.0,33.0)) \
			* lerpf(0.74,1.15,(1.0 + depth) * 0.5) \
			* (1.0 - breaking * 0.51)
		var part := Ornament.Part.WATER_PETAL if watery else Ornament.Part.FIRE_PETAL
		Ornament.draw_piece(layer,part,position,size,turn * face + gold_tilt + 0.37,
			Color(1.10,1.02,0.94,visible * energy * (0.95 if near else 0.73)))

func paint_spin_section(layer: Node2D, path: PackedVector2Array, width: float, strand: int,
		time: float, opacity: float, span: Vector2) -> void:
	Brush.stroke(layer,path,width * 0.59,SHADE,JADE,opacity * 0.49)
	Brush.paint(layer,path,width,Brush.Ink.TIDE,
		time + strand * 0.067,opacity,Color(1.05,1.13,1.14),span)
	Brush.stroke(layer,path,3.8,JADE,FOAM,opacity * 0.62)

func draw_dash_wake(layer: Node2D) -> void:
	if dash_fading <= 0.0 or dash_path.size() < 2:
		return
	var power := dash_fading / 0.18
	var face := dash_face
	var time: float = hero.clock
	var wake := PackedVector2Array()
	var low := PackedVector2Array()
	var high := PackedVector2Array()
	var tail := dash_path[0] + Vector2(-153.0 * face,8.0)
	for i in 35:
		var u := float(i) / 34.0
		var v := u * (dash_path.size() - 1)
		var index := mini(int(v),dash_path.size() - 2)
		var track := dash_path[index].lerp(dash_path[index + 1],v - index)
		var wake_point := to_local(tail.lerp(track,smoothstep(0.0,0.84,u)))
		wake.append(wake_point + Vector2(0.0,sin(u * 7.3 + time * 32.0) * 10.0))
		low.append(wake_point + Vector2(-15.0 * face,35.0 - 24.0 * u))
		high.append(wake_point + Vector2(-17.0 * face,-28.0 + 16.0 * u))
	Brush.stroke(layer,wake,54.0 * power,Color("9e392f"),AMBER,0.57 * power)
	Brush.paint(layer,wake,68.0 * power,Brush.Ink.FURNACE,time,power,Color(1.13,1.06,0.91))
	Brush.paint(layer,low,31.0 * power,Brush.Ink.PRESSURE,time + 0.08,0.77 * power)
	Brush.paint(layer,high,23.0 * power,Brush.Ink.FILIGREE,time + 0.16,0.82 * power)

func draw_dash(layer: Node2D, time: float, start: float, progress: float, recovery: float, face: float) -> void:
	if time < start:
		var heel := Vector2(-23.0 * face,-23.0)
		Brush.halo(layer,heel,Vector2(36.0,13.0),time * 12.0,1.3,AMBER,time / start)
		Brush.glint(layer,heel,18.0,face * -0.32,GOLD,time / start)
		return
	var power := pow(1.0 - recovery,1.7)
	var tip := to_local(hero.held_weapon.staff_tip())
	var lead := Vector2((110.0 + 43.0 * sin(progress * PI)) * face,-74.0 + 15.0 * recovery)
	lead = lead.lerp(tip,0.16)
	var path := PackedVector2Array()
	var fringe := PackedVector2Array()
	var below := PackedVector2Array()
	for i in 29:
		var u := float(i) / 28.0
		var point := tip.lerp(lead,u)
		point.x = maxf(42.0,point.x * face - (1.0 - u) * 94.0) * face
		point.y += 27.0 * sin(PI * u) - 16.0 * (1.0 - u)
		path.append(point)
		fringe.append(point + Vector2(0.0,-28.0 * sin(PI * u) - 4.0))
		below.append(point + Vector2(-8.0 * face,18.0 * sin(PI * u)))
	var pressure := pow(sin(PI * clampf(progress + 0.20,0.0,1.0)),0.7)
	Brush.halo(layer,lead - Vector2(36.0 * face,5.0),Vector2(25.0,48.0) * (0.78 + pressure * 0.46),
		time * -16.5 * face,1.85,AMBER,power * pressure * 0.82)
	Brush.stroke(layer,path,45.0 * power,Color("a63825"),GOLD,power * 0.51)
	Brush.paint(layer,below,32.0 * power,Brush.Ink.FURNACE,time + 0.03,power * 0.80)
	Brush.paint(layer,path,50.0 * power,Brush.Ink.PRESSURE,time,power,Color(1.15,1.07,0.93))
	Brush.paint(layer,fringe,22.0 * power,Brush.Ink.FILIGREE,time + 0.09,power * 0.92)
	Brush.glint(layer,lead,29.0 * power,0.1,IVORY,power)

func draw_cast(layer: Node2D, time: float) -> void:
	var palm := to_local(hero.held_weapon.casting_palm())
	var charge := clampf(time / Motion.WHEEL_RELEASE,0.0,1.0)
	var leaving := clampf((time - Motion.WHEEL_RELEASE) / 0.09,0.0,1.0)
	if leaving >= 1.0:
		return
	var alpha := charge * (1.0 - leaving)
	var measure := lerpf(39.0,20.0,charge) + leaving * 23.0
	Brush.halo(layer,palm,Vector2(measure,measure * 0.73),time * -20.0,2.2,GOLD,alpha * 0.85)
	for arm in 2:
		var arc := PackedVector2Array()
		for i in 21:
			var u := float(i) / 20.0
			var angle := arm * PI + time * 36.0 + u * 2.72
			var radius := lerpf(27.0,8.0,charge) + 14.0 * leaving + (1.0 - u) * 10.0
			arc.append(palm + Vector2(cos(angle),sin(angle) * 0.76) * radius)
		Brush.paint(layer,arc,9.4,Brush.Ink.TIDE if arm == 1 else Brush.Ink.GOLD,time,alpha)
		Brush.stroke(layer,arc,3.8,JADE if arm == 1 else AMBER,IVORY,alpha)
	Brush.glint(layer,palm,7.0 + charge * 13.0,time * 7.0,IVORY,alpha)
