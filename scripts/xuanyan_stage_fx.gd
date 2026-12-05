extends Node2D
class_name XuanyanStageFX
## Blade-master (Xuanyan) stage-level VFX director attached lazily to arena:
## - World ground decals (crater, crimson ritual scorch, skid tear, footsteps)
## - Bouncing physics debris, U tear scar, O hover lock-on, L phantom clones & screen cuts
## - Screen-space post shader (shockwave refraction, zoom punch, Xuan-paper time-stop)
## - Micro-hitstop & high-contrast Impact Frames respecting arena.shake_enabled

const Brush = preload("res://scripts/brush_trail.gd")
const TEX_DECALS := preload("res://assets/vfx/xuanyan_ground_decals.png")
const TEX_SEALS := preload("res://assets/vfx/xuanyan_seals_fx.png")
const TEX_SLASHES := preload("res://assets/vfx/xuanyan_ink_slashes.png")
const TEX_CORES := preload("res://assets/vfx/xuanyan_ink_cores.png")
const SCREEN_FX_SHADER := preload("res://scripts/xuanyan_screen_fx.gdshader")

const INK := Color("0d0b12")
const GOLD := Color("ffcf68")
const IVORY := Color("fff4d6")
const BLOOD_RED := Color("d81828")
const BLOOD_BRIGHT := Color("ff4452")
const STEP_CYAN := Color("a8dcff")
const PURPLE_CORE := Color("e6c8ff")

const MAX_DECALS := 10
const MAX_DEBRIS := 64
const MAX_SHOCKWAVES := 2

var arena: Node2D
var hero: Node2D

var decal_layer := Node2D.new()
var world_front := Node2D.new()
var screen_layer := CanvasLayer.new()
var post_rect := ColorRect.new()
var post_mat: ShaderMaterial
var overlay_ctrl := Control.new()

var decals: Array[Dictionary] = []
var debris: Array[Dictionary] = []
var dash_scars: Array[Dictionary] = []
var step_cuts: Array[Dictionary] = []
var scatters: Array[Dictionary] = []
var mark_bursts: Array[Dictionary] = []
var plunge_lock := {"active": false, "pos": Vector2.ZERO, "age": 0.0}

var shockwaves: Array[Dictionary] = []
var zoom_center := Vector2(0.5, 0.5)
var zoom_peak := 0.0
var zoom_age := 0.0
var zoom_life := 0.0
var impact_flash := {"age": 0.0, "life": 0.0, "style": "ink_white", "uv": Vector2(0.5, 0.5)}

var timestop_active := false
var timestop_amount := 0.0
var timestop_radius := 2.0
var timestop_uv := Vector2(0.5, 0.5)

var camera_kick := Vector2.ZERO
var hitstop_active := false
var hitstop_end_usec := 0
var hitstop_frames_left := 0
var last_wall_usec := 0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "XuanyanStageFX"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 20

	decal_layer.z_index = -1
	world_front.z_index = 4
	add_child(decal_layer)
	add_child(world_front)
	decal_layer.draw.connect(_draw_decals)
	world_front.draw.connect(_draw_world_front)

	screen_layer.layer = 12
	add_child(screen_layer)

	post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = SCREEN_FX_SHADER
	post_rect.material = post_mat
	post_rect.visible = false
	screen_layer.add_child(post_rect)

	overlay_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_ctrl.draw.connect(_draw_screen_overlay)
	screen_layer.add_child(overlay_ctrl)

	last_wall_usec = Time.get_ticks_usec()
	rng.randomize()


func _exit_tree() -> void:
	reset()


func reset() -> void:
	end_hitstop()
	timestop_active = false
	timestop_amount = 0.0
	timestop_radius = 2.0
	impact_flash.life = 0.0
	shockwaves.clear()
	zoom_life = 0.0
	zoom_peak = 0.0
	camera_kick = Vector2.ZERO
	plunge_lock.active = false
	decals.clear()
	debris.clear()
	dash_scars.clear()
	step_cuts.clear()
	scatters.clear()
	mark_bursts.clear()
	if is_instance_valid(post_rect):
		post_rect.visible = false
	if is_instance_valid(decal_layer):
		decal_layer.queue_redraw()
	if is_instance_valid(world_front):
		world_front.queue_redraw()
	if is_instance_valid(overlay_ctrl):
		overlay_ctrl.queue_redraw()


func _screen_enabled() -> bool:
	if not is_instance_valid(arena):
		return true
	var val = arena.get("shake_enabled")
	return true if val == null else bool(val)


func world_to_uv(world_pos: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(0.5, 0.5)
	var vs := vp.get_visible_rect().size
	if vs.x <= 1.0 or vs.y <= 1.0:
		return Vector2(0.5, 0.5)
	var screen_pos: Vector2 = world_pos
	if is_instance_valid(arena):
		screen_pos = arena.get_canvas_transform() * world_pos
	return (screen_pos / vs).clamp(Vector2(0.05, 0.05), Vector2(0.95, 0.95))


func _snap_floor_y(world_pos: Vector2) -> float:
	if not is_instance_valid(arena):
		return world_pos.y
	var space := arena.get_world_2d().direct_space_state
	if space == null:
		return world_pos.y
	var q := PhysicsRayQueryParameters2D.create(world_pos + Vector2(0.0, -36.0), world_pos + Vector2(0.0, 260.0), 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return float(hit.position.y)
	return world_pos.y


func spawn_ground_decal(world_pos: Vector2, cell_idx: int, sz: Vector2, life: float, tint := Color.WHITE, flip_x := false) -> void:
	if decals.size() >= MAX_DECALS:
		decals.pop_front()
	var snapped := Vector2(world_pos.x, _snap_floor_y(world_pos))
	decals.append({
		"pos": snapped,
		"cell": clampi(cell_idx, 0, 3),
		"size": sz,
		"age": 0.0,
		"life": maxf(0.15, life),
		"tint": tint,
		"flip_x": flip_x,
	})


func spawn_debris(world_pos: Vector2, count: int, speed_range: Vector2, spark_tint: Color) -> void:
	var floor_y := _snap_floor_y(world_pos)
	for i in count:
		if debris.size() >= MAX_DEBRIS:
			debris.pop_front()
		var spd := rng.randf_range(speed_range.x, speed_range.y)
		var ang := rng.randf_range(-PI * 0.88, -PI * 0.12)
		var is_rock := (i % 3 != 2)
		debris.append({
			"pos": world_pos + Vector2(rng.randf_range(-42.0, 42.0), rng.randf_range(-16.0, -2.0)),
			"vel": Vector2.from_angle(ang) * spd,
			"rot": rng.randf_range(0.0, TAU),
			"vrot": rng.randf_range(-11.0, 11.0),
			"size": rng.randf_range(16.0, 32.0) if is_rock else rng.randf_range(4.0, 8.5),
			"age": 0.0,
			"life": rng.randf_range(0.45, 0.92),
			"floor_y": floor_y,
			"tint": Color.WHITE if is_rock else spark_tint.lerp(IVORY, rng.randf_range(0.15, 0.55)),
			"bounces": 0,
			"is_rock": is_rock,
		})


func spawn_dash_scar(start_world: Vector2, end_world: Vector2, facing: int) -> void:
	if start_world.distance_squared_to(end_world) < 64.0:
		return
	dash_scars.append({
		"p0": start_world + Vector2(0.0, -82.0),
		"p1": end_world + Vector2(0.0, -82.0),
		"facing": facing,
		"age": 0.0,
		"life": 0.42,
	})


func update_plunge_lock(world_x: float, hero_y: float, active: bool) -> void:
	plunge_lock.active = active
	if active:
		var floor_y := _snap_floor_y(Vector2(world_x, hero_y))
		plunge_lock.pos = Vector2(world_x, floor_y)
	else:
		plunge_lock.age = 0.0


func spawn_step_execution_cut(world_pos: Vector2, slash_idx: int, facing: int, hero_tex: Texture2D, art_scale: float) -> void:
	var angles := [-0.44, 0.42, -0.14]
	var side := -1 if (slash_idx % 2 == 0) else 1
	step_cuts.append({
		"pos": world_pos,
		"slash_idx": slash_idx,
		"facing": facing * (-1 if slash_idx == 1 else 1),
		"age": 0.0,
		"life": 0.44 if slash_idx < 2 else 0.58,
		"angle": angles[clampi(slash_idx, 0, 2)],
		"clone_tex": hero_tex,
		"clone_scale": art_scale,
		"clone_offset": Vector2(float(side) * 58.0 * float(facing), 42.0),
	})


func emit_wave_scatter(world_pos: Vector2, dir: int, col: Color, core: Color, sc: float) -> void:
	scatters.append({
		"pos": world_pos,
		"facing": dir,
		"age": 0.0,
		"life": 0.34,
		"col": col,
		"core": core,
		"scale": sc,
	})
	spawn_debris(world_pos + Vector2(0.0, 20.0), 6, Vector2(95.0, 240.0), col)


func emit_lamp_detonation(world_pos: Vector2) -> void:
	mark_bursts.append({
		"pos": world_pos,
		"age": 0.0,
		"life": 0.46,
	})
	spawn_debris(world_pos, 6, Vector2(85.0, 210.0), BLOOD_BRIGHT)
	trigger_shockwave(world_pos, 0.34, 0.016, 0.24, 0.002)


func trigger_shockwave(world_pos: Vector2, max_radius := 0.65, force := 0.032, duration := 0.36, chroma_amt := 0.005) -> void:
	if not _screen_enabled():
		return
	if shockwaves.size() >= MAX_SHOCKWAVES:
		shockwaves.pop_front()
	shockwaves.append({
		"uv": world_to_uv(world_pos),
		"age": 0.0,
		"life": maxf(0.10, duration),
		"max_radius": max_radius,
		"force": force,
		"chroma": chroma_amt,
	})


func trigger_zoom_punch(world_pos: Vector2, amount := 0.045, duration := 0.28) -> void:
	if not _screen_enabled():
		return
	zoom_center = world_to_uv(world_pos)
	zoom_peak = clampf(amount, 0.0, 0.12)
	zoom_age = 0.0
	zoom_life = maxf(0.10, duration)


func trigger_impact_frame(duration := 0.045, style := "ink_white", world_pos := Vector2.ZERO) -> void:
	if not _screen_enabled():
		return
	impact_flash.age = 0.0
	impact_flash.life = maxf(0.02, duration)
	impact_flash.style = style
	impact_flash.uv = world_to_uv(world_pos) if world_pos != Vector2.ZERO else Vector2(0.5, 0.5)


func kick_camera(offset_px: Vector2) -> void:
	if not _screen_enabled():
		return
	camera_kick += offset_px


func request_hitstop(duration_sec: float) -> void:
	if not _screen_enabled() or get_tree().paused:
		return
	if is_instance_valid(hero) and bool(hero.get("step_time_stop_active")):
		return
	var usec := int(clampf(duration_sec, 0.02, 0.075) * 1_000_000.0)
	var target_end := Time.get_ticks_usec() + usec
	hitstop_end_usec = maxi(hitstop_end_usec, target_end)
	hitstop_frames_left = maxi(hitstop_frames_left, 3)
	if not hitstop_active:
		hitstop_active = true
		Engine.time_scale = 0.07


func end_hitstop() -> void:
	if hitstop_active or Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
	hitstop_active = false
	hitstop_end_usec = 0
	hitstop_frames_left = 0


func set_timestop_visual(active: bool, world_pos: Vector2) -> void:
	timestop_active = active
	timestop_uv = world_to_uv(world_pos)
	if active:
		end_hitstop()
		timestop_radius = 0.08


func _physics_process(delta: float) -> void:
	if hitstop_active:
		hitstop_frames_left -= 1
		if hitstop_frames_left <= 0 or Time.get_ticks_usec() >= hitstop_end_usec or get_tree().paused:
			end_hitstop()

	if is_instance_valid(arena) and is_instance_valid(arena.get("camera")):
		var cam: Camera2D = arena.camera
		if _screen_enabled() and camera_kick.length_squared() > 0.04:
			cam.offset += camera_kick
		camera_kick = camera_kick.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))


func _process(_scaled_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real_dt := clampf(float(now - last_wall_usec) / 1_000_000.0, 0.0, 0.05)
	last_wall_usec = now

	if hitstop_active and (now >= hitstop_end_usec or get_tree().paused):
		end_hitstop()

	if not is_instance_valid(hero) or bool(hero.get("dead")):
		reset()
		return

	if plunge_lock.active:
		plunge_lock.age += real_dt

	for i in range(decals.size() - 1, -1, -1):
		decals[i].age += real_dt
		if decals[i].age >= decals[i].life:
			decals.remove_at(i)

	for i in range(debris.size() - 1, -1, -1):
		var d := debris[i]
		d.age += real_dt
		if d.age >= d.life:
			debris.remove_at(i)
		else:
			d.vel.y += 1150.0 * real_dt
			d.pos += d.vel * real_dt
			d.rot += d.vrot * real_dt
			if d.pos.y >= d.floor_y and d.vel.y > 0.0:
				d.pos.y = d.floor_y
				d.vel.y = -absf(d.vel.y) * 0.42
				d.vel.x *= 0.72
				d.vrot *= 0.65
				d.bounces += 1

	for i in range(dash_scars.size() - 1, -1, -1):
		dash_scars[i].age += real_dt
		if dash_scars[i].age >= dash_scars[i].life:
			dash_scars.remove_at(i)

	for i in range(step_cuts.size() - 1, -1, -1):
		step_cuts[i].age += real_dt
		if step_cuts[i].age >= step_cuts[i].life:
			step_cuts.remove_at(i)

	for i in range(scatters.size() - 1, -1, -1):
		scatters[i].age += real_dt
		if scatters[i].age >= scatters[i].life:
			scatters.remove_at(i)

	for i in range(mark_bursts.size() - 1, -1, -1):
		mark_bursts[i].age += real_dt
		if mark_bursts[i].age >= mark_bursts[i].life:
			mark_bursts.remove_at(i)

	for i in range(shockwaves.size() - 1, -1, -1):
		shockwaves[i].age += real_dt
		if shockwaves[i].age >= shockwaves[i].life:
			shockwaves.remove_at(i)

	if zoom_life > 0.0:
		zoom_age += real_dt
		if zoom_age >= zoom_life:
			zoom_life = 0.0
			zoom_peak = 0.0

	if impact_flash.life > 0.0:
		impact_flash.age += real_dt
		if impact_flash.age >= impact_flash.life:
			impact_flash.life = 0.0

	if timestop_active:
		timestop_amount = move_toward(timestop_amount, 0.90, real_dt * 11.0)
		timestop_radius = move_toward(timestop_radius, 2.2, real_dt * 9.5)
	elif timestop_amount > 0.0:
		timestop_amount = move_toward(timestop_amount, 0.0, real_dt * 5.2)
		if timestop_amount <= 0.001:
			timestop_radius = 2.0

	_sync_screen_shader()
	if not decals.is_empty():
		decal_layer.queue_redraw()
	elif decals.is_empty():
		decal_layer.queue_redraw()
	world_front.queue_redraw()
	overlay_ctrl.queue_redraw()


func _sync_screen_shader() -> void:
	var zoom_cur := 0.0
	if zoom_life > 0.0:
		var zu := clampf(zoom_age / zoom_life, 0.0, 1.0)
		zoom_cur = zoom_peak * sin(PI * clampf(1.0 - zu, 0.0, 1.0)) * pow(1.0 - zu, 0.65)
	var active := not shockwaves.is_empty() or zoom_cur > 0.0005 or timestop_amount > 0.002
	post_rect.visible = active
	if not active:
		return

	var vp := get_viewport()
	if vp != null:
		var vs := vp.get_visible_rect().size
		if vs.y > 1.0:
			post_mat.set_shader_parameter("aspect_vec", Vector2(vs.x / vs.y, 1.0))

	post_mat.set_shader_parameter("zoom_punch", zoom_cur)
	post_mat.set_shader_parameter("zoom_center", zoom_center)

	var w_vecs := [Vector4(0.5, 0.5, -1.0, 0.0), Vector4(0.5, 0.5, -1.0, 0.0)]
	var max_chroma := 0.0
	for i in mini(2, shockwaves.size()):
		var sw := shockwaves[i]
		var u := clampf(sw.age / sw.life, 0.0, 1.0)
		var rad := lerpf(0.02, float(sw.max_radius), 1.0 - pow(1.0 - u, 2.2))
		var force := float(sw.force) * pow(1.0 - u, 1.25)
		w_vecs[i] = Vector4(sw.uv.x, sw.uv.y, rad, force)
		max_chroma = maxf(max_chroma, float(sw.chroma) * (1.0 - u))
	post_mat.set_shader_parameter("wave1", w_vecs[0])
	post_mat.set_shader_parameter("wave2", w_vecs[1])
	post_mat.set_shader_parameter("chroma", max_chroma)
	post_mat.set_shader_parameter("timestop_amount", timestop_amount)
	post_mat.set_shader_parameter("timestop_center", timestop_uv)
	post_mat.set_shader_parameter("timestop_radius", timestop_radius)


func _draw_cell(item: CanvasItem, tex: Texture2D, cell_idx: int, center: Vector2, sz: Vector2, rot: float, flip_x: bool, tint: Color) -> void:
	if tex == null or tint.a <= 0.01:
		return
	var tw := float(tex.get_width()) * 0.5
	var th := float(tex.get_height()) * 0.5
	var c := cell_idx % 2
	var r := cell_idx / 2
	var src := Rect2(float(c) * tw, float(r) * th, tw, th)
	item.draw_set_transform(center, rot, Vector2(-1.0 if flip_x else 1.0, 1.0))
	item.draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), src, tint)
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_decals() -> void:
	for d in decals:
		var u: float = clampf(d.age / d.life, 0.0, 1.0)
		var fade := 1.0 if u < 0.55 else pow(1.0 - (u - 0.55) / 0.45, 1.25)
		var col := Color(d.tint, d.tint.a * fade)
		_draw_cell(decal_layer, TEX_DECALS, int(d.cell), d.pos, d.size, 0.0, bool(d.flip_x), col)


func _draw_world_front() -> void:
	# 1. O skill ground lock-on seal
	if plunge_lock.active:
		var pu: float = clampf(plunge_lock.age / 0.16, 0.0, 1.0)
		var ring_sz := Vector2(260.0, 96.0) * lerpf(1.35, 0.72, pu)
		_draw_cell(world_front, TEX_SEALS, 1, plunge_lock.pos, ring_sz, 0.0, false, Color(1, 1, 1, 0.85 * (0.65 + 0.35 * sin(pu * PI))))
		world_front.draw_line(plunge_lock.pos + Vector2(0, -180), plunge_lock.pos, Color(INK, 0.45), 4.0)
		world_front.draw_line(plunge_lock.pos + Vector2(0, -180), plunge_lock.pos, Color(GOLD, 0.65), 1.5)

	# 2. U Counter-Dash full-path spatial tear scar
	for sc in dash_scars:
		var u: float = clampf(sc.age / sc.life, 0.0, 1.0)
		var fade := pow(1.0 - u, 1.45)
		var p0: Vector2 = sc.p0
		var p1: Vector2 = sc.p1
		var mid := p0.lerp(p1, 0.5)
		var dir := (p1 - p0).normalized()
		var nrm := dir.orthogonal()
		var ribbon := PackedVector2Array([p0 - dir * 24.0, mid + nrm * 3.0, p1 + dir * 48.0])
		Brush.stroke(world_front, ribbon, 34.0 * fade, INK, GOLD, 0.82 * fade)
		Brush.stroke(world_front, ribbon, 9.5 * fade, GOLD, IVORY, 0.96 * fade)
		world_front.draw_line(p0 - dir * 55.0, p1 + dir * 130.0, Color(IVORY, 0.95 * fade), 2.5 * fade, true)

	# 3. Physics bouncing debris chunks & embers
	for d in debris:
		var u: float = clampf(d.age / d.life, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.65, 1.0, u)
		if bool(d.is_rock):
			_draw_cell(world_front, TEX_DECALS, 3, d.pos, Vector2.ONE * float(d.size), float(d.rot), false, Color(1, 1, 1, 0.94 * fade))
		else:
			var g_sz := float(d.size) * fade
			if g_sz >= 3.2:
				Brush.glint(world_front, d.pos, g_sz, float(d.rot), d.tint, 0.90 * fade)
			elif g_sz > 0.25:
				var dir_s := Vector2.from_angle(float(d.rot)) * maxf(1.2, g_sz)
				world_front.draw_line(d.pos - dir_s, d.pos + dir_s, Color(d.tint, 0.85 * fade), 1.6, true)

	# 4. L Time-Stop Phantom Clones + Screen-Piercing Razor Slash Lines
	for c in step_cuts:
		var u: float = clampf(c.age / c.life, 0.0, 1.0)
		var fade := pow(1.0 - u, 1.3)
		var pos: Vector2 = c.pos
		var ang: float = float(c.angle)
		var s_idx := int(c.slash_idx)
		if c.clone_tex is Texture2D:
			var c_off: Vector2 = c.clone_offset
			var c_pos: Vector2 = pos + c_off + Vector2(float(c.facing) * u * 38.0, 0.0)
			var tex: Texture2D = c.clone_tex
			var c_sz := tex.get_size() * float(c.clone_scale) * 0.92
			world_front.draw_set_transform(c_pos, ang * 0.25, Vector2(float(c.facing), 1.0))
			world_front.draw_texture_rect(tex, Rect2(Vector2(-c_sz.x * 0.5, -c_sz.y * 0.85), c_sz), false, Color(0.72, 0.92, 1.0, 0.42 * fade))
			world_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Long razor cut line piercing past enemy silhouette
		var cut_dir := Vector2.from_angle(ang)
		var cut_len := 1350.0 if s_idx == 2 else 950.0
		var line_col := GOLD if s_idx == 2 else STEP_CYAN
		world_front.draw_line(pos - cut_dir * cut_len, pos + cut_dir * cut_len, Color(INK, 0.72 * fade), (11.0 if s_idx == 2 else 7.0) * fade, true)
		world_front.draw_line(pos - cut_dir * cut_len, pos + cut_dir * cut_len, Color(line_col, 0.95 * fade), (4.5 if s_idx == 2 else 2.8) * fade, true)
		world_front.draw_line(pos - cut_dir * cut_len, pos + cut_dir * cut_len, Color(IVORY, 0.98 * fade), (1.8 if s_idx == 2 else 1.2) * fade, true)

	# 5. Blade-wave hit / wall burst scatter
	for sc in scatters:
		var u: float = clampf(sc.age / sc.life, 0.0, 1.0)
		var fade := pow(1.0 - u, 1.25)
		var sz := Vector2(185.0, 175.0) * float(sc.scale) * (0.72 + u * 0.55)
		_draw_cell(world_front, TEX_SLASHES, 3, sc.pos, sz, 0.15 * float(sc.facing), float(sc.facing) < 0.0, Color(1, 1, 1, 0.92 * fade))
		_draw_cell(world_front, TEX_CORES, 3, sc.pos, sz, 0.15 * float(sc.facing), float(sc.facing) < 0.0, Color(sc.col, 0.95 * fade))
		Brush.halo(world_front, sc.pos, Vector2(28.0 + u * 52.0, 28.0 + u * 52.0) * float(sc.scale), u * 9.0, 2.2, sc.core, fade)

	# 6. Lamp Mark (烬灯印) Ink Lotus Detonation
	for mb in mark_bursts:
		var u: float = clampf(mb.age / mb.life, 0.0, 1.0)
		if u < 0.14:
			var cu := u / 0.14
			Brush.halo(world_front, mb.pos, Vector2(56.0, 56.0) * (1.0 - cu * 0.72), cu * 8.0, 2.5, GOLD, 0.95)
		else:
			var bu := (u - 0.14) / 0.86
			var fade := pow(1.0 - bu, 1.25)
			var l_sz := Vector2.ONE * (110.0 + bu * 135.0)
			_draw_cell(world_front, TEX_SEALS, 2, mb.pos, l_sz, bu * 0.45, false, Color(1, 1, 1, 0.96 * fade))
			Brush.halo(world_front, mb.pos, Vector2(36.0 + bu * 92.0, 36.0 + bu * 92.0), -bu * 9.0, 2.4, BLOOD_BRIGHT, 0.85 * fade)


func _draw_screen_overlay() -> void:
	var sz := overlay_ctrl.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return

	# A. High-contrast 2-3 frame Impact Flash
	if impact_flash.life > 0.0:
		var fu: float = clampf(impact_flash.age / impact_flash.life, 0.0, 1.0)
		var f_alpha := (1.0 - fu)
		var st := str(impact_flash.style)
		if st == "blood_ink":
			overlay_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.06, 0.01, 0.02, 0.62 * f_alpha))
			overlay_ctrl.draw_circle(impact_flash.uv * sz, sz.y * (0.28 + fu * 0.25), Color(0.95, 0.14, 0.18, 0.34 * f_alpha))
		elif st == "gold_ink":
			overlay_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.04, 0.06, 0.55 * f_alpha))
			overlay_ctrl.draw_circle(impact_flash.uv * sz, sz.y * (0.24 + fu * 0.22), Color(1.0, 0.86, 0.42, 0.32 * f_alpha))
		else:
			overlay_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.96, 0.95, 0.92, 0.56 * f_alpha))

	if not is_instance_valid(hero) or bool(hero.get("dead")):
		return

	# B. Skill L 2s sprint cyan corner speed-lines
	if hero.get("state") == "xy_step" and hero.get("step_phase") == "sprint":
		var clk := float(hero.get("clock"))
		var face := float(hero.get("facing"))
		for i in 12:
			var side_y := sz.y * (0.06 + 0.88 * (float(i) / 11.0))
			if side_y > sz.y * 0.20 and side_y < sz.y * 0.80:
				continue
			var len_x := 110.0 + fmod(float(i) * 47.0 + clk * 680.0, 170.0)
			var sx := 0.0 if face < 0.0 else sz.x - len_x
			overlay_ctrl.draw_line(Vector2(sx, side_y), Vector2(sx + len_x, side_y), Color(STEP_CYAN, 0.28), 2.0)

	# C. Skill H breathing blood-red edge vignette
	var aw_left := float(hero.get("awakening_remaining"))
	if aw_left > 0.0:
		var clk := float(hero.get("clock"))
		var fade := clampf(aw_left / 0.8, 0.0, 1.0)
		var pulse := (0.12 + 0.05 * sin(clk * 7.5)) * fade
		var edge := 96.0
		var col := Color(0.68, 0.04, 0.08, pulse)
		var clear := Color(0.68, 0.04, 0.08, 0.0)
		# Top, Bottom, Left, Right subtle vignette bands
		overlay_ctrl.draw_primitive([Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, edge), Vector2(0, edge)], [col, col, clear, clear], PackedVector2Array())
		overlay_ctrl.draw_primitive([Vector2(0, sz.y - edge), Vector2(sz.x, sz.y - edge), Vector2(sz.x, sz.y), Vector2(0, sz.y)], [clear, clear, col, col], PackedVector2Array())
		overlay_ctrl.draw_primitive([Vector2(0, 0), Vector2(edge * 1.2, 0), Vector2(edge * 1.2, sz.y), Vector2(0, sz.y)], [col, clear, clear, col], PackedVector2Array())
		overlay_ctrl.draw_primitive([Vector2(sz.x - edge * 1.2, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(sz.x - edge * 1.2, sz.y)], [clear, col, col, clear], PackedVector2Array())
