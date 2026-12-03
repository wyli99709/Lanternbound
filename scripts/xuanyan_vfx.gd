extends Node2D
## Bold sumi-e ink-wash calligraphy VFX for Xuanyan:
## J dry-brush arcs & J3 glint, U inward suction & wind-pierce rings, I dual moon cleaves,
## O hover/sonic rings/twin tidal ink waves, L flowing ink scarf & elastic seals, H twin helices.

const Brush = preload("res://scripts/brush_trail.gd")
const Ornament = preload("res://scripts/combat_ornaments.gd")
const Events = preload("res://scripts/vfx_art.gd")

const TEX_INK_SLASHES := preload("res://assets/vfx/xuanyan_ink_slashes.png")
const TEX_INK_CORES := preload("res://assets/vfx/xuanyan_ink_cores.png")
const TEX_INK_BURST_H := preload("res://assets/vfx/xuanyan_ink_burst_h.png")
const TEX_INK_PLUNGE_O := preload("res://assets/vfx/xuanyan_ink_plunge_o.png")
const TEX_SEALS := preload("res://assets/vfx/xuanyan_seals_fx.png")

const IVORY := Color("fff4d6")
const INK := Color("0d0b12")
const INK_WASH := Color("1d1a26")
const CRIMSON := Color("f05b32")
const BLOOD_RED := Color("d81828")
const BLOOD_BRIGHT := Color("ff4452")
const BLOOD_CORE := Color("ffd6d2")
const GOLD := Color("ffcf68")
const INDIGO := Color("3b4f8c")
const STEP_CYAN := Color("b8dcff")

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
var scarf_points: PackedVector2Array = PackedVector2Array()
var mark_stamp_ages: Dictionary = {}
var ghost_clock := 0.0
var spark_clock := 0.0
var wheel_spark_clock := 0.0
var was_drawing := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "XuanyanCombatVFX"
	back.z_index = -1
	front.z_index = 4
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
	scarf_points.clear()
	mark_stamp_ages.clear()
	ghost_clock = 0.0
	wheel_spark_clock = 0.0
	was_drawing = false
	back.queue_redraw()
	front.queue_redraw()


func weapon_palette() -> Array[Color]:
	if hero != null and hero.awakening_remaining > 0.0:
		return [BLOOD_RED, BLOOD_BRIGHT, BLOOD_CORE]
	var weapon_id: String = Session.profile.get("equipped", {}).get("weapon", "cantie_dao")
	match weapon_id:
		"songyan_dao":
			return [Color("3f7fa3"), Color("99d6e8"), IVORY]
		"liuying_dao":
			return [Color("8f63c9"), Color("d7b8ff"), Color("fff2a6")]
		"yaodeng_dao":
			return [Color("d9a32b"), Color("ffea85"), Color("fff9db")]
		_:
			return [Color("6f7f91"), Color("d2dbe3"), IVORY]


func emit_parry_flash() -> void:
	bursts.append({
		"kind": "parry",
		"age": 0.0,
		"life": 0.34,
		"facing": hero.facing,
		"pos": Vector2(46.0 * hero.facing, -86.0),
	})
	emit_sparks(hero.global_position + Vector2(48.0 * hero.facing, -86.0), Vector2(hero.facing * 220.0, -95.0), GOLD, 20)
	emit_sparks(hero.global_position + Vector2(36.0 * hero.facing, -80.0), Vector2(hero.facing * 155.0, -45.0), INK, 14)


func emit_plunge_impact() -> void:
	var anchor: Vector2 = hero.global_position + Vector2(18.0 * hero.facing, 0.0)
	bursts.append({
		"kind": "plunge",
		"age": 0.0,
		"life": 0.62,
		"facing": hero.facing,
		"world_pos": anchor,
	})
	emit_sparks(anchor + Vector2(0.0, -14.0), Vector2(0.0, -250.0), INK, 24)
	emit_sparks(anchor + Vector2(0.0, -14.0), Vector2(0.0, -220.0), GOLD, 24)


func emit_awaken_burst() -> void:
	bursts.append({
		"kind": "awaken",
		"age": 0.0,
		"life": 0.68,
		"facing": hero.facing,
		"pos": Vector2(0.0, -6.0),
	})
	emit_sparks(hero.global_position + Vector2(0.0, -78.0), Vector2(0.0, -225.0), INK, 24)
	emit_sparks(hero.global_position + Vector2(0.0, -78.0), Vector2(0.0, -205.0), BLOOD_RED, 30)
	emit_sparks(hero.global_position + Vector2(0.0, -78.0), Vector2(0.0, -175.0), BLOOD_BRIGHT, 16)


func emit_step_slash(world_pos: Vector2, slash_idx: int, dir: int) -> void:
	bursts.append({
		"kind": "step_slash",
		"age": 0.0,
		"life": 0.40 if slash_idx < 2 else 0.54,
		"facing": dir,
		"slash_idx": slash_idx,
		"world_pos": world_pos,
		"angle": [-0.14, 0.16, 0.0][clampi(slash_idx, 0, 2)],
	})
	emit_sparks(world_pos, Vector2(dir * 185.0, -95.0), INK, 14 if slash_idx < 2 else 22)
	emit_sparks(world_pos, Vector2(-dir * 155.0, -115.0), STEP_CYAN if slash_idx < 2 else GOLD, 12 if slash_idx < 2 else 20)


func emit_sparks(origin: Vector2, velocity: Vector2, pigment: Color, count: int) -> void:
	for i in mini(count, 120 - sparks.size()):
		var drift := velocity * rng.randf_range(0.35, 1.35)
		drift += Vector2(rng.randf_range(-140.0, 140.0), rng.randf_range(-115.0, 44.0))
		var is_ink := pigment == INK
		sparks.append({
			"position": origin + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0)),
			"velocity": drift,
			"age": 0.0,
			"life": rng.randf_range(0.18, 0.46),
			"size": rng.randf_range(3.2, 9.0) if is_ink else rng.randf_range(2.6, 7.5),
			"pigment": INK if is_ink else pigment.lerp(IVORY, rng.randf_range(0.15, 0.65)),
		})


func add_ghost(tint: Color) -> void:
	if ghosts.size() >= 10 or not is_instance_valid(hero.sprite) or hero.sprite.texture == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = hero.sprite.texture
	ghost.centered = false
	ghost.top_level = true
	ghost.z_index = -1
	ghost.modulate = tint
	add_child(ghost)
	ghost.global_transform = hero.sprite.global_transform
	ghosts.append({"sprite": ghost, "age": 0.0, "life": 0.24, "base_a": tint.a})


func _physics_process(delta: float) -> void:
	if hero == null or hero.dead or not hero.is_physics_processing():
		if was_drawing or not ghosts.is_empty():
			reset()
		return
	var sprinting: bool = hero.state == "xy_step" and hero.step_phase == "sprint"
	var counter_dashing: bool = hero.state == "xy_parry" and hero.parry_phase == "counter_dash"
	var dashing: bool = sprinting \
		or (hero.state == "xy_parry" and hero.is_in_move_window()) \
		or (hero.state == "xy_plunge" and hero.plunge_phase == "dive")
	if dashing:
		ghost_clock -= delta
		if ghost_clock <= 0.0:
			var tint := Color(0.18, 0.25, 0.42, 0.36) if sprinting else (Color(0.95, 0.78, 0.34, 0.48) if counter_dashing else Color(0.16, 0.14, 0.20, 0.42))
			if hero.awakening_remaining > 0.0:
				tint = Color(0.88, 0.12, 0.18, 0.44)
			add_ghost(tint)
			ghost_clock = 0.055 if sprinting else (0.018 if counter_dashing else 0.028)
	else:
		ghost_clock = 0.0

	# Flowing world-space ink scarf during L sprint
	if sprinting:
		var anchor: Vector2 = hero.global_position + Vector2(-12.0 * float(hero.facing), -92.0)
		if scarf_points.is_empty():
			for i in 7:
				scarf_points.append(anchor - Vector2(float(hero.facing) * float(i) * 14.0, 0.0))
		else:
			scarf_points[0] = anchor
			for i in range(1, scarf_points.size()):
				var prev := scarf_points[i - 1]
				var target_p := prev + Vector2(-float(hero.facing) * 16.0, sin(hero.clock * 19.0 - float(i) * 0.8) * 3.5)
				scarf_points[i] = scarf_points[i].lerp(target_p, clampf(delta * 26.0, 0.0, 1.0))
	elif not scarf_points.is_empty():
		scarf_points.clear()

	# Advance mark stamp elastic animations during L
	if hero.state == "xy_step":
		for target in hero.step_marked_targets:
			if is_instance_valid(target):
				var tid: int = target.get_instance_id()
				mark_stamp_ages[tid] = float(mark_stamp_ages.get(tid, 0.0)) + delta
	elif not mark_stamp_ages.is_empty():
		mark_stamp_ages.clear()

	# Tangential droplets during I wheel cleave
	if hero.state == "xy_wheel" and hero.active_frame >= 2 and hero.active_frame <= 8:
		wheel_spark_clock -= delta
		if wheel_spark_clock <= 0.0:
			wheel_spark_clock = 0.028
			var pal := weapon_palette()
			var ang: float = float(hero.clock) * 16.0 * float(hero.facing)
			var pos: Vector2 = hero.global_position + Vector2(cos(ang) * 120.0, -82.0 + sin(ang) * 44.0)
			var tang := Vector2(-sin(ang), cos(ang)) * 185.0 * float(hero.facing)
			emit_sparks(pos, tang, INK, 1)
			emit_sparks(pos, tang * 1.15, pal[1], 1)

	# Awakening persistent ink + blood-red embers
	if hero.awakening_remaining > 0.0:
		spark_clock -= delta
		if spark_clock <= 0.0:
			emit_sparks(
				hero.global_position + Vector2(rng.randf_range(-28.0, 28.0), rng.randf_range(-114.0, -20.0)),
				Vector2(hero.facing * -30.0, -135.0),
				BLOOD_BRIGHT if rng.randf() > 0.40 else (INK if rng.randf() > 0.45 else BLOOD_RED),
				3
			)
			spark_clock = 0.05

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
			spark.velocity.y += 140.0 * delta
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


func draw_sheet_cell(
	layer: Node2D,
	tex: Texture2D,
	cell_idx: int,
	cols: int,
	rows: int,
	center: Vector2,
	size: Vector2,
	rotation_rad: float,
	flip_x: bool,
	tint: Color,
) -> void:
	if tex == null or tint.a <= 0.01:
		return
	var tw := float(tex.get_width()) / float(cols)
	var th := float(tex.get_height()) / float(rows)
	var c := cell_idx % cols
	var r := cell_idx / cols
	var src := Rect2(float(c) * tw, float(r) * th, tw, th)
	layer.draw_set_transform(center, rotation_rad, Vector2(-1.0 if flip_x else 1.0, 1.0))
	layer.draw_texture_rect_region(tex, Rect2(-size * 0.5, size), src, tint)
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_layer(layer: Node2D, near: bool) -> void:
	if hero == null or hero.dead:
		return
	var pal := weapon_palette()
	var face: float = float(hero.facing)
	var t: float = hero.clock

	# Persistent awakening bold ink + blood-red flame aura behind hero
	if not near and hero.awakening_remaining > 0.0:
		var pulse := 0.88 + 0.14 * sin(t * 14.0)
		var fade := clampf(hero.awakening_remaining / 0.8, 0.0, 1.0)
		Brush.halo(layer, Vector2(0.0, -18.0), Vector2(72.0, 20.0) * pulse, t * 8.0 * face, 2.5, INK, 0.78 * fade)
		Brush.halo(layer, Vector2(0.0, -22.0), Vector2(66.0, 16.0) * pulse, -t * 9.0 * face, 2.2, BLOOD_BRIGHT, 0.88 * fade)
		Ornament.draw_ring(layer, Ornament.Part.SEAL, Vector2(0.0, -76.0), Vector2(64.0, 78.0) * pulse,
			0.08 * face, -t * 5.0 * face, 1.0, 0.15, Color(1.22, 0.18, 0.22, 0.62 * fade))

	# Flowing scarf ribbon behind hero during L sprint
	if not near and scarf_points.size() >= 2:
		var local_scarf := PackedVector2Array()
		for p in scarf_points:
			local_scarf.append(to_local(p))
		Brush.stroke(layer, local_scarf, 18.0, INK, STEP_CYAN, 0.72)
		Brush.stroke(layer, local_scarf, 6.0, STEP_CYAN, IVORY, 0.88)

	if near:
		if hero.state == "xy_step" and not hero.step_marked_targets.is_empty():
			draw_marked_seals(layer, face, t)

		for spark in sparks:
			var loc := to_local(spark.position)
			var life: float = 1.0 - spark.age / spark.life
			var sp_sz: float = spark.size * (0.3 + life * 0.75)
			if sp_sz >= 3.0:
				Brush.glint(layer, loc, sp_sz, spark.velocity.angle(), spark.pigment, 0.92 * life)
			elif sp_sz > 0.3:
				layer.draw_circle(loc, maxf(1.0, sp_sz * 0.45), Color(spark.pigment, 0.85 * life))

		for burst in bursts:
			var u: float = clampf(burst.age / burst.life, 0.0, 1.0)
			var alpha := pow(1.0 - u, 1.15)
			if burst.kind == "parry":
				var pos: Vector2 = burst.pos
				draw_sheet_cell(layer, TEX_INK_SLASHES, 3, 2, 2, pos, Vector2(220.0, 205.0) * (0.75 + u * 0.45), 0.0, float(burst.facing) < 0.0, Color(1, 1, 1, 0.92 * alpha))
				draw_sheet_cell(layer, TEX_INK_CORES, 3, 2, 2, pos, Vector2(220.0, 205.0) * (0.75 + u * 0.45), 0.0, float(burst.facing) < 0.0, Color(GOLD, 0.95 * alpha))
				draw_sheet_cell(layer, TEX_SEALS, 3, 2, 2, pos, Vector2(150.0, 150.0) * (0.75 + u * 0.40), u * 0.6, false, Color(1, 1, 1, alpha))
			elif burst.kind == "plunge":
				var pos: Vector2 = to_local(burst.world_pos)
				var fidx := clampi(floori(u * 8.0), 0, 7)
				var flip := float(burst.facing) < 0.0
				draw_sheet_cell(layer, TEX_INK_PLUNGE_O, fidx, 4, 2, pos + Vector2(0.0, -152.0), Vector2(580.0, 350.0), 0.0, flip, Color(1, 1, 1, minf(1.0, alpha * 1.35)))
				# Dual roaring lateral sumi-e ink tidal waves matching full 520px width
				var spread := lerpf(32.0, 265.0, 1.0 - pow(1.0 - u, 2.2))
				for side in [-1.0, 1.0]:
					var wave_pts := PackedVector2Array([
						pos + Vector2(side * spread * 0.25, -8.0),
						pos + Vector2(side * spread * 0.65, -72.0 * (1.0 - u * 0.45)),
						pos + Vector2(side * spread, -118.0 * (1.0 - u * 0.35)),
					])
					Brush.stroke(layer, wave_pts, 46.0 * alpha, INK, GOLD, 0.82 * alpha)
					Brush.stroke(layer, wave_pts, 14.0 * alpha, GOLD, IVORY, 0.92 * alpha)
				Brush.halo(layer, pos + Vector2(0.0, -8.0), Vector2(72.0 + u * 245.0, 18.0 + u * 36.0), t * 10.0, 2.6, INK, alpha * 0.92)
				Brush.halo(layer, pos + Vector2(0.0, -14.0), Vector2(58.0 + u * 220.0, 14.0 + u * 28.0), -t * 12.0, 2.2, GOLD, alpha * 0.95)
			elif burst.kind == "awaken":
				var pos: Vector2 = burst.pos
				var fidx := clampi(floori(u * 8.0), 0, 7)
				var flip := float(burst.facing) < 0.0
				draw_sheet_cell(layer, TEX_INK_BURST_H, fidx, 4, 2, pos + Vector2(0.0, -155.0), Vector2(490.0, 390.0), 0.0, flip, Color(1, 1, 1, minf(1.0, alpha * 1.35)))
				# Twin counter-spiraling blood-crimson & pitch-ink helices rising skyward
				for dir_s: float in [-1.0, 1.0]:
					var helix := PackedVector2Array()
					for hi in 16:
						var hu := float(hi) / 15.0
						var ang: float = hu * TAU * 1.35 * dir_s + u * 11.0 * dir_s
						var rad := (64.0 - hu * 28.0) * (0.85 + u * 0.35)
						helix.append(pos + Vector2(cos(ang) * rad, -14.0 - hu * (160.0 + u * 155.0)))
					Brush.stroke(layer, helix, 24.0 * alpha, INK if dir_s < 0.0 else BLOOD_RED, BLOOD_BRIGHT, 0.78 * alpha)
					Brush.stroke(layer, helix, 7.0 * alpha, BLOOD_BRIGHT, BLOOD_CORE, 0.92 * alpha)
				Brush.halo(layer, pos + Vector2(0.0, -68.0), Vector2(56.0 + u * 195.0, 54.0 + u * 145.0), t * 11.0, 2.8, INK, alpha * 0.88)
				Brush.halo(layer, pos + Vector2(0.0, -68.0), Vector2(40.0 + u * 165.0, 40.0 + u * 125.0), -t * 14.0, 2.4, BLOOD_BRIGHT, alpha)
			elif burst.kind == "step_slash":
				var pos: Vector2 = to_local(burst.world_pos)
				var s_idx := int(burst.slash_idx)
				var cell_idx := 1 if s_idx == 0 else (2 if s_idx == 1 else 3)
				var flip := float(burst.facing) < 0.0
				var slash_scale := (0.98 + u * 0.25) if s_idx < 2 else (1.16 + u * 0.32)
				var sz := Vector2(325.0, 295.0) * slash_scale
				var core_col := STEP_CYAN if s_idx == 0 else (Color("e8d6ff") if s_idx == 1 else GOLD)
				draw_sheet_cell(layer, TEX_INK_SLASHES, cell_idx, 2, 2, pos, sz, float(burst.angle), flip, Color(1, 1, 1, minf(1.0, alpha * 1.35)))
				draw_sheet_cell(layer, TEX_INK_CORES, cell_idx, 2, 2, pos, sz, float(burst.angle), flip, Color(core_col, 0.95 * alpha))
				var bg_sz := (28.0 if s_idx < 2 else 44.0) * alpha
				if bg_sz >= 3.0:
					Brush.glint(layer, pos, bg_sz, float(burst.angle), IVORY, alpha)

	# Active state weapon VFX
	if near and hero.state in ["attack", "air"]:
		draw_attack_arc(layer, pal, face)
	elif hero.state == "xy_parry":
		draw_parry_thrust(layer, near, pal, face)
	elif hero.state == "xy_wheel":
		draw_wheel_cleave(layer, near, pal, face)
	elif near and hero.state == "xy_plunge":
		draw_plunge(layer, pal, face)
	elif near and hero.state == "xy_step":
		draw_shadow_step(layer, pal, face)


func draw_marked_seals(layer: Node2D, face: float, t: float) -> void:
	for target in hero.step_marked_targets:
		if not is_instance_valid(target) or bool(target.get("dead")):
			continue
		var seal_pos := to_local(target.global_position) + Vector2(0.0, -76.0 if target.get("group") == "moth" else -138.0)
		var m_age := float(mark_stamp_ages.get(target.get_instance_id(), 0.2))
		var slam_t := smoothstep(0.0, 0.14, m_age)
		var sc := lerpf(1.78, 1.0, slam_t)
		var pulse := 0.94 + 0.08 * sin(t * 14.0)
		draw_sheet_cell(layer, TEX_SEALS, 0, 2, 2, seal_pos, Vector2(68.0, 68.0) * sc * pulse, sin(t * 3.0) * 0.08, false, Color(1, 1, 1, 0.94))
		if m_age < 0.28:
			var ru := m_age / 0.28
			Brush.halo(layer, seal_pos, Vector2(22.0 + ru * 42.0, 22.0 + ru * 42.0), t * 9.0, 2.2, STEP_CYAN, 1.0 - ru)


func draw_attack_arc(layer: Node2D, pal: Array[Color], face: float) -> void:
	if not hero.action.has("active_frames"):
		return
	var a0 := int(hero.action.active_frames[0])
	var a1 := int(hero.action.active_frames[1])
	var f: int = hero.active_frame
	var idx: int = 3 if hero.state == "air" else clampi(hero.combo, 0, 2)
	# J3 startup blade-tip glint anticipation
	if idx == 2 and f < a0:
		var pulse := 0.8 + 0.3 * sin(hero.action_time * 36.0)
		draw_sheet_cell(layer, TEX_SEALS, 3, 2, 2, Vector2(-18.0 * face, -106.0), Vector2(64.0, 64.0) * pulse, hero.action_time * 4.0, false, Color(1, 1, 1, 0.92))
		return
	if f < a0 or f > a1 + 1:
		return
	var form: Vector4 = ATTACK_ARCS[idx]
	var progress := clampf(float(f - a0 + 1) / float(maxi(1, a1 - a0 + 2)), 0.0, 1.0)
	var fade := 1.0 if f <= a1 else 0.45
	var center := Vector2(22.0 * face, -84.0)
	var path := PackedVector2Array()
	var turn := deg_to_rad(form.y - form.x)
	var span := 0.78 * progress
	for i in 19:
		var u := float(i) / 18.0
		var ang := deg_to_rad(form.x) + (progress - span * (1.0 - u)) * turn
		path.append(center + Vector2(cos(ang) * form.z * face, sin(ang) * form.w))
	var width := (28.0 if idx == 2 else 20.0) * fade
	# Outer high-contrast sumi-e black dry-brush backing
	Brush.stroke(layer, path, width * 1.48, INK, pal[0], 0.72 * fade)
	Brush.stroke(layer, path, width * 0.86, pal[0], pal[1], 0.68 * fade)
	Brush.stroke(layer, path, width * 0.34, pal[1], pal[2], 0.92 * fade)
	# J2 delayed echo slash line
	if idx == 1 and progress > 0.25:
		var echo := PackedVector2Array()
		for i in 13:
			var u := float(i) / 12.0
			var ang := deg_to_rad(form.x) + (progress * 0.85 - span * 0.7 * (1.0 - u)) * turn
			echo.append(center + Vector2(cos(ang) * form.z * 0.84 * face, sin(ang) * form.w * 0.84))
		Brush.stroke(layer, echo, 9.0 * fade, INK, pal[2], 0.70 * fade)
	# J3 heavy slash stamps textured ink slash + sharp piercing line
	if idx == 2:
		draw_sheet_cell(layer, TEX_INK_SLASHES, 1, 2, 2, Vector2(58.0 * face, -80.0), Vector2(245.0, 195.0), 0.14 * face, face < 0.0, Color(1, 1, 1, 0.92 * fade))
		draw_sheet_cell(layer, TEX_INK_CORES, 1, 2, 2, Vector2(58.0 * face, -80.0), Vector2(245.0, 195.0), 0.14 * face, face < 0.0, Color(pal[1], 0.95 * fade))
		layer.draw_line(center + Vector2(-90.0 * face, -84.0), center + Vector2(180.0 * face, 26.0), Color(pal[2], 0.90 * fade), 2.2 * fade, true)
	var arc_g_sz := (20.0 if idx == 2 else 15.0) * fade
	if arc_g_sz >= 3.0:
		Brush.glint(layer, path[-1], arc_g_sz, turn, pal[2], 0.88 * fade)


func draw_parry_thrust(layer: Node2D, near: bool, pal: Array[Color], face: float) -> void:
	var t: float = hero.parry_timer
	if not near and hero.parry_phase == "charge":
		Brush.halo(layer, Vector2(0.0, -14.0), Vector2(56.0, 15.0), t * 9.0 * face, 2.3, INK, 0.75)
		return
	if near and hero.parry_phase == "charge":
		var charge_u := clampf(hero.parry_charge_elapsed / maxf(0.1, float(hero.action.get("max_charge_seconds", 1.0))), 0.0, 1.0)
		var pulse := 0.86 + 0.16 * sin(t * 30.0)
		var guard := Vector2(36.0 * face, -86.0)
		# 8 inward-converging suction ink threads
		for i in 8:
			var ang := float(i) * (TAU / 8.0) + t * 2.2 * face
			var outer_r := lerpf(92.0, 58.0, charge_u) * (0.85 + 0.15 * sin(t * 18.0 + float(i)))
			var inner_r := 18.0
			var p0 := guard + Vector2.from_angle(ang) * outer_r
			var p1 := guard + Vector2.from_angle(ang) * inner_r
			layer.draw_line(p0, p1, Color(INK, 0.72), 3.0, true)
			layer.draw_line(p0, p1, Color(GOLD, 0.55 + 0.4 * charge_u), 1.4, true)
		Brush.halo(layer, guard, Vector2(20.0 + charge_u * 14.0, 48.0 + charge_u * 16.0) * pulse, 0.2 * face, 2.5, INK, 0.82)
		Brush.halo(layer, guard, Vector2(15.0 + charge_u * 11.0, 42.0 + charge_u * 13.0) * pulse, -t * 10.0 * face, 2.2, GOLD, 0.90)
		if charge_u >= 0.92 or (charge_u >= 0.48 and charge_u <= 0.62):
			draw_sheet_cell(layer, TEX_SEALS, 3, 2, 2, guard + Vector2(6.0 * face, -14.0), Vector2(88.0, 88.0) * pulse, t * 3.0, false, Color(1, 1, 1, 0.95))
	elif near and hero.parry_phase == "counter_dash":
		var wake := PackedVector2Array([Vector2(-150.0 * face, -84.0), Vector2(-42.0 * face, -90.0), Vector2(148.0 * face, -82.0)])
		draw_sheet_cell(layer, TEX_INK_SLASHES, 3, 2, 2, Vector2(56.0 * face, -84.0), Vector2(320.0, 175.0), 0.0, face < 0.0, Color(1, 1, 1, 0.90))
		draw_sheet_cell(layer, TEX_INK_CORES, 3, 2, 2, Vector2(56.0 * face, -84.0), Vector2(320.0, 175.0), 0.0, face < 0.0, Color(GOLD, 0.94))
		Brush.stroke(layer, wake, 36.0, INK, GOLD, 0.80)
		Brush.stroke(layer, wake, 12.0, GOLD, IVORY, 0.96)
		Brush.glint(layer, Vector2(160.0 * face, -82.0), 30.0, 0.0, IVORY, 0.96)
	elif near and hero.is_in_move_window():
		var col := GOLD if hero.parried_current_cast else pal[1]
		var tail := Vector2(-24.0 * face, -82.0)
		var tip := Vector2(156.0 * face, -82.0)
		# 3 nested conical wind-pierce gas rings
		for ri in 3:
			var rx := lerpf(28.0, 118.0, float(ri) / 2.0) * face
			var ry := 44.0 - float(ri) * 10.0
			Brush.halo(layer, Vector2(rx, -82.0), Vector2(12.0, ry), 0.0, 2.6, INK, 0.75)
			Brush.halo(layer, Vector2(rx, -82.0), Vector2(9.0, ry * 0.85), PI, 2.2, col, 0.82)
		var path := PackedVector2Array([tail, tail.lerp(tip, 0.5) + Vector2(0.0, -5.0), tip])
		Brush.stroke(layer, path, 28.0, INK, col, 0.78)
		Brush.stroke(layer, path, 10.0, col, pal[2], 0.95)
		Brush.glint(layer, tip, 22.0, 0.0, pal[2], 0.96)


func draw_wheel_cleave(layer: Node2D, near: bool, pal: Array[Color], face: float) -> void:
	var f: int = hero.active_frame
	if f < 2 or f > 8:
		return
	var u := clampf(float(f - 2) / 6.0, 0.0, 1.0)
	var fade := sin(PI * clampf(u * 0.95 + 0.05, 0.0, 1.0))
	var center := Vector2(12.0 * face, -82.0)
	if not near:
		Brush.halo(layer, Vector2(0.0, -24.0), Vector2(148.0, 32.0), -hero.clock * 12.0 * face, 2.4, INK, 0.78 * fade)
		Brush.halo(layer, Vector2(0.0, -18.0), Vector2(170.0, 22.0), hero.clock * 15.0 * face, 1.8, pal[1], 0.55 * fade)
		Ornament.draw_ring(layer, Ornament.Part.SEAL, Vector2(0.0, -24.0), Vector2(136.0, 28.0),
			0.0, hero.clock * -10.0 * face, 1.0, 1.0 - fade, Color(pal[1].r, pal[1].g, pal[1].b, 0.76 * fade))
		return
	var rot := (u - 0.35) * 0.52 * face
	var sz := Vector2(375.0, 200.0)
	draw_sheet_cell(layer, TEX_INK_SLASHES, 0, 2, 2, center + Vector2(0.0, 8.0), sz, rot, face < 0.0, Color(1, 1, 1, minf(1.0, fade * 1.25)))
	draw_sheet_cell(layer, TEX_INK_CORES, 0, 2, 2, center + Vector2(0.0, 8.0), sz, rot, face < 0.0, Color(pal[1], 0.94 * fade))
	# Secondary counter-tilted upper moon slash layer for crisp 360 double-crescent feel
	draw_sheet_cell(layer, TEX_INK_SLASHES, 0, 2, 2, center + Vector2(-4.0 * face, -12.0), sz * Vector2(0.92, 0.84), -rot * 0.65 + 0.22 * face, face >= 0.0, Color(1, 1, 1, 0.65 * fade))
	draw_sheet_cell(layer, TEX_INK_CORES, 0, 2, 2, center + Vector2(-4.0 * face, -12.0), sz * Vector2(0.92, 0.84), -rot * 0.65 + 0.22 * face, face >= 0.0, Color(pal[2], 0.72 * fade))
	var ring := PackedVector2Array()
	var start_a := u * TAU * 1.18
	for i in 25:
		var ang := start_a - (float(i) / 24.0) * PI * 1.65
		ring.append(center + Vector2(cos(ang) * 164.0 * face, sin(ang) * 64.0))
	Brush.stroke(layer, ring, 32.0 * fade, INK, pal[0], 0.74 * fade)
	Brush.stroke(layer, ring, 11.0 * fade, pal[1], pal[2], 0.96 * fade)
	var ring_g_sz := 26.0 * fade
	if ring_g_sz >= 3.0:
		Brush.glint(layer, ring[0], ring_g_sz, start_a, pal[2], fade)


func draw_plunge(layer: Node2D, _pal: Array[Color], face: float) -> void:
	if hero.plunge_phase == "rise":
		for side in [-1.0, 1.0]:
			var wing := PackedVector2Array([Vector2(side * 16.0, -28.0), Vector2(side * 42.0, -76.0), Vector2(side * 64.0, -124.0)])
			Brush.stroke(layer, wing, 18.0, INK, GOLD, 0.72)
	elif hero.plunge_phase == "hover":
		Brush.halo(layer, Vector2(16.0 * face, -96.0), Vector2(52.0, 28.0), hero.clock * 16.0, 2.3, INK, 0.86)
		Brush.halo(layer, Vector2(16.0 * face, -96.0), Vector2(40.0, 22.0), -hero.clock * 16.0, 1.9, GOLD, 0.92)
	elif hero.plunge_phase == "dive":
		# 3 upward-peeling conical sonic-boom rings during fast drop
		for ri in 3:
			var yy := -34.0 - float(ri) * 44.0
			var rw := 54.0 + float(ri) * 18.0
			Brush.halo(layer, Vector2(12.0 * face, yy), Vector2(rw, 14.0), hero.clock * 12.0 + float(ri), 2.5, INK, 0.78)
			Brush.halo(layer, Vector2(12.0 * face, yy), Vector2(rw * 0.85, 10.0), -hero.clock * 14.0, 2.0, IVORY, 0.82)
		draw_sheet_cell(layer, TEX_INK_SLASHES, 1, 2, 2, Vector2(22.0 * face, -80.0), Vector2(225.0, 250.0), 0.72 * face, face < 0.0, Color(1, 1, 1, 0.90))
		draw_sheet_cell(layer, TEX_INK_CORES, 1, 2, 2, Vector2(22.0 * face, -80.0), Vector2(225.0, 250.0), 0.72 * face, face < 0.0, Color(GOLD, 0.88))
		var p := PackedVector2Array([Vector2(-12.0 * face, -162.0), Vector2(18.0 * face, -88.0), Vector2(52.0 * face, -6.0)])
		Brush.stroke(layer, p, 34.0, INK, GOLD, 0.80)
		Brush.stroke(layer, p, 11.0, GOLD, IVORY, 0.96)


func draw_shadow_step(layer: Node2D, _pal: Array[Color], face: float) -> void:
	if hero.step_phase == "sprint":
		var t: float = hero.clock
		var speed_fade := 0.72 + 0.25 * sin(t * 20.0)
		var ribbon := PackedVector2Array([
			Vector2(-86.0 * face, -68.0 + sin(t * 16.0) * 5.0),
			Vector2(-32.0 * face, -76.0),
			Vector2(34.0 * face, -72.0 - cos(t * 16.0) * 4.0),
		])
		Brush.stroke(layer, ribbon, 16.0, INK_WASH, STEP_CYAN, 0.56 * speed_fade)
		Brush.stroke(layer, ribbon, 4.5, STEP_CYAN, IVORY, 0.80 * speed_fade)
	elif hero.step_phase == "finisher":
		var tip := Vector2(58.0 * face, -80.0)
		Brush.halo(layer, tip, Vector2(28.0, 28.0), hero.clock * 18.0, 2.2, STEP_CYAN, 0.88)
		Brush.glint(layer, tip, 20.0, 0.0, IVORY, 0.94)
