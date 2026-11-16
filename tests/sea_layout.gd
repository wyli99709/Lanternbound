extends Node
var game
var failures: Array = []
var checks = 0

func check(ok: bool, label: String) -> void:
	checks+=1
	print("LAYOUT ","PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func release() -> void:
	for action in ["move_right","jump","dash","interact"]: Input.action_release(action)

func prepare():
	game.close_overlay()
	game.start_run("level_02")
	var level = game.level
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	return level

func _ready() -> void:
	await frames(3)
	var level = prepare()
	await frames(3)
	var rosters = [["crab","shrimp","crab"], ["crab","shrimp","caster","crab"], ["crab","shrimp","caster"],
		["crab","shrimp","shrimp","caster","crab"], ["crab","shrimp","caster","caster","shrimp"],
		["crab","shrimp","caster","crab","shrimp"], ["crab","shrimp","shrimp"],
		["crab","shrimp","caster","caster","crab","shrimp"]]
	for i in 8:
		var stage = level.stages[i]
		check(stage.enemies.map(func(e): return e.kind)==rosters[i],"stage %d uses its terrain-specific roster" % i)
		for enemy in stage.enemies:
			var p = Vector2(enemy.position[0],enemy.position[1])
			var ray = PhysicsRayQueryParameters2D.create(p-Vector2(0,5),p+Vector2(0,12),1)
			check(not level.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(),"stage %d %s supported at spawn" % [i,enemy.kind])
	# The lower passage cannot be skipped by walking straight into the tide gate.
	var hero = level.player
	hero.position = Vector2(2650,700)
	await frames(5)
	Input.action_press("move_right")
	await frames(45)
	release()
	check(hero.position.x<2700,"closed tide gate blocks straight route")
	hero.position = Vector2(1650,180)
	hero.velocity = Vector2.ZERO
	await frames(5)
	Input.action_press("interact")
	await frames(2)
	release()
	check(level.mechanisms[0].opened,"E opens tide gate from upper detour")
	hero.position = Vector2(2650,700)
	hero.velocity = Vector2.ZERO
	await frames(5)
	Input.action_press("move_right")
	await frames(45)
	release()
	check(hero.position.x>2760,"opened tide gate allows passage")
	level.save_landing(1)
	game.load_level()
	await frames(5)
	check(game.level.mechanisms[0].opened,"opened seal survives retry")
	# Old terrain safe points are remapped instead of spawning inside a cliff.
	for i in 8:
		Session.checkpoint.spawn = [i*1450+135,[620,560,640,590,650,570,630,620][i]]
		Session.checkpoint.sea_layout_version = 0
		Session.checkpoint.cleared_encounter_ids = range(i).map(func(n): return "sea_"+str(n))
		game.load_level()
		await frames(10)
		var p = game.level.stages[i].spawn
		check(game.level.player.position.distance_to(Vector2(p[0],p[1]))<2 and game.level.player.is_on_floor(),"legacy checkpoint %d remaps to safe floor" % i)
	# Remove the water support in independent fixtures and try real mobility inputs.
	for mode in ["well","ferry_apex","ferry_late","ferry_dash"]:
		level = prepare()
		await frames(3)
		hero = level.player
		for lift in level.lifts:
			lift.frozen = true
			lift.get_child(0).set_deferred("disabled",true)
		hero.position = Vector2(4760,800) if mode=="well" else Vector2(10900,680)
		hero.velocity = Vector2.ZERO
		await frames(5)
		Input.action_press("move_right")
		if mode=="ferry_dash": Input.action_press("dash")
		else: Input.action_press("jump")
		await frames(1)
		Input.action_release("jump")
		Input.action_release("dash")
		var second = false
		var reached = false
		for tick in 200:
			if hero.dead: break
			if not second and hero.state=="idle" and hero.jump_count==1 and hero.velocity.y>(430 if mode=="ferry_late" else -30):
				Input.action_press("jump")
				second = true
			else: Input.action_release("jump")
			if mode=="well" and hero.position.x>4910 and hero.position.y<430: reached = true
			if mode!="well" and hero.position.x>=11910 and hero.is_on_floor(): reached = true
			await frames(1)
		release()
		check(not reached,"water support required: "+mode)
		if mode=="well": check(not hero.dead,"well has safe floor rather than an unnecessary death pit")
	print("LAYOUT RESULT ",checks," checks; failures=",failures)
	GameAudio.quit_game(0 if failures.is_empty() else 1)
