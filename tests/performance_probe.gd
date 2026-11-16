extends SceneTree
var samples: Array = []

func _initialize() -> void:
	call_deferred("run")

func measure(game, id: String, combat: bool) -> void:
	var start = Time.get_ticks_usec()
	game.start_run(id)
	print("PERF load ",id," ms=",(Time.get_ticks_usec()-start)/1000.0)
	if combat: game.level.player.position.x = 300
	for i in 60: await process_frame
	var draw_calls = 0.0
	var process_ms = 0.0
	var max_ms = 0.0
	var memory_start = Performance.get_monitor(Performance.MEMORY_STATIC)
	var draw_usec = 0.0
	var redraws = 0
	var wall_start = Time.get_ticks_usec()
	var intervals: Array = []
	var previous_tick = wall_start
	for i in 45:
		await process_frame
		var now = Time.get_ticks_usec()
		intervals.append((now-previous_tick)/1000.0)
		previous_tick = now
		draw_calls+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var ms = Performance.get_monitor(Performance.TIME_PROCESS)*1000.0
		process_ms+=ms
		max_ms = maxf(max_ms,ms)
		if id=="level_02": draw_usec+=game.level.last_draw_usec
	if id=="level_02": redraws=game.level.redraw_count
	intervals.sort()
	var row = {"level":id,"combat":combat,"draw_calls_avg":draw_calls/45,"process_ms_avg":process_ms/45,"process_ms_max":max_ms,"sea_draw_ms_avg":draw_usec/45000,"sea_redraws":redraws,"elapsed_ms":(Time.get_ticks_usec()-wall_start)/1000.0,"static_memory_mb":Performance.get_monitor(Performance.MEMORY_STATIC)/1048576,"memory_change_mb":(Performance.get_monitor(Performance.MEMORY_STATIC)-memory_start)/1048576}
	samples.append(row)
	row["frame_ms_median"] = intervals[22]
	row["frame_ms_max"] = intervals[-1]
	if id=="level_02":
		row["scenery_redraws"] = game.level.scenery_chunks.map(func(c): return c.redraw_count)
		if not combat:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://validation/performance/sea_after.png")
	print("PERF ",JSON.stringify(row))

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var session = root.get_node("Session")
	session.profile.level = 7
	session.profile.cleared_levels = ["level_01"]
	await measure(game,"level_01",false)
	await measure(game,"level_02",false)
	await measure(game,"level_02",true)
	var level = game.level
	var hero = level.player
	hero.invulnerable = 100
	hero.hp = 10000
	for id in ["lantern_wheel","tidal_spin"]: session.learn_skill(id)
	for enemy in level.living: enemy.hp = 10000
	var max_effects = 0
	var start = Time.get_ticks_msec()
	for i in 180:
		if i%30==0:
			hero.clear_action()
			hero.hurt_lock = 0
			hero.cooldowns.tidal_spin = 0
			hero.try_skill("tidal_spin")
		if i%30==15: hero.start_combo(2)
		await process_frame
		max_effects = maxi(max_effects,get_nodes_in_group("combat_effects").size())
	print("PERF effects duration_ms=",Time.get_ticks_msec()-start," max_effects=",max_effects," max_fps=",Engine.max_fps," fps_setting=",ProjectSettings.get_setting("application/run/max_fps"))
	var suffix = "after" if "--after" in OS.get_cmdline_user_args() else "before"
	var report = FileAccess.open("res://validation/performance/"+suffix+".json",FileAccess.WRITE)
	report.store_string(JSON.stringify(samples,"  "))
	report.close()
	root.get_node("GameAudio").quit_game()
