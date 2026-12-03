extends "res://scripts/player.gd"

const Motion = preload("res://scripts/xuanyan_motion.gd")
const XuanyanVFX = preload("res://scripts/xuanyan_vfx.gd")
const StageFX = preload("res://scripts/xuanyan_stage_fx.gd")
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
var parry_phase := ""          # "" / "charge" / "counter_dash" / "thrust"
var parry_timer := 0.0
var parry_charge_elapsed := 0.0
var step_phase := ""           # "" / "sprint" / "finisher"
var step_timer := 0.0
var step_marked_targets: Array = []
var step_slash_index := 0
var step_time_stop_nodes: Array = []
var step_time_stop_active := false
var wave_spawned := false
var plunge_phase := ""       # "rise" / "hover" / "dive" / "land"
var plunge_timer := 0.0
var plunge_landed := false
var skill_damage_scale := 1.0
var hit_sfx_cooldown := 0.0
var stage_fx
var parry_dash_origin := Vector2.ZERO
var j3_fx_spawned := false


func _exit_tree() -> void:
	exit_step_time_stop()
	if is_instance_valid(stage_fx):
		stage_fx.reset()


func ensure_stage_fx() -> StageFX:
	if is_instance_valid(stage_fx):
		return stage_fx
	if arena == null:
		return null
	var existing = arena.get_node_or_null("XuanyanStageFX")
	if is_instance_valid(existing):
		stage_fx = existing
		stage_fx.hero = self
		return stage_fx
	var dir := StageFX.new()
	dir.arena = arena
	dir.hero = self
	arena.add_child(dir)
	stage_fx = dir
	return stage_fx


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
	ensure_stage_fx()
	pose("idle")


func _on_footstep(side: int) -> void:
	super._on_footstep(side)
	if awakening_remaining > 0.0:
		var sfx_dir := ensure_stage_fx()
		if sfx_dir != null:
			var step_pos := global_position + Vector2(-float(facing) * (18.0 if side == 0 else 6.0), 0.0)
			sfx_dir.spawn_ground_decal(step_pos, 1, Vector2(72.0, 24.0), 0.55, Color(1.0, 0.32, 0.35, 0.85))
		if is_instance_valid(combat_vfx):
			combat_vfx.emit_sparks(global_position + Vector2(0.0, -8.0), Vector2(-float(facing) * 45.0, -90.0), Color("ff4452"), 2)


func emit_mark_burst_vfx(target: Node2D, _direction: int) -> bool:
	var sfx_dir := ensure_stage_fx()
	if sfx_dir != null:
		sfx_dir.emit_lamp_detonation(target.global_position + Vector2(0.0, -34.0 if target.get("group") == "moth" else -72.0))
		return true
	return false


func awakening_time_left() -> float:
	return awakening_remaining


func is_in_parry_window() -> bool:
	if state != "xy_parry":
		return false
	if parry_phase == "charge":
		return true
	return parry_phase == "thrust" and parry_timer <= 0.08


func is_in_move_window() -> bool:
	if state == "xy_parry":
		if parry_phase == "counter_dash":
			return true
		if parry_phase != "thrust":
			return false
	if not action.has("move_frames"):
		return false
	var mf: Array = action.move_frames
	return active_frame >= int(mf[0]) and active_frame <= int(mf[1])


func can_reflect_pearl() -> bool:
	if state == "xy_wheel" and action.has("active_frames"):
		return active_frame >= int(action.active_frames[0]) and active_frame <= int(action.active_frames[1])
	if state == "xy_plunge" and plunge_phase in ["hover", "dive", "land"]:
		return true
	if state == "xy_parry" and (parry_phase in ["charge", "counter_dash"] or active_frame >= int(action.get("active_frames", [4, 6])[0])):
		return true
	if is_in_parry_window():
		return true
	return false


func read_combat_input(delta: float) -> void:
	jump_age += delta
	hit_sfx_cooldown = maxf(0.0, hit_sfx_cooldown - delta)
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
			else:
				start_combo(0)
	for skill in DB.character_def("xuanyan").get("skills", []):
		if Input.is_action_just_pressed(skill):
			try_xuanyan_skill(skill)
	if Input.is_action_just_pressed("golden_avatar"):
		try_xuanyan_awakening()


func play_action_sfx(kind: String) -> void:
	if kind == "attack":
		var cues := [&"xy_j_1", &"xy_j_2", &"xy_j_3"]
		GameAudio.play_sfx(cues[clampi(combo, 0, 2)])
	elif kind == "air":
		GameAudio.play_sfx(&"xy_j_2")
	elif kind in ["dash", "lantern_wheel", "tidal_spin"]:
		GameAudio.play_sfx(StringName(kind))


func play_hit_sfx(skill: bool) -> void:
	if hit_sfx_cooldown > 0.0:
		return
	if state == "xy_step" and step_phase == "finisher":
		return
	hit_sfx_cooldown = 0.075
	if skill:
		GameAudio.play_sfx(&"xy_hit_heavy")
	elif state == "attack":
		GameAudio.play_sfx(&"xy_hit_heavy" if combo == 2 else &"xy_j_hit_light")
	elif state == "air":
		GameAudio.play_sfx(&"xy_j_hit_light")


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
	parry_phase = ""
	parry_timer = 0.0
	parry_charge_elapsed = 0.0
	step_phase = ""
	step_timer = 0.0
	step_marked_targets.clear()
	step_slash_index = 0
	exit_step_time_stop()
	wave_spawned = false
	plunge_phase = ""
	plunge_timer = 0.0
	plunge_landed = false
	match skill:
		"dash":
			start_action("xy_parry", cfg)
			parry_phase = "charge"
			active_frame = 0
			GameAudio.play_sfx(&"xy_u_charge")
		"lantern_wheel":
			start_action("xy_wheel", cfg)
			GameAudio.play_sfx(&"tidal_spin")
		"tidal_spin":
			start_action("xy_plunge", cfg)
			GameAudio.play_sfx(&"xy_o_fall")
			if is_on_floor():
				plunge_phase = "rise"
				velocity.y = float(cfg.get("launch_velocity", -520.0))
			else:
				plunge_phase = "hover"
			plunge_timer = 0.0
		"sunfall":
			start_action("xy_step", cfg)
			step_phase = "sprint"
			var ts: Array = cfg.get("mark_touch_size", [92, 132])
			hit = Hit.new(Vector2(float(ts[0]), float(ts[1])), 16)
			GameAudio.play_sfx(&"xy_l_sprint")
			if is_instance_valid(arena):
				arena.popup(global_position + Vector2(0, -162), "灯影瞬步", Color("a7c4ff"))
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
	GameAudio.play_sfx(&"xy_h_start")
	return true


func walk_speed_multiplier() -> float:
	if state == "xy_step" and step_phase == "sprint":
		return float(action.get("sprint_speed_multiplier", 1.5))
	return 1.0


func can_jump() -> bool:
	return state in ["idle", "attack", "air", "recover"] or (state == "xy_step" and step_phase == "sprint")


func can_walk() -> bool:
	return state in ["idle", "air", "recover"] or (state == "attack" and not is_on_floor()) or (state == "xy_step" and step_phase == "sprint")


func apply_custom_velocity(_delta: float, current: Vector2) -> bool:
	match state:
		"xy_parry":
			if parry_phase == "counter_dash":
				velocity.x = facing * float(action.get("counter_dash_speed", 1150.0))
			elif parry_phase == "thrust" and is_in_move_window():
				velocity.x = facing * float(action.get("move_speed", 680.0))
			else:
				velocity.x = current.x
			return true
		"xy_step":
			if step_phase == "finisher":
				velocity.x = current.x
				return true
			return false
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
	elif state == "xy_parry" and parry_phase == "counter_dash":
		velocity.y = 0.0
	elif state == "xy_step" and step_phase == "finisher":
		velocity.y = 0.0


func perform_jump(second: bool) -> void:
	if state != "idle" and not (state == "xy_step" and step_phase == "sprint"):
		clear_action(true)
	loco_clip = ""
	jump_age = 0.0
	jump_variant = "jump_second" if second else "jump_first"
	super.perform_jump(second)


func start_combo(index: int) -> void:
	combo = index
	loco_clip = ""
	wave_spawned = false
	j3_fx_spawned = false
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


func spawn_blade_wave(damage_mult: float, speed: float, max_range: float, color: Color, scale_factor := 1.0, core_color := Color("fff4d6"), wave_sfx: StringName = &"lantern_wheel") -> void:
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
	wave.wave_core = core_color
	wave.wave_scale = scale_factor
	wave.position = arena.to_local(global_position + Vector2(56.0 * facing, -82.0))
	arena.add_child(wave)
	if wave_sfx != &"":
		GameAudio.play_sfx(wave_sfx)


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
				if state == "attack" and combo == 2 and not j3_fx_spawned:
					j3_fx_spawned = true
					var sfx_dir := ensure_stage_fx()
					if sfx_dir != null:
						var hit_at := global_position + Vector2(72.0 * float(facing), -6.0)
						var pcol: Color = combat_vfx.weapon_palette()[1] if is_instance_valid(combat_vfx) else Color("ffcf68")
						sfx_dir.spawn_ground_decal(hit_at, 2, Vector2(148.0, 34.0), 0.65, Color(1, 1, 1, 0.85), facing < 0)
						sfx_dir.spawn_debris(hit_at, 6, Vector2(110.0, 240.0), pcol)
				if not wave_spawned and awakening_remaining > 0.0:
					wave_spawned = true
					var aw := DB.awakening_def("xuanyan")
					spawn_blade_wave(float(aw.get("wave_damage_multiplier", 0.55)), 660.0, 340.0, Color("e81c2c"), 0.96, Color("ffd6d2"), &"xy_h_wave")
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
			parry_timer += delta
			var clip: String = action.clip
			if parry_phase == "charge":
				parry_charge_elapsed += delta
				var dir := Input.get_axis("move_left", "move_right")
				if dir != 0.0:
					facing = int(sign(dir))
				active_frame = clampi(floori(parry_timer / 0.055), 0, 2)
				if (not Input.is_action_pressed("dash") and parry_timer >= 0.06) or parry_charge_elapsed >= float(action.get("max_charge_seconds", 1.0)):
					parry_phase = "thrust"
					parry_timer = 0.0
					active_frame = 3
					GameAudio.stop_sfx(&"xy_u_charge")
					GameAudio.play_sfx(&"xy_u_thrust")
			elif parry_phase == "counter_dash":
				var dur := float(action.get("counter_dash_duration", 0.21))
				active_frame = clampi(4 + floori(parry_timer / maxf(0.01, dur) * 3.0), 4, 7)
				if hit != null:
					var c_off_arr: Array = action.get("counter_hitbox_offset", [56, -78])
					var c_off := Vector2(float(c_off_arr[0]) * facing, float(c_off_arr[1]))
					var c_mult := float(action.get("counter_damage_multiplier", 2.85)) * skill_damage_scale * awakening_damage_mul()
					for target in hit.targets(self, global_position + c_off):
						if blade_reaches(target):
							deal_hit(target, c_mult, true, true, hit, float(action.get("normal_enemy_knockback", 95.0)))
				if parry_timer >= dur:
					var sfx_dir := ensure_stage_fx()
					if sfx_dir != null:
						sfx_dir.spawn_dash_scar(parry_dash_origin, global_position, facing)
						sfx_dir.spawn_ground_decal((parry_dash_origin + global_position) * 0.5, 2, Vector2(290.0, 58.0), 1.4, Color(1, 1, 1, 0.92), facing < 0)
					clear_action()
			else:
				var index := clampi(3 + floori(parry_timer / 0.06), 3, 7)
				active_frame = index
				if index >= int(action.active_frames[0]) and index <= int(action.active_frames[1]) and hit != null:
					var charge_t := clampf(parry_charge_elapsed / maxf(0.1, float(action.get("max_charge_seconds", 1.0))), 0.0, 1.0)
					var charge_mul := lerpf(1.0, float(action.get("charge_bonus_multiplier", 1.35)), charge_t)
					var mult := float(action.damage_multiplier) * charge_mul * skill_damage_scale * awakening_damage_mul()
					if parried_current_cast:
						mult *= float(action.get("parry_bonus_multiplier", 1.5))
					var offset := Vector2(action.hitbox_offset[0] * facing, action.hitbox_offset[1])
					for target in hit.targets(self, global_position + offset):
						if blade_reaches(target):
							deal_hit(target, mult, true, parried_current_cast, hit, float(action.get("normal_enemy_knockback", 95.0)))
				if parry_timer >= 0.30:
					clear_action()

		"xy_wheel":
			var clip: String = action.clip
			var index := Motion.sample(clip, action_time)
			active_frame = index
			if not wave_spawned and index >= int(action.get("wave_frame", 6)):
				wave_spawned = true
				var w_dmg := float(action.get("wave_damage_multiplier", 1.25)) * skill_damage_scale
				var w_pal: Array[Color] = combat_vfx.weapon_palette() if is_instance_valid(combat_vfx) else [Color("d9a32b"), Color("ffc652"), Color("fff4d6")]
				spawn_blade_wave(w_dmg, float(action.get("wave_speed", 560.0)), float(action.get("wave_range", 420.0)), w_pal[1], 1.18, w_pal[2])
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
				var lock_dir := ensure_stage_fx()
				if lock_dir != null:
					lock_dir.update_plunge_lock(global_position.x + 18.0 * float(facing), global_position.y, true)
				if plunge_timer >= float(action.hover_seconds):
					plunge_phase = "dive"
					plunge_timer = 0.0
					if lock_dir != null:
						lock_dir.update_plunge_lock(0.0, 0.0, false)
					hit = Hit.new(Vector2(float(action.hitbox_size[0]), float(action.hitbox_size[1])), 16)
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
						arena.shake = maxf(arena.shake, 5.2)
					var land_dir := ensure_stage_fx()
					if land_dir != null:
						var anchor := global_position + Vector2(18.0 * float(facing), 0.0)
						land_dir.request_hitstop(0.050)
						land_dir.trigger_impact_frame(0.036, "gold_ink", anchor)
						land_dir.trigger_shockwave(anchor, 0.76, 0.038, 0.42, 0.006)
						land_dir.kick_camera(Vector2(0.0, 16.0))
						land_dir.spawn_ground_decal(anchor, 0, Vector2(520.0, 118.0), 2.4)
						land_dir.spawn_debris(anchor, 14, Vector2(180.0, 420.0), Color("ffcf68"))
			elif plunge_phase == "land":
				active_frame = 6 if plunge_timer < float(action.recovery_seconds) * 0.5 else 7
				if plunge_timer >= float(action.recovery_seconds):
					clear_action()

		"xy_step":
			step_timer += delta
			if step_phase == "sprint":
				if hit != null:
					var m_off_arr: Array = action.get("mark_touch_offset", [0, -68])
					var m_off := Vector2(float(m_off_arr[0]) * facing, float(m_off_arr[1]))
					for target in hit.targets(self, global_position + m_off):
						if is_instance_valid(target) and not bool(target.get("dead")) and not (target in step_marked_targets):
							step_marked_targets.append(target)
							GameAudio.play_sfx(&"step_right")
							if is_instance_valid(arena):
								var mark_y: float = -78.0 if target.get("group") == "moth" else -148.0
								arena.popup(target.global_position + Vector2(0, mark_y), "瞬印", Color("96b8ff"))
				if step_timer >= float(action.get("sprint_duration", 2.0)):
					var living: Array = []
					for t in step_marked_targets:
						if is_instance_valid(t) and not bool(t.get("dead")):
							living.append(t)
					step_marked_targets = living
					if step_marked_targets.is_empty():
						clear_action()
					else:
						step_phase = "finisher"
						step_timer = 0.0
						step_slash_index = 0
						active_frame = 1
						hit = Hit.new(Vector2(220, 180), 16)
						enter_step_time_stop()
						GameAudio.stop_sfx(&"xy_l_sprint")
						GameAudio.play_sfx(&"xy_l_finisher")
			else:
				var fin_dur := float(action.get("finisher_duration", 0.78))
				active_frame = clampi(1 + floori(step_timer / maxf(0.01, fin_dur) * 4.0), 1, 4)
				var slash_times: Array = action.get("finisher_slash_times", [0.10, 0.29, 0.50])
				var slash_mults: Array = action.get("finisher_slash_multipliers", [0.95, 1.05, 1.85])
				while step_slash_index < slash_times.size() and step_timer >= float(slash_times[step_slash_index]):
					var base_mult := float(slash_mults[step_slash_index]) * skill_damage_scale * awakening_damage_mul()
					var non_lethal: bool = step_slash_index < slash_times.size() - 1
					var last_cut_pos := global_position + Vector2(0.0, -72.0)
					var sfx_dir := ensure_stage_fx()
					var clone_tex: Texture2D = DB.pose("xuanyan", "skill_L_0" + str(clampi(step_slash_index + 2, 1, 5)))
					for target in step_marked_targets:
						if is_instance_valid(target):
							var t_center: Vector2 = target.global_position + Vector2(0.0, -34.0 if target.get("group") == "moth" else -76.0)
							last_cut_pos = t_center
							if is_instance_valid(combat_vfx):
								combat_vfx.emit_step_slash(t_center, step_slash_index, facing)
							if sfx_dir != null:
								sfx_dir.spawn_step_execution_cut(t_center, step_slash_index, facing, clone_tex, art_scale)
							if not bool(target.get("dead")):
								deal_hit(target, base_mult, true, false, hit, 95.0 if not non_lethal else 12.0, facing, non_lethal)
					if not non_lethal and sfx_dir != null:
						sfx_dir.trigger_impact_frame(0.042, "ink_white", last_cut_pos)
						sfx_dir.trigger_shockwave(last_cut_pos, 0.80, 0.036, 0.40, 0.006)
						sfx_dir.kick_camera(Vector2(float(facing) * 12.0, -6.0))
					if is_instance_valid(arena):
						arena.shake = maxf(arena.shake, 4.2 if non_lethal else 7.2)
					step_slash_index += 1
				if step_timer >= fin_dur:
					exit_step_time_stop()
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
				var sfx_dir := ensure_stage_fx()
				if sfx_dir != null:
					sfx_dir.request_hitstop(0.048)
					sfx_dir.trigger_impact_frame(0.052, "blood_ink", global_position + Vector2(0.0, -78.0))
					sfx_dir.trigger_shockwave(global_position + Vector2(0.0, -78.0), 0.78, 0.040, 0.44, 0.007)
					sfx_dir.trigger_zoom_punch(global_position + Vector2(0.0, -78.0), 0.052, 0.38)
					sfx_dir.spawn_ground_decal(global_position, 1, Vector2(340.0, 92.0), 2.6)
				if is_instance_valid(arena):
					arena.shake = maxf(arena.shake, 5.6)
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


func enter_step_time_stop() -> void:
	exit_step_time_stop()
	if arena == null:
		return
	step_time_stop_active = true
	var containers: Array = []
	if arena.get("actors") is Node:
		containers.append(arena.actors)
	if arena.get("shots") is Node:
		containers.append(arena.shots)
	for container in containers:
		for child in container.get_children():
			if child == self:
				continue
			step_time_stop_nodes.append({"node": child, "mode": child.process_mode})
			child.process_mode = Node.PROCESS_MODE_DISABLED
	var sfx_dir := ensure_stage_fx()
	if sfx_dir != null:
		sfx_dir.set_timestop_visual(true, global_position + Vector2(0.0, -72.0))
		sfx_dir.trigger_zoom_punch(global_position + Vector2(0.0, -72.0), 0.050, 0.72)


func exit_step_time_stop() -> void:
	if not step_time_stop_active and step_time_stop_nodes.is_empty():
		return
	for entry in step_time_stop_nodes:
		var raw = entry.get("node")
		if is_instance_valid(raw):
			(raw as Node).process_mode = int(entry.get("mode", Node.PROCESS_MODE_INHERIT))
	step_time_stop_nodes.clear()
	step_time_stop_active = false
	if is_instance_valid(stage_fx):
		stage_fx.set_timestop_visual(false, global_position + Vector2(0.0, -72.0))


func clear_action(interrupted := false) -> void:
	exit_step_time_stop()
	if state == "xy_parry" and parry_phase == "charge":
		GameAudio.stop_sfx(&"xy_u_charge")
	elif state == "xy_step" and step_phase == "sprint":
		GameAudio.stop_sfx(&"xy_l_sprint")
	if is_instance_valid(stage_fx):
		if state == "xy_plunge":
			stage_fx.update_plunge_lock(0.0, 0.0, false)
		if interrupted:
			stage_fx.end_hitstop()
	if state == "recover" and not interrupted:
		if recover_clip.ends_with("_run"):
			run_phase = Motion.entry_phase("run", 1)
			was_running = true
	else:
		loco_clip = ""
	parried_current_cast = false
	parry_phase = ""
	parry_timer = 0.0
	parry_charge_elapsed = 0.0
	step_phase = ""
	step_timer = 0.0
	step_marked_targets.clear()
	step_slash_index = 0
	wave_spawned = false
	j3_fx_spawned = false
	plunge_phase = ""
	plunge_timer = 0.0
	plunge_landed = false
	super.clear_action(interrupted)


func take_damage(amount: int, direction: int = 1, knock: float = 0, burst: bool = false) -> bool:
	if dead or invulnerable > 0.0:
		return false
	# U (照影破) charge/brace window negates damage and counter-dashes across the screen!
	if is_in_parry_window():
		parried_current_cast = true
		parry_phase = "counter_dash"
		parry_timer = 0.0
		parry_dash_origin = global_position
		var dash_dur := float(action.get("counter_dash_duration", 0.21))
		invulnerable = maxf(invulnerable, dash_dur + 0.14)
		var cs: Array = action.get("counter_hitbox_size", [190, 122])
		hit = Hit.new(Vector2(float(cs[0]), float(cs[1])), 16)
		GameAudio.stop_sfx(&"xy_u_charge")
		GameAudio.play_sfx(&"xy_u_thrust")
		if is_instance_valid(combat_vfx):
			combat_vfx.emit_parry_flash()
		var sfx_dir := ensure_stage_fx()
		if sfx_dir != null:
			sfx_dir.request_hitstop(0.042)
			sfx_dir.trigger_impact_frame(0.045, "ink_white", global_position + Vector2(0.0, -72.0))
			sfx_dir.trigger_shockwave(global_position + Vector2(0.0, -72.0), 0.62, 0.030, 0.34, 0.005)
			sfx_dir.kick_camera(Vector2(float(facing) * 14.0, -4.0))
		if is_instance_valid(arena):
			arena.shake = maxf(arena.shake, 4.6)
			arena.popup(global_position + Vector2(0, -165), "照影破阵", Color("ffdd7a"))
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
	var sprinting: bool = state == "xy_step" and step_phase == "sprint"
	var running: bool = (state == "idle" or sprinting) and hurt_lock <= 0.0 and is_on_floor() and distance > 0.05 and landing <= 0.02
	run_weight = 1.0 if running else 0.0
	run_rig.hide()
	if hurt_lock > 0.0:
		var progress: float = 1.0 - hurt_lock / float(DB.xuanyan_combat.hurt_seconds)
		Motion.display(self, hurt_clip, clampi(floori(progress * 6.0), 0, 5))
	elif state == "xy_parry" or (state == "xy_step" and step_phase == "finisher"):
		Motion.display(self, action.clip, active_frame)
	elif state in ["attack", "air", "xy_wheel", "xy_awaken"]:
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
