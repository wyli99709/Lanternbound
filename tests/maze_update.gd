extends SceneTree
var game
var level
var hero
var failed: Array = []
var checks = 0
var leftward = 0.0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/maze_opening"))
	call_deferred("run")

func frame(n: int=1) -> void:
	for i in n:
		var previous = hero.position.x if is_instance_valid(hero) else 0.0
		await physics_frame
		if is_instance_valid(hero): leftward+=maxf(0,previous-hero.position.x)

func release() -> void:
	for key in ["move_left","move_right","jump","interact"]: Input.action_release(key)

func check(ok: bool, label_: String) -> void:
	checks+=1
	print("UPDATE ","PASS " if ok else "FAIL ",label_)
	if not ok: failed.append(label_)

func setup(position_: Vector2) -> void:
	release()
	game.close_overlay()
	game.start_run("level_02")
	level = game.level
	hero = level.player
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	hero.position = position_
	hero.velocity = Vector2.ZERO
	await frame(5)

func go(point: Array) -> bool:
	var jump_down = false
	for tick in 800:
		release()
		if hero.dead: break
		var dx = float(point[0])-hero.position.x
		if absf(dx)<12 and absf(float(point[1])-hero.position.y)<16 and hero.is_on_floor():
			print("UPDATE landed ",point.slice(0,2)," actual=",hero.position)
			return true
		if absf(dx)>7: Input.action_press("move_right" if dx>0 else "move_left")
		var jump = point[2] and not jump_down and (hero.is_on_floor() or hero.jump_count==1 and hero.velocity.y>=-30 and hero.velocity.y<100)
		if jump: Input.action_press("jump")
		jump_down = jump
		await frame()
	check(false,"route target "+str(point)+" actual "+str(hero.position))
	return false

func follow(points: Array) -> bool:
	for point in points:
		if point[0] is String:
			release()
			Input.action_press("interact")
			await frame()
			Input.action_release("interact")
			await frame()
			check(level.mechanisms[point[1]].opened,"detour seal "+str(point[1]))
			if not level.mechanisms[point[1]].opened: return false
		elif not await go(point): return false
	release()
	return true

func routes() -> void:
	await setup(Vector2(5910,420))
	leftward = 0
	var palace = [[6250,360,true],[6700,420,false],[7040,800,false],[6880,760,true],[6450,800,false],["seal",1],
		[6700,800,false],[6890,760,true],[7100,800,false],[7380,800,false],[7580,680,true],[7830,560,true],[8090,440,true],
		[7800,330,true],[7710,330,false],[7480,210,true],["seal",2],[7770,330,false],[8090,440,false],[8600,680,false],[8830,800,false]]
	check(await follow(palace),"new folded palace route and ship connection")
	check(leftward>1000,"palace includes meaningful leftward detours")
	await setup(Vector2(10760,680))
	check(await go([10890,680,false]),"translated ferry boarding")
	var carried = false
	for i in 1200:
		await frame()
		if hero.dead: break
		if hero.position.x>11760 and hero.is_on_floor():
			carried = true
			break
	check(carried,"water ferry still carries to far shore")
	if carried: check(await follow([[12000,500,true],[12250,500,false]]),"ferry connects to new last maze")
	await setup(Vector2(12250,500))
	leftward = 0
	var courtyard = [[12460,500,false],[12750,620,false],[13050,500,true],[13360,380,true],[13650,260,true],
		[13420,380,false],[13240,380,false],[13000,200,true],["seal",3],[13420,380,false],[13650,260,true],[13970,500,false],[14150,700,false],[14350,620,true]]
	check(await follow(courtyard),"new last maze upper loop to boss approach")
	check(leftward>550,"last maze requires looking back and returning")
	await setup(Vector2(12750,620))
	check(await follow([[13000,820,false],[13260,820,false],[13400,700,true],[13180,500,true]]),"last maze lower branch reconnects upward")

func hazard_checks() -> void:
	await setup(Vector2(7040,800))
	var anchor = level.hazards[0]
	var hp = hero.hp
	await frame(30)
	check(hero.hp==hp and anchor.state=="windup","anchor gives a visible windup before damage")
	await frame(45)
	check(hero.hp==hp-16,"anchor damages once on impact")
	await frame(15)
	check(hero.hp==hp-16,"anchor does not repeatedly damage in one cycle")
	Input.action_press("move_left")
	await frame(15)
	release()
	check(hero.position.x<7010 and not hero.dead,"anchor recovery permits escape")
	var time_before = anchor.clock
	paused = true
	for i in 10: await process_frame
	check(anchor.clock==time_before,"hazards freeze while paused")
	paused = false
	await setup(Vector2(9585,860))
	var vortex = level.hazards[1]
	vortex.clock = 1.2
	hp = hero.hp
	await frame(40)
	check(hero.hp==hp-10,"vortex center causes one light hit")
	check(absf(hero.position.x-9620)<35,"vortex briefly draws an idle hero inward")
	Input.action_press("move_left")
	for i in 70:
		await frame()
		if hero.position.x<9508: break
	release()
	await frame(5)
	check(hero.position.x<9515 and not hero.dead,"moving against vortex escapes safely")
	await frame(130)
	check(vortex.current_for(hero)==Vector2.ZERO,"vortex suction expires")
	await setup(Vector2(9620,860))
	vortex = level.hazards[1]
	vortex.clock = 1.3
	Input.action_press("jump")
	await frame()
	Input.action_release("jump")
	await frame(18)
	check(hero.position.y<770 and vortex.current_for(hero)==Vector2.ZERO,"jumping leaves the suction layer")
	# HUD state: two ready skills out of three, then a fully recovered row.
	hero.cooldowns.dash = 3
	await frame(2)
	check(game.readiness_text.text.contains("2 / 3") and game.status_frame.skill_states==[0,1,1,-1,-1],"HUD clearly counts ready learned skills")

func connectors() -> void:
	await setup(Vector2(10060,620))
	check(await follow([[10540,800,false],[10760,680,true]]),"new descending ship exit connects to ferry shore")
	for stage in level.stages.slice(4,8):
		for enemy in stage.enemies:
			var p = Vector2(enemy.position[0],enemy.position[1])
			var ray = PhysicsRayQueryParameters2D.create(p-Vector2(0,5),p+Vector2(0,12),1)
			check(not level.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(),stage.name+" "+enemy.kind+" on valid ground")
	await setup(Vector2(13880,820))
	await frame(65)
	var chunk_ok = level.scenery_chunks.any(func(c): return c.visible and c.surfaces.any(func(t): return t.rect.position==Vector2(12920,820)))
	check(hero.is_on_floor() and chunk_ok,"long lower gallery remains rendered at its far end")
	level.begin_boss_fight()
	level.boss.set_physics_process(false)
	check(level.boss.position.x>level.boss_left and level.boss.position.x<level.boss_right,"boss translation lands inside the new arena")
	var session = root.get_node("Session")
	session.checkpoint.level_id = "level_02"
	var saved = session.complete_level()
	var landing = session.checkpoint.spawn
	check(saved and Vector2(landing[0],landing[1])==Vector2(15400,620),"completion uses translated shrine position")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var session = root.get_node("Session")
	session.profile.level = 7
	session.profile.cleared_levels = ["level_01"]
	session.profile.learned_skills = ["dash","lantern_wheel","tidal_spin","lamp_mark"]
	if "--maze-connectors" in OS.get_cmdline_user_args(): await connectors()
	elif "--maze-routes" in OS.get_cmdline_user_args(): await routes()
	else: await hazard_checks()
	print("UPDATE RESULT ",checks," checks; failures=",failed)
	root.get_node("GameAudio").quit_game(0 if failed.is_empty() else 1)
