extends SceneTree
var game
var session
var results: Array = []
var failures: Array = []
var checks = 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/feedback_20261101_r2"))
	call_deferred("run")

func frames(n: int) -> void:
	for i in n: await physics_frame

func release() -> void:
	for action in ["move_right","move_left","jump"]: Input.action_release(action)

func check(ok: bool, name_: String) -> void:
	checks+=1
	print("PLAYTEST ","PASS " if ok else "FAIL ",name_)
	if not ok: failures.append(name_)

func click_button(b: Button) -> void:
	var location = b.global_position+Vector2(b.size.x*0.7,b.size.y*0.5)
	var motion = InputEventMouseMotion.new()
	motion.position = location
	motion.global_position = location
	root.push_input(motion,true)
	await process_frame
	await process_frame
	for pressed in [true,false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = location
		event.global_position = location
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame
		await process_frame
	await process_frame

func surface(x: float):
	return root.get_node("DB").level.surfaces.filter(func(s): return s.rect[0]==x)[0]

func fresh():
	release()
	game.close_overlay()
	game.start_run("level_02")
	var level = game.level
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	return level

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	session = root.get_node("Session")
	session.profile.cleared_levels = ["level_01"]
	for entry in [["intro",450,0,470],["intro_upper",760,470,780],["palace_entry",2160,1450,2180],["reported_wreck",3250,2900,3200],["wreck_lower_beam",9100,8700,9040],["wreck_upper_beam",9440,9040,9370],["lower_branch",9720,9480,9740],["courtyard",12900,12500,12920]]:
		var level = fresh()
		var hero = level.player
		var floor_y: float = surface(entry[2]).rect[1]
		var target = surface(entry[3]).rect
		hero.position = Vector2(entry[1],floor_y)
		hero.velocity = Vector2.ZERO
		await frames(8)
		Input.action_press("move_right")
		Input.action_press("jump")
		await frames(1)
		Input.action_release("jump")
		var landed = false
		var minimum_y = floor_y
		for tick in 180:
			await frames(1)
			minimum_y = minf(minimum_y,hero.position.y)
			if hero.dead: break
			if tick>8 and hero.is_on_floor():
				landed = absf(hero.position.y-target[1])<3 and hero.position.x>=target[0]-18
				break
		release()
		var row = {"case":entry[0],"rise_required":floor_y-target[1],"landed":landed,"dead":hero.dead,"position":[hero.position.x,hero.position.y],"rise_actual":floor_y-minimum_y}
		results.append(row)
		print("PLAYTEST SINGLE ",JSON.stringify(row))
		if not landed: failures.append(entry[0])
	var before = "--before" in OS.get_cmdline_user_args()
	var file = FileAccess.open("res://validation/feedback_20261101_r2/jumps_"+("before" if before else "after")+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(results,"  "))
	print("PLAYTEST SINGLE RESULT failures=",failures)
	if before:
		root.get_node("GameAudio").quit_game()
		return
	# Check the actual camera transform while standing still before a drop.
	for entry in [[Vector2(9630,560),Vector2(9630,860)],[Vector2(6590,420),Vector2(7040,800)],[Vector2(10890,680),Vector2(11920,500)]]:
		var level = fresh()
		level.player.position = entry[0]
		level.player.velocity = Vector2.ZERO
		await frames(110)
		var screen = level.get_canvas_transform()*entry[1]
		var viewport_size = root.get_visible_rect().size
		print("PLAYTEST CAMERA landing=",entry[1]," screen=",screen," viewport=",viewport_size," zoom=",level.camera.zoom)
		check(screen.y>0 and screen.y<viewport_size.y*0.87 and screen.x>20 and screen.x<viewport_size.x-20,"landing visible before walking off "+str(entry[0]))
	# These fixtures use normal menu callbacks and real mouse events.
	session.profile.cleared_levels = ["level_01","level_02"]
	session.commit()
	game.show_menu()
	await process_frame
	check(game.menu_buttons.size()==9,"seven main feature actions plus new journey and exit")
	check(["equipment","skills","camp","tasks","achievements","shop","codex"].all(func(id): return game.menu_buttons[id].atlas!=null),"all seven painted feature plaques loaded")
	var saved_profile = session.profile.duplicate(true)
	await click_button(game.menu_buttons["new"])
	check(is_instance_valid(game.overlay) and session.profile==saved_profile,"new journey opens confirmation without replacing profile")
	var cancel = game.overlay.get_children().filter(func(n): return n is Button and n.text=="保留现有旅程")
	await click_button(cancel[0])
	check(not is_instance_valid(game.overlay) and session.profile==saved_profile,"cancel preserves journey and returns to map")
	await process_frame
	await click_button(game.menu_buttons.camp)
	check(game.mode=="camp","illustrated camp button opens camp")
	game.show_menu()
	await process_frame
	await click_button(game.menu_buttons.shop)
	check(game.mode=="shop","illustrated market button opens market")
	game.show_menu()
	await process_frame
	await click_button(game.menu_buttons.codex)
	check(game.panel_open and is_instance_valid(game.overlay),"illustrated codex button opens three-lamp codex")
	session.profile.cleared_levels = []
	game.show_menu()
	await process_frame
	await click_button(game.menu_buttons.shop)
	check(game.mode=="menu" and is_instance_valid(game.overlay),"fresh journey market retains first-lamp lock")
	game.show_menu()
	await process_frame
	check(game.menu_buttons.quit.pressed.is_connected(Callable(root.get_node("GameAudio"),"quit_game")),"illustrated exit connected")
	print("PLAYTEST RESULT ",checks," UI and camera checks; failures=",failures)
	if failures.is_empty():
		print("PLAYTEST quitting through illustrated exit button")
		await click_button(game.menu_buttons.quit)
	else: root.get_node("GameAudio").quit_game(1)
