extends "res://scripts/player.gd"

const Motion = preload("res://scripts/xuanyan_motion.gd")
## Xuanyan keeps the blade in hand at all times and the package frames already
## contain it, so there is no draw/sheathe state and no second weapon rig.
## The blade resolves after the shared body movement, so a jump, a landing or a
## platform transfer on this tick cannot leave a hit at an old position.
var jump_age := 10.0
var jump_variant := "jump_first"
var hurt_clip := "hurt_ground"
var recover_clip := "recover_low_idle"
var loco_clip := ""          # "" / "start_run" / "stop_run" ground bridge
var loco_time := 0.0
var idle_time := 0.0
var run_phase := 0.0
var was_running := false
var active_clip := "idle"
var active_frame := 0

func setup_character_visuals() -> void:
	# Base damage/blink code expects this node. Xuanyan uses complete drawings,
	# so no Ashuo rig, interchangeable armor or additional held weapon is built.
	run_rig = Node2D.new()
	run_rig.name = "UnusedRunRig"
	run_rig.hide()
	visual.add_child(run_rig)
	pose("idle")

func read_combat_input(delta: float) -> void:
	jump_age += delta
	var attacking := Input.is_action_just_pressed("attack")
	if hurt_lock > 0.0 or arena.cutscene_active or arena.victory_finished:
		return
	if attacking:
		if state == "attack" and combo < 2 and is_on_floor():
			if action_time >= float(action.queue_window[0]) - float(DB.xuanyan_combat.input_buffer_seconds):
				queued = true
		elif state in ["idle", "recover"]:
			if not is_on_floor():
				if not air_used:
					air_used = true
					start_action("air", DB.xuanyan_combat.air_attack)
					GameAudio.play_sfx(&"swing_2")
			else:
				start_combo(0)

func can_jump() -> bool:
	return state in ["idle", "attack", "air", "recover"]

func can_walk() -> bool:
	return state in ["idle", "air", "recover"] or (state == "attack" and not is_on_floor())

func perform_jump(second: bool) -> void:
	if state != "idle":
		clear_action(true)
	loco_clip = ""
	jump_age = 0.0
	jump_variant = "jump_second" if second else "jump_first"
	super.perform_jump(second)

func start_combo(index: int) -> void:
	combo = index
	loco_clip = ""
	start_action("attack", DB.xuanyan_combat.attacks[index])
	attacks_started.append(index + 1)

func update_action() -> void:
	# Resolved in update_locomotion after move_and_slide(); see class comment.
	pass

## Grounded swings hand control back through a short recovery drawing:
## attacks 1/3 return low, attack 2 returns high; the run variant keeps momentum
## and hands straight back to the run cycle (清单 phase_links).
func begin_recover(finished_clip: String) -> void:
	var moving := is_on_floor() and Input.get_axis("move_left", "move_right") != 0.0
	var height := "high" if finished_clip == "attack_2" else "low"
	recover_clip = "recover_%s_%s" % [height, "run" if moving else "idle"]
	start_action("recover", {})

func advance_xuanyan_action() -> void:
	match state:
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
				elif is_on_floor() and state == "attack":
					begin_recover(clip)
				else:
					clear_action()
		"recover":
			if action_time + 0.00001 >= Motion.duration(recover_clip):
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
	if state == "recover" and not interrupted:
		if recover_clip.ends_with("_run"):
			# recover_*_run ends on run frame 1; keep the cycle rolling from there.
			run_phase = Motion.entry_phase("run", 1)
			was_running = true
	else:
		loco_clip = ""
	super.clear_action(interrupted)

func take_damage(amount: int, direction: int = 1, knock: float = 0, burst: bool = false) -> bool:
	var selected := "hurt_air" if not is_on_floor() else "hurt_ground"
	if not super.take_damage(amount, direction, knock, burst):
		return false
	hurt_clip = selected
	hurt_lock = float(DB.xuanyan_combat.hurt_seconds)
	loco_clip = ""
	Motion.display(self, hurt_clip, 3 if dead else 0)
	return true

func pose(frame: String) -> void:
	if not is_instance_valid(sprite):
		return
	match frame:
		"hurt": Motion.display(self, hurt_clip, 0)
		"jump": Motion.display(self, jump_clip(), airborne_frame())
		_: Motion.display(self, "idle", 0)

func fall_into_abyss() -> void:
	super.fall_into_abyss()
	if dead:
		Motion.display(self, "hurt_air", 3)

func jump_clip() -> String:
	return jump_variant

## Manifest jump_sampling: spring frames 0/1 flash past, then physics-phase
## poses by vertical speed (-310/-80/80); landing frames need real ground.
func airborne_frame() -> int:
	if jump_age < 0.04: return 0
	if jump_age < 0.08: return 1
	if velocity.y < -310.0: return 2
	if velocity.y < -80.0: return 3
	if velocity.y < 80.0: return 4
	return 5

func update_locomotion(delta: float, distance: float) -> void:
	advance_xuanyan_action()
	var running: bool = state == "idle" and hurt_lock <= 0.0 and is_on_floor() and distance > 0.05 and landing <= 0.02
	run_weight = 1.0 if running else 0.0
	run_rig.hide()
	if hurt_lock > 0.0:
		var progress: float = 1.0 - hurt_lock / float(DB.xuanyan_combat.hurt_seconds)
		Motion.display(self, hurt_clip, clampi(floori(progress * 6.0), 0, 5))
	elif state in ["attack", "air"]:
		Motion.display(self, action.clip, Motion.sample(action.clip, action_time))
	elif state == "recover":
		Motion.display(self, recover_clip, Motion.sample(recover_clip, action_time))
	elif not is_on_floor():
		Motion.display(self, jump_clip(), airborne_frame())
	elif landing > 0.02:
		Motion.display(self, jump_clip(), 6 if landing > 0.075 else 7)
	else:
		update_ground_display(delta, distance, running)
	was_running = running

func update_ground_display(delta: float, distance: float, running: bool) -> void:
	var direction := Input.get_axis("move_left", "move_right")
	# Ground bridges are input-driven: start_run from a fresh press, stop_run
	# once the slide after releasing input has settled.
	if loco_clip == "start_run":
		loco_time += delta
		if direction == 0.0:
			loco_clip = ""
		elif loco_time + 0.00001 >= Motion.duration("start_run"):
			loco_clip = ""
			run_phase = Motion.entry_phase("run", 2)
			was_running = true
		else:
			Motion.display(self, "start_run", Motion.sample("start_run", loco_time))
			return
	elif loco_clip == "stop_run":
		loco_time += delta
		if direction != 0.0:
			loco_clip = "start_run"
			loco_time = 0.0
			Motion.display(self, "start_run", 0)
			return
		if loco_time + 0.00001 >= Motion.duration("stop_run"):
			loco_clip = ""
		else:
			Motion.display(self, "stop_run", Motion.sample("stop_run", loco_time))
			return
	if running:
		if not was_running and direction != 0.0:
			loco_clip = "start_run"
			loco_time = 0.0
			Motion.display(self, "start_run", 0)
			return
		var previous := run_phase
		run_phase += distance / float(DB.xuanyan_animation.run_cycle_distance_world)
		if floori(run_phase * 2.0) > floori(previous * 2.0):
			_on_footstep(floori(run_phase * 2.0) % 2)
		Motion.display(self, "run", Motion.sample("run", fposmod(run_phase, 1.0) * Motion.duration("run")))
	elif direction == 0.0 and was_running:
		loco_clip = "stop_run"
		loco_time = 0.0
		Motion.display(self, "stop_run", 0)
	else:
		idle_time += delta
		Motion.display(self, "idle", Motion.sample("idle", idle_time, true))
