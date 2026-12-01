extends "res://scripts/actor.gd"

const Hit = preload("res://scripts/hit.gd")
const BambooEnemyVFX = preload("res://scripts/bamboo_enemy_vfx.gd")
const BambooGuardianVFX = preload("res://scripts/bamboo_guardian_vfx.gd")
const BossWisp = preload("res://scripts/boss_wisp.gd")
const SoulDrain = preload("res://scripts/soul_drain.gd")
const BossSigilVfx = preload("res://scripts/boss_sigil_vfx.gd")
const BossMortar = preload("res://scripts/boss_mortar.gd")
const BossSpike = preload("res://scripts/boss_spike.gd")
const DECK_EDGE_INSET := 10.0
const WISP_THRESHOLD_RATIO := 0.20
const WISP_MISSING_HEAL_RATIO := 0.20
const WISP_TIMEOUT := 10.0
const WISP_CAST_DURATION := 2.6
const WISP_OFFSETS := [Vector2(-220, -48), Vector2(-145, -84), Vector2(145, -84), Vector2(220, -48)]
var config: Dictionary
@export var enemy_type = "wood_puppet"
var puppet_attack_fx: Node2D
static var puppet_walk_frames: Array[AtlasTexture] = []
var puppet_walk_config: Dictionary
var puppet_walk_distance := 0.0
var puppet_walk_facing := 0
var max_hp = 44
var mark_time = 0.0
var bursts = 0
var phase = "wait"
var phase_time = 0.8
var move_name = "sweep"
var attack
var stagger = 0.0
var charge_start = 0.0
var home_y = 500.0
var moves_seen: Dictionary = {}
var dying := false
var death_time := 0.0
var death_previous_hp := 0.0
var death_display_hp := 0.0
var death_bar_alpha := 1.0
var display_hp: float = 0.0
var bar_hit_age := 1.0
var bar_trail_start := 0.0
var guard_deck := Rect2()
var jump_cooldown := 0.0
var wisp_waves: Array[Dictionary] = []
var wisp_thresholds_triggered := 0
var pending_wisp_casts := 0
var wisp_cast_effect: BossSigilVfx
var slam_cooldown := 0.0
var mortar_cooldown := 0.0
var mortar_aimed := false
var slam_wave_spawned := false
var last_boss_move := ""

func _ready() -> void:
	config = DB.enemies[enemy_type]
	group = config.art_group
	max_hp = int(config.hp) if hp <= 1 else hp
	hp = max_hp
	display_hp = hp
	if group == "moth":
		build_actor(Vector2(48,48),Vector2.ZERO,4,16)
		home_y = position.y
		phase_time = 1
	else:
		build_actor(Vector2(config.body_size[0],config.body_size[1]),Vector2(config.body_center[0],config.body_center[1]),4,16)
		if group == "boss":
			phase_time = config.entry_wait
	if enemy_type == "wood_puppet":
		prepare_puppet_walk()
		puppet_attack_fx = Node2D.new()
		puppet_attack_fx.name = "PuppetAttackFX"
		puppet_attack_fx.z_index = 3
		puppet_attack_fx.draw.connect(draw_puppet_attack_fx)
		add_child(puppet_attack_fx)
	elif enemy_type == "bamboo_guardian":
		var guardian_attack_fx := BambooGuardianVFX.new()
		guardian_attack_fx.name = "GuardianAttackFX"
		add_child(guardian_attack_fx)

func _physics_process(delta: float) -> void:
	# 死亡表演期间仍需刷新血条，直到扣到 0 并淡出。
	if dying:
		update_death(delta)
		return
	if dead or not is_instance_valid(arena.player) or arena.player.dead:
		return
	if group == "boss":
		update_wisp_waves(delta)
		slam_cooldown = maxf(0.0, slam_cooldown - delta)
		mortar_cooldown = maxf(0.0, mortar_cooldown - delta)
	animate(delta)
	mark_time = maxf(0, mark_time-delta)
	stagger = maxf(0,stagger-delta)
	jump_cooldown = maxf(0.0, jump_cooldown-delta)
	if is_instance_valid(arena.combat_hud_fx):
		bar_hit_age += delta
		display_hp = lerpf(bar_trail_start, float(hp), smoothstep(0.42, 0.85, bar_hit_age))
	else:
		display_hp = move_toward(display_hp,float(hp),delta*maxf(40.0,float(max_hp)*3.0))
	phase_time -= delta
	if group == "moth":
		moth_ai(delta)
	else:
		ground_ai(delta)
		animate_melee(delta)
	var before_x := position.x
	move_and_slide()
	if position.x < arena.bounds.x+26:
		position.x = arena.bounds.x+26
	if position.x > arena.bounds.y-26:
		position.x = arena.bounds.y-26
	if enemy_type == "wood_puppet":
		update_puppet_walk(absf(position.x - before_x))
	queue_redraw()

func ground_ai(delta: float) -> void:
	velocity.y = minf(velocity.y+1800*delta,1100)
	velocity.x = move_toward(velocity.x,0,delta*800)
	if group == "boss" and phase == "wisp_cast":
		velocity = Vector2.ZERO
		var cast_elapsed: float = WISP_CAST_DURATION - phase_time
		pose("wisp_windup" if cast_elapsed < WISP_CAST_DURATION * 0.62 else "wisp_summon")
		if phase_time <= 0.0:
			finish_wisp_cast()
		return
	if stagger > 0:
		return
	var dx = arena.player.position.x-position.x
	var on_deck := on_guard_deck()
	var dy: float = arena.player.position.y-position.y
	if group == "melee" and jump_cooldown <= 0.0 and (absf(dx) > 42.0 or absf(dy) > 45.0):
		var player_grounded: bool = arena.player.is_on_floor()
		var needs_jump: bool = player_grounded and ((on_deck and dy > 48.0) or (is_on_floor() and dy < -70.0 and absf(dx) > 50.0))
		if needs_jump:
			facing = 1 if dx >= 0.0 else -1
			velocity.y = -560.0
			velocity.x = facing * minf(float(config.move_speed) * 1.35, 260.0)
			jump_cooldown = 0.85
			# Ground enemies share walk and attack frames. Keep the jump motion
			# physical without requesting a missing enemy sprite frame.
			pose("walk_a")
			return
	if phase == "wait":
		if enemy_type != "wood_puppet":
			pose("idle")
		if phase_time <= 0:
			facing = 1 if dx>=0 else -1
			if group=="boss":
				move_name = choose_boss_move(absf(dx))
				begin_windup(config[move_name])
			elif absf(dx) <= config.attack_distance and (not on_deck or absf(arena.player.position.y-position.y)<110.0):
				begin_windup(config)
			else:
				var speed := float(config.move_speed)
				if on_deck:
					var limit := guard_deck.end.x-DECK_EDGE_INSET if facing>0 else guard_deck.position.x+DECK_EDGE_INSET
					speed = minf(speed,maxf(0.0,(limit-position.x)*facing/delta))
				velocity.x = facing*speed
				if speed > 0 and enemy_type != "wood_puppet":
					pose("walk_a" if int(clock*7)%2==0 else "walk_b")
	elif phase == "windup":
		if group == "boss":
			if move_name == "mortar":
				var windup_dur := maxf(0.01, float(config.mortar.windup))
				var u := 1.0 - clampf(phase_time / windup_dur, 0.0, 1.0)
				pose("cannon_windup" if u < 0.42 else "cannon_aim")
				if u >= 0.42 and not mortar_aimed:
					mortar_aimed = true
					spawn_mortar_barrage(maxf(0.05, phase_time))
			elif move_name == "slam":
				pose("slam_windup")
			else:
				pose(move_name + "_windup")
		else:
			pose("idle" if group == "melee" else "attack")
		if phase_time <= 0:
			phase = "active"
			if group == "boss" and move_name in ["sweep", "charge"]:
				GameAudio.play_sfx(&"boss_cast")
			if group == "boss" and move_name == "charge":
				GameAudio.play_sfx(&"boss_charge")
			var a = config[move_name] if group=="boss" else config
			phase_time = a.active
			charge_start = position.x
			if group == "boss" and move_name == "mortar":
				attack = null
			else:
				attack = Hit.new(Vector2(a.hitbox_size[0],a.hitbox_size[1]),8)
	elif phase == "active":
		var a = config[move_name] if group=="boss" else config
		if group == "boss":
			if move_name == "mortar":
				var active_dur := maxf(0.01, float(a.active))
				var u := 1.0 - clampf(phase_time / active_dur, 0.0, 1.0)
				pose("cannon_fire" if u < 0.45 else "cannon_recoil")
			elif move_name == "slam":
				pose("slam_impact")
				if not slam_wave_spawned:
					slam_wave_spawned = true
					spawn_bamboo_spike_wave(a)
			else:
				pose(move_name)
		else:
			pose("attack")
		if group=="boss" and move_name=="charge":
			velocity.x = a.speed*facing
			if absf(position.x-charge_start)>=a.max_distance or is_on_wall():
				phase_time = 0
		if attack != null:
			var center = global_position+Vector2(a.hitbox_offset[0]*facing,a.hitbox_offset[1])
			for target in attack.targets(self,center):
				if target.take_damage(int(a.damage),facing):
					GameAudio.play_sfx(&"boss_hit" if group == "boss" else &"mob_hit")
		if phase_time <= 0:
			phase = "recover"
			phase_time = a.recovery
			attack = null
			velocity.x = 0
	elif phase == "recover":
		if group == "boss" and move_name == "slam":
			var rec_elapsed := maxf(0.0, float(config.slam.recovery) - phase_time)
			pose("slam_impact" if rec_elapsed < 0.24 else "idle")
		elif group == "boss" and move_name == "mortar":
			var rec_elapsed := maxf(0.0, float(config.mortar.recovery) - phase_time)
			pose("cannon_recoil" if rec_elapsed < 0.16 else "idle")
		else:
			pose("idle")
		if phase_time <= 0:
			phase = "wait"
			phase_time = config.get("decision_wait",0.12)

func on_guard_deck() -> bool:
	return guard_deck.has_area() and is_on_floor() and absf(position.y-guard_deck.position.y)<2.0

func prepare_puppet_walk() -> void:
	puppet_walk_config = DB.art.actors.melee.walk_cycle
	puppet_walk_distance = float(puppet_walk_config.frame_distances_px[int(puppet_walk_config.start_frame)])
	if not puppet_walk_frames.is_empty():
		return
	var atlas: Texture2D = DB.texture(puppet_walk_config.path)
	var columns := int(puppet_walk_config.columns)
	var cell := Vector2(puppet_walk_config.cell_px[0], puppet_walk_config.cell_px[1])
	for index in puppet_walk_config.frame_distances_px.size():
		var frame := AtlasTexture.new()
		frame.atlas = atlas
		@warning_ignore("integer_division")
		frame.region = Rect2(Vector2(index % columns, index / columns) * cell, cell)
		frame.filter_clip = true
		puppet_walk_frames.append(frame)


func update_puppet_walk(moved: float) -> void:
	var steps: Array = puppet_walk_config.frame_distances_px
	var entry := float(steps[int(puppet_walk_config.start_frame)])
	if phase != "wait" or stagger > 0.0:
		puppet_walk_distance = entry
		return
	if not is_on_floor():
		pose("walk_a" if velocity.y < 0.0 else "walk_b")
		return
	if moved < 0.04:
		puppet_walk_distance = entry
		pose("idle")
		return
	# Advance on real ground travel rather than the chase timer, which also runs
	# while a wall or platform edge has stopped the puppet.
	if puppet_walk_facing != facing:
		puppet_walk_facing = facing
		puppet_walk_distance = entry
	puppet_walk_distance = fposmod(puppet_walk_distance + moved, float(puppet_walk_config.distance_px))
	var index := 0
	for next in range(1, steps.size()):
		if puppet_walk_distance < float(steps[next]):
			break
		index = next
	var pose_id := "walk_cycle_%02d" % index
	if current_pose != pose_id:
		current_pose = pose_id
		sprite.texture = puppet_walk_frames[index]
	visual.position = Vector2.ZERO
	visual.rotation = 0.0
	visual.scale = Vector2(art_scale * facing, art_scale)


## 待机和挥棍仍沿用原表演，地面行走的起伏已画在图集里。
func animate_melee(delta: float) -> void:
	if group != "melee":
		return
	if is_instance_valid(puppet_attack_fx):
		puppet_attack_fx.queue_redraw()
	var sx := 1.0
	var sy := 1.0
	var rot := 0.0
	var offset := Vector2.ZERO
	if phase == "wait":
		if absf(velocity.x) > 1.0 and enemy_type != "wood_puppet":
			var step := sin(clock*8.0)
			offset.y = -absf(step)*2.4
			rot = 0.035*facing
			sy = 1.0+step*0.012
			sx = 1.0-step*0.008
		elif absf(velocity.x) <= 1.0:
			offset.y = sin(clock*2.6)*0.8
	elif phase == "windup":
		var u := 1.0-clampf(phase_time/maxf(float(config.windup),0.001),0.0,1.0)
		rot = -0.11*facing*u
		offset.x = -7.0*facing*u
		sy = 1.0-0.05*u
		sx = 1.0+0.03*u
	elif phase == "active":
		rot = 0.20*facing
		offset.x = 11.0*facing
		sy = 1.04
		sx = 0.97
	elif phase == "recover":
		var u := clampf(phase_time/maxf(float(config.recovery),0.001),0.0,1.0)
		rot = 0.20*facing*u
		offset.x = 11.0*facing*u
	visual.position = offset
	visual.rotation = rot
	visual.scale = Vector2(art_scale*facing*sx,art_scale*sy)
	if flash>0 and group != "boss":
		visual.scale *= Vector2(1.035,0.97)

func begin_windup(a: Dictionary) -> void:
	phase = "windup"
	phase_time = a.windup
	mortar_aimed = false
	slam_wave_spawned = false
	if group == "boss":
		last_boss_move = move_name
	moves_seen[move_name] = int(moves_seen.get(move_name,0))+1

func choose_boss_move(distance: float) -> String:
	var n_sweep := int(moves_seen.get("sweep", 0))
	var n_charge := int(moves_seen.get("charge", 0))
	var n_slam := int(moves_seen.get("slam", 0))
	var n_mortar := int(moves_seen.get("mortar", 0))
	if distance <= float(config.sweep_choice_distance):
		if n_sweep == 0 or last_boss_move in ["slam", "mortar"]:
			return "sweep"
		if mortar_cooldown <= 0.0 and config.has("mortar") and n_charge >= 1 and n_slam >= 1 and n_mortar < n_slam:
			mortar_cooldown = float(config.mortar.get("cooldown", 7.5))
			return "mortar"
		if slam_cooldown <= 0.0 and config.has("slam"):
			slam_cooldown = float(config.slam.get("cooldown", 7.0))
			return "slam"
		if mortar_cooldown <= 0.0 and config.has("mortar") and n_charge >= 1 and n_slam >= 1:
			mortar_cooldown = float(config.mortar.get("cooldown", 7.5))
			return "mortar"
		return "sweep"
	if n_charge == 0 or last_boss_move == "mortar":
		return "charge"
	if mortar_cooldown <= 0.0 and config.has("mortar"):
		mortar_cooldown = float(config.mortar.get("cooldown", 7.5))
		return "mortar"
	return "charge"

func floor_point_at(x: float) -> Vector2:
	var min_x := float(arena.bounds.x) + 48.0
	var max_x := float(arena.bounds.y) - 48.0
	var clamped_x := clampf(x, min_x, max_x)
	var fallback_y := float(DB.level.get("floor_y", global_position.y))
	var top := Vector2(clamped_x, global_position.y - 160.0)
	var bottom := Vector2(clamped_x, fallback_y + 120.0)
	var ray := PhysicsRayQueryParameters2D.create(top, bottom, 1)
	var hit_floor := get_world_2d().direct_space_state.intersect_ray(ray)
	return hit_floor.get("position", Vector2(clamped_x, fallback_y))

func spawn_mortar_barrage(fire_delay: float) -> void:
	if not is_instance_valid(arena) or not is_instance_valid(arena.player):
		return
	var m_cfg: Dictionary = config.mortar
	var start := global_position + Vector2(92.0 * facing, -125.0)
	var lead_x: float = arena.player.global_position.x + arena.player.velocity.x * 0.20
	if absf(lead_x - global_position.x) < 120.0:
		lead_x = global_position.x + float(facing) * 145.0
	var min_x: float = float(arena.bounds.x) + 70.0
	var max_x: float = float(arena.bounds.y) - 70.0
	var arena_mid: float = (min_x + max_x) * 0.5
	var open_dir := 1.0 if lead_x <= arena_mid else -1.0
	var p0 := clampf(lead_x, min_x, max_x)
	var targets: Array[float] = [p0]
	var second := p0 + open_dir * 185.0
	if second < min_x or second > max_x:
		second = p0 - open_dir * 185.0
	targets.append(clampf(second, min_x, max_x))
	if hp <= int(float(max_hp) * 0.5):
		var third := p0 - open_dir * 185.0
		if third < min_x or third > max_x:
			third = p0 + open_dir * 370.0
		targets.append(clampf(third, min_x, max_x))
	for i in targets.size():
		var shot := BossMortar.new()
		shot.arena = arena
		shot.owner_actor = self
		shot.start_pos = start
		shot.target_pos = floor_point_at(targets[i])
		shot.delay = fire_delay + float(i) * 0.24
		shot.flight_time = float(m_cfg.get("flight_time", 1.15))
		shot.gravity_val = float(m_cfg.get("gravity", 1200.0))
		shot.damage = int(m_cfg.get("damage", 20))
		shot.hitbox_size = Vector2(m_cfg.hitbox_size[0], m_cfg.hitbox_size[1])
		arena.shots.add_child(shot)

func wisp_threshold_ratios() -> Array[float]:
	if group != "boss":
		return []
	var ratios: Array[float] = []
	for idx in 4:
		ratios.append(clampf(1.0 - float(idx + 1) * WISP_THRESHOLD_RATIO, 0.0, 1.0))
	return ratios

func spawn_bamboo_spike_wave(a: Dictionary) -> void:
	if not is_instance_valid(arena):
		return
	GameAudio.play_sfx(&"boss_slam_spikes")
	var distances: Array = a.get("spike_distances", [135, 250, 365])
	var step_delay := float(a.get("spike_step_delay", 0.13))
	var spike_dmg := int(a.get("spike_damage", 16))
	for i in distances.size():
		var spike := BossSpike.new()
		spike.arena = arena
		spike.owner_actor = self
		spike.facing = facing
		spike.damage = spike_dmg
		spike.delay = float(i) * step_delay
		spike.target_pos = floor_point_at(global_position.x + float(facing) * float(distances[i]))
		arena.shots.add_child(spike)
	if hp <= int(float(max_hp) * 0.5):
		var back_spike := BossSpike.new()
		back_spike.arena = arena
		back_spike.owner_actor = self
		back_spike.facing = -facing
		back_spike.damage = spike_dmg
		back_spike.delay = 0.08
		back_spike.target_pos = floor_point_at(global_position.x - float(facing) * 145.0)
		arena.shots.add_child(back_spike)

func check_wisp_thresholds() -> void:
	if group != "boss" or hp <= 0:
		return
	var threshold: float = float(max_hp) * WISP_THRESHOLD_RATIO
	var crossed := 0
	while wisp_thresholds_triggered < 4 and hp <= max_hp - threshold * (wisp_thresholds_triggered + 1):
		wisp_thresholds_triggered += 1
		crossed += 1
	if crossed > 0 and phase != "wisp_cast" and wisp_waves.is_empty():
		pending_wisp_casts = 1
		start_wisp_cast()

func start_wisp_cast() -> void:
	if group != "boss" or dead or pending_wisp_casts <= 0:
		return
	pending_wisp_casts = 0
	phase = "wisp_cast"
	phase_time = WISP_CAST_DURATION
	velocity = Vector2.ZERO
	attack = null
	if is_instance_valid(arena) and is_instance_valid(arena.player):
		facing = 1 if arena.player.position.x >= position.x else -1
	pose("wisp_windup")
	spawn_wisp_cast_effect()
	arena.message("竹甲守卫绘下厄印 · 魂火将至")
	GameAudio.play_sfx(&"boss_wisp_cast")
	queue_redraw()

func finish_wisp_cast() -> void:
	if phase != "wisp_cast":
		return
	if is_instance_valid(wisp_cast_effect):
		wisp_cast_effect.dismiss()
	wisp_cast_effect = null
	pending_wisp_casts = 0
	summon_wisp_wave()
	phase = "recover"
	phase_time = float(config.get("decision_wait", 0.55))
	pose("wisp_summon")

func spawn_wisp_cast_effect() -> void:
	wisp_cast_effect = BossSigilVfx.new()
	wisp_cast_effect.position = Vector2(0, -10)
	add_child(wisp_cast_effect)

func summon_wisp_wave() -> void:
	var wave: Dictionary = {"wisps": [], "time_left": WISP_TIMEOUT, "state": "waiting", "effects": []}
	for index in WISP_OFFSETS.size():
		var wisp := BossWisp.new()
		wisp.boss = self
		wisp.arena = arena
		wisp.seed = float(index) * 0.47 + float(wisp_thresholds_triggered) * 0.83
		wisp.origin = global_position + WISP_OFFSETS[index]
		arena.actors.add_child(wisp)
		wave["wisps"].append(wisp)
	wisp_waves.append(wave)
	arena.message("竹甲守卫召出四盏魂火 · 10 秒内击破")

func update_wisp_waves(delta: float) -> void:
	for wave_index in range(wisp_waves.size() - 1, -1, -1):
		var wave: Dictionary = wisp_waves[wave_index]
		var survivors: Array = []
		for wisp in wave["wisps"]:
			if is_instance_valid(wisp) and not wisp.dead and not wisp.draining:
				survivors.append(wisp)
		wave["wisps"] = survivors
		if wave["state"] == "waiting":
			if survivors.is_empty():
				wisp_waves.remove_at(wave_index)
				continue
			wave["time_left"] = float(wave["time_left"]) - delta
			if wave["time_left"] <= 0.0:
				begin_wisp_drain(wave)
			wisp_waves[wave_index] = wave
		elif wave["state"] in ["draining", "resolved"] and wave["effects"].is_empty():
			wisp_waves.remove_at(wave_index)

func on_boss_wisp_killed(wisp) -> void:
	for wave in wisp_waves:
		var survivors: Array = wave["wisps"]
		survivors.erase(wisp)
		wave["wisps"] = survivors

func begin_wisp_drain(wave: Dictionary) -> void:
	var sides := {-1: [], 1: []}
	for wisp in wave["wisps"]:
		if not is_instance_valid(wisp) or wisp.dead or wisp.draining:
			continue
		var drain_side := -1 if wisp.global_position.x < global_position.x else 1
		sides[drain_side].append(wisp.global_position)
		wisp.begin_drain()
	wave["state"] = "draining"
	wave["wisps"] = []
	var effects: Array = []
	for drain_side in [-1, 1]:
		var positions: Array[Vector2] = []
		for point in sides[drain_side]:
			positions.append(point)
		if positions.is_empty():
			continue
		var effect: SoulDrain = SoulDrain.new()
		effect.setup(global_position, positions, drain_side)
		effect.follow_target = self
		effect.soul_landed.connect(_on_wisp_soul_landed)
		effect.finished.connect(_on_wisp_drain_finished)
		arena.add_child(effect)
		effects.append(effect)
	wave["effects"] = effects
	if effects.is_empty():
		wave["state"] = "resolved"

func _on_wisp_soul_landed() -> void:
	if dead:
		return
	var missing := maxi(0, int(max_hp) - int(hp))
	if missing <= 0:
		return
	var heal_amount := maxi(1, roundi(float(missing) * WISP_MISSING_HEAL_RATIO))
	hp = mini(max_hp, hp + heal_amount)
	display_hp = maxf(display_hp, float(hp))
	bar_hit_age = 1.0
	arena.popup(global_position + Vector2(0, -210), "+" + str(heal_amount), Color("72deb0"))
	queue_redraw()

func _on_wisp_drain_finished(effect) -> void:
	for wave in wisp_waves:
		var effects: Array = wave["effects"]
		effects.erase(effect)
		wave["effects"] = effects

func clear_wisp_waves() -> void:
	pending_wisp_casts = 0
	if is_instance_valid(wisp_cast_effect):
		wisp_cast_effect.queue_free()
	wisp_cast_effect = null
	for wave in wisp_waves:
		for wisp in wave["wisps"]:
			if is_instance_valid(wisp):
				wisp.queue_free()
		for effect in wave["effects"]:
			if is_instance_valid(effect):
				effect.queue_free()
	wisp_waves.clear()

func moth_ai(delta: float) -> void:
	var dx = arena.player.position.x-position.x
	facing = 1 if dx>=0 else -1
	velocity.x = 0
	velocity.y = (home_y+sin(clock*2.5)*config.hover_amplitude-position.y)*5
	if phase == "wait":
		pose("fly_up" if int(clock*6)%2==0 else "fly_down")
		if absf(dx) > config.desired_horizontal_distance+20:
			velocity.x = facing*config.move_speed
		elif absf(dx) < 155:
			velocity.x = -facing*config.move_speed*0.45
		if phase_time<=0 and arena.projectile_count(self)<config.projectile_limit:
			phase = "windup"
			phase_time = config.windup
	else:
		pose("cast")
		if phase_time<=0:
			arena.spawn_projectile(self)
			phase = "wait"
			phase_time = config.attack_interval-config.windup
	if flash>0:
		pose("hurt")

func update_death(delta: float) -> void:
	death_time += delta
	death_display_hp = lerpf(death_previous_hp,0.0,clampf(death_time/0.16,0.0,1.0))
	if death_time>0.16:
		death_bar_alpha = clampf(1.0-(death_time-0.16)/0.22,0.0,1.0)
	queue_redraw()

## 致命一击后不要立刻删节点：先把血条从最后一击前的血量扣到 0，
## 再让血条淡出，同时身体向受击方向倒地并淡出。
func start_death(previous_hp: int, direction: int, knock: float) -> void:
	clear_wisp_waves()
	if is_instance_valid(puppet_attack_fx):
		puppet_attack_fx.hide()
	if group == "boss" and is_instance_valid(arena):
		arena.clear_shots()
	dead = true
	dying = true
	death_time = 0.0
	death_previous_hp = maxf(float(previous_hp),1.0)
	death_display_hp = float(previous_hp)
	death_bar_alpha = 1.0
	hurtbox.set_deferred("collision_layer",0)
	attack = null
	phase = "dead"
	velocity.x = float(direction)*minf(knock*0.55,120.0)
	var fall_direction := float(direction) if direction!=0 else float(facing)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(visual,"rotation",fall_direction*0.58,0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual,"position:y",24.0,0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(visual,"modulate:a",0.0,0.34).set_delay(0.16)
	tween.chain().tween_callback(queue_free)
	queue_redraw()

func take_damage(amount: int, direction: int=1, knock: float=0, burst: bool=false) -> void:
	if dead or (group == "boss" and phase == "wisp_cast"):
		return
	var previous_hp: int = int(hp)
	hp = maxi(0,hp-amount)
	if hp < previous_hp and is_instance_valid(arena.combat_hud_fx):
		bar_trail_start = maxf(display_hp, float(previous_hp))
		display_hp = bar_trail_start
		bar_hit_age = 0.0
	flash = 0.09
	check_wisp_thresholds()
	if not is_instance_valid(arena.combat_hud_fx):
		arena.popup(global_position+Vector2(0,-105 if group!="moth" else -38),str(amount)+( " · 灯印" if burst else ""),Color("f6a04d") if burst else Color("f5e9c7"))
	if group!="boss":
		velocity.x = direction*knock
		stagger = 0.12
		# 台边的重击可以把傀儡推出落脚面，落地后继续正常追击。
		if hp>0 and knock>=55.0 and direction!=0 and on_guard_deck():
			var edge := guard_deck.end.x if direction>0 else guard_deck.position.x
			if absf(position.x-edge)<=32.0:
				velocity.x = direction*420.0
				stagger = 0.20
	if hp<=0:
		start_death(previous_hp,direction,knock)
		arena.enemy_defeated(self)

func _draw() -> void:
	var segmented := true
	if dying:
		if segmented:
			draw_segmented_bar(death_display_hp, death_display_hp, death_bar_alpha)
		else:
			draw_death_bar()
		return
	if dead:
		return
	var y = -250 if group=="boss" else (-130 if group=="melee" else -55)
	var width = 120 if group=="boss" else 52
	if segmented:
		draw_segmented_bar(float(hp), display_hp)
	else:
		draw_style_box(bar_style(Color(0.05,0.16,0.13,0.8)),Rect2(-width/2,y,width,5))
		draw_rect(Rect2(-width/2,y,width*float(display_hp)/max_hp,5),Color("e5b970"))
		draw_rect(Rect2(-width/2,y,width*float(hp)/max_hp,5),Color("d96a55"))


func draw_puppet_attack_fx() -> void:
	if dead or dying:
		return
	var offset := Vector2(config.hitbox_offset[0], config.hitbox_offset[1])
	if phase == "windup" and phase_time <= 0.12:
		BambooEnemyVFX.draw_puppet_windup(puppet_attack_fx, facing, offset, 1.0 - phase_time / 0.12)
	elif phase == "active":
		var size := Vector2(config.hitbox_size[0], config.hitbox_size[1])
		var progress := clampf(1.0 - phase_time / float(config.active), 0.0, 1.0)
		BambooEnemyVFX.draw_puppet_sweep(puppet_attack_fx, facing, offset, size, progress)
	elif phase == "recover":
		var age := float(config.recovery) - float(phase_time)
		if age < 0.08:
			BambooEnemyVFX.draw_puppet_chips(puppet_attack_fx, facing, offset, 1.0 + age / 0.08, 1.0 - age / 0.08)

func draw_segmented_bar(value: float, trail_value: float, opacity := 1.0) -> void:
	if opacity <= 0.0:
		return
	var bar_size := Vector2(120, 10) if group == "boss" else Vector2(76, 7)
	var height := -252.0 if group == "boss" else (-64.0 if group == "moth" else -139.0)
	var rect := Rect2(Vector2(-bar_size.x * 0.5, height), bar_size)
	var inner := rect.grow(-1.0)
	var filled := roundf(inner.size.x * clampf(value / max_hp, 0.0, 1.0))
	var trailing := roundf(inner.size.x * clampf(trail_value / max_hp, 0.0, 1.0))
	draw_rect(rect, Color(Color("544161"), opacity))
	draw_rect(inner, Color(Color("151221"), opacity))
	if trailing > filled:
		var lost_color := Color("fff4ed") if bar_hit_age < 0.07 else Color("ffc8ab")
		draw_rect(Rect2(inner.position + Vector2(filled, 0), Vector2(trailing - filled, inner.size.y)), Color(lost_color, opacity))
	if filled > 0:
		draw_rect(Rect2(inner.position, Vector2(filled, inner.size.y)), Color(Color("e04351"), opacity))
		draw_rect(Rect2(inner.position, Vector2(filled, 1)), Color(Color("ffadb4"), opacity))
		draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 1), Vector2(filled, 1)), Color(Color("b52a38"), opacity))
	for cell in range(1, 10):
		var divider := roundf(inner.size.x * cell / 10.0)
		draw_rect(Rect2(inner.position + Vector2(divider, 0), Vector2(1, inner.size.y)), Color(Color("170d19"), opacity))

func draw_death_bar() -> void:
	if death_bar_alpha<=0.0:
		return
	var y = (-250 if group=="boss" else (-130 if group=="melee" else -55)) + visual.position.y
	var width = 120 if group=="boss" else 52
	var back := Color(0.05,0.16,0.13,0.8*death_bar_alpha)
	var fill := Color("d96a55")
	fill.a = death_bar_alpha
	draw_style_box(bar_style(back),Rect2(-width/2,y,width,5))
	draw_rect(Rect2(-width/2,y,width*clampf(death_display_hp/maxf(1.0,float(max_hp)),0.0,1.0),5),fill)

func bar_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	return style
