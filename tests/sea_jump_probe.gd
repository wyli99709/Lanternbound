extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count: await physics_frame

func tap() -> void:
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var session = root.get_node("Session")
	session.profile.cleared_levels = ["level_01"]
	game.start_run("level_02")
	var level = game.level
	level.set_physics_process(false)
	level.wall(Vector2(1500,-950),Vector2(3000,100),level)
	var hero = level.player
	var rows: Array = []
	for mode in ["single","double_height","double_range"]:
		hero.position = Vector2(160,-1000)
		hero.velocity = Vector2.ZERO
		hero.clear_action()
		await frames(10)
		Input.action_press("move_right")
		await frames(12)
		var start = hero.position
		var highest = start.y
		await tap()
		var jumped_again = false
		for i in 150:
			await physics_frame
			highest = minf(highest,hero.position.y)
			if mode!="single" and not jumped_again and hero.velocity.y>=(480 if mode=="double_range" else -30):
				await tap()
				jumped_again = true
			if i>5 and hero.is_on_floor(): break
		Input.action_release("move_right")
		rows.append({"mode":mode,"rise":start.y-highest,"range":hero.position.x-start.x})
	print("JUMP MEASURE ",JSON.stringify(rows))
	var file = FileAccess.open("res://validation/performance/jump_measure.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(rows,"  "))
	root.get_node("GameAudio").quit_game()
