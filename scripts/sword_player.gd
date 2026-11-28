extends "res://scripts/player.gd"

const Motion = preload("res://scripts/sword_character_motion.gd")
var weapon_drawn := false
var draw_queued := false
var quiet_time := 0.0
var idle_time := 0.0
var run_phase := 0.0
var was_running := false
var jump_age := 10.0
var jump_variant := "jump_first"
var hurt_clip := "hurt_ground_back"
var active_clip := "idle_back"
var active_frame := 0

func setup_character_visuals() -> void:
	# Base damage/blink code expects this node. Jianghe uses complete drawings,
	# so no Ashuo rig, interchangeable armor or additional held weapon is built.
	run_rig = Node2D.new()
	run_rig.name = "UnusedRunRig"
	run_rig.hide()
	visual.add_child(run_rig)
	pose("idle")

func read_combat_input(delta: float) -> void:
	jump_age += delta
	quiet_time += delta
	var moving := Input.get_axis("move_left", "move_right") != 0.0
	var attacking := Input.is_action_just_pressed("attack")
	if state == "sheathe" and (moving or attacking or Input.is_action_just_pressed("jump")):
		clear_action(true)
	if hurt_lock > 0.0 or arena.cutscene_active or arena.victory_finished:
		return
	if attacking:
		quiet_time = 0.0
		if state == "draw":
			draw_queued = true
		elif state == "attack" and combo < 2 and is_on_floor():
			if action_time >= float(action.queue_window[0]) - float(DB.sword_combat.input_buffer_seconds):
				queued = true
		elif state == "idle":
			if not is_on_floor():
				if not air_used:
					air_used = true
					weapon_drawn = true
					start_action("air", DB.sword_combat.air_attack)
					GameAudio.play_sfx(&"swing_2")
			elif weapon_drawn:
				start_combo(0)
			else:
				weapon_drawn = true
				draw_queued = false
				start_action("draw", {})
	if state == "idle" and weapon_drawn and is_on_floor() and not moving and absf(velocity.x) < 4.0:
		if quiet_time >= float(DB.sword_combat.sheathe_after_seconds):
			start_action("sheathe", {})

func can_jump() -> bool:
	return state in ["idle", "draw", "sheathe", "attack", "air"]

func can_walk() -> bool:
	return state in ["idle", "air"] or (state == "attack" and not is_on_floor())

func perform_jump(second: bool) -> void:
	if state != "idle":
		clear_action(true)
	jump_age = 0.0
	jump_variant = "jump_second" if second else "jump_first"
	super.perform_jump(second)

func start_combo(index: int) -> void:
	combo = index
	weapon_drawn = true
	start_action("attack", DB.sword_combat.attacks[index])
	attacks_started.append(index + 1)

func update_action() -> void:
	# Resolve the blade after the shared body movement, so a jump, a landing or
	# a platform transfer on this tick cannot leave a hit at an old position.
	pass

func advance_sword_action() -> void:
	match state:
		"draw":
			if action_time + 0.00001 >= Motion.duration("draw"):
				var follow_up := draw_queued
				draw_queued = false
				start_combo(0)
				queued = follow_up
		"sheathe":
			if action_time + 0.00001 >= Motion.duration("sheathe"):
				weapon_drawn = false
				clear_action()
		"attack", "air":
			if state == "air" and is_on_floor():
				clear_action(true)
				return
			var clip: String = action.clip
			var index := Motion.sample(clip, action_time)
			if index >= int(action.active_frames[0]) and index <= int(action.active_frames[1]) and hit != null:
				var offset := Vector2(action.hitbox_offset[0] * facing, action.hitbox_offset[1])
				for target in hit.targets(self, global_position + offset):
					if blade_reaches(target):
						deal_hit(target, float(action.damage_multiplier), false, false, hit)
			if action_time + 0.00001 >= Motion.duration(clip):
				if state == "attack" and queued and combo < 2 and is_on_floor():
					start_combo(combo + 1)
				else:
					clear_action()

func blade_reaches(target: Node2D) -> bool:
	var center := target.global_position + Vector2(0, -64)
	for child in target.get_children():
		if child is Area2D and child.collision_layer & 16:
			for shape in child.get_children():
				if shape is CollisionShape2D:
					center = shape.global_position
					break
			break
	var query := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -80), center, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func clear_action(interrupted := false) -> void:
	quiet_time = 0.0
	idle_time = 0.0
	action_time = 0.0
	draw_queued = false
	super.clear_action(interrupted)

func take_damage(amount: int, direction: int = 1, knock: float = 0, burst: bool = false) -> bool:
	var selected := "hurt_air" if not is_on_floor() else "hurt_ground"
	selected += "_armed" if weapon_drawn else "_back"
	if not super.take_damage(amount, direction, knock, burst):
		return false
	hurt_clip = selected
	hurt_lock = float(DB.sword_combat.hurt_seconds)
	Motion.display(self, hurt_clip, 3 if dead else 0)
	return true

func pose(frame: String) -> void:
	if not is_instance_valid(sprite):
		return
	match frame:
		"hurt": Motion.display(self, hurt_clip, 0)
		"jump": Motion.display(self, jump_clip(), airborne_frame())
		_: Motion.display(self, "idle_armed" if weapon_drawn else "idle_back", 0)

func fall_into_abyss() -> void:
	super.fall_into_abyss()
	if dead:
		Motion.display(self, "hurt_air_armed" if weapon_drawn else "hurt_air_back", 3)

func jump_clip() -> String:
	return jump_variant + ("_armed" if weapon_drawn else "_back")

func airborne_frame() -> int:
	if jump_age < 0.035: return 0
	if jump_age < 0.075: return 1
	if velocity.y < -310.0: return 2
	if velocity.y < -80.0: return 3
	if velocity.y < 80.0: return 4
	return 5

func update_locomotion(delta: float, distance: float) -> void:
	advance_sword_action()
	var running: bool = state == "idle" and hurt_lock <= 0.0 and is_on_floor() and distance > 0.05 and landing <= 0.02
	run_weight = 1.0 if running else 0.0
	run_rig.hide()
	if hurt_lock > 0.0:
		var progress: float = 1.0 - hurt_lock / float(DB.sword_combat.hurt_seconds)
		Motion.display(self, hurt_clip, clampi(floori(progress * 6.0), 0, 5))
	elif state in ["draw", "sheathe"]:
		Motion.display(self, state, Motion.sample(state, action_time))
	elif state in ["attack", "air"]:
		Motion.display(self, action.clip, Motion.sample(action.clip, action_time))
	elif not is_on_floor():
		Motion.display(self, jump_clip(), airborne_frame())
	elif landing > 0.02:
		Motion.display(self, jump_clip(), 6 if landing > 0.075 else 7)
	elif running:
		if not was_running: run_phase = 0.0
		var previous := run_phase
		run_phase += distance / float(DB.sword_animation.run_cycle_distance_world)
		if floori(run_phase * 2.0) > floori(previous * 2.0):
			_on_footstep(floori(run_phase * 2.0) % 2)
		var clip := "run_armed" if weapon_drawn else "run_back"
		Motion.display(self, clip, Motion.sample(clip, fposmod(run_phase, 1.0) * Motion.duration(clip)))
	else:
		var clip := "idle_armed" if weapon_drawn else "idle_back"
		idle_time += delta
		Motion.display(self, clip, Motion.sample(clip, idle_time, true))
	was_running = running
