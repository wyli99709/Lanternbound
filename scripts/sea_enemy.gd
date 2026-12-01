extends CharacterBody2D

const Art = preload("res://scripts/sea_art.gd")
const Attack = preload("res://scripts/sea_attack.gd")
const Motion = preload("res://scripts/dragon_motion.gd")
const DragonFx = preload("res://scripts/dragon_vfx.gd")
const CastFx = preload("res://scripts/dragon_cast_fx.gd")
const CastLayout = preload("res://scripts/dragon_cast_layout.gd")
const MobPose = preload("res://scripts/sea_enemy_pose.gd")
const Navigation = preload("res://scripts/sea_navigation.gd")
const PixelHpBar = preload("res://scripts/pixel_hp_bar.gd")
const Tactics = preload("res://scripts/sea_enemy_tactics.gd")
const MOBS = {
	"crab": {"hp": 192, "damage": 16, "xp": 32, "sand": 6, "windup": 0.56, "strike": 0.25, "recover": 0.80, "notice_y": 72.0},
	"shrimp": {"hp": 144, "damage": 14, "xp": 34, "sand": 7, "windup": 0.62, "strike": 0.22, "recover": 0.74},
	"caster": {"hp": 156, "damage": 18, "xp": 38, "sand": 8, "windup": 0.82, "strike": 0.40, "recover": 0.64},
}
const SIDESTEP_TIME = 0.42
const TIDE_INTERVAL = 3.65

var arena
var kind = "crab"
var group = "melee"
var hp = 0
var max_hp = 0
var dead = false
var mark_time = 0.0
var bursts = 0
var facing = -1
var config: Dictionary
var sprite: Sprite2D
var mob_pose: MobPose
var clock = 0.0
var timer = 0.8
var state = "idle"
var move_name = ""
var moves_seen: Dictionary = {}
var cooldowns: Dictionary = {}
var last_move = ""
var recent_damage = 0.0
var locked = Vector2.ZERO
var fired = false
var flash = 0.0
var phase = 1
var reward_id = ""
var spawned_frame = 0
var idle_clock = 0.0
var action_clock = 0.0
var windup_duration = 0.85
var counter_stagger = false
var cast_fx
var cast_serial = 0
var patrol_side = -1
var patrol_target = Vector2.INF
var crossing: Dictionary = {}
var airborne_crossing = false
var last_footing = Vector2.ZERO
var rejected_link = Vector2i(-1,-1)
var reject_until = 0.0
var walk_exclusions: Array[RID] = []
var sidestep_side = 0
var sidestep_cooldown = 0.0
var stagger_cooldown = 0.0
var tide_cooldown = 0.0
var shadow_drop = 0.0
var display_hp: float = 0.0
var bar_hit_age := 1.0
var bar_trail_start := 0.0
var hurtbox: Area2D
var reposition: Dictionary = {}
var decision_time = 0.0
var jump_cooldown = 0.0
var stance_navigation: Navigation
var escape_route: Dictionary = {}
var escape_check_at = 0.0
var break_aim_ready_at = 0.0
var staff_ready_at = 0.0
var attack_ready_at = 0.0
var next_escape_crossing = 0.0

func _ready() -> void:
	spawned_frame = Engine.get_physics_frames()
	last_footing = position
	if kind=="dragon":
		hp = 2600
		group = "boss"
	else:
		config = MOBS[kind]
		hp = config.hp
		timer = {"crab": 0.16, "shrimp": 0.24, "caster": 0.18}[kind]
		platform_floor_layers = 0
		for lift in arena.lifts:
			add_collision_exception_with(lift)
			walk_exclusions.append(lift.get_rid())
		if kind=="caster": tide_cooldown = 1.45+fposmod(position.x,125.0)/250.0
	max_hp = hp
	display_hp = hp
	collision_layer = 4
	collision_mask = 1
	var body = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(90,160) if kind=="dragon" else Vector2(Navigation.HALF_WIDTH*2,Navigation.BODY_HEIGHT)
	body.shape = shape
	body.position.y = -shape.size.y/2
	add_child(body)
	hurtbox = Area2D.new()
	hurtbox.name = "HurtBox"
	hurtbox.collision_layer = 16
	hurtbox.collision_mask = 0
	var hurt_shape = CollisionShape2D.new()
	hurt_shape.shape = shape.duplicate()
	hurt_shape.position.y = body.position.y
	hurtbox.add_child(hurt_shape)
	add_child(hurtbox)
	if kind=="dragon":
		Motion.warm_up()
		DragonFx.Art.warm_up()
		sprite = Sprite2D.new()
		sprite.texture = Art.texture(kind)
		var waterline := ShaderMaterial.new()
		waterline.shader = Motion.SUBMERGE
		sprite.set_meta("waterline", waterline)
		add_child(sprite)
		cast_fx = CastFx.new()
		cast_fx.subject = self
		add_child(cast_fx)
	else:
		mob_pose = MobPose.new()
		mob_pose.subject = self
		add_child(mob_pose)
	update_visual(0)

func _physics_process(delta: float) -> void:
	if dead or arena.player.dead: return
	clock+=delta
	action_clock+=delta
	timer-=delta
	mark_time = maxf(0,mark_time-delta)
	flash = maxf(0,flash-delta)
	if is_instance_valid(arena.combat_hud_fx):
		bar_hit_age += delta
		display_hp = lerpf(bar_trail_start, float(hp), smoothstep(0.42, 0.85, bar_hit_age))
	else:
		display_hp = move_toward(display_hp,float(hp),delta*maxf(40.0,float(max_hp)*3.0))
	var previous_x = position.x
	if kind=="dragon":
		update_dragon(delta)
	else:
		update_mob(delta)
		if state!="traverse" and not is_zero_approx(velocity.x) and not walk_clear(int(sign(velocity.x)), absf(velocity.x)*delta):
			velocity.x = 0
	velocity.y = minf(velocity.y+Navigation.GRAVITY*delta,1000)
	move_and_slide()
	if kind=="dragon": position.x = clampf(position.x,arena.bounds.x+60,arena.bounds.y-60)
	else:
		finish_crossing()
		shadow_drop = 0
		if not is_on_floor():
			var below = terrain_ray(global_position+Vector2(0,1),global_position+Vector2(0,258))
			shadow_drop = INF if below.is_empty() else below.position.y-global_position.y
	update_visual(delta, position.x-previous_x)
	if is_instance_valid(cast_fx): cast_fx.refresh()
	queue_redraw()

func update_dragon(delta: float) -> void:
	recent_damage = maxf(0,recent_damage-delta*50)
	for key in cooldowns: cooldowns[key] = maxf(0,cooldowns[key]-delta)
	if hp<max_hp/2 and phase==1:
		phase = 2
		arena.message("逆鳞亮起，海流骤急。")
	var dx: float = arena.player.position.x-position.x
	if state=="idle":
		facing = 1 if dx>0 else -1
		velocity.x = 0
		if timer<=0:
			choose_boss_move(dx)
		elif absf(dx)<180:
			velocity.x = -facing*115
	elif state=="windup":
		velocity.x = 0
		if timer<=0: execute_move()
	elif state=="dive":
		velocity.x = 0
		if timer<=0:
			position.x = locked.x
			state = "recover"
			timer = 1.0
			action_clock = 0
			sprite.modulate.a = 1
			DragonFx.burst(arena.shots,position,"emerge",Vector2.UP,0.85)
	elif state=="recover":
		velocity.x = move_toward(velocity.x,0,delta*600)
		if timer<=0:
			state = "idle"
			timer = 0.35 if phase==2 else 0.6
	if velocity.x!=0 and not safe_step(int(sign(velocity.x))): velocity.x = 0

func update_visual(delta: float, travelled: float=0.0) -> void:
	if kind=="dragon":
		sprite.flip_h = facing>0
		idle_clock += delta
		var progress = clampf(1-timer/maxf(0.001,windup_duration),0,1)
		Motion.apply(sprite,move_name,state,progress,action_clock,idle_clock,facing,counter_stagger)
		sprite.modulate = Color(1,0.65,0.5) if flash>0 else Color.WHITE
		if flash>0 and kind != "dragon": sprite.scale *= Vector2(1.035,0.97)
	else:
		mob_pose.update_view(delta, travelled)

func update_mob(delta: float) -> void:
	sidestep_cooldown = maxf(0, sidestep_cooldown-delta)
	stagger_cooldown = maxf(0, stagger_cooldown-delta)
	tide_cooldown = maxf(-1.0,tide_cooldown-delta)
	decision_time = maxf(0,decision_time-delta)
	jump_cooldown = maxf(0,jump_cooldown-delta)
	match state:
		"idle":
			var speed = mob_walk_speed()
			velocity.x = move_toward(velocity.x, speed, 1400*delta) if state=="idle" else 0.0
		"prepare_jump":
			velocity.x = 0
			if kind!="crab" and Tactics.nearby_threat(self,crossing.landing,Tactics.SAFE_LANDING):
				clear_crossing()
				reposition = {}
				set_mob_state("idle",0.20)
				return
			if timer<=0:
				airborne_crossing = false
				var platform: PhysicsBody2D = crossing.get("platform")
				if is_instance_valid(platform): add_collision_exception_with(platform)
				velocity.y = -crossing.lift
				set_mob_state("traverse",1.55)
				velocity.x = crossing_velocity(delta)
		"traverse":
			velocity.x = crossing_velocity(delta)
		"land":
			velocity.x = 0
			if timer<=0: set_mob_state("idle",0.0)
		"windup":
			velocity.x = 0
			if should_break_aim():
				# Cancel only the early tell. Released attacks and late windups
				# remain committed so a perfect dodge does not retarget them.
				cast_serial += 1
				break_aim_ready_at = clock+2.0
				if move_name=="column": tide_cooldown = 0.65
				set_mob_state("idle",0.0)
			elif timer<=0:
				fired = false
				set_mob_state("strike", config.strike)
		"strike":
			velocity.x = claw_advance_speed() if kind=="crab" else 0.0
			if kind=="shrimp" and not fired and action_clock>=Attack.SPEAR_CONTACT:
				fired = true
				release_spear()
			if timer<=0:
				attack_ready_at = clock+config.recover+0.16
				set_mob_state("recover",config.recover)
		"recover":
			velocity.x = 0
			# Keep the punish window. Once the weapon is back in guard the
			# enemy may react to a player who is still pressing forward.
			var quick_defense = kind!="crab" and action_clock>=0.32 and Tactics.nearby_threat(self,position,185)
			if timer<=0 or quick_defense:
				set_mob_state("idle",0.10)
		"sidestep":
			if timer<=0 or not walk_clear(sidestep_side,6) or (arena.player.position.x-position.x)*sidestep_side>8:
				velocity.x = 0
				set_mob_state("idle",0.06)
			else:
				velocity.x = sidestep_side*lerpf(285,195,action_clock/SIDESTEP_TIME)
		"stagger":
			velocity.x = move_toward(velocity.x, 0, 700*delta)
			if timer<=0: set_mob_state("idle", 0.16)

func should_break_aim() -> bool:
	if move_name not in ["spear","column"] or clock<break_aim_ready_at: return false
	if action_clock>=windup_duration*0.55 or not Tactics.under_pressure(self): return false
	var initial_distance = position.distance_to(locked+Vector2(0,70))
	return initial_distance-position.distance_to(arena.player.position)>32

func mob_walk_speed() -> float:
	if not is_on_floor(): return 0.0
	var hero = arena.player
	var offset: Vector2 = hero.position-position
	var gap = absf(offset.x)
	var nav: Navigation = arena.enemy_navigation()
	var floor_id = nav.floor_below(position)
	if floor_id<0: return 0.0
	if nav!=stance_navigation:
		stance_navigation = nav
		reposition = {}
		escape_route = {}
		escape_check_at = 0.0
		decision_time = 0.0
	if kind!="crab": return ranged_walk_speed(nav,floor_id)
	if gap>620 or absf(offset.y)>395: return patrol_speed(nav,floor_id)
	patrol_target = Vector2.INF
	var toward = facing if gap<8 else (1 if offset.x>0 else -1)
	var hero_floor = nav.floor_below(hero.position,390)
	var hero_center: Vector2 = hero.global_position+Vector2(0,-64)
	# Both positions on this flank must be within reach of the claw.
	var stance = 68.0
	for other in arena.living:
		if other==self or other.dead or other.kind!="crab" or absf(other.position.y-position.y)>20: continue
		var other_gap: float = (hero.position.x-other.position.x)*toward
		if other_gap>=0 and (other_gap<gap or is_equal_approx(other_gap,gap) and other.get_instance_id()<get_instance_id()):
			stance = 104.0
			break
	var closing = maxf(0,-toward*hero.velocity.x)
	var strike_distance = 108.0+minf(16,closing*0.10)
	if gap<=strike_distance and absf(offset.y)<=config.notice_y and terrain_ray(global_position+Vector2(0,-40),hero_center).is_empty():
		facing = toward
		if can_start_attack(): begin_move("claw",config.windup)
		if state!="idle" or gap<=stance+4: return 0.0
	return navigate(nav,floor_id,hero_floor,hero.position.x-toward*stance,180)

func ranged_walk_speed(nav: Navigation, floor_id: int) -> float:
	var dx: float = arena.player.position.x-position.x
	var toward = facing if absf(dx)<6 else int(signf(dx))
	facing = toward
	if Tactics.under_pressure(self):
		reposition = {}
		return defend_space(nav,floor_id,toward)

	escape_route = {}
	escape_check_at = 0.0
	if kind=="caster":
		try_tide()
		return 0.0

	if Tactics.spear_lane(self,position):
		reposition = {}
		var spread = Tactics.spread_shooters(self,nav.floors[floor_id],toward)
		if spread!=0.0: return spread
		if can_start_attack(): begin_move("spear",config.windup)
		return 0.0
	if not reposition.is_empty() and Tactics.nearby_threat(self,reposition.point,Tactics.SAFE_LANDING):
		reposition = {}
		decision_time = 0.0
	if decision_time<=0:
		reposition = Tactics.firing_position(self,nav,floor_id)
		decision_time = 0.45+fposmod(position.x,13)/65.0
	if reposition.is_empty(): return 0.0
	if position.distance_to(reposition.point)<9:
		reposition = {}
		return 0.0
	var speed = navigate(nav,floor_id,reposition.floor,reposition.point.x,145)
	if state=="idle": facing = toward
	return speed

func defend_space(nav: Navigation, floor_id: int, toward: int) -> float:
	var floor_: Rect2 = nav.floors[floor_id]
	var back = -toward
	var room = floor_.end.x-position.x if back>0 else position.x-floor_.position.x
	var gap = absf(arena.player.position.x-position.x)
	var closing: float = -toward*arena.player.velocity.x

	# Once a tide is due, allow one short escape first, then finish the cast.
	if kind=="caster" and tide_cooldown<=-0.65 and try_tide(): return 0.0
	# A player who follows a dodge should get a fight, not a second
	# automatic dodge. Give the rear guard a chance to plant and counter.
	if sidestep_cooldown>0.0 and try_counter(gap): return 0.0
	if room>=82 and start_sidestep(back):
		return 0.0

	# At a ledge, a fresh escape decision does not wait for the backstep
	# timer or for a usable shot. The actual landing must be safe.
	var escape_distance = 185.0+clampf(closing*0.18,0,40)
	if room<82 and gap<=escape_distance and clock>=next_escape_crossing and crossing_available():
		if clock>=escape_check_at:
			escape_route = Tactics.escape_link(self,nav,floor_id,toward)
			escape_check_at = clock+0.15
		if not escape_route.is_empty() and escape_route.key.x==floor_id:
			var safe_launch: bool = (escape_route.launch.x-position.x)*toward<=16
			if safe_launch and not Tactics.nearby_threat(self,escape_route.landing,Tactics.SAFE_LANDING):
				var speed = follow_link(escape_route,185)
				if state=="prepare_jump":
					next_escape_crossing = clock+(5.0 if kind=="shrimp" else 6.0)
				if state=="idle": facing = toward
				if state!="idle" or not is_zero_approx(speed): return speed
			escape_route = {}

	# If the player catches the retreat or cuts off the exit, commit to a
	# visible counter. Backstep cooldown only limits bursts, not footwork.
	var can_back_up = room>8 and walk_clear(back,4)
	var must_counter = not can_back_up or gap<=110 or closing<70
	if must_counter and try_counter(gap): return 0.0
	if can_back_up: return back*minf(180.0,sqrt(2*1400*room))
	return 0.0

func try_counter(gap: float) -> bool:
	if kind=="shrimp":
		if not can_start_attack() or not Tactics.spear_lane(self,position): return false
		begin_move("spear",config.windup)
	elif gap<=Attack.STAFF_REACH and absf(arena.player.position.y-position.y)<70 and clock>=staff_ready_at and can_start_attack():
		staff_ready_at = clock+1.65
		begin_move("staff",Attack.STAFF_WINDUP)
	elif not try_tide():
		return false
	break_aim_ready_at = maxf(break_aim_ready_at,clock+windup_duration)
	return true

func patrol_speed(nav: Navigation, floor_id: int) -> float:
	var floor_: Rect2 = nav.floors[floor_id]
	if not patrol_target.is_finite() or position.distance_to(patrol_target)<12:
		var end_x = clampf(position.x+patrol_side*238,floor_.position.x,floor_.end.x)
		if absf(end_x-position.x)<45:
			patrol_side *= -1
			end_x = clampf(position.x+patrol_side*238,floor_.position.x,floor_.end.x)
		patrol_target = Vector2(end_x,floor_.position.y)
	return ground_speed(clampf(patrol_target.x,floor_.position.x,floor_.end.x),92)

func navigate(nav: Navigation, floor_id: int, target: int, x: float, speed: float) -> float:
	var link = nav.next_link(floor_id,target,blocked_link())
	if not link.is_empty(): return follow_link(nav.nearby_drop(link,position),speed)
	var floor_: Rect2 = nav.floors[floor_id]
	return ground_speed(clampf(x,floor_.position.x,floor_.end.x),speed)

func ground_speed(x: float, speed: float) -> float:
	var distance = x-position.x
	if absf(distance)<1.5: return 0.0
	var side = int(sign(distance))
	if not walk_clear(side, minf(absf(distance),4)): return 0.0
	facing = side
	return side*minf(speed,sqrt(2*1400*absf(distance)))

func follow_link(link: Dictionary, speed: float) -> float:
	if kind!="crab" and Tactics.nearby_threat(self,link.landing,Tactics.SAFE_LANDING):
		reposition = {}
		return 0.0
	if absf(position.x-link.launch.x)>2.2: return ground_speed(link.launch.x,speed)
	if not crossing_available(): return 0.0
	crossing = link
	var side: float = link.landing.x-position.x
	if absf(side)>4: facing = int(sign(side))
	jump_cooldown = 1.7
	set_mob_state("prepare_jump",0.16 if link.lift>0 else 0.08)
	return 0.0

func crossing_available() -> bool:
	if jump_cooldown>0: return false
	for other in arena.living:
		if other==self or other.dead: continue
		if other.state in ["prepare_jump","traverse"] and absf(other.position.x-position.x)<720: return false
	return true

func crossing_velocity(delta: float) -> float:
	return clampf((crossing.landing.x-position.x)/delta,-Navigation.AIR_SPEED,Navigation.AIR_SPEED)

func blocked_link() -> Vector2i:
	return rejected_link if clock<reject_until else Vector2i(-1,-1)

func finish_crossing() -> void:
	if position.y>1045:
		# An unexpected collision must not leave a living enemy below the encounter.
		position = last_footing
		velocity = Vector2.ZERO
		if not crossing.is_empty(): reject_crossing()
		set_mob_state("land",0.18)
		return
	if state=="traverse":
		if not is_on_floor():
			airborne_crossing = true
		elif airborne_crossing or timer<=0 or is_on_wall():
			if absf(position.y-crossing.landing.y)>5 or absf(position.x-crossing.landing.x)>42:
				reject_crossing()
			else:
				clear_crossing()
			velocity.x = 0
			set_mob_state("land",0.20)
	if is_on_floor() and state!="traverse": last_footing = position

func reject_crossing() -> void:
	rejected_link = crossing.key
	reject_until = clock+2.5
	clear_crossing()
	patrol_target = Vector2.INF

func clear_crossing() -> void:
	var platform: PhysicsBody2D = crossing.get("platform")
	if is_instance_valid(platform): remove_collision_exception_with(platform)
	crossing = {}
	escape_route = {}

func try_tide() -> bool:
	if tide_cooldown>0: return false
	for shot in arena.shots.get_children():
		if shot is Attack and shot.kind=="column" and not shot.boss_attack and not shot.is_queued_for_deletion(): return false
	var foot: Vector2 = arena.player.global_position
	var floor_hit: Dictionary = {}
	for offset in [0.0,-14.0,14.0]:
		var start = foot+Vector2(offset,-6)
		var candidate = terrain_ray(start,Vector2(start.x,1044))
		if candidate.is_empty() or candidate.normal.y>=-0.7: continue
		if floor_hit.is_empty() or candidate.position.y<floor_hit.position.y: floor_hit = candidate
		if candidate.position.y<=foot.y+3: break
	if floor_hit.is_empty():
		tide_cooldown = 0.12
		return false
	tide_cooldown = TIDE_INTERVAL
	begin_move("column",config.windup,get_parent().to_local(floor_hit.position),floor_hit.collider as AnimatableBody2D)
	return true

func start_sidestep(side: int) -> bool:
	if sidestep_cooldown>0 or not is_on_floor(): return false
	if not walk_clear(side,34): return false
	sidestep_side = side
	sidestep_cooldown = 1.22 if kind=="shrimp" else 1.55
	set_mob_state("sidestep", SIDESTEP_TIME)
	return true

func can_start_attack() -> bool:
	if timer>0 or clock<attack_ready_at: return false
	var other_attacks = 0
	for other in arena.living:
		if other==self or other.dead or other.move_name=="column" or absf(other.position.x-position.x)>720: continue
		if other.state not in ["windup","strike"]: continue
		if kind=="crab" and other.kind=="crab": return false
		other_attacks += 1
		# Show one fresh tell at a time; a second actor can commit before the first recovers.
		if other_attacks>=2 or other.state=="windup" and other.action_clock<0.40: return false
	return true

func claw_advance_speed() -> float:
	if action_clock>=0.14: return 0.0
	var remaining: float = (locked.x-position.x)*facing-32.0
	return facing*clampf(remaining/get_physics_process_delta_time(),0.0,270.0)

func set_mob_state(next: String, duration: float) -> void:
	state = next
	timer = duration
	action_clock = 0.0

func walk_clear(side: int, travel: float) -> bool:
	var offset = side*(Navigation.HALF_WIDTH+travel+4.0)
	var edge_x = position.x+offset
	if edge_x<arena.bounds.x+10 or edge_x>arena.bounds.y-10: return false
	if test_move(global_transform, Vector2(side*travel,0)): return false
	# Check under the leading edge of the body on the current floor.
	var foot = global_position+Vector2(offset,0)
	var ray = PhysicsRayQueryParameters2D.create(foot-Vector2(0,6),foot+Vector2(0,18),1,walk_exclusions)
	var support = get_world_2d().direct_space_state.intersect_ray(ray)
	return not support.is_empty() and support.normal.y< -0.7

func terrain_ray(from: Vector2, to: Vector2) -> Dictionary:
	return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from,to,1))

func spear_solution(foot: Vector2, target: Vector2, side: int) -> Dictionary:
	var reach = (target.x-foot.x)*side-12.0
	var grip = Vector2(side*clampf(reach,10.0,47.0),-51.0)
	var tip: Vector2 = mob_pose.spear_tip()
	tip.x = side*absf(tip.x)
	var portion = clampf(inverse_lerp(absf(grip.x),absf(tip.x),reach),0.0,1.0)
	var muzzle = grip.lerp(tip,portion)
	var base = get_parent().to_global(foot)
	if not terrain_ray(base+Vector2(0,-51),base+grip).is_empty(): return {}
	if muzzle!=grip and not terrain_ray(base+grip,base+muzzle).is_empty(): muzzle = grip
	var origin = foot+muzzle
	var distance = maxf(0.0,(target.x-origin.x)*side)
	var run = maxf(20.0,distance)
	# Sweep the launch trajectory toward the visible part of the player's body.
	for offset: float in [0.0,-34.0,34.0]:
		var rise = clampf(target.y+offset-origin.y,-run*0.82,run*0.50)
		var slope = rise/run
		var contact = origin+Vector2(side*distance,slope*distance)
		if contact.y<target.y-58.0 or contact.y>target.y+70.0: continue
		if not terrain_ray(base+muzzle,get_parent().to_global(contact)).is_empty(): continue
		return {"origin":origin,"direction":Vector2(side,slope).normalized()}
	return {}

func spear_direction() -> Vector2:
	return spear_solution(position,locked,facing).get("direction",Vector2(facing,0))

func release_spear() -> void:
	var shot = spear_solution(position,locked,facing)
	if not shot.is_empty(): make_attack("spear",shot.origin,shot.direction,0,2.5,config.damage)

func mouth_offset() -> Vector2:
	return sprite.get_meta("mouth",Vector2(facing*72,-110))

func safe_step(side: int) -> bool:
	var from = position+Vector2(side*52,-16)
	var ray = PhysicsRayQueryParameters2D.create(from,from+Vector2(0,75),1)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func choose_boss_move(dx: float) -> void:
	var pool: Array = ["pearl","columns","wave","jet"]
	if absf(dx)<200 or recent_damage>110: pool.append_array(["dive","dive","wave"])
	if arena.player.position.y<position.y-80: pool.append_array(["jet","columns"])
	var available: Array = []
	for candidate in pool:
		if candidate!=last_move and cooldowns.get(candidate,0)<=0: available.append(candidate)
	if available.is_empty():
		timer = 0.4
		return
	var chosen: String = available.pick_random()
	begin_move(chosen,0.85 if phase==1 else 0.7)

func begin_move(name_: String, delay: float, floor_point: Vector2=Vector2.INF, support: AnimatableBody2D=null) -> void:
	if name_=="spear" and absf(arena.player.position.x-position.x)<110 and absf(arena.player.position.y-position.y)<65:
		delay = 0.32
	cast_serial += 1
	state = "windup"
	action_clock = 0
	windup_duration = delay
	counter_stagger = false
	move_name = name_
	last_move = name_
	moves_seen[name_] = int(moves_seen.get(name_,0))+1
	timer = delay
	locked = arena.player.position+Vector2(0,-70)
	if kind=="dragon" or absf(locked.x-position.x)>8: facing = 1 if locked.x>position.x else -1
	if kind!="dragon":
		if name_=="claw":
			make_attack("claw", position, Vector2(facing,0), delay+Attack.CLAW_CONTACT, config.strike-Attack.CLAW_CONTACT, config.damage)
		elif name_=="staff":
			make_attack("staff",position,Vector2(facing,0),delay+Attack.MOB_COLUMN_CONTACT,0.16,Attack.STAFF_DAMAGE)
		elif name_=="column" and floor_point.is_finite():
			var column = make_attack("column", floor_point, Vector2(facing,0), delay+Attack.MOB_COLUMN_CONTACT, 0.48, config.damage)
			column.bind_column_floor(support)
		return
	cooldowns[name_] = 5.0 if name_ in ["columns","dive"] else 3.0
	if name_=="columns":
		var floor_y = arena.surface_y(locked.x)
		make_attack("column",Vector2(locked.x,floor_y),Vector2.LEFT,delay+0.45,0.6,24)
		if phase==2:
			# Only two fixed zones; the remainder of the arena always stays open.
			var other = clampf(locked.x+240*facing,arena.bounds.x+100,arena.bounds.y-100)
			make_attack("column",Vector2(other,620),Vector2.LEFT,delay+0.75,0.6,24)
	elif name_=="jet":
		# Predict the release pose; the projectile rebinds to the actual mouth
		# on activation. Its far endpoint remains 650px from the body root.
		var mouth = Motion.mouth_for("breath",4,facing)
		var jet = make_attack("jet",position+mouth,Vector2(facing,0),delay,0.48,26)
		jet.length = 650-absf(mouth.x)
	elif name_=="dive":
		locked = Vector2(clampf(arena.player.position.x+(-360 if arena.player.position.x>arena.boss_camera_x else 360),arena.boss_left+80,arena.boss_right-80),620)

func execute_move() -> void:
	state = "recover"
	action_clock = 0
	timer = 1.1
	update_visual(0)
	if move_name in ["wave","jet"]: arena.shake = maxf(arena.shake,1.1)
	if move_name=="pearl":
		var origin = position+CastLayout.release_socket(facing)
		make_attack("pearl",origin,(locked-origin).normalized(),0,4,22)
		timer = 1.5
	elif move_name=="wave":
		make_attack("wave",position+Vector2(facing*75,-20),Vector2(facing,0),0,3,23)
	elif move_name=="dive":
		GameAudio.play_sfx(&"dragon_dive_cast")
		state = "dive"
		timer = 0.6
		DragonFx.burst(arena.shots,position,"dive",Vector2.UP,0.85)
		var path = DragonFx.burst(arena.shots,position,"path")
		path.endpoint = locked-position

func make_attack(type: String, pos: Vector2, dir: Vector2, delay: float, life: float, amount: int) -> Node2D:
	var shot = Attack.new()
	shot.arena = arena
	shot.owner_actor = self
	shot.kind = type
	shot.position = pos
	shot.direction = dir
	shot.warning = delay
	shot.duration = life
	shot.damage = amount
	shot.boss_attack = kind=="dragon"
	shot.cast_serial = cast_serial
	if type=="pearl": shot.speed = 265
	if type=="wave": shot.speed = 360
	arena.shots.add_child(shot)
	return shot

func take_damage(amount: int, direction: int=1, knock: float=0, burst: bool=false) -> bool:
	if dead or state=="dive": return false
	if kind=="crab" and state in ["idle", "windup"] and direction==-facing and not burst: amount = maxi(1,roundi(amount*0.65))
	if kind=="dragon" and state=="recover": amount = roundi(amount*1.2)
	var previous_hp: int = int(hp)
	hp = maxi(0,hp-amount)
	if hp < previous_hp and is_instance_valid(arena.combat_hud_fx):
		bar_trail_start = maxf(display_hp, float(previous_hp))
		display_hp = bar_trail_start
		bar_hit_age = 0.0
	recent_damage+=amount
	flash = 0.12
	if kind!="dragon":
		# A combo finisher or lamp burst can interrupt a tell. Repeated light hits only cause recoil.
		if hp>0 and stagger_cooldown<=0 and (knock>=120 or burst) and state not in ["strike", "recover", "traverse"]:
			if state=="windup" and kind=="caster": tide_cooldown = 1.0
			crossing = {}
			cast_serial += 1
			stagger_cooldown = 1.75
			velocity.x = direction*120.0
			set_mob_state("stagger", 0.26)
	if not is_instance_valid(arena.combat_hud_fx):
		arena.popup(position+Vector2(-20,-140),str(amount),Color("fff2bb"))
	if hp<=0:
		dead = true
		if is_instance_valid(cast_fx): cast_fx.hide()
		collision_layer = 0
		if is_instance_valid(hurtbox):
			hurtbox.set_deferred("collision_layer", 0)
		arena.enemy_defeated(self)
		var visual: CanvasItem = sprite if kind=="dragon" else mob_pose
		var tween = create_tween()
		tween.tween_property(visual,"modulate:a",0,0.35)
		tween.tween_callback(queue_free)
	queue_redraw()
	return true

func countered() -> void:
	take_damage(180,0,0,true)
	if dead: return
	cast_serial += 1
	state = "recover"
	timer = 2.3
	action_clock = 0
	counter_stagger = true
	DragonFx.burst(arena.shots,position+Vector2(0,-105),"counter",Vector2.UP,1.0,1.0)
	arena.shake = 3

func _draw() -> void:
	if dead: return
	if is_finite(shadow_drop):
		var alpha = 0.3*(1-clampf(shadow_drop/258.0,0,1))
		draw_set_transform(Vector2(0,shadow_drop),0,Vector2(1,0.2))
		draw_circle(Vector2.ZERO,48 if kind=="dragon" else 35,Color(0.01,0.07,0.1,alpha))
		draw_set_transform(Vector2.ZERO)
	if kind=="dragon":
		var bar_alpha := 1.0
		if state=="dive":
			bar_alpha = 1.0 - smoothstep(0.0, 0.22, action_clock)
		elif state=="recover" and move_name=="dive":
			bar_alpha = smoothstep(0.0, 0.25, action_clock)
		draw_segmented_bar(display_hp, bar_alpha)
	elif hp<max_hp:
		draw_segmented_bar(display_hp)

func draw_segmented_bar(trail_value: float, opacity: float = 1.0) -> void:
	var bar_size := Vector2(120, 10) if kind == "dragon" else Vector2(76, 7)
	var height := -240.0 if kind == "dragon" else -150.0
	PixelHpBar.draw(self, bar_size, height, float(hp), trail_value, float(max_hp), bar_hit_age, opacity)
