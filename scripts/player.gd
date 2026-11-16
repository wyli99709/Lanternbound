extends "res://scripts/actor.gd"

const Hit = preload("res://scripts/hit.gd")
var state = "idle"
var action: Dictionary = {}
var action_time = 0.0
var combo = 0
var queued = false
var buffer_time = 0.0
var air_used = false
var invulnerable = 0.0
var hurt_lock = 0.0
var coyote = 0.0
var jump_buffer = 0.0
var cooldowns = {"dash":0.0, "lantern_wheel":0.0, "tidal_spin":0.0}
var hit
var wheel_spawned = false
var attacks_started: Array = []
var jump_count = 0
var run_rig: Node2D
var run_weight = 0.0
var landing = 0.0
var jump_spring = 0.0
var held_weapon: Node2D
var combat_vfx: Node2D
const VFX = preload("res://scripts/vfx_art.gd")

func _ready() -> void:
	group = "hero"
	build_actor(Vector2(38,128),Vector2(0,-64),2,8)
	held_weapon = preload("res://scripts/held_weapon.gd").new()
	sprite.add_child(held_weapon)
	held_weapon.setup(sprite)
	run_rig = preload("res://scripts/run_rig.gd").new()
	run_rig.visible = false
	run_rig.footstep.connect(_on_footstep)
	visual.add_child(run_rig)
	hp = Session.stats().hp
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
	jump_buffer = DB.combat.player.jump_buffer_seconds if Input.is_action_just_pressed("jump") else maxf(0,jump_buffer-delta)
	if is_on_floor():
		air_used = false
		jump_count = 0
	elif coyote<=0 and jump_count==0:
		jump_count = 1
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
	for skill in ["dash", "lantern_wheel", "tidal_spin"]:
		if Input.is_action_just_pressed(skill):
			try_skill(skill)
	if state != "idle":
		action_time += delta
		update_action()
	var direction = Input.get_axis("move_left", "move_right")
	var current = arena.environment_current(self) if arena.has_method("environment_current") else Vector2.ZERO
	if jump_buffer>0 and hurt_lock<=0 and (state=="idle" or state=="air"):
		if coyote>0 and jump_count==0:
			perform_jump(false)
		elif not is_on_floor() and jump_count<int(DB.combat.player.max_jumps):
			perform_jump(true)
	if state == "idle" and hurt_lock <= 0:
		var walk_scale := 1.0
		if is_on_floor() and velocity.y>=0 and arena.has_method("ground_walk_scale"):
			walk_scale = arena.ground_walk_scale(global_position)
		var target_speed = direction * DB.combat.player.move_speed * walk_scale + current.x
		velocity.x = move_toward(velocity.x,target_speed,delta*(DB.combat.player.acceleration if direction!=0 else DB.combat.player.deceleration))
		if direction != 0:
			facing = int(sign(direction))
		if not is_on_floor() or velocity.y<0:
			pose("jump")
		elif direction != 0:
			pose("run_1")
		else:
			pose("idle")
	elif hurt_lock > 0:
		pose("hurt")
		velocity.x = move_toward(velocity.x,0,delta*1000)
	elif state == "dash" and action_time < action.move_duration and action_time >= action.active[0]:
		velocity.x = facing * action.move_speed
	else:
		velocity.x = current.x
	velocity.y = minf(velocity.y + DB.combat.player.gravity * delta,DB.combat.player.max_fall_speed)
	var was_grounded = is_on_floor()
	var previous_x = position.x
	move_and_slide()
	if not was_grounded and is_on_floor():
		jump_count = 0
		landing = 0.14
		GameAudio.play_sfx(&"land")
	update_locomotion(delta,absf(position.x-previous_x))
	if invulnerable > 0:
		var blink = 0.55 + 0.45 * absf(sin(clock * 24))
		sprite.modulate.a *= blink
		run_rig.modulate.a *= blink

func perform_jump(second: bool) -> void:
	GameAudio.play_sfx(&"jump")
	if state=="air":
		clear_action()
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
	var running = is_on_floor() and distance>0.05 and state=="idle" and hurt_lock<=0
	var can_blend = state=="idle" and hurt_lock<=0 and is_on_floor()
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
	if state=="idle":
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
	if kind == "attack":
		GameAudio.play_sfx(StringName("swing_%d" % (combo + 1)))
	elif kind in ["dash", "lantern_wheel", "tidal_spin"]:
		GameAudio.play_sfx(StringName(kind))
	if config.has("hitbox_size"):
		hit = Hit.new(Vector2(config.hitbox_size[0],config.hitbox_size[1]),16)
	else:
		hit = null

func try_skill(skill: String) -> bool:
	if not skill in Session.profile.learned_skills:
		arena.message("打开技能面板免费学习：回灯轮需三级，回潮旋舞需四级。")
		return false
	if state != "idle" or hurt_lock > 0 or (not is_on_floor() and skill!="tidal_spin") or cooldowns[skill] > 0:
		return false
	cooldowns[skill] = Session.skill_cooldown(skill)
	var skill_config = DB.combat.skills[skill].duplicate(true)
	if skill_config.has("damage_multiplier"):
		skill_config.damage_multiplier = float(skill_config.damage_multiplier)*Session.skill_damage_multiplier(skill)
	start_action(skill,skill_config)
	return true

func update_action() -> void:
	if state == "lantern_wheel":
		pose("cast")
		if not wheel_spawned and action_time >= 0.12:
			wheel_spawned = true
			arena.spawn_wheel(self)
			VFX.emit(arena,position+Vector2(50*facing,-85),"cast",facing)
		if action_time >= action.cast_lock:
			clear_action()
		return
	var active = action.active
	pose("attack_windup" if action_time < active[0] else ("attack_3" if state == "attack" and combo == 2 else "attack_1"))
	if state=="tidal_spin":
		pose("attack_3")
		held_weapon.spin(clampf(action_time/action.duration,0,1))
	elif action_time>=active[0]:
		var swing = clampf((action_time-active[0])/(active[1]-active[0]),0,1)
		held_weapon.arc_swing(lerpf(-0.6,0.6,swing)*(-1 if state=="attack" and combo==1 else 1))
	visual.rotation = sin(action_time / action.duration * PI) * (-0.09 if combo==1 else 0.07) * facing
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

func deal_hit(target, multiplier: float, skill: bool, mark: bool, attack) -> void:
	var amount = maxi(1,roundi(Session.stats().attack * multiplier))
	var burst = skill and target.mark_time > 0 and not attack.detonated.has(target.get_instance_id())
	if burst:
		target.mark_time = 0
		attack.detonated[target.get_instance_id()] = true
		amount += roundi(Session.stats().attack * DB.combat.lamp_mark.detonation_damage_multiplier)
		target.bursts += 1
	var knock = float(action.get("normal_enemy_knockback",0)) if not skill else 70.0
	var before_hp: int = target.hp
	target.take_damage(amount,facing,knock,burst)
	var landed = target.hp<before_hp
	if landed:
		if state == "attack" and not skill:
			GameAudio.play_sfx(StringName("hit_%d" % (combo + 1)))
		var point = Vector2(clampf(global_position.x,target.global_position.x-32,target.global_position.x+32),target.global_position.y+(-20 if target.group=="moth" else -75))
		if burst: point.x = target.global_position.x
		VFX.emit(arena,point,"burst" if burst else "impact",facing,1.25 if mark else 0.8)
	if landed and mark and not target.dead and "lamp_mark" in Session.profile.learned_skills:
		target.mark_time = DB.combat.lamp_mark.duration
		var sigil = target.get_node_or_null("LampMarkVFX")
		if not is_instance_valid(sigil):
			sigil = VFX.emit(target,Vector2(0,-145),"sigil")
			sigil.name = "LampMarkVFX"
			sigil.subject = target
		sigil.age = 0
	if burst or mark:
		arena.shake = 3.0

func clear_action() -> void:
	state = "idle"
	action = {}
	hit = null
	queued = false
	buffer_time = 0
	visual.rotation = 0
	if is_instance_valid(held_weapon): held_weapon.refresh_pose()
	if is_instance_valid(combat_vfx): combat_vfx.update_view(0)
	queue_redraw()

func fall_into_abyss() -> void:
	if dead: return
	hp = 0
	dead = true
	clear_action()
	velocity = Vector2.ZERO
	arena.player_died.call_deferred()

func take_damage(amount: int, direction: int = 1, _knock: float = 0, _burst: bool = false) -> bool:
	if dead or invulnerable > 0:
		return false
	if "--test-drive" in OS.get_cmdline_user_args():
		print("HIT player amount=",amount," y=",position.y," state=",state)
	clear_action()
	run_weight = 0
	run_rig.visible = false
	sprite.modulate.a = 1
	jump_spring = 0
	landing = 0
	hp = maxi(0,hp-amount)
	flash = 0.1
	invulnerable = DB.combat.player.hurt_invulnerability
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
