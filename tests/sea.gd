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

func _ready() -> void:
	await frames(3)
	Session.new_game()
	Session.profile.level = 3
	Session.profile.xp = 62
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
	check(level.world_width>=DB.read_json("level_01").world_size[0]*1.9,"map twice the first")
	level.player.position.x = 280
	await frames(4)
	check(level.living.size()==3,"all three enemies spawn in first stage")
	var tick = level.living[0].spawned_frame
	check(level.living.all(func(e): return e.spawned_frame==tick),"three types spawn same frame")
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
	game.level.claimed = []
	game.level.set_physics_process(false)
	game.level.player.set_physics_process(false)
	for i in 8:
		game.level.clear_gates()
		for enemy in game.level.living: enemy.queue_free()
		game.level.living.clear()
		game.level.start_sea_encounter(i)
		check(game.level.living.size()==3,"stage %d three types" % i)
		await frames(1)
	check(Session.has_lamp("level_01") and not Session.has_lamp("level_02"),"sea not complete prematurely")
	Session.checkpoint.level_id = "level_02"
	check(Session.complete_level() and Session.has_lamp("level_02"),"sea grants second lamp only")
	Session.checkpoint.boss_defeated = false
	check(Session.complete_level() and Session.profile.cleared_levels.count("level_02")==1,"completion idempotent")
	game.show_menu()
	print("SEA RESULT ",checks," checks; failures=",failures)
	get_tree().quit(0 if failures.is_empty() else 1)
