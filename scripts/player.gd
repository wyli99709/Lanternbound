extends "res://scripts/actor.gd"

const Hit = preload("res://scripts/hit.gd")
const CombatMotion = preload("res://scripts/player_combat_motion.gd")
const SunfallAction = preload("res://scripts/sunfall_action.gd")
const AwakeningAction = preload("res://scripts/awakening_action.gd")
const WHEEL_CATCH_DURATION := 0.17
const STAGGER_PROTECTED_ACTIONS := ["dash", "lantern_wheel", "tidal_spin", "sunfall", "golden_avatar"]
var state = "idle"
var action: Dictionary = {}
var action_time = 0.0
var combo = 0
var queued = false
var buffer_time = 0.0
var air_used = false
var invulnerable = 0.0
var fell_into_abyss := false
var hurt_lock = 0.0
var coyote = 0.0
var jump_buffer = 0.0
var cooldowns: Dictionary = {}
var sunfall := SunfallAction.new()
var awakening := AwakeningAction.new()
var hit
var wheel_spawned = false
var attacks_started: Array = []
var jump_count = 0
var run_rig: Node2D
var run_weight = 0.0
var landing = 0.0
var jump_spring = 0.0
var held_weapon: Node2D
var recovery_vfx: Node2D
var combat_vfx: Node2D
var combat_angle := 0.0
var wheel_catch_remaining := 0.0
const VFX = preload("res://scripts/vfx_art.gd")

func _ready() -> void:
	group = DB.character_def(Session.character_id()).get("art_group", "hero")
	build_actor(Vector2(38,128),Vector2(0,-64),2,8)
	visual.z_index = 2
	setup_character_visuals()
	hp = Session.stats().hp

func setup_character_visuals() -> void:
	for skill in DB.combat.skills:
		cooldowns[skill] = 0.0
	cooldowns.golden_avatar = 0.0
	var armor = preload("res://scripts/armor_visual.gd").new()
	sprite.add_child(armor)
	armor.setup(sprite)
	held_weapon = preload("res://scripts/held_weapon.gd").new()
	sprite.add_child(held_weapon)
	held_weapon.setup(sprite)
	CombatMotion.load_frames()
	run_rig = preload("res://scripts/run_rig.gd").new()
	run_rig.visible = false
	run_rig.footstep.connect(_on_footstep)
	visual.add_child(run_rig)
	combat_vfx = preload("res://scripts/player_vfx.gd").new()
	combat_vfx.hero = self
	add_child(combat_vfx)

func _physics_process(delta: float) -> void:
	if dead:
		return
	animate(delta)
	landing = maxf(0,landing-delta)
	jump_spring = maxf(0,jump_spring-delta)
	invulnerable = maxf(0, invulnerable - delta)
	hurt_lock = maxf(0, hurt_lock - delta)
	wheel_catch_remaining = maxf(0.0, wheel_catch_remaining - delta)
	var skill_became_ready := false
	for key in cooldowns:
		var previous_cooldown: float = cooldowns[key]
		cooldowns[key] = maxf(0, previous_cooldown - delta)
		if previous_cooldown > 0 and cooldowns[key] == 0:
			skill_became_ready = true
	if skill_became_ready:
		GameAudio.play_sfx(&"cooldown_ready")
	buffer_time = maxf(0, buffer_time - delta)
	coyote = DB.combat.player.coyote_seconds if is_on_floor() else maxf(0,coyote-delta)
	var dropped := false
	if Input.is_action_just_pressed("jump") and arena.has_method("wants_drop_through") and arena.wants_drop_through():
		dropped = arena.drop_through_platform()
	jump_buffer = DB.combat.player.jump_buffer_seconds if Input.is_action_just_pressed("jump") and not dropped else maxf(0,jump_buffer-delta)
	if is_on_floor():
		air_used = false
		jump_count = 0
	elif coyote<=0 and jump_count==0:
		jump_count = 1
	read_combat_input(delta)
	var direction := Input.get_axis("move_left", "move_right")
	if state == "golden_avatar" and direction != 0.0:
		facing = int(sign(direction))
	if state != "idle":
		action_time += delta
		update_action()
	var current = arena.environment_current(self) if arena.has_method("environment_current") else Vector2.ZERO
	if jump_buffer>0 and hurt_lock<=0 and can_jump():
		if coyote>0 and jump_count==0:
			perform_jump(false)
		elif not is_on_floor() and jump_count<int(DB.combat.player.max_jumps):
			perform_jump(true)
	if can_walk() and hurt_lock <= 0:
		var walk_scale := walk_speed_multiplier()
		if is_on_floor() and velocity.y>=0 and arena.has_method("ground_walk_scale"):
			walk_scale *= arena.ground_walk_scale(global_position)
		var target_speed = direction * DB.combat.player.move_speed * walk_scale + current.x
		velocity.x = move_toward(velocity.x,target_speed,delta*(DB.combat.player.acceleration if direction!=0 else DB.combat.player.deceleration))
		if direction != 0:
			facing = int(sign(direction))
		if not is_on_floor() or velocity.y<0:
			pose("jump")
		elif direction != 0:
			pose("run_1")
		elif state == "golden_avatar":
			awakening.pose_hero(self)
		elif wheel_catch_remaining > 0.0:
			CombatMotion.apply(self,"wheel_catch",1.0 - wheel_catch_remaining / WHEEL_CATCH_DURATION)
		else:
			pose("idle")
	elif hurt_lock > 0:
		pose("hurt")
		velocity.x = move_toward(velocity.x,0,delta*1000)
	elif apply_custom_velocity(delta, current):
		pass
	elif state == "dash" and action_time < action.move_duration and action_time >= action.active[0]:
		velocity.x = facing * action.move_speed
	else:
		velocity.x = current.x
	velocity.y = minf(velocity.y + DB.combat.player.gravity * delta,DB.combat.player.max_fall_speed)
	before_custom_move(delta)
	if state == "sunfall":
		sunfall.before_move(self)
	var was_grounded = is_on_floor()
	var previous_x = position.x
	move_and_slide()
	var sunfall_landed := state == "sunfall" and sunfall.after_move(self)
	if not was_grounded and is_on_floor():
		jump_count = 0
		landing = 0.14
		if not sunfall_landed:
			GameAudio.play_sfx(&"land")
	# A moving cloud carries the feet without turning an idle stance into a run.
	var ground_travel := get_platform_velocity().x * delta if is_on_floor() else 0.0
	update_locomotion(delta,absf(position.x - previous_x - ground_travel))
	if invulnerable > 0:
		var blink = 0.55 + 0.45 * absf(sin(clock * 24))
		sprite.modulate.a *= blink
		run_rig.modulate.a *= blink

func read_combat_input(_delta: float) -> void:
	if Input.is_action_just_pressed("attack"):
		if state == "attack" and combo < 2 and is_on_floor():
			var window = action.get("queue_window")
			if window != null and action_time >= window[0] - DB.combat.combo.input_buffer_seconds and action_time <= window[1]:
				buffer_time = DB.combat.combo.input_buffer_seconds
				queued = action_time >= window[0]
		elif state == "idle" and hurt_lock <= 0:
			if is_on_floor():
				start_combo(0)
			elif not air_used:
				air_used = true
				start_action("air", DB.combat.air_attack)
	for skill in DB.combat.skills:
		if Input.is_action_just_pressed(skill):
			try_skill(skill)
	if Input.is_action_just_pressed("golden_avatar"):
		try_awakening()

func can_jump() -> bool:
	return state in ["idle", "air", "golden_avatar"]

func apply_custom_velocity(_delta: float, _current: Vector2) -> bool:
	return false

func before_custom_move(_delta: float) -> void:
	pass

func awakening_time_left() -> float:
	if state == "golden_avatar":
		return maxf(0.0, float(DB.combat.awakening.duration) - action_time)
	return 0.0

func pose(frame: String) -> void:
	if is_instance_valid(held_weapon) and not held_weapon.combat_frame.is_empty():
		held_weapon.combat_frame = {}
		var anchor: Array = DB.art.actors.hero.anchor_px
		sprite.position = -Vector2(anchor[0], anchor[1])
		sprite.scale = Vector2.ONE
	super.pose(frame)
	if arena != null and arena.has_method("jump_pose_offset"):
		var anchor: Array = DB.art.actors.hero.anchor_px
		sprite.position = -Vector2(anchor[0], anchor[1])
		if frame == "jump":
			sprite.position += arena.jump_pose_offset()

func perform_jump(second: bool) -> void:
	GameAudio.play_sfx(&"jump")
	if state=="air":
		clear_action(true)
	velocity.y = DB.combat.player.double_jump_velocity if second else DB.combat.player.jump_velocity
	jump_count = 2 if second else 1
	jump_buffer = 0
	coyote = 0
	jump_spring = 0.13
	landing = 0
	if second:
		var ring = preload("res://scripts/jump_ring.gd").new()
		ring.position = position+Vector2(0,-6)
		arena.add_child(ring)

func update_locomotion(delta: float, distance: float) -> void:
	var can_blend := can_walk() and hurt_lock <= 0 and is_on_floor()
	var running := can_blend and distance > 0.05
	var was_stopped = run_weight<=0.001
	run_weight = 1.0 if running and can_blend else 0.0
	if running and was_stopped:
		run_rig.reset()
	run_rig.visible = run_weight>0
	run_rig.modulate = Color(sprite.modulate,run_weight)
	sprite.modulate.a = 1.0-run_weight
	if run_rig.visible:
		run_rig.advance(distance,absf(velocity.x)/DB.combat.player.move_speed)
	var squash = sin(landing/0.14*PI)*0.085 if landing>0 else 0.0
	var stretch = sin(jump_spring/0.13*PI)*0.06 if jump_spring>0 else 0.0
	# 静止：缓慢呼吸 + 轻微重心左右移动，避免单帧钉死。
	var breath = sin(clock*2.1)
	var sway = sin(clock*1.05+0.4)
	var base_scale = Vector2(art_scale*facing*(1+squash-stretch*0.45),art_scale*(1-squash+stretch))
	var idle_scale = Vector2(base_scale.x*(1.0+breath*0.004),base_scale.y*(1.0+breath*0.008))
	visual.scale = idle_scale.lerp(base_scale,run_weight)
	visual.position = Vector2(sway*1.5*(1.0-run_weight),breath*2.0*(1.0-run_weight))
	if can_walk() and not current_pose.begins_with("wheel_"):
		var target_rotation = 0.015*facing*run_weight+sway*0.008*(1.0-run_weight)
		visual.rotation = lerp_angle(visual.rotation,target_rotation,minf(1,delta*10))

func _on_footstep(side: int) -> void:
	if arena==null or not is_on_floor() or run_weight<0.35:
		return
	GameAudio.play_sfx(&"step_left" if side == 0 else &"step_right")
	var puff = preload("res://scripts/dust.gd").new()
	puff.water = arena.has_method("ground_walk_scale") and arena.ground_walk_scale(global_position)<1.0
	puff.position = global_position+Vector2(-facing*(24 if side==0 else 10),-3)
	arena.add_child(puff)

func walk_speed_multiplier() -> float:
	return 1.0

func can_walk() -> bool:
	return state == "idle" or state == "golden_avatar"

func start_combo(index: int) -> void:
	combo = index
	start_action("attack", DB.combat.combo.attacks[index])
	attacks_started.append(index+1)

func start_action(kind: String, config: Dictionary) -> void:
	state = kind
	action = config
	action_time = 0
	queued = false
	buffer_time = 0
	wheel_spawned = false
	wheel_catch_remaining = 0.0
	play_action_sfx(kind)
	if config.has("hitbox_size"):
		hit = Hit.new(Vector2(config.hitbox_size[0],config.hitbox_size[1]),16)
	else:
		hit = null

func play_action_sfx(kind: String) -> void:
	if kind == "attack":
		GameAudio.play_sfx(StringName("swing_%d" % (combo + 1)))
	elif kind == "air":
		GameAudio.play_sfx(&"swing_1")
	elif kind in ["dash", "lantern_wheel", "tidal_spin"]:
		GameAudio.play_sfx(StringName(kind))

func try_skill(skill: String) -> bool:
	var skill_config: Dictionary = DB.combat.skills[skill]
	if not skill in Session.profile.learned_skills:
		if Session.profile.level >= skill_config.learn_level:
			arena.message("按 V 打开技能面板，免费学习%s。" % skill_config.name)
		else:
			arena.message("%s在角色 %d 级时开放。" % [skill_config.name, skill_config.learn_level])
		return false
	if state != "idle" or hurt_lock > 0 or (not is_on_floor() and skill!="tidal_spin") or cooldowns.get(skill, 0.0) > 0:
		return false
	cooldowns[skill] = Session.skill_cooldown(skill)
	skill_config = skill_config.duplicate(true)
	if skill_config.has("damage_multiplier"):
		skill_config.damage_multiplier = float(skill_config.damage_multiplier)*Session.skill_damage_multiplier(skill)
	start_action(skill,skill_config)
	if skill == "sunfall":
		sunfall.begin(self)
	return true

func try_awakening() -> bool:
	var config: Dictionary = DB.combat.awakening
	if not Session.awakening_unlocked():
		arena.message("归灯金身需 %d 点觉醒，按 V 查看心法。" % int(config.unlock_points))
		return false
	if state != "idle" or not is_on_floor() or hurt_lock > 0.0 or cooldowns.golden_avatar > 0.0:
		return false
	cooldowns.golden_avatar = float(config.cooldown)
	start_action("golden_avatar", config)
	awakening.begin(self)
	return true

func update_action() -> void:
	if state == "sunfall":
		sunfall.update(self)
		return
	if state == "golden_avatar":
		awakening.update(self)
		return
	if state == "lantern_wheel":
		CombatMotion.apply(self,state,clampf(action_time / action.cast_lock, 0.0, 1.0))
		if not wheel_spawned and action_time >= CombatMotion.WHEEL_RELEASE:
			wheel_spawned = true
			arena.spawn_wheel(self)
			var release_point: Vector2 = held_weapon.casting_palm() + Vector2(17.0 * facing,-1.0)
			VFX.emit(arena,arena.to_local(release_point),"cast",facing)
		if action_time >= action.cast_lock:
			clear_action()
		return
	var active = action.active
	var clip: String = "staff_%d" % (combo + 1) if state == "attack" else state
	CombatMotion.apply(self,clip,clampf(action_time / action.duration, 0.0, 1.0))
	if state == "attack" and combo < 2 and buffer_time > 0 and action_time >= action.queue_window[0]:
		queued = true
	if action_time >= active[0] and action_time <= active[1]:
		var offset = Vector2(action.hitbox_offset[0]*facing,action.hitbox_offset[1])
		for target in hit.targets(self,global_position+offset):
			deal_hit(target,action.damage_multiplier,state in ["dash","tidal_spin"],state == "attack" and combo == 2,hit)
	if action_time >= action.duration:
		if state == "attack" and queued and combo < 2:
			start_combo(combo+1)
		else:
			clear_action()

func deal_hit(target, multiplier: float, skill: bool, mark: bool, attack,
		knock_override := -1.0, direction_override := 0, non_lethal := false) -> bool:
	var has_own_impact: bool = state in ["sunfall", "golden_avatar", "xy_step", "xy_awaken"]
	var amount = maxi(1,roundi(Session.stats().attack * multiplier))
	var burst = skill and target.mark_time > 0 and not attack.detonated.has(target.get_instance_id())
	if burst:
		target.mark_time = 0
		attack.detonated[target.get_instance_id()] = true
		amount += roundi(Session.stats().attack * float(DB.lamp_mark_def(Session.character_id()).detonation_damage_multiplier))
		target.bursts += 1
	if non_lethal and int(target.hp) > 1:
		amount = clampi(amount, 1, int(target.hp) - 1)
	var knock = float(action.get("normal_enemy_knockback",0)) if not skill else 70.0
	if knock_override >= 0.0:
		knock = knock_override
	var direction: int = facing if direction_override == 0 else direction_override
	var before_hp: int = target.hp
	target.take_damage(amount,direction,knock,burst)
	var landed = target.hp<before_hp
	if landed:
		Session.note_hit()
		if is_instance_valid(arena.combat_hud_fx):
			var popup_at: Vector2 = target.global_position + Vector2(0, -38 if target.group == "moth" else -105)
			if arena.combat_hud_fx.record_hit(popup_at, before_hp - target.hp, cooldowns, direction):
				GameAudio.play_sfx(&"cooldown_ready")
		if state == "attack" and not skill:
			play_hit_sfx(false)
		elif state == "air" and not skill:
			play_hit_sfx(false)
		elif skill:
			play_hit_sfx(true)
		if is_instance_valid(arena.procedural_hit_vfx) and (skill or state in ["attack", "air"]):
			arena.procedural_hit_vfx.emit(target, direction, skill or (state == "attack" and combo == 2))
		elif burst or not has_own_impact:
			if burst and emit_mark_burst_vfx(target, direction):
				pass
			else:
				var point = Vector2(clampf(global_position.x,target.global_position.x-32,target.global_position.x+32),target.global_position.y+(-20 if target.group=="moth" else -75))
				if burst: point.x = target.global_position.x
				VFX.emit(arena,point,"burst" if burst else "impact",direction,1.25 if mark else 0.8)
	if landed and mark and not target.dead and "lamp_mark" in Session.profile.learned_skills:
		target.mark_time = float(DB.lamp_mark_def(Session.character_id()).duration)
		var sigil = target.get_node_or_null("LampMarkVFX")
		if not is_instance_valid(sigil):
			sigil = VFX.emit(target,Vector2(0,-145),"sigil")
			sigil.name = "LampMarkVFX"
			sigil.subject = target
		sigil.age = 0
	if burst or mark:
		arena.shake = 3.0
	return landed

func emit_mark_burst_vfx(_target: Node2D, _direction: int) -> bool:
	return false

func play_hit_sfx(skill: bool) -> void:
	if skill:
		return
	if state == "attack":
		GameAudio.play_sfx(StringName("hit_%d" % (combo + 1)))
	elif state == "air":
		GameAudio.play_sfx(&"hit_1")

func receive_wheel() -> void:
	if state == "idle" and is_on_floor() and hurt_lock <= 0.0 and absf(velocity.x) < 30.0:
		wheel_catch_remaining = WHEEL_CATCH_DURATION

func clear_action(interrupted := false) -> void:
	if state == "sunfall":
		visual.show()
	elif state == "golden_avatar":
		awakening.finish()
	state = "idle"
	action = {}
	hit = null
	queued = false
	buffer_time = 0
	wheel_catch_remaining = 0.0
	visual.rotation = 0
	pose("idle" if is_on_floor() else "jump")
	if interrupted and is_instance_valid(combat_vfx):
		combat_vfx.reset()
	queue_redraw()

func recover(amount: int, revive := false) -> void:
	if revive:
		if fell_into_abyss or not is_on_floor():
			position = arena.recovery_position()
			jump_count = 0
		fell_into_abyss = false
		dead = false
		hurt_lock = 0.0
		flash = 0.0
		velocity = Vector2.ZERO
		invulnerable = Session.PROTECTION_SECONDS
		pose("idle")
		hp = 0
	var gained := mini(amount, Session.stats().hp - hp)
	hp += gained
	# A fall pauses the previous heal. Discard its label and glow before resuming.
	if is_instance_valid(recovery_vfx):
		recovery_vfx.hide()
		recovery_vfx.queue_free()
	var effect = preload("res://scripts/recovery_effect.gd").new()
	recovery_vfx = effect
	effect.revive = revive
	effect.amount = gained
	add_child(effect)

func fall_into_abyss() -> void:
	if dead: return
	if is_instance_valid(arena) and arena.has_method("restore_victory_footing") and arena.victory_finished:
		arena.restore_victory_footing()
		return
	fell_into_abyss = true
	hp = 0
	dead = true
	clear_action(true)
	velocity = Vector2.ZERO
	arena.player_died.call_deferred()

func take_damage(amount: int, direction: int = 1, _knock: float = 0, _burst: bool = false) -> bool:
	if dead or invulnerable > 0 or (state == "sunfall" and sunfall.launched and sunfall.landed_at < 0.0):
		return false
	# Once a skill starts, damage must not consume its cooldown while cancelling
	# the cast. It still costs HP; lethal damage always clears the action below.
	var keeps_action: bool = state in STAGGER_PROTECTED_ACTIONS and hp > amount
	if not keeps_action:
		clear_action(true)
	run_weight = 0
	run_rig.visible = false
	sprite.modulate.a = 1
	jump_spring = 0
	landing = 0
	hp = maxi(0,hp-amount)
	Session.break_chain()
	flash = 0.1
	invulnerable = DB.combat.player.hurt_invulnerability
	if not keeps_action:
		hurt_lock = DB.combat.player.hurt_lock_seconds
		velocity.x = direction*160
	arena.popup(global_position+Vector2(0,-165),"−"+str(amount),Color("d96a55"))
	if hp <= 0:
		dead = true
		pose("hurt")
		arena.player_died.call_deferred()
	return true

func _draw() -> void:
	draw_ellipse_shadow()

func draw_ellipse_shadow() -> void:
	if is_on_floor():
		draw_set_transform(Vector2.ZERO,0,Vector2(1,0.22))
		draw_circle(Vector2.ZERO,32,Color(0.03,0.12,0.1,0.28))
		draw_set_transform(Vector2.ZERO)
