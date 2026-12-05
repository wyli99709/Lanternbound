extends Node2D
## Charge-only presentation. Every stored position is in world space.

const Motion = preload("res://scripts/cloud_stag_charge_motion.gd")
const GOLD = preload("res://scripts/cloud_stag_gold.gdshader")
var actor
var settings: Dictionary
var art: Dictionary = {}
var particles: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []
var foreground: Node2D
var gold_sprite: Sprite2D
var gold_material: ShaderMaterial
var stage := ""
var previous_position := Vector2.ZERO
var trail_distance := 0.0
var ghost_distance := 0.0
var spark_time := 0.0
var serial := 0
var last_gait := -1
var launch_count := 0
var brake_count := 0
var hit_count := 0

func _ready() -> void:
	z_index = -1
	settings = DB.read_json("cloud_stag_charge").vfx
	var atlas: Texture2D = DB.texture(settings.atlas)
	for key: String in settings.regions:
		var region: Array = settings.regions[key]
		var part := AtlasTexture.new()
		part.atlas = atlas
		part.region = Rect2(region[0], region[1], region[2], region[3])
		part.filter_clip = true
		art[key] = part
	foreground = Node2D.new()
	foreground.z_index = 3
	foreground.draw.connect(draw_front)
	add_child(foreground)
	gold_material = ShaderMaterial.new()
	gold_material.shader = GOLD
	gold_sprite = Sprite2D.new()
	gold_sprite.centered = false
	gold_sprite.material = gold_material
	gold_sprite.hide()
	foreground.add_child(gold_sprite)
	previous_position = actor.global_position

func blocked() -> bool:
	return not is_instance_valid(actor) or actor.dead or not is_instance_valid(actor.arena.player) or actor.arena.player.dead or actor.arena.cutscene_active

func _physics_process(_delta: float) -> void:
	# Parent drives sync after pose/movement; this guard also runs on its defeat tick.
	if blocked():
		clear_effects()

func clear_effects() -> void:
	stage = ""
	particles.clear()
	ghosts.clear()
	if is_instance_valid(gold_sprite):
		gold_sprite.hide()
	queue_redraw()
	if is_instance_valid(foreground):
		foreground.queue_redraw()

func sync(delta: float) -> void:
	if blocked():
		clear_effects()
		return
	advance_particles(delta)
	var next_stage: String = actor.state if Motion.active(actor) else ""
	var moved: float = actor.global_position.distance_to(previous_position)
	previous_position = actor.global_position
	if next_stage != stage:
		var previous := stage
		stage = next_stage
		if stage == "windup":
			trail_distance = 0.0
			ghost_distance = 0.0
			last_gait = -1
		elif stage == "strike":
			launch_count += 1
			emit_burst(actor.global_position + Vector2(-actor.facing * 35.0, -18), Vector2(245, 145), 0.40, false)
			for i in 12:
				emit_spark(actor.global_position + Vector2(-actor.facing * 15.0, -24), Vector2(-actor.facing * (70 + i * 13), -40.0 - sin(i * 1.4) * 56), 0.25 + i * 0.014)
			actor.arena.shake = maxf(actor.arena.shake, float(settings.launch_shake))
		elif stage == "recover" and previous == "strike":
			brake_count += 1
			emit_cloud(actor.global_position + Vector2(actor.facing * 95, -8), Vector2(actor.facing * 68, -18), Vector2(240, 85), 0.58, 0.92)
			emit_cloud(actor.global_position + Vector2(-actor.facing * 70, -5), Vector2(-actor.facing * 42, -11), Vector2(180, 62), 0.48, 0.75)
			actor.arena.shake = maxf(actor.arena.shake, float(settings.brake_shake))
	if stage == "strike":
		trail_distance += moved
		ghost_distance += moved
		var spacing: float = settings.trail_spacing
		if trail_distance >= spacing:
			trail_distance = fposmod(trail_distance, spacing)
			emit_cloud(actor.global_position + Vector2(-actor.facing * 62.0, -31), Vector2(-actor.facing * 38.0, -12), Vector2(180, 78), float(settings.trail_lifetime), 0.56)
		if ghost_distance >= float(settings.ghost_spacing):
			ghost_distance = fposmod(ghost_distance, float(settings.ghost_spacing))
			ghosts.append({"transform":actor.sprite.global_transform, "texture":actor.sprite.texture, "offset":actor.sprite.offset, "age":0.0})
			if ghosts.size() > 3:
				ghosts.pop_front()
		var gait: int = actor.sprite.get_meta("charge_frame", 0)
		if gait != last_gait and gait in [0, 3, 4]:
			var foot_x: float = -92.0 if gait == 0 else (47.0 if gait == 3 else -25.0)
			emit_cloud(actor.global_position + Vector2(actor.facing * foot_x, -2), Vector2(-actor.facing * 35.0, -7), Vector2(115, 37), 0.30, 0.78)
		last_gait = gait
	if stage in ["windup", "strike"]:
		spark_time += delta
		if spark_time >= 0.04:
			spark_time = fposmod(spark_time, 0.04)
			var point := Motion.marker(actor, "lamp")
			emit_spark(point, Vector2(-actor.facing * (20.0 + serial % 4 * 14.0), -22.0 - serial % 5 * 9.0), 0.28)
	update_gold()
	queue_redraw()
	foreground.queue_redraw()

func update_gold() -> void:
	if stage.is_empty():
		gold_sprite.hide()
		return
	var strength := 0.0
	if stage == "windup":
		var progress: float = actor.state_time / float(actor.WINDUP.ram)
		strength = smoothstep(0.14, 0.95, progress) * 0.86
	elif stage == "strike":
		strength = 0.78
	else:
		strength = (1.0 - smoothstep(0.0, 0.22, actor.state_time)) * 0.65
	if actor.phase == 2:
		strength *= 1.24
	gold_sprite.texture = actor.sprite.texture
	gold_sprite.offset = actor.sprite.offset
	gold_sprite.transform = actor.sprite.transform
	gold_material.set_shader_parameter("strength", strength)
	gold_material.set_shader_parameter("flow", actor.clock)
	gold_sprite.visible = strength > 0.01

func advance_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var item: Dictionary = particles[i]
		item.age += delta
		item.position += item.velocity * delta
		if item.kind == "spark":
			item.velocity.y += 80.0 * delta
		if item.age >= item.life:
			particles.remove_at(i)
	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i].age += delta
		if ghosts[i].age >= float(settings.ghost_lifetime):
			ghosts.remove_at(i)

func append_particle(item: Dictionary) -> void:
	serial += 1
	particles.append(item)
	if particles.size() > int(settings.particle_budget):
		particles.pop_front()

func emit_cloud(at: Vector2, velocity: Vector2, size_: Vector2, life: float, alpha: float) -> void:
	append_particle({"kind":"cloud", "position":at, "velocity":velocity, "size":size_, "life":life, "age":0.0, "alpha":alpha, "facing":actor.facing, "spin":sin(serial * 1.8) * 0.12})

func emit_spark(at: Vector2, velocity: Vector2, life: float) -> void:
	append_particle({"kind":"spark", "position":at, "velocity":velocity, "life":life, "age":0.0, "size":1.0 + serial % 3 * 0.6})

func emit_burst(at: Vector2, size_: Vector2, life: float, front: bool) -> void:
	append_particle({"kind":"burst", "position":at, "velocity":Vector2.ZERO, "size":size_, "life":life, "age":0.0, "front":front, "facing":actor.facing})

func confirmed_hit(at: Vector2) -> void:
	if blocked():
		return
	hit_count += 1
	emit_burst(at, Vector2(190, 160), 0.32, true)
	for i in 16:
		var angle := i * TAU / 16.0 + 0.13
		emit_spark(at, Vector2(cos(angle), sin(angle)) * (100.0 + i % 4 * 30.0), 0.22 + i % 4 * 0.04)
	actor.arena.shake = maxf(actor.arena.shake, float(settings.hit_shake))
	foreground.queue_redraw()

func stamp(canvas: Node2D, kind: String, at: Vector2, size_: Vector2, alpha: float, facing: int = 1, rotation_: float = 0.0) -> void:
	canvas.draw_set_transform(at, rotation_, Vector2(facing, 1))
	canvas.draw_texture_rect(art[kind], Rect2(-size_ * 0.5, size_), false, Color(1,1,1,alpha))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw() -> void:
	if art.is_empty():
		return
	for ghost in ghosts:
		var p: float = ghost.age / float(settings.ghost_lifetime)
		var relative: Transform2D = global_transform.affine_inverse() * ghost.transform
		draw_set_transform_matrix(relative)
		draw_texture(ghost.texture, ghost.offset, Color(0.68, 0.52, 0.86, (1.0 - p) * 0.16))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	for item in particles:
		if item.kind == "spark" or (item.kind == "burst" and item.front):
			continue
		var p: float = item.age / item.life
		var at: Vector2 = to_local(item.position)
		if item.kind == "cloud":
			stamp(self, "wisp", at, item.size * (1.0 + p * 0.45), (1.0 - p) * item.alpha, item.facing, item.spin * p)
		else:
			stamp(self, "burst", at, item.size * (0.55 + p * 0.9), pow(1.0 - p, 1.6), item.facing)
	if stage == "windup":
		var p: float = clampf(actor.state_time / float(actor.WINDUP.ram), 0, 1)
		for i in 2:
			var at := Vector2(actor.facing * (-70.0 + i * 105.0 + cos(actor.clock * 5.0) * 12.0), -12.0 - i * 10.0)
			stamp(self, "wisp", at, Vector2(185, 57) * (0.7 + p * 0.4), p * 0.52, actor.facing, (i * 2 - 1) * p * 0.08)
	elif stage == "strike":
		var pulse := 1.0 + sin(actor.state_time * 22.0) * 0.045
		stamp(self, "wake", Vector2(-actor.facing * 93, -82), Vector2(430,155) * pulse, 0.86, actor.facing)
		stamp(self, "wisp", Vector2(-actor.facing * 88, -23), Vector2(365,85), 0.84, actor.facing)

func lightning(canvas: Node2D, from: Vector2, to: Vector2, seed_: float, strength: float) -> void:
	var line := PackedVector2Array()
	var tick := floorf(actor.clock * 24.0)
	var normal := (to - from).orthogonal().normalized()
	for i in 9:
		var p := i / 8.0
		var offset := sin(i * 2.7 + tick * 1.8 + seed_) * sin(p * PI) * 5.5
		line.append(from.lerp(to, p) + normal * offset)
	canvas.draw_polyline(line, Color(1.0,0.54,0.16,0.13 * strength), 7.0, true)
	canvas.draw_polyline(line, Color(1.0,0.74,0.32,0.80 * strength), 2.0, true)
	canvas.draw_polyline(line, Color(1.0,0.97,0.80,0.90 * strength), 0.8, true)

func draw_front() -> void:
	if art.is_empty():
		return
	for item in particles:
		var p: float = item.age / item.life
		var at: Vector2 = to_local(item.position)
		if item.kind == "spark":
			var alpha := 1.0 - p
			var length_: Vector2 = item.velocity.normalized() * (3.0 + (1.0 - p) * 7.0)
			foreground.draw_line(at - length_, at, Color(1.0,0.71,0.29,alpha * 0.8), item.size, true)
			foreground.draw_circle(at, item.size * 0.54, Color(1.0,0.94,0.68,alpha))
		elif item.kind == "burst" and item.front:
			stamp(foreground, "burst", at, item.size * (0.6 + p * 0.9), pow(1.0 - p, 1.5), item.facing)
	if stage.is_empty():
		return
	var head := to_local(Motion.marker(actor, "head"))
	var lamp := to_local(Motion.marker(actor, "lamp"))
	var strength := 1.0
	if stage == "windup":
		strength = smoothstep(0.18, 0.90, actor.state_time / float(actor.WINDUP.ram))
	elif stage == "recover":
		strength = 1.0 - smoothstep(0.0, 0.20, actor.state_time)
	var count := 5 if actor.phase == 2 else 3
	for i in count:
		var angle: float = actor.clock * 5.4 + i * TAU / count
		var orbit := lamp + Vector2(cos(angle) * 19.0, sin(angle) * 11.0)
		foreground.draw_circle(orbit, 3.5, Color(1.0,0.60,0.16,strength * 0.12))
		foreground.draw_circle(orbit, 1.2, Color(1.0,0.94,0.68,strength * 0.9))
	if strength > 0.04:
		lightning(foreground, lamp, head + Vector2(-actor.facing * 22.0, -30), 0.4, strength * 0.75)
		if actor.phase == 2:
			lightning(foreground, head + Vector2(-actor.facing * 15, -27), head + Vector2(-actor.facing * 86, -57), 2.1, strength * 0.8)
	if stage == "strike":
		var size_ := Vector2(210, 232) * Vector2(1.0, 1.0 + sin(actor.state_time * 26.0) * 0.035)
		stamp(foreground, "crest", Vector2(actor.facing * (142.0 - size_.x * 0.5), -103), size_, 0.86 if actor.phase == 1 else 0.98, actor.facing)
