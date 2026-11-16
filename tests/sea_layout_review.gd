extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var session = root.get_node("Session")
	session.profile.cleared_levels = ["level_01"]
	game.start_run("level_02")
	var level = game.level
	level.set_physics_process(false)
	level.player.set_physics_process(false)
	for lift in level.lifts: lift.frozen = true
	var views = [
		[Vector2(350,620),Vector2(640,390)],
		[Vector2(2330,580),Vector2(2110,440)],
		[Vector2(3390,580),Vector2(3570,530)],
		[Vector2(4760,600),Vector2(4860,570)],
		[Vector2(6710,800),Vector2(6810,570)],
		[Vector2(9210,680),Vector2(9470,550)],
		[Vector2(11350,560),Vector2(11410,530)],
		[Vector2(13360,380),Vector2(13470,390)],
	]
	level.lifts[0].position = Vector2(4760,600)
	level.lifts[1].position = Vector2(11350,560)
	var measurements: Array = []
	for index in views.size():
		level.current_section = index
		level.player.position = views[index][0]
		var framing = level.camera_framing()
		level.camera.position = framing.position
		level.camera.zoom = framing.zoom
		level.update_scenery_visibility()
		game.toast_time = 0
		for i in 15: await process_frame
		var intervals: Array = []
		var previous = Time.get_ticks_usec()
		for i in 45:
			await process_frame
			var now = Time.get_ticks_usec()
			intervals.append((now-previous)/1000.0)
			previous = now
		intervals.sort()
		measurements.append({"stage":index+1,"frame_ms_median":intervals[22],"frame_ms_max":intervals[-1],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)})
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://validation/feedback_20261101/stage_"+str(index+1)+".png")
	print("LAYOUT captured eight actual 1280x720 scene previews")
	var report = FileAccess.open("res://validation/feedback_20261101/visual_performance.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(measurements,"  "))
	print("LAYOUT VIEW PERFORMANCE ",JSON.stringify(measurements))
	root.get_node("GameAudio").quit_game()
