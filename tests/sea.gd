extends Node

var game
var failures: Array = []
var checks = 0

func check(ok: bool, name_: String) -> void:
	checks+=1
	print("SEA ","PASS " if ok else "FAIL ",name_)
	if not ok: failures.append(name_)

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func wait_state(enemy, wanted: String, limit: int=150) -> bool:
	for i in limit:
		if enemy.state==wanted: return true
		await frames(1)
	return enemy.state==wanted

func duel(kind: String, hero_position: Vector2, enemy_position: Vector2, stage_index: int=-1):
	game.start_run("level_02")
	var level = game.level
	level.set_physics_process(false)
	if stage_index>=0:
		var limits = level.stages[stage_index].bounds
		level.lock_bounds(Vector2(limits[0],limits[1]))
	level.player.position = hero_position
	return level.spawn_sea_enemy(kind, enemy_position)

func first_shot(kind: String):
	for shot in game.level.shots.get_children():
		if "kind" in shot and shot.kind==kind: return shot
	return null

func wait_on_floor(enemy, height: float, limit: int=620) -> Dictionary:
	var walk: Dictionary = {}
	var crossings = 0
	for i in limit:
		if enemy.mob_pose.clip_name=="walk":
			walk[enemy.mob_pose.frame_index] = enemy.mob_pose.sprite.texture
		if enemy.state=="traverse" and enemy.action_clock==0: crossings += 1
		if enemy.is_on_floor() and absf(enemy.position.y-height)<4:
			return {"arrived":true,"frames":walk.values(),"crossings":crossings}
		await frames(1)
	return {"arrived":false,"frames":walk.values(),"crossings":crossings}

func mob_combat() -> void:
	var crab = duel("crab", Vector2(14825,620), Vector2(15005,620))
	var hero = game.level.player
	var hp: int = hero.hp
	check(await wait_state(crab,"windup"),"crab approaches and raises its claw")
	check(crab.position.x<14934 and crab.mob_pose.stride_pixels>0,"crab gait advances with real movement")
	var before: int = crab.hp
	crab.take_damage(20,1)
	check(crab.max_hp==192 and before-crab.hp==13,"crab keeps its front guard in the tell")
	await frames(25)
	var claw = first_shot("claw")
	check(hero.hp==hp and is_instance_valid(claw) and not claw.activated,"claw tell deals no damage")
	check(await wait_state(crab,"recover"),"crab commits to a swing and recovers")
	check(hero.hp==hp-16,"claw hits once for sixteen")
	before = crab.hp
	crab.take_damage(20,1)
	check(before-crab.hp==20,"crab takes full damage during recovery")

	crab = duel("crab", Vector2(14825,620), Vector2(14920,620))
	hero = game.level.player
	hp = hero.hp
	await wait_state(crab,"windup")
	await frames(15)
	Input.action_press("jump")
	await frames(1)
	Input.action_release("jump")
	await wait_state(crab,"recover")
	check(hero.hp==hp and crab.facing==-1,"a real jump clears the locked claw sweep")

	crab = duel("crab",Vector2(14825,620),Vector2(14865,620))
	hero = game.level.player
	hp = hero.hp
	await wait_state(crab,"windup")
	await wait_state(crab,"recover")
	check(crab.position.x>=hero.position.x+30 and hero.hp==hp-16,"point blank claw stops in front of the player and actually connects")

	var shrimp = duel("shrimp", Vector2(14825,620), Vector2(14960,620))
	hero = game.level.player
	hp = hero.hp
	check(await wait_state(shrimp,"sidestep"),"shrimp reacts to a close hero")
	await frames(22)
	check(shrimp.position.x>15014 and shrimp.max_hp==144,"shrimp makes room for its spear")
	check(await wait_state(shrimp,"windup"),"shrimp plants its feet to aim")
	var aim: Vector2 = shrimp.spear_direction()
	await wait_state(shrimp,"strike")
	await frames(7)
	var spear = first_shot("spear")
	check(is_instance_valid(spear) and spear.direction.is_equal_approx(aim) and spear.damage==14,"spear leaves on the locked trajectory")
	await frames(48)
	check(hero.hp==hp-14,"spear hits a stationary hero once")

	shrimp = duel("shrimp", Vector2(684,510), Vector2(730,510))
	hero = game.level.player
	hp = hero.hp
	for i in 70:
		await frames(1)
		if hero.hp<hp: break
	check(shrimp.position.x>710 and shrimp.is_on_floor() and hero.hp==hp-14,"cornered shrimp lands a close thrust instead of crossing a stationary hero")
	shrimp = duel("shrimp", Vector2(12010,500), Vector2(11945,500))
	game.level.player.invulnerable = 100
	await frames(240)
	check(shrimp.is_on_floor() and shrimp.position.y<501 and shrimp.position.x>=11910,"shrimp avoids the abyss while evading near the ferry")

	var caster = duel("caster", Vector2(14830,620), Vector2(15140,620))
	hero = game.level.player
	hp = hero.hp
	check(await wait_state(caster,"windup"),"caster raises its staff before the tide")
	var column = first_shot("column")
	var locked_floor: Vector2 = column.position if is_instance_valid(column) else Vector2.INF
	Input.action_press("move_left")
	await frames(35)
	Input.action_release("move_left")
	check(is_instance_valid(column) and column.position==locked_floor and locked_floor.is_equal_approx(Vector2(14830,620)) and not column.activated,"water column stays on its marked platform")
	await frames(140)
	check(hero.hp==hp and absf(caster.position.x-15140)<5 and caster.max_hp==156,"caster keeps a safe casting position after the hero moves away")

	caster = duel("caster", Vector2(14830,620), Vector2(15140,620))
	hero = game.level.player
	hp = hero.hp
	await wait_state(caster,"windup")
	column = first_shot("column")
	caster.take_damage(25,1,150)
	await frames(2)
	check(hero.hp==hp and not is_instance_valid(column) and caster.state=="stagger","a heavy hit interrupts the pending column")
	await wait_state(caster,"windup")
	await wait_state(caster,"recover")
	check(hero.hp==hp-18,"caster recasts and deals eighteen to the marked hero")

	crab = duel("crab", Vector2(14880,620), Vector2(14975,620))
	var level = game.level
	level.player.invulnerable = 100
	shrimp = level.spawn_sea_enemy("shrimp",Vector2(15180,620))
	caster = level.spawn_sea_enemy("caster",Vector2(14610,620))
	var second_caster = level.spawn_sea_enemy("caster",Vector2(14390,620))
	var max_committed = 0
	var previous_start = -1000
	var shortest_interval = 1000
	var max_tides = 0
	for i in 480:
		await frames(1)
		for attacker in [crab,shrimp]:
			if attacker.state=="windup" and attacker.action_clock==0:
				shortest_interval = mini(shortest_interval,i-previous_start)
				previous_start = i
		var committed = level.living.filter(func(e): return e.kind!="caster" and e.state in ["windup", "strike"]).size()
		max_committed = maxi(max_committed,committed)
		max_tides = maxi(max_tides,level.shots.get_children().filter(func(s): return "kind" in s and s.kind=="column").size())
	check(max_committed==2 and shortest_interval>=15 and crab.moves_seen.get("claw",0)>=2 and shrimp.moves_seen.get("spear",0)>=2,"crab and shrimp can both commit with readable staggered windups")
	check(max_tides==1 and caster.moves_seen.has("column") and second_caster.moves_seen.has("column"),"two live casters alternate their tides")

	crab = duel("crab",Vector2(14840,620),Vector2(14930,620))
	level = game.level
	level.player.invulnerable = 100
	var rear_crab = level.spawn_sea_enemy("crab",Vector2(15130,620))
	await frames(240)
	check(rear_crab.moves_seen.has("claw") and crab.moves_seen.has("claw"),"both crabs on one flank can reach their target")

	shrimp = duel("shrimp",Vector2(14830,620),Vector2(15180,620))
	level = game.level
	level.player.invulnerable = 100
	var second_shrimp = level.spawn_sea_enemy("shrimp",Vector2(15185,620))
	await frames(180)
	check(absf(shrimp.position.x-second_shrimp.position.x)>68 and shrimp.moves_seen.has("spear") and second_shrimp.moves_seen.has("spear"),"two shrimp spread their firing positions while both remain active")

func mob_routes() -> void:
	var crab = duel("crab",Vector2(915,400),Vector2(340,620),0)
	game.level.player.invulnerable = 100
	var result = await wait_on_floor(crab,400)
	check(result.arrived and result.crossings>=2 and crab.position.x>780,"crab climbs both coral terraces under its own control")
	check(result.frames.size()>=5 and result.frames.all(func(f): return f is AtlasTexture),"crab locomotion uses distinct atlas frames")
	var shrimp = duel("shrimp",Vector2(280,620),Vector2(640,510),0)
	game.level.player.invulnerable = 100
	await frames(480)
	check(shrimp.is_on_floor() and absf(shrimp.position.y-510)<4 and absf(shrimp.position.x-640)<5 and shrimp.moves_seen.get("spear",0)>=2,"shrimp fires from its terrace while the hero stands below")
	shrimp = duel("shrimp",Vector2(915,400),Vector2(340,620),0)
	game.level.player.invulnerable = 100
	var jump_frames: Dictionary = {}
	var closest = INF
	for i in 500:
		await frames(1)
		if shrimp.mob_pose.clip_name=="jump": jump_frames[shrimp.mob_pose.frame_index] = true
		closest = minf(closest,absf(shrimp.position.x-915))
	check(shrimp.is_on_floor() and absf(shrimp.position.y-510)<4 and closest>=230 and shrimp.moves_seen.has("spear"),"shrimp climbs only to the intermediate firing platform")
	check(jump_frames.keys().all(func(i): return i>=0 and i<8) and jump_frames.size()==8,"shrimp leap includes push-off, ascent, apex, descent and landing frames")

	game.start_run("level_02")
	var level = game.level
	level.cleared = range(7).map(func(i): return "sea_"+str(i))
	level.player.position = Vector2(13370,380)
	level.player.invulnerable = 100
	await frames(5)
	var return_guards = level.living.filter(func(e): return e.reward_id=="sea_7_caster_return")
	check(return_guards.size()==1 and level.living.size()==6,"boss approach starts six enemies with its caster on the broad floor")
	if return_guards.size()==1:
		var caster = return_guards[0]
		var max_flights = 0
		for i in 600:
			await frames(1)
			max_flights = maxi(max_flights,level.living.filter(func(e): return e.state in ["prepare_jump","traverse"]).size())
		check(max_flights<=1,"nearby enemies stagger platform crossings instead of jumping together")
		check(caster.is_on_floor() and absf(caster.position.y-620)<4 and caster.position.distance_to(Vector2(12755,620))<5 and caster.moves_seen.get("column",0)>=2,"approach caster stays at range and summons across floors")
		var casts: int = caster.moves_seen.get("column",0)
		for other in level.living.duplicate():
			if other.kind!="caster": other.take_damage(10000)
		await frames(360)
		check(caster.position.distance_to(Vector2(12755,620))<5 and caster.moves_seen.get("column",0)>casts,"remaining casters keep their ranged role when allies die")
	else:
		check(false,"nearby enemies stagger platform crossings instead of jumping together")
		check(false,"approach caster stays at range and summons across floors")
		check(false,"remaining casters keep their ranged role when allies die")
	var trapped = duel("caster",Vector2(13935,500),Vector2(13965,500),7)
	game.level.player.invulnerable = 100
	result = await wait_on_floor(trapped,820,730)
	check(result.arrived and trapped.position.x>13550,"cornered caster drops to a safe lower gallery when threatened")

func pressure_at_platform_edges() -> void:
	# The player pushes the fish against the left edge of the top palace shelf.
	var caster = duel("caster",Vector2(1660,180),Vector2(1557,180),1)
	var hero = game.level.player
	Input.action_press("move_left")
	await frames(15)
	Input.action_release("move_left")
	check(caster.position.y>192,"cornered palace caster is descending within a quarter second")
	await frames(55)
	check(caster.is_on_floor() and absf(caster.position.y-700)<3 and absf(caster.position.x-1557)<8,"the 520px drop through the palace shelf lands on the floor below")
	var before: int = hero.hp
	await frames(120)
	check(hero.hp<before and caster.moves_seen.has("column"),"escaped caster can hit the original platform with a tide")

	# Enter the wreck shrimp's sightline first, then run at a live windup.
	var shrimp = duel("shrimp",Vector2(3557,650),Vector2(3804,650),2)
	await wait_state(shrimp,"windup")
	Input.action_press("move_right")
	await frames(30)
	check(shrimp.position.x>3816,"shrimp changes position during a rush at its early spear tell")
	await frames(18)
	Input.action_release("move_right")
	hero = game.level.player
	before = hero.hp
	await frames(240)
	check(shrimp.is_on_floor() and absf(shrimp.position.y-790)<3 and hero.hp<before,"shrimp lands on the next deck and throws back at its pursuer")

	# Run off the upper lip onto the solid tower as the fish raises its staff.
	caster = duel("caster",Vector2(7920,330),Vector2(8154,440),4)
	await wait_state(caster,"windup")
	var original_warning = first_shot("column")
	Input.action_press("move_right")
	await frames(37)
	check(caster.position.x>8166 and not is_instance_valid(original_warning),"caster releases its stale warning and steps away from the incoming player")
	await frames(26)
	Input.action_release("move_right")
	await frames(110)
	check(caster.is_on_floor() and absf(caster.position.y-560)<3 and caster.moves_seen.get("column",0)>=2,"tower caster takes the side deck then casts again")

	# There is no safe exit beyond the last plank in the wreck encounter.
	caster = duel("caster",Vector2(4072,790),Vector2(4132,790),2)
	hero = game.level.player
	before = hero.hp
	await wait_state(caster,"windup")
	await frames(13)
	var sweep = first_shot("staff")
	check(is_instance_valid(sweep) and not sweep.activated and hero.hp==before,"cornered fish shows the staff sweep before it can deal damage")
	await wait_state(caster,"recover")
	check(hero.hp==before-12,"a stationary player in reach takes one staff hit")

	caster = duel("caster",Vector2(4072,790),Vector2(4132,790),2)
	hero = game.level.player
	before = hero.hp
	await wait_state(caster,"windup")
	await frames(6)
	Input.action_press("jump")
	await frames(1)
	Input.action_release("jump")
	await wait_state(caster,"recover")
	check(hero.hp==before and caster.move_name=="staff","jumping the telegraphed staff sweep avoids the hit")
	var fish_hp: int = caster.hp
	Input.action_press("attack")
	await frames(1)
	Input.action_release("attack")
	await frames(14)
	check(caster.hp<fish_hp,"the player can punish the missed staff sweep with an attack")

func distant_tides() -> void:
	var caster = duel("caster",Vector2(12240,500),Vector2(13825,260),7)
	var hero = game.level.player
	var hp: int = hero.hp
	check(await wait_state(caster,"windup"),"offscreen caster starts a tide on a different platform")
	var tide = first_shot("column")
	check(is_instance_valid(tide) and tide.position.is_equal_approx(Vector2(12240,500)) and absf(caster.position.x-hero.position.x)>1000,"distant tide marks the hero's actual ground")
	await wait_state(caster,"recover")
	check(hero.hp==hp-18,"the first distant tide hits a stationary hero")
	await wait_state(caster,"windup",280)
	tide = first_shot("column")
	check(is_instance_valid(tide) and caster.moves_seen.get("column",0)>=2,"a living offscreen caster keeps summoning")
	caster.take_damage(10000)
	var after_kill: int = hero.hp
	await frames(240)
	check(not is_instance_valid(tide) and first_shot("column")==null and hero.hp==after_kill,"killing the caster clears the warning and future tides")

	caster = duel("caster",Vector2(10890,680),Vector2(12024,500),6)
	hero = game.level.player
	hero.invulnerable = 100
	var ferry = game.level.lifts[1]
	ferry.clock = ferry.dwell+2.0
	await frames(5)
	hero.position = ferry.position-Vector2(0,2)
	hero.velocity = Vector2.ZERO
	await frames(12)
	await wait_state(caster,"windup")
	tide = first_shot("column")
	var offset: Vector2 = tide.position-ferry.position if is_instance_valid(tide) else Vector2.INF
	await frames(21)
	check(is_instance_valid(tide) and tide.column_floor==ferry and tide.position.distance_to(ferry.position+offset)<5,"tide warning remains attached to the moving ferry deck")

func retry_mixed_stage() -> void:
	game.start_run("level_02")
	var level = game.level
	level.cleared = ["sea_0","sea_1","sea_2"]
	level.player.position = Vector2(4500,800)
	await frames(4)
	var low_shrimp = level.living.filter(func(e): return e.reward_id=="sea_3_shrimp_well")[0]
	var sand: int = Session.profile.materials.spirit_sand
	low_shrimp.take_damage(10000)
	game.load_level()
	await frames(4)
	level = game.level
	level.player.position = Vector2(4500,800)
	await frames(4)
	var ids = level.living.map(func(e): return e.reward_id)
	check(ids.size()==4 and "sea_3_shrimp" in ids and not "sea_3_shrimp_well" in ids and Session.profile.materials.spirit_sand==sand+7,"retry preserves individual rewards for two shrimp")

func _ready() -> void:
	await frames(3)
	Session.new_game()
	var first: Dictionary = DB.read_json("level_01")
	Session.profile.level = int(first.expected_rewards_before_boss.level)
	Session.profile.xp = int(first.expected_rewards_before_boss.current_level_xp)
	Session.profile.cleared_levels = ["level_01"]
	Session.profile.materials.spirit_sand = 1000
	Session.learn_wheel()
	check(not Session.learn_skill("tidal_spin"),"spin locked before four")
	Session.profile.level = 4
	check(Session.learn_skill("tidal_spin"),"spin free learn at four")
	check(Session.rank_cap()==3,"rank four gated by level five")
	Session.profile.level = 5
	check(Session.rank_cap()==4,"rank four opens at five")
	Session.profile.level = 7
	for i in 4: Session.upgrade_skill("tidal_spin")
	for i in 5: Session.enhance("weapon",true)
	check(Session.skill_level("tidal_spin")==5 and Session.profile.enhancement_levels.weapon==5,"rank five upgrades persist")
	check(Session.valid_save({"schema_version":1,"profile":Session.profile,"checkpoint":{}}),"expanded save accepts level seven rank five")
	var legacy = Session.initial_profile()
	legacy.level = 6
	legacy.enhancement_levels.weapon = 3
	check(Session.valid_save({"schema_version":1,"profile":legacy,"checkpoint":{}}),"legacy six-level save without skill levels accepted")
	game.start_run("level_02")
	await frames(5)
	var level = game.level
	check(level.world_width>first.world_size[0],"second map remains longer than the first")
	level.player.position.x = 280
	await frames(4)
	check(level.living.map(func(e): return e.kind)==["crab","shrimp","crab"],"entry places two crabs and a shrimp on the terraces")
	var tick = level.living[0].spawned_frame
	check(level.living.all(func(e): return e.spawned_frame==tick),"encounter spawns its roster on one frame")
	var shrimp = level.living[1]
	level.player.position = shrimp.position-Vector2(180,0)
	shrimp.timer = 5
	await frames(5)
	check(shrimp.velocity.x>0,"shrimp retreats from close hero")
	# Combat fixture: real physics hit query, fixed placement, AI disabled.
	for enemy in level.living:
		enemy.set_physics_process(false)
		enemy.hp = 500
		enemy.max_hp = 500
		enemy.state = "recover"
	# Use the unchanged flat boss court for this combat-only fixture.
	level.player.position = Vector2(14620,620)
	level.living[0].position = Vector2(14510,620)
	level.living[1].position = Vector2(14730,620)
	level.living[2].position = Vector2(14970,620)
	await frames(3)
	check(level.player.try_skill("tidal_spin"),"spin starts")
	await frames(38)
	check(level.living[0].hp<500 and level.living[1].hp<500,"spin hits both sides")
	var expected = roundi(Session.stats().attack*2.2*Session.skill_damage_multiplier("tidal_spin"))
	check(500-level.living[0].hp==expected,"one hit per spin target")
	# Boss reflection fixture verifies the real attack code, rather than calling counter directly.
	for enemy in level.living: enemy.queue_free()
	level.living.clear()
	level.clear_gates()
	level.active = {"id":"test"}
	level.boss = level.spawn_sea_enemy("dragon",Vector2(14970,620))
	level.boss.set_physics_process(false)
	level.boss.state = "windup"
	level.player.cooldowns.tidal_spin = 0
	level.player.try_skill("tidal_spin")
	await frames(10)
	var pearl = level.boss.make_attack("pearl",level.player.position+Vector2(100,-70),Vector2.LEFT,0,4,22)
	await frames(2)
	check(pearl.reflected,"active spin reflects special blue pearl")
	await frames(50)
	check(level.boss.hp<2600 and level.boss.state=="recover","reflected pearl causes damage and recovery")
	level.player.invulnerable = 99
	level.player.position.y = 1100
	await frames(3)
	check(level.player.dead and level.player.hp==0,"abyss kills through invulnerability")
	game.close_overlay()
	game.retry()
	await frames(4)
	check(game.level.player.position.y<700 and not game.level.player.dead,"retry safe landing")
	# Complete one real stage and retry it: experience and sand are claimed once.
	game.level.player.invulnerable = 99
	game.level.player.position.x = 280
	await frames(4)
	for enemy in game.level.living.duplicate(): enemy.take_damage(10000)
	await frames(4)
	check("sea_0" in game.level.cleared,"last enemy unlocks stage")
	var xp_before = Session.profile.xp
	var sand_before = Session.profile.materials.spirit_sand
	game.load_level()
	await frames(4)
	game.level.player.position.x = 300
	await frames(4)
	check(game.level.living.is_empty() and Session.profile.xp==xp_before and Session.profile.materials.spirit_sand==sand_before,"cleared stage retry cannot duplicate rewards")
	await mob_combat()
	await mob_routes()
	await pressure_at_platform_edges()
	await distant_tides()
	await retry_mixed_stage()
	game.level.claimed = []
	game.level.set_physics_process(false)
	game.level.player.set_physics_process(false)
	for i in 8:
		game.level.clear_gates()
		for enemy in game.level.living: enemy.queue_free()
		game.level.living.clear()
		game.level.start_sea_encounter(i)
		var roster = game.level.stages[i].enemies.map(func(e): return e.kind)
		check(game.level.living.map(func(e): return e.kind)==roster,"stage %d spawns its configured roster" % i)
		await frames(1)
	check(Session.has_cleared("level_01") and not Session.has_cleared("level_02"),"sea not complete prematurely")
	Session.checkpoint.level_id = "level_02"
	check(Session.complete_level() and Session.has_cleared("level_02") and not Session.has_lamp("level_02"),"sea completion records clear with task lamp still unclaimed")
	Session.checkpoint.boss_defeated = false
	check(Session.complete_level() and Session.profile.cleared_levels.count("level_02")==1,"completion idempotent")
	game.show_menu()
	print("SEA RESULT ",checks," checks; failures=",failures)
	GameAudio.quit_game(0 if failures.is_empty() else 1)
