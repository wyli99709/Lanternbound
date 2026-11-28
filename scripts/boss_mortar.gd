extends Node2D

## High-arc parabolic bamboo mortar shell with ground telegraph and emerald burst VFX.

const Hit = preload("res://scripts/hit.gd")

const TELEGRAPH_TEX := "assets/vfx/boss/bamboo_mortar_telegraph.png"
const SHELL_TEX := "assets/vfx/boss/bamboo_mortar_proj.png"
const BURST_TEX := "assets/vfx/boss/bamboo_mortar_burst_sheet.png"

const BURST_DURATION := 0.48
const BURST_FRAMES := 8
const BURST_HIT_WINDOW := 0.14
const SHELL_SCALE := 0.28
const BURST_SCALE := 0.68
const TELEGRAPH_BASE_SCALE := Vector2(0.41, 0.30)

var arena
var owner_actor
var start_pos := Vector2.ZERO
var target_pos := Vector2.ZERO
var flight_time := 1.15
var gravity_val := 1200.0
var damage := 20
var hitbox_size := Vector2(132, 118)
var delay := 0.0

var wait_elapsed := 0.0
var total_wait := 0.0
var launched := false
var detonated := false
var flight_age := 0.0
var burst_age := 0.0
var velocity := Vector2.ZERO
var hit: Hit
var trail_points := PackedVector2Array()

var telegraph: Node2D
var telegraph_sprite: Sprite2D
var shell_sprite: Sprite2D
var burst_sprite: Sprite2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 6
	total_wait = maxf(0.01, delay + flight_time)
	global_position = start_pos
	hit = Hit.new(hitbox_size, 8)

	shell_sprite = Sprite2D.new()
	shell_sprite.texture = DB.texture(SHELL_TEX)
	shell_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shell_sprite.offset = Vector2(-47.0, 0.0)
	shell_sprite.scale = Vector2.ONE * SHELL_SCALE
	shell_sprite.visible = false
	add_child(shell_sprite)

	burst_sprite = Sprite2D.new()
	burst_sprite.texture = DB.texture(BURST_TEX)
	burst_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	burst_sprite.hframes = 4
	burst_sprite.vframes = 2
	burst_sprite.centered = false
	burst_sprite.offset = Vector2(-192.0, -370.0)
	burst_sprite.scale = Vector2.ONE * BURST_SCALE
	burst_sprite.visible = false
	add_child(burst_sprite)

	spawn_telegraph()
	if delay <= 0.0:
		launch_shell()

func _exit_tree() -> void:
	if is_instance_valid(telegraph):
		telegraph.queue_free()

func spawn_telegraph() -> void:
	telegraph = Node2D.new()
	telegraph.z_index = -1
	telegraph.global_position = target_pos
	telegraph_sprite = Sprite2D.new()
	telegraph_sprite.texture = DB.texture(TELEGRAPH_TEX)
	telegraph_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	telegraph_sprite.scale = TELEGRAPH_BASE_SCALE * 0.5
	telegraph_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	telegraph.add_child(telegraph_sprite)
	if is_instance_valid(arena):
		arena.add_child(telegraph)
	else:
		add_sibling(telegraph)

func launch_shell() -> void:
	launched = true
	flight_age = 0.0
	global_position = start_pos
	var t := maxf(0.25, flight_time)
	velocity.x = (target_pos.x - start_pos.x) / t
	velocity.y = (target_pos.y - start_pos.y - 0.5 * gravity_val * t * t) / t
	shell_sprite.visible = true
	trail_points.append(global_position)
	update_shell_visual()
	GameAudio.play_sfx(&"boss_mortar_fire")

func update_shell_visual() -> void:
	shell_sprite.rotation = velocity.angle()
	shell_sprite.flip_v = velocity.x < 0.0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(arena) or (is_instance_valid(arena.player) and arena.player.dead):
		queue_free()
		return
	if is_instance_valid(telegraph) and not detonated:
		wait_elapsed += delta
		var progress := clampf(wait_elapsed / total_wait, 0.0, 1.0)
		var pulse := 1.0 + 0.08 * sin(wait_elapsed * 16.0)
		telegraph_sprite.scale = TELEGRAPH_BASE_SCALE * lerpf(0.65, 1.04, progress) * pulse
		telegraph_sprite.modulate = Color(1.0, 1.05 + 0.25 * progress, 1.0, lerpf(0.55, 0.96, progress))

	if not launched:
		delay -= delta
		if delay <= 0.0:
			launch_shell()
		return

	if not detonated:
		flight_age += delta
		velocity.y += gravity_val * delta
		global_position += velocity * delta
		update_shell_visual()
		trail_points.append(global_position)
		if trail_points.size() > 12:
			trail_points.remove_at(0)
		queue_redraw()
		if flight_age >= flight_time or global_position.y >= target_pos.y:
			detonate()
		return

	burst_age += delta
	if burst_age <= BURST_HIT_WINDOW and is_instance_valid(owner_actor):
		var hit_center := target_pos + Vector2(0.0, -hitbox_size.y * 0.45)
		for target in hit.targets(owner_actor, hit_center):
			if target.take_damage(damage, 1 if target.global_position.x >= target_pos.x else -1):
				GameAudio.play_sfx(&"boss_hit")
	var frame_idx := mini(BURST_FRAMES - 1, floori(burst_age / (BURST_DURATION / float(BURST_FRAMES))))
	burst_sprite.frame = frame_idx
	if burst_age >= BURST_DURATION:
		queue_free()

func detonate() -> void:
	detonated = true
	burst_age = 0.0
	global_position = target_pos
	trail_points.clear()
	shell_sprite.visible = false
	burst_sprite.visible = true
	burst_sprite.frame = 0
	if is_instance_valid(telegraph):
		telegraph.queue_free()
		telegraph = null
	GameAudio.play_sfx(&"boss_mortar_impact")
	queue_redraw()

func _draw() -> void:
	if detonated or not launched or trail_points.size() < 2:
		return
	for i in range(1, trail_points.size()):
		var p0 := to_local(trail_points[i - 1])
		var p1 := to_local(trail_points[i])
		var u := float(i) / float(trail_points.size())
		draw_line(p0, p1, Color(0.45, 0.96, 0.42, u * 0.55), 2.0 + u * 6.0, true)
