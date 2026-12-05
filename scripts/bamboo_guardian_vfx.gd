extends Node2D

const SWEEP_SHADER = preload("res://scripts/guardian_bamboo_sweep.gdshader")
const GOLD_SHADER = preload("res://scripts/guardian_gold.gdshader")

var skill := ""
var stage := ""
var age := 0.0
var progress := 0.0
var bearing := 1
var previous_x := 0.0
var track_distance := 0.0
var serial := 0
var settings: Dictionary
var dust: Array[Dictionary] = []
var fragments: Array[Dictionary] = []
var foreground: Node2D
var sweep_sprite: Sprite2D
var sweep_material: ShaderMaterial
var gold_material: ShaderMaterial
var original_material: Material
var dust_texture: Texture2D
var fragment_texture: Texture2D


func _ready() -> void:
	show_behind_parent = true
	z_index = -1
	settings = DB.read_json("bamboo_guardian_vfx")
	previous_x = global_position.x
	dust_texture = DB.texture(settings.dust.texture)
	fragment_texture = DB.texture(settings.fragments.texture)
	foreground = Node2D.new()
	foreground.z_index = 3
	foreground.draw.connect(draw_fragments)
	add_child(foreground)
	sweep_material = ShaderMaterial.new()
	sweep_material.shader = SWEEP_SHADER
	sweep_sprite = Sprite2D.new()
	sweep_sprite.name = "BambooSweep"
	sweep_sprite.texture = DB.texture(settings.sweep.texture)
	sweep_sprite.centered = false
	sweep_sprite.material = sweep_material
	sweep_sprite.z_index = 0
	sweep_sprite.hide()
	add_child(sweep_sprite)
	gold_material = ShaderMaterial.new()
	gold_material.shader = GOLD_SHADER
	original_material = get_parent().sprite.material
	get_parent().sprite.material = gold_material


func _exit_tree() -> void:
	var guardian = get_parent()
	if is_instance_valid(guardian) and is_instance_valid(guardian.sprite):
		guardian.sprite.material = original_material


func _physics_process(delta: float) -> void:
	var guardian = get_parent()
	var hero = guardian.arena.player
	if guardian.dead or not is_instance_valid(hero) or hero.dead:
		clear_effects()
		return
	advance_debris(delta)
	var x := global_position.x
	var moved := absf(x - previous_x)
	previous_x = x
	var next_stage: String = guardian.phase
	var next_skill: String = guardian.move_name
	var entered := next_skill != skill or next_stage != stage
	var was_charging := skill == "charge" and stage == "active"
	if next_skill not in ["sweep", "charge"] or next_stage not in ["windup", "active", "recover"]:
		skill = ""
		stage = ""
		sweep_sprite.hide()
		gold_material.set_shader_parameter("strength", 0.0)
		redraw_layers()
		return
	skill = next_skill
	stage = next_stage
	bearing = int(guardian.facing)
	var tuning: Dictionary = guardian.config[skill]
	var phase_key := "recovery" if stage == "recover" else stage
	var duration := float(tuning[phase_key])
	age = clampf(duration - float(guardian.phase_time), 0.0, duration)
	progress = age / duration
	if skill == "sweep":
		gold_material.set_shader_parameter("strength", 0.0)
		update_sweep(entered)
	else:
		sweep_sprite.hide()
		update_charge(entered, was_charging, moved)
	redraw_layers()


func clear_effects() -> void:
	skill = ""
	stage = ""
	dust.clear()
	fragments.clear()
	sweep_sprite.hide()
	gold_material.set_shader_parameter("strength", 0.0)
	redraw_layers()


func redraw_layers() -> void:
	queue_redraw()
	foreground.queue_redraw()


func update_sweep(entered: bool) -> void:
	var fade_time := float(settings.sweep.afterglow_seconds)
	if stage == "windup":
		sweep_sprite.hide()
		if entered:
			for i in 3:
				emit_fragment(int(settings.fragments.leaf), Vector2(-112.0 - i * 10.0, -182.0 + i * 5.0), Vector2(37.0, -16.0), 14.0 + i * 2.0, 0.57, 28.0)
		return
	if stage == "recover" and age >= fade_time:
		sweep_sprite.hide()
		return
	var stretch := lerpf(0.74, 1.0, smoothstep(0.0, 0.36, progress)) if stage == "active" else 1.0 + age * 0.16
	var display_size := Vector2(settings.sweep.size[0], settings.sweep.size[1])
	var offset := Vector2(settings.sweep.offset[0], settings.sweep.offset[1])
	sweep_sprite.position = Vector2(offset.x * bearing, offset.y)
	sweep_sprite.scale = display_size / Vector2(sweep_sprite.texture.get_size()) * Vector2(bearing * stretch, 1.0)
	sweep_sprite.modulate.a = 1.0 if stage == "active" else 1.0 - age / fade_time
	sweep_material.set_shader_parameter("reveal", minf(1.0, progress * 2.8) if stage == "active" else 1.0)
	sweep_material.set_shader_parameter("dissolve", 0.0 if stage == "active" else age / fade_time)
	sweep_material.set_shader_parameter("flow", progress * 0.7 if stage == "active" else 0.7 + age)
	sweep_sprite.show()
	if entered and stage == "active":
		for i in 9:
			var kind := int(settings.fragments.wood) if i % 3 == 0 else int(settings.fragments.leaf)
			var p := Vector2(82.0 + i * 12.0, -110.0 + sin(i * 1.3) * 26.0)
			emit_fragment(kind, p, Vector2(66.0 + i * 7.0, -45.0 + i * 8.0), 12.0 + i % 4 * 2.0, 0.36 + i * 0.025, 135.0)


func update_charge(entered: bool, was_charging: bool, moved: float) -> void:
	var strength := 0.0
	match stage:
		"windup":
			strength = smoothstep(0.22, 0.96, progress) * 0.82
			if entered:
				emit_dust(-38.0, 148.0, 0.9)
		"active":
			strength = 1.0
			if entered:
				track_distance = 0.0
				emit_dust(-42.0, 244.0, 1.0)
				emit_stones(-18.0, true)
			track_distance += moved
			if track_distance >= float(settings.dust.track_spacing):
				track_distance = fposmod(track_distance, float(settings.dust.track_spacing))
				emit_dust(-40.0, 178.0 + serial % 3 * 13.0, 0.85)
				emit_stones(36.0, false)
		"recover":
			strength = 1.0 - smoothstep(0.0, 0.20, age)
			if was_charging:
				emit_dust(32.0, 236.0, 1.0)
				emit_stones(44.0, true)
	gold_material.set_shader_parameter("strength", strength)
	gold_material.set_shader_parameter("charge_time", get_parent().clock)


func emit_dust(offset: float, width: float, opacity: float) -> void:
	dust.append({"world": global_position + Vector2(offset * bearing, 1.0), "face": bearing,
		"age": 0.0, "width": width, "opacity": opacity})


func emit_stones(offset: float, heavy: bool) -> void:
	var stones: Array = settings.fragments.stones
	for i in (5 if heavy else 2):
		var seed := float((serial * 13 + i * 7) % 19) / 18.0
		var size := lerpf(32.0 if heavy else 22.0, 72.0 if heavy else 46.0, seed)
		emit_fragment(int(stones[(serial + i) % stones.size()]), Vector2(offset + i * 7.0, -8.0),
			Vector2(lerpf(-94.0, 69.0, seed), -lerpf(90.0, 176.0, seed)), size, 0.65, 680.0)
	serial += 1


func emit_fragment(tile: int, offset: Vector2, velocity: Vector2, size: float, life: float, gravity: float) -> void:
	fragments.append({"world": global_position + offset * Vector2(bearing, 1.0),
		"velocity": velocity * Vector2(bearing, 1.0), "tile": tile, "size": size, "life": life,
		"age": 0.0, "spin": (float(tile % 3) - 0.8) * 5.0 * bearing, "rotation": float(serial % 7) * 0.43,
		"gravity": gravity, "floor": global_position.y + 1.0, "bounced": false})


func advance_debris(delta: float) -> void:
	var end: float = settings.dust.frame_ends[-1]
	for i in range(dust.size() - 1, -1, -1):
		dust[i].age += delta
		if float(dust[i].age) >= end:
			dust.remove_at(i)
	for i in range(fragments.size() - 1, -1, -1):
		var p: Dictionary = fragments[i]
		p.age += delta
		if float(p.age) >= float(p.life):
			fragments.remove_at(i)
			continue
		p.velocity.y += float(p.gravity) * delta
		p.world += Vector2(p.velocity) * delta
		p.rotation += float(p.spin) * delta
		if float(p.world.y) > float(p.floor):
			p.world.y = p.floor
			p.velocity = Vector2(float(p.velocity.x) * 0.52, -absf(float(p.velocity.y)) * 0.20 if not p.bounced else 0.0)
			p.bounced = true


func _draw() -> void:
	var cell := Vector2(settings.dust.cell_size[0], settings.dust.cell_size[1])
	var anchor := Vector2(settings.dust.anchor[0], settings.dust.anchor[1])
	var ends: Array = settings.dust.frame_ends
	for cloud in dust:
		var t: float = cloud.age
		var index := 0
		while index < ends.size() - 1 and t >= float(ends[index]):
			index += 1
		@warning_ignore("integer_division")
		var region := Rect2(Vector2(index % int(settings.dust.columns), index / int(settings.dust.columns)) * cell, cell)
		var size := Vector2(float(cloud.width), float(cloud.width) * cell.y / cell.x)
		var drift := Vector2(-float(cloud.face) * t * 21.0, -t * 4.0)
		draw_set_transform(to_local(Vector2(cloud.world)) + drift, 0.0, Vector2(float(cloud.face), 1.0))
		var fade := 1.0 - smoothstep(0.47, float(ends[-1]), t)
		draw_texture_rect_region(dust_texture, Rect2(-anchor / cell * size, size), region, Color(1, 1, 1, fade * float(cloud.opacity)), false, true)
	draw_set_transform(Vector2.ZERO)


func draw_fragments() -> void:
	var cell := float(settings.fragments.cell_size)
	for p in fragments:
		var fade := 1.0 - smoothstep(float(p.life) * 0.58, float(p.life), float(p.age))
		var size := Vector2.ONE * float(p.size)
		foreground.draw_set_transform(to_local(Vector2(p.world)), float(p.rotation))
		foreground.draw_texture_rect_region(fragment_texture, Rect2(-size * 0.5, size),
			Rect2(float(p.tile) * cell, 0.0, cell, cell), Color(1, 1, 1, fade), false, true)
	foreground.draw_set_transform(Vector2.ZERO)
