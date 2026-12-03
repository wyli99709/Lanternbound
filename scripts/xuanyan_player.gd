extends "res://scripts/player.gd"

const Motion = preload("res://scripts/xuanyan_motion.gd")
const XuanyanVFX = preload("res://scripts/xuanyan_vfx.gd")
const Projectile = preload("res://scripts/projectile.gd")

const XY_PROTECTED_STATES := ["xy_parry", "xy_wheel", "xy_plunge", "xy_step", "xy_awaken"]

## Xuanyan keeps the blade in hand at all times and the package frames already
## contain it, so there is no draw/sheathe state and no second weapon rig.
## Blade hitboxes resolve after shared body movement, so a jump, landing, or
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

var awakening_remaining := 0.0
var parried_current_cast := false
var wave_spawned := false
var plunge_phase := ""       # "rise" / "hover" / "dive" / "land"
var plunge_timer := 0.0
var plunge_landed := false
var skill_damage_scale := 1.0


func setup_character_visuals() -> void:
	for skill in DB.character_def("xuanyan").get("skills", []):
		cooldowns[skill] = 0.0
	cooldowns["golden_avatar"] = 0.0
	var armor = preload("res://scripts/armor_visual.gd").new()
	sprite.add_child(armor)
	armor.setup(sprite)
	held_weapon = preload("res://scripts/held_weapon.gd").new()
	sprite.add_child(held_weapon)
	held_weapon.setup(sprite)
	# Base damage/blink code expects run_rig. Xuanyan uses complete drawings.
	run_rig = Node2D.new()
	run_rig.name = "UnusedRunRig"
	run_rig.hide()
	visual.add_child(run_rig)
	combat_vfx = XuanyanVFX.new()
	combat_vfx.hero = self
	add_child(combat_vfx)
	pose("idle")


func awakening_time_left() -> float:
	return awakening_remaining


func is_in_parry_window() -> bool:
	if state != "xy_parry" or not action.has("parry_window"):
		return false
	var w: Array = action.parry_window
	return action_time >= float(w[0]) and action_time <= float(w[1])


func is_in_move_window() -> bool:
	if not action.has("move_frames"):
		return false
	var mf: Array = action.move_frames
	return active_frame >= int(mf[0]) and active_frame <= int(mf[1])


func can_reflect_pearl() -> bool:
	if state == "xy_wheel" and action.has("active_frames"):
		return active_frame >= int(action.active_frames[0]) and active_frame <= int(action.active_frames[1])
	if state == "xy_plunge" and plunge_phase in ["hover", "dive", "land"]:
		return true
	if is_in_parry_window():
		return true
	return false


func read_combat_input(delta: float) -> void:
	jump_age += delta
	awakening_remaining = maxf(0.0, awakening_remaining - delta)
	if hurt_lock > 0.0 or arena.cutscene_active or arena.victory_finished:
		return
	var attacking := Input.is_action_just_pressed("attack")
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
	for skill in DB.character_def("xuanyan").get("skills", []):
		if Input.is_action_just_pressed(skill):
			try_xuanyan_skill(skill)
	if Input.is_action_just_pressed("golden_avatar"):
		try_xuanyan_awakening()


func try_xuanyan_skill(skill: String) -> bool:
	var skill_config: Dictionary = DB.skill_def("xuanyan", skill)
	if skill_config.is_empty():
		return false
	if not skill in Session.profile.learned_skills:
		if Session.profile.level >= int(skill_config.learn_level):
			arena.message("按 V 打开技能面板，免费学习%s。" % skill_config.name)
		else:
			arena.message("%s在角色 %d 级时开放。" % [skill_config.name, int(skill_config.learn_level)])
		return false
	var air_ok := skill in ["tidal_spin", "sunfall"]
	if not (state in ["idle", "recover"]) or hurt_lock > 0.0 or (not is_on_floor() and not air_ok) or cooldowns.get(skill, 0.0) > 0.0:
		return false
	cooldowns[skill] = Session.skill_cooldown(skill)
	skill_damage_scale = Session.skill_damage_multiplier(skill)
	var cfg := skill_config.duplicate(true)
	loco_clip = ""
	parried_current_cast = false
	wave_spawned = false
	plunge_phase = ""
	plunge_timer = 0.0
	plunge_landed = false
	match skill:
		"dash":
			start_action("xy_parry", cfg)
			GameAudio.play_sfx(&"dash")
		"lantern_wheel":
			start_action("xy_wheel", cfg)
			GameAudio.play_sfx(&"tidal_spin")
		"tidal_spin":
			start_action("xy_plunge", cfg)
			GameAudio.play_sfx(&"sunfall")
			if is_on_floor():
				plunge_phase = "rise"
				velocity.y = float(cfg.get("launch_velocity", -520.0))
			else:
				plunge_phase = "hover"
			plunge_timer = 0.0
		"sunfall":
			start_action("xy_step", cfg)
			GameAudio.play_sfx(&"dash")
			invulnerable = maxf(invulnerable, 0.28)
	return true


func try_xuanyan_awakening() -> bool:
	var cfg: Dictionary = DB.awakening_def("xuanyan")
	if not Session.awakening_unlocked():
		arena.message("%s需 %d 点觉醒，按 V 查看心法。" % [cfg.name, int(cfg.unlock_points)])
		return false
	if not (state in ["idle", "recover"]) or not is_on_floor() or hurt_lock > 0.0 or cooldowns.get("golden_avatar", 0.0) > 0.0:
		return false
	cooldowns["golden_avatar"] = float(cfg.cooldown)
	loco_clip = ""
	wave_spawned = false
	invulnerable = maxf(invulnerable, float(cfg.cast_duration))
	start_action("xy_awaken", cfg.duplicate(true))
	hit = Hit.new(Vector2(float(cfg.burst_size[0]), float(cfg.burst_size[1])), 16)
	GameAudio.play_sfx(&"golden_avatar")
	return true


func can_jump() -> bool:
	return state in ["idle", "attack", "air", "recover"]


func can_walk() -> bool:
	return state in ["idle", "air", "recover"] or (state == "attack" and not is_on_floor())


func apply_custom_velocity(_delta: float, current: Vector2) -> bool:
	match state:
		"xy_parry":
			if is_in_move_window():
				velocity.x = facing * float(action.get("move_speed", 680.0))
			else:
				velocity.x = current.x
			return true
		"xy_step":
			if is_in_move_window():
				velocity.x = facing * float(action.get("move_speed", 1080.0))
			else:
				velocity.x = move_toward(velocity.x, current.x, 120.0)
			return true
		"xy_wheel", "xy_awaken":
			velocity.x = current.x
			return true
		"xy_plunge":
			if plunge_phase == "dive":
				velocity.x = facing * 135.0
			else:
				velocity.x = current.x
			return true
	return false


func before_custom_move(_delta: float) -> void:
	if state == "xy_plunge":
		if plunge_phase == "hover":
			velocity.y = 0.0
		elif plunge_phase == "dive":
			velocity.y = float(action.get("dive_speed", 1080.0))
	elif state == "xy_step" and is_in_move_window():
		velocity.y = 0.0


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
	wave_spawned = false
	start_action("attack", DB.xuanyan_combat.attacks[index])
	attacks_started.append(index + 1)


func update_action() -> void:
	# Resolved in update_locomotion after move_and_slide().
	pass


func begin_recover(finished_clip: String) -> void:
	var moving := is_on_floor() and Input.get_axis("move_left", "move_right") != 0.0
	var height := "high" if finished_clip == "attack_2" else "low"
	recover_clip = "recover_%s_%s" % [height, "run" if moving else "idle"]
	start_action("recover", {})


func spawn_blade_wave(damage_mult: float, speed: float, max_range: float, color: Color, scale_factor := 1.0) -> void:
	if arena == null:
		return
	var wave := Projectile.new()
	wave.arena = arena
	wave.owner_actor = self
	wave.blade_wave = true
	wave.direction = Vector2(facing, 0.0)
	wave.wave_speed = speed
	wave.wave_range = max_range
	wave.wave_damage = damage_mult * awakening_damage_mul()
	wave.wave_color = color
	wave.wave_scale = scale_factor
	wave.position = arena.to_local(global_position + Vector2(56.0 * facing, -82.0))
	arena.add_child(wave)
	GameAudio.play_sfx(&"lantern_wheel")


func awakening_damage_mul() -> float:
	if awakening_remaining > 0.0:
		return float(DB.awakening_def("xuanyan").get("damage_bonus", 1.35))
	return 1.0


func advance_xuanyan_action(delta: float) -> void:
	match state:
		"attack", "air":
			if state == "air" and is_on_floor():
				clear_action(true)
				return
			var clip: String = action.clip
			var index := Motion.sample(clip, action_time)
			active_frame = index
			if index >= int(action.active_frames[0]) and index <= int(action.active_frames[1]):
				if not wave_spawned and awakening_remaining > 0.0:
					wave_spawned = true
					var aw := DB.awakening_def("xuanyan")
					spawn_blade_wave(float(aw.get("wave_damage_multiplier", 0.55)), 620.0, 290.0, Color("ff7838"), 0.78)
				if hit != null:
					var offset := Vector2(action.hitbox_offset[0] * facing, action.hitbox_offset[1])
					var apply_mark := bool(action.get("apply_lamp_mark", false))
					for target in hit.targets(self, global_position + offset):
						if blade_reaches(target):
							deal_hit(target, float(action.damage_multiplier) * awakening_damage_mul(), false, apply_mark, hit)
			if action_time + 0.00001 >= Motion.duration(clip):
				if state == "attack" and queued and combo < 2 and is_on_floor():
					start_combo(combo + 1)
				elif is_on_floor() and state == "attack":
					begin_recover(clip)
				else:
					clear_action()

		"xy_parry":
			var clip: String = action.clip
			var index := Motion.sample(clip, action_time)
			active_frame = index
			if index >= int(action.active_frames[0]) and index <= int(action.active_frames[1]) and hit != null:
				var mult := float(action.damage_multiplier) * skill_damage_scale * awakening_damage_mul()
				if parried_current_cast:
					mult *= float(action.get("parry_bonus_multiplier", 1.5))
				var offset := Vector2(action.hitbox_offset[0] * facing, action.hitbox_offset[1])
				for target in hit.targets(self, global_position + offset):
					if blade_reaches(target):
						deal_hit(target, mult, true, parried_current_cast, hit, float(action.get("normal_enemy_knockback", 95.0)))
			if action_time + 0.00001 >= Motion.duration(clip):
				clear_action()

		"xy_wheel":
			var clip: String = action.clip
			var index := Motion.sample(clip, action_time)
			active_frame = index
			if not wave_spawned and index >= int(action.get("wave_frame", 6)):
				wave_spawned = true
				var w_dmg := float(action.get("wave_damage_multiplier", 1.25)) * skill_damage_scale
				spawn_blade_wave(w_dmg, float(action.get("wave_speed", 560.0)), float(action.get("wave_range", 420.0)), Color("ffc652"), 1.05)
			if index >= int(action.active_frames[0]) and index <= int(action.active_frames[1]) and hit != null:
				var mult := float(action.damage_multiplier) * skill_damage_scale * awakening_damage_mul()
				var offset := Vector2(action.hitbox_offset[0] * facing, action.hitbox_offset[1])
				for target in hit.targets(self, global_position + offset):
					if blade_reaches(target):
						deal_hit(target, mult, true, false, hit, float(action.get("normal_enemy_knockback", 80.0)))
			if action_time + 0.00001 >= Motion.duration(clip):
				clear_action()

		"xy_plunge":
			plunge_timer += delta
			if plunge_phase == "rise":
				active_frame = 0 if plunge_timer < 0.07 else 1
				if plunge_timer >= 0.14 or velocity.y >= -60.0:
					plunge_phase = "hover"
					plunge_timer = 0.0
			elif plunge_phase == "hover":
				active_frame = 2 if plunge_timer < float(action.hover_seconds) * 0.55 else 3
				if plunge_timer >= float(action.hover_seconds):
					plunge_phase = "dive"
					plunge_timer = 0.0
					hit = Hit.new(Vector2(float(action.hitbox_size[0]), float(action.hitbox_size[1])), 16)
					GameAudio.play_sfx(&"swing_3")
			elif plunge_phase == "dive":
				active_frame = 4 if plunge_timer < 0.06 else 5
				if hit != null:
					var offset := Vector2(action.hitbox_offset[0] * facing, action.hitbox_offset[1])
					var dive_mult := float(action.damage_multiplier) * skill_damage_scale * awakening_damage_mul()
					for target in hit.targets(self, global_position + offset):
						if blade_reaches(target):
							deal_hit(target, dive_mult, true, false, hit, 50.0)
				if is_on_floor() or plunge_timer >= float(action.get("max_dive_seconds", 0.9)):
					plunge_phase = "land"
					plunge_timer = 0.0
					plunge_landed = true
					active_frame = 6
					var imp_hit := Hit.new(Vector2(float(action.impact_size[0]), float(action.impact_size[1])), 16)
					var imp_off := Vector2(action.impact_offset[0] * facing, action.impact_offset[1])
					var imp_mult := float(action.impact_damage) * skill_damage_scale * awakening_damage_mul()
					for target in imp_hit.targets(self, global_position + imp_off):
						if blade_reaches(target):
							deal_hit(target, imp_mult, true, false, imp_hit, float(action.get("normal_enemy_knockback", 110.0)))
					if is_instance_valid(combat_vfx):
						combat_vfx.emit_plunge_impact()
					if is_instance_valid(arena):
						arena.shake = maxf(arena.shake, 4.5)
					GameAudio.play_sfx(&"sunfall_cut")
			elif plunge_phase == "land":
				active_frame = 6 if plunge_timer < float(action.recovery_seconds) * 0.5 else 7
				if plunge_timer >= float(action.recovery_seconds):
					clear_action()

		"xy_step":
			var clip: String = action.clip
			var index := Motion.sample(clip, action_time)
			active_frame = index
			if index >= int(action.active_frames[0]) and index <= int(action.active_frames[1]) and hit != null:
				var mult := float(action.damage_multiplier) * skill_damage_scale * awakening_damage_mul()
				var offset := Vector2(action.hitbox_offset[0] * facing, action.hitbox_offset[1])
				for target in hit.targets(self, global_position + offset):
					if blade_reaches(target):
						deal_hit(target, mult, true, false, hit, float(action.get("normal_enemy_knockback", 85.0)))
			if action_time + 0.00001 >= Motion.duration(clip):
				clear_action()

		"xy_awaken":
			var clip: String = action.clip
			var index := Motion.sample(clip, action_time)
			active_frame = index
			if not wave_spawned and index >= 1:
				wave_spawned = true
				awakening_remaining = float(action.get("duration", 6.5))
				if is_instance_valid(combat_vfx):
					combat_vfx.emit_awaken_burst()
				if is_instance_valid(arena):
					arena.shake = maxf(arena.shake, 5.2)
				if hit != null:
					var b_mult := float(action.get("burst_damage", 2.6))
					for target in hit.targets(self, global_position + Vector2(0.0, -86.0)):
						if blade_reaches(target):
							deal_hit(target, b_mult, true, true, hit, 130.0)
			if action_time + 0.00001 >= Motion.duration(clip):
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
			run_phase = Motion.entry_phase("run", 1)
			was_running = true
	else:
		loco_clip = ""
	parried_current_cast = false
	wave_spawned = false
	plunge_phase = ""
	plunge_timer = 0.0
	plunge_landed = false
	super.clear_action(interrupted)


func take_damage(amount: int, direction: int = 1, knock: float = 0, burst: bool = false) -> bool:
	if dead or invulnerable > 0.0:
		return false
	# U (照影破) frontal/active parry window negates incoming damage and empowers thrust!
	if is_in_parry_window():
		parried_current_cast = true
		invulnerable = maxf(invulnerable, 0.35)
		GameAudio.play_sfx(&"sunfall_cut")
		if is_instance_valid(combat_vfx):
			combat_vfx.emit_parry_flash()
		if is_instance_valid(arena):
			arena.shake = maxf(arena.shake, 3.2)
			arena.popup(global_position + Vector2(0, -165), "照影弹反", Color("ffdd7a"))
		return false
	# L (灯影瞬步) and H (燃灯觉醒) cast burst grant invulnerability.
	if state == "xy_step" or state == "xy_awaken":
		return false
	var selected := "hurt_air" if not is_on_floor() else "hurt_ground"
	var keeps_action: bool = state in XY_PROTECTED_STATES and hp > amount
	if keeps_action:
		hp = maxi(0, hp - amount)
		Session.break_chain()
		flash = 0.1
		invulnerable = DB.combat.player.hurt_invulnerability
		if is_instance_valid(arena):
			arena.popup(global_position + Vector2(0, -165), "−" + str(amount), Color("d96a55"))
		return true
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


func airborne_frame() -> int:
	if jump_age < 0.04: return 0
	if jump_age < 0.08: return 1
	if velocity.y < -310.0: return 2
	if velocity.y < -80.0: return 3
	if velocity.y < 80.0: return 4
	return 5


func update_locomotion(delta: float, distance: float) -> void:
	advance_xuanyan_action(delta)
	var running: bool = state == "idle" and hurt_lock <= 0.0 and is_on_floor() and distance > 0.05 and landing <= 0.02
	run_weight = 1.0 if running else 0.0
	run_rig.hide()
	if hurt_lock > 0.0:
		var progress: float = 1.0 - hurt_lock / float(DB.xuanyan_combat.hurt_seconds)
		Motion.display(self, hurt_clip, clampi(floori(progress * 6.0), 0, 5))
	elif state in ["attack", "air", "xy_parry", "xy_wheel", "xy_step", "xy_awaken"]:
		Motion.display(self, action.clip, Motion.sample(action.clip, action_time))
	elif state == "xy_plunge":
		Motion.display(self, action.clip, active_frame)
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
