extends "res://scripts/player.gd"

const Arrow = preload("res://scripts/ranged_arrow.gd")
const RANGED_ATTACK := "ranged_attack"
const APEX_SPEED := 65.0

var shot_clip := ""
var arrow_released := false
var hurt_clip := "hurt_light"
var idle_time := 0.0

func setup_character_visuals() -> void:
	run_rig = preload("res://scripts/run_rig.gd").new()
	var footsteps: Array[int] = [0, 3]
	run_rig.configure(group, false, footsteps)
	run_rig.visible = false
	run_rig.footstep.connect(_on_footstep)
	visual.add_child(run_rig)
	pose("idle")

func read_combat_input(_delta: float) -> void:
	if state != "idle" or hurt_lock > 0.0 or arena.cutscene_active or arena.victory_finished:
		return
	if not Input.is_action_pressed("attack") and not Input.is_action_just_pressed("attack"):
		return
	shot_clip = "shoot"
	if not is_on_floor():
		shot_clip = "shoot_air_up" if velocity.y <= APEX_SPEED else "shoot_air_down"
	start_action(RANGED_ATTACK, DB.ranged_combat)

func can_jump() -> bool:
	return state in ["idle", RANGED_ATTACK]

func can_walk() -> bool:
	return state == "idle" or (state == RANGED_ATTACK and not is_on_floor())

func perform_jump(second: bool) -> void:
	if state == RANGED_ATTACK:
		clear_action(true)
	super.perform_jump(second)

func pose(frame: String) -> void:
	match frame:
		"idle": frame = clip_frame("idle", 0)
		"jump": frame = airborne_pose()
		"hurt": frame = clip_frame(hurt_clip, 0)
	super.pose(frame)

func update_action() -> void:
	# The base moves the body after ticking action_time. Resolve the shot from
	# update_locomotion so jumping or landing on the release tick can cancel it.
	if state != RANGED_ATTACK:
		super.update_action()

func clear_action(interrupted := false) -> void:
	shot_clip = ""
	arrow_released = false
	action_time = 0.0
	idle_time = 0.0
	run_weight = 0.0
	run_rig.hide()
	sprite.modulate.a = 1.0
	super.clear_action(interrupted)

func take_damage(amount: int, direction: int = 1, knock: float = 0, burst: bool = false) -> bool:
	var airborne := not is_on_floor()
	if not super.take_damage(amount, direction, knock, burst):
		return false
	if airborne:
		hurt_clip = "hurt_air"
	else:
		hurt_clip = "hurt_heavy" if amount >= int(DB.ranged_combat.heavy_hurt_damage) else "hurt_light"
	pose(clip_frame(hurt_clip, 0))
	return true

func fall_into_abyss() -> void:
	super.fall_into_abyss()
	if dead:
		pose(clip_frame("hurt_air", 0))

func update_locomotion(delta: float, distance: float) -> void:
	visual.position = Vector2.ZERO
	if state == RANGED_ATTACK:
		update_shot()

	var jump_clip: Dictionary = DB.ranged_animation.clips.jump
	var landing_pose: bool = is_on_floor() and landing > 0.14 - float(jump_clip.landing_seconds)
	var running: bool = state == "idle" and hurt_lock <= 0.0 and is_on_floor() and not landing_pose and distance > 0.05
	if running and run_weight <= 0.0:
		run_rig.reset()
	run_weight = 1.0 if running else 0.0
	run_rig.visible = running
	run_rig.modulate = sprite.modulate
	sprite.modulate.a = 0.0 if running else 1.0
	visual.scale = Vector2(art_scale * facing, art_scale)
	if running:
		run_rig.advance(distance, 1.0)

	if hurt_lock > 0.0:
		var hurt_progress: float = 1.0 - hurt_lock / float(DB.combat.player.hurt_lock_seconds)
		pose(clip_frame(hurt_clip, clampi(floori(hurt_progress * 6), 0, 5)))
	elif state == RANGED_ATTACK:
		pose(clip_frame(shot_clip, shot_frame()))
	elif landing_pose:
		pose(clip_frame("jump", 5))
	elif not is_on_floor():
		pose(airborne_pose())
	elif not running:
		var frame_seconds := float(DB.ranged_animation.clips.idle.seconds_per_frame)
		pose(clip_frame("idle", floori(idle_time / frame_seconds) % 6))
		idle_time += delta
		return
	idle_time = 0.0

func airborne_pose() -> String:
	if jump_spring > 0.10:
		return clip_frame("jump", 0)
	if jump_spring > 0.06:
		return clip_frame("jump", 1)
	if velocity.y < -APEX_SPEED:
		return clip_frame("jump", 2)
	return clip_frame("jump", 3 if velocity.y <= APEX_SPEED else 4)

func clip_frame(clip: String, index: int) -> String:
	return DB.ranged_animation.clips[clip].frames[index]

func shot_frame() -> int:
	var elapsed := float(action_time)
	var durations: Array = DB.ranged_combat.shot_frame_seconds
	for index in durations.size():
		elapsed -= float(durations[index])
		if elapsed < -0.00001:
			return index
	return durations.size() - 1

func update_shot() -> void:
	if shot_clip != "shoot" and is_on_floor():
		clear_action(true)
		return
	if not arrow_released and action_time + 0.00001 >= float(action.release_seconds):
		arrow_released = true
		release_arrow()
	if action_time + 0.00001 >= float(action.shot_duration):
		clear_action()

func release_arrow() -> void:
	var clip: Dictionary = DB.ranged_animation.clips[shot_clip]
	var pixels: Array = clip.release_point_px
	var anchor: Array = DB.ranged_animation.anchor_px
	# Facing may change with aerial movement before release.
	visual.scale = Vector2(art_scale * facing, art_scale)
	var muzzle := visual.to_global(Vector2(pixels[0] - anchor[0], pixels[1] - anchor[1]))
	var arrow := Arrow.new()
	arrow.arena = arena
	arrow.owner_actor = self
	arrow.position = arena.shots.to_local(muzzle)
	arrow.direction = Vector2(facing, 0.0)
	arrow.damage = maxi(1, roundi(Session.stats().attack * float(action.damage_multiplier)))
	arrow.speed = float(action.arrow_speed)
	arrow.max_range = float(action.arrow_range)
	arrow.ground_aim_depth = float(action.ground_aim_depth) if shot_clip == "shoot" else 0.0
	GameAudio.play_sfx(&"swing_1")
	arena.shots.add_child(arrow)
