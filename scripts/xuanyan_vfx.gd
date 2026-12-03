extends Node2D
## Procedural ink-blade arcs, parry flashes, shadow-step ghosts, and awakening flames for Xuanyan.

const Brush = preload("res://scripts/brush_trail.gd")
const Ornament = preload("res://scripts/combat_ornaments.gd")
const Events = preload("res://scripts/vfx_art.gd")

const IVORY := Color("fff4d6")
const CRIMSON := Color("f05b32")
const GOLD := Color("ffcf68")
const INDIGO := Color("3b4f8c")

const ATTACK_ARCS := [
	Vector4(-42.0, 22.0, 122.0, 48.0),   # attack_1 horizontal forehand
	Vector4(-72.0, 52.0, 126.0, 74.0),   # attack_2 overhead diagonal cleave
	Vector4(-105.0, 38.0, 148.0, 78.0),  # attack_3 heavy finisher
	Vector4(-78.0, 62.0, 122.0, 74.0),   # attack_air downward cleave
]

var hero
var back := Node2D.new()
var front := Node2D.new()
var ghosts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var ghost_clock := 0.0
var spark_clock := 0.0
var was_drawing := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "XuanyanCombatVFX"
	back.z_index = -1
	front.z_index = 3
	add_child(back)
	add_child(front)
	back.draw.connect(draw_layer.bind(back, false))
	front.draw.connect(draw_layer.bind(front, true))


func reset() -> void:
	for ghost in ghosts:
		if is_instance_valid(ghost.sprite):
			ghost.sprite.queue_free()
	ghosts.clear()
	sparks.clear()
	bursts.clear()
	ghost_clock = 0.0
	was_drawing = false
	back.queue_redraw()
	front.queue_redraw()


func weapon_palette() -> Array[Color]:
	if hero != null and hero.awakening_remaining > 0.0:
		return [CRIMSON, GOLD, IVORY]
	var weapon_id: String = Session.profile.get("equipped", {}).get("weapon", "cantie_dao")
	match weapon_id:
		"songyan_dao":
			return [Color("3f7fa3"), Color("99d6e8"), IVORY]
		"liuying_dao":
			return [Color("8f63c9"), Color("d7b8ff"), Color("f5ebff")]
		"yaodeng_dao":
			return [Color("d9a32b"), Color("ffea85"), Color("fff9db")]
		_:
			return [Color("6f7f91"), Color("d2dbe3"), IVORY]


func emit_parry_flash() -> void:
	bursts.append({"kind": "parry", "age": 0.0, "life": 0.24, "facing": hero.facing, "pos": Vector2(46.0 * hero.facing, -86.0)})
	emit_sparks(hero.global_position + Vector2(48.0 * hero.facing, -86.0), Vector2(hero.facing * 180.0, -90.0), GOLD, 16)
	if is_instance_valid(hero.arena):
		Events.emit(hero.arena, hero.arena.to_local(hero.global_position + Vector2(46.0 * hero.facing, -84.0)), "reflection", hero.facing, 1.0)


func emit_plunge_impact() -> void:
	bursts.append({"kind": "plunge", "age": 0.0, "life": 0.34, "facing": hero.facing, "pos": Vector2(22.0 * hero.facing, -8.0)})
	emit_sparks(hero.global_position + Vector2(20.0 * hero.facing, -12.0), Vector2(0.0, -190.0), GOLD, 22)
	if is_instance_valid(hero.arena):
		Events.emit(hero.arena, hero.arena.to_local(hero.global_position + Vector2(20.0 * hero.facing, -10.0)), "burst", hero.facing, 1.35)


func emit_awaken_burst() -> void:
	bursts.append({"kind": "awaken", "age": 0.0, "life": 0.45, "facing": hero.facing, "pos": Vector2(0.0, -76.0)})
	emit_sparks(hero.global_position + Vector2(0.0, -78.0), Vector2(0.0, -170.0), CRIMSON, 28)
	if is_instance_valid(hero.arena):
		Events.emit(hero.arena, hero.arena.to_local(hero.global_position + Vector2(0.0, -76.0)), "burst", hero.facing, 1.5)


func emit_sparks(origin: Vector2, velocity: Vector2, pigment: Color, count: int) -> void:
	for i in mini(count, 80 - sparks.size()):
		var drift := velocity * rng.randf_range(0.35, 1.25)
		drift += Vector2(rng.randf_range(-115.0, 115.0), rng.randf_range(-90.0, 35.0))
		sparks.append({
			"position": origin + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 10.0)),
			"velocity": drift,
			"age": 0.0,
			"life": rng.randf_range(0.14, 0.38),
			"size": rng.randf_range(2.2, 6.8),
			"pigment": pigment.lerp(IVORY, rng.randf_range(0.15, 0.72)),
		})


func add_ghost(tint: Color) -> void:
	if ghosts.size() >= 6 or not is_instance_valid(hero.sprite) or hero.sprite.texture == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = hero.sprite.texture
	ghost.centered = false
	ghost.top_level = true
	ghost.z_index = -1
	ghost.modulate = tint
	add_child(ghost)
	ghost.global_transform = hero.sprite.global_transform
	ghosts.append({"sprite": ghost, "age": 0.0, "life": 0.19, "base_a": tint.a})


func _physics_process(delta: float) -> void:
	if hero == null or hero.dead or not hero.is_physics_processing():
		if was_drawing or not ghosts.is_empty():
			reset()
		return
	# Shadow-step (L) or U-thrust dash ghosts
	var dashing: bool = (hero.state == "sunfall" and hero.is_in_move_window()) \
		or (hero.state == "dash" and hero.is_in_move_window()) \
		or (hero.state == "tidal_spin" and hero.plunge_phase == "dive")
	if dashing:
		ghost_clock -= delta
		if ghost_clock <= 0.0:
			var tint := Color(0.45, 0.62, 1.0, 0.34) if hero.state == "sunfall" else Color(1.0, 0.74, 0.32, 0.28)
			if hero.awakening_remaining > 0.0:
				tint = Color(1.0, 0.48, 0.22, 0.36)
			add_ghost(tint)
			ghost_clock = 0.032
	else:
		ghost_clock = 0.0

	# Awakening persistent rising flame embers
	if hero.awakening_remaining > 0.0:
		spark_clock -= delta
		if spark_clock <= 0.0:
			emit_sparks(hero.global_position + Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(-110.0, -24.0)),
				Vector2(hero.facing * -25.0, -110.0), GOLD if rng.randf() > 0.4 else CRIMSON, 2)
			spark_clock = 0.055

	for i in range(ghosts.size() - 1, -1, -1):
		var ghost := ghosts[i]
		ghost.age += delta
		if ghost.age >= ghost.life:
			if is_instance_valid(ghost.sprite):
				ghost.sprite.queue_free()
			ghosts.remove_at(i)
		elif is_instance_valid(ghost.sprite):
			ghost.sprite.modulate.a = float(ghost.base_a) * pow(1.0 - ghost.age / ghost.life, 1.4)

	for i in range(sparks.size() - 1, -1, -1):
		var spark := sparks[i]
		spark.age += delta
		if spark.age >= spark.life:
			sparks.remove_at(i)
		else:
			spark.velocity.y += 120.0 * delta
			spark.position += spark.velocity * delta

	for i in range(bursts.size() - 1, -1, -1):
		bursts[i].age += delta
		if bursts[i].age >= bursts[i].life:
			bursts.remove_at(i)

	var drawing: bool = hero.state != "idle" or hero.awakening_remaining > 0.0 \
		or not sparks.is_empty() or not bursts.is_empty()
	if drawing or was_drawing:
		back.queue_redraw()
		front.queue_redraw()
	was_drawing = drawing


func draw_layer(layer: Node2D, near: bool) -> void:
	if hero == null or hero.dead:
		return
	var pal := weapon_palette()
	var face: float = float(hero.facing)
	var t: float = hero.clock

	# Persistent awakening flame aura behind hero
	if not near and hero.awakening_remaining > 0.0:
		var pulse := 0.85 + 0.15 * sin(t * 14.0)
		var fade := clampf(hero.awakening_remaining / 0.8, 0.0, 1.0)
		Brush.halo(layer, Vector2(0.0, -20.0), Vector2(58.0, 16.0) * pulse, t * 7.5 * face, 2.2, GOLD, 0.72 * fade)
		Ornament.draw_ring(layer, Ornament.Part.SEAL, Vector2(0.0, -76.0), Vector2(54.0, 68.0) * pulse,
			0.08 * face, -t * 4.5 * face, 1.0, 0.15, Color(1.18, 0.72, 0.35, 0.42 * fade))

	if near:
		for spark in sparks:
			var loc := to_local(spark.position)
			var life: float = 1.0 - spark.age / spark.life
			Brush.glint(layer, loc, spark.size * (0.25 + life * 0.75), spark.velocity.angle(), spark.pigment, 0.85 * life)

		for burst in bursts:
			var u: float = clampf(burst.age / burst.life, 0.0, 1.0)
			var alpha := pow(1.0 - u, 1.35)
			var pos: Vector2 = burst.pos
			if burst.kind == "parry":
				Brush.halo(layer, pos, Vector2(22.0 + u * 54.0, 34.0 + u * 58.0), t * 18.0, 2.6, GOLD, alpha)
				Brush.glint(layer, pos, 34.0 * (1.0 - u * 0.5), 0.2, IVORY, alpha)
			elif burst.kind == "plunge":
				Brush.halo(layer, pos, Vector2(46.0 + u * 168.0, 14.0 + u * 36.0), t * 9.0, 2.4, GOLD, alpha * 0.9)
				Brush.halo(layer, pos + Vector2(0.0, -14.0), Vector2(30.0 + u * 115.0, 10.0 + u * 22.0), -t * 11.0, 1.8, CRIMSON, alpha * 0.7)
			elif burst.kind == "awaken":
				Brush.halo(layer, pos, Vector2(42.0 + u * 175.0, 42.0 + u * 130.0), t * 10.0, 2.8, CRIMSON, alpha * 0.85)
				Brush.halo(layer, pos, Vector2(28.0 + u * 130.0, 28.0 + u * 98.0), -t * 14.0, 2.2, GOLD, alpha)

	# Active state weapon arcs
	if near and hero.state in ["attack", "air"]:
		draw_attack_arc(layer, pal, face)
	elif hero.state == "dash":
		draw_parry_thrust(layer, near, pal, face)
	elif hero.state == "lantern_wheel":
		draw_wheel_cleave(layer, near, pal, face)
	elif near and hero.state == "tidal_spin":
		draw_plunge(layer, pal, face)
	elif near and hero.state == "sunfall":
		draw_shadow_step(layer, pal, face)


func draw_attack_arc(layer: Node2D, pal: Array[Color], face: float) -> void:
	if not hero.action.has("active_frames"):
		return
	var a0 := int(hero.action.active_frames[0])
	var a1 := int(hero.action.active_frames[1])
	var f: int = hero.active_frame
	if f < a0 or f > a1 + 1:
		return
	var idx: int = 3 if hero.state == "air" else clampi(hero.combo, 0, 2)
	var form: Vector4 = ATTACK_ARCS[idx]
	var progress := clampf(float(f - a0 + 1) / float(maxi(1, a1 - a0 + 2)), 0.0, 1.0)
	var fade := 1.0 if f <= a1 else 0.45
	var center := Vector2(22.0 * face, -84.0)
	var path := PackedVector2Array()
	var turn := deg_to_rad(form.y - form.x)
	var span := 0.72 * progress
	for i in 19:
		var u := float(i) / 18.0
		var ang := deg_to_rad(form.x) + (progress - span * (1.0 - u)) * turn
		path.append(center + Vector2(cos(ang) * form.z * face, sin(ang) * form.w))
	var width := (24.0 if idx == 2 else 17.0) * fade
	Brush.stroke(layer, path, width, pal[0], pal[1], 0.55 * fade)
	Brush.stroke(layer, path, width * 0.36, pal[1], pal[2], 0.85 * fade)
	Brush.glint(layer, path[-1], 14.0 * fade, turn, pal[2], 0.8 * fade)


func draw_parry_thrust(layer: Node2D, near: bool, pal: Array[Color], face: float) -> void:
	var t: float = hero.action_time
	if near and hero.is_in_parry_window():
		var pulse := 0.75 + 0.25 * sin(t * 36.0)
		var guard := Vector2(36.0 * face, -86.0)
		Brush.halo(layer, guard, Vector2(14.0, 44.0) * pulse, 0.1 * face, 2.2, GOLD, 0.72)
		Brush.glint(layer, guard + Vector2(6.0 * face, -14.0), 14.0 * pulse, 0.0, IVORY, 0.85)
	elif near and hero.is_in_move_window():
		var col := GOLD if hero.parried_current_cast else pal[1]
		var tail := Vector2(-24.0 * face, -82.0)
		var tip := Vector2((168.0 if hero.parried_current_cast else 142.0) * face, -82.0)
		var path := PackedVector2Array([tail, tail.lerp(tip, 0.5) + Vector2(0.0, -5.0), tip])
		Brush.stroke(layer, path, 28.0 if hero.parried_current_cast else 20.0, pal[0], col, 0.7)
		Brush.stroke(layer, path, 8.0, col, IVORY, 0.92)
		Brush.glint(layer, tip, 24.0 if hero.parried_current_cast else 16.0, 0.0, IVORY, 0.95)


func draw_wheel_cleave(layer: Node2D, near: bool, pal: Array[Color], face: float) -> void:
	var f: int = hero.active_frame
	if f < 2 or f > 8:
		return
	var u := clampf(float(f - 2) / 6.0, 0.0, 1.0)
	var fade := sin(PI * clampf(u * 0.95 + 0.05, 0.0, 1.0))
	var center := Vector2(10.0 * face, -82.0)
	if not near:
		Ornament.draw_ring(layer, Ornament.Part.SEAL, Vector2(0.0, -24.0), Vector2(128.0, 26.0),
			0.0, hero.clock * -10.0 * face, 1.0, 1.0 - fade, Color(1.15, 0.95, 0.65, 0.65 * fade))
		return
	var ring := PackedVector2Array()
	var start_a := u * TAU * 1.15
	for i in 25:
		var ang := start_a - (float(i) / 24.0) * PI * 1.55
		ring.append(center + Vector2(cos(ang) * 144.0 * face, sin(ang) * 56.0))
	Brush.stroke(layer, ring, 26.0 * fade, pal[0], pal[1], 0.68 * fade)
	Brush.stroke(layer, ring, 8.5 * fade, pal[1], pal[2], 0.90 * fade)
	Brush.glint(layer, ring[0], 20.0 * fade, start_a, pal[2], fade)


func draw_plunge(layer: Node2D, pal: Array[Color], face: float) -> void:
	if hero.plunge_phase == "hover":
		Brush.halo(layer, Vector2(16.0 * face, -96.0), Vector2(36.0, 22.0), hero.clock * 14.0, 1.8, GOLD, 0.72)
	elif hero.plunge_phase == "dive":
		var p := PackedVector2Array([Vector2(-10.0 * face, -148.0), Vector2(16.0 * face, -88.0), Vector2(46.0 * face, -14.0)])
		Brush.stroke(layer, p, 24.0, CRIMSON, GOLD, 0.68)
		Brush.stroke(layer, p, 8.0, GOLD, IVORY, 0.92)


func draw_shadow_step(layer: Node2D, pal: Array[Color], face: float) -> void:
	if not hero.is_in_move_window():
		return
	var streak := PackedVector2Array([Vector2(-112.0 * face, -74.0), Vector2(-36.0 * face, -78.0), Vector2(68.0 * face, -76.0)])
	Brush.stroke(layer, streak, 24.0, INDIGO, GOLD, 0.62)
	Brush.stroke(layer, streak, 6.5, GOLD, IVORY, 0.88)
