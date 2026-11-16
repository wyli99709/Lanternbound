extends SceneTree
var game
var output = "res://validation/maze_opening/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func settle(n: int=15) -> void:
	for i in n: await process_frame

func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+file+".png")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.show_opening(false)
	var opening = game.opening_view
	opening.set_process(false)
	if "--title-only" in OS.get_cmdline_user_args():
		opening.advance(opening.duration)
		await settle()
		await shot("opening_title")
		root.get_node("GameAudio").quit_game()
		return
	if not "--visual-finish" in OS.get_cmdline_user_args():
		for i in 4:
			opening.advance(float(i*13+7)-opening.elapsed)
			await settle()
			await shot("opening_"+str(i+1))
	opening.advance(opening.duration-opening.elapsed)
	await settle()
	await shot("opening_title")
	opening.request_departure()
	await settle(2)
	var session = root.get_node("Session")
	session.profile.level = 7
	session.profile.cleared_levels = ["level_01"]
	session.profile.learned_skills = ["dash","lantern_wheel","tidal_spin","lamp_mark"]
	game.start_run("level_02")
	var level = game.level
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	level.player.set_physics_process(false)
	for lift in level.lifts: lift.frozen = true
	for hazard in level.hazards: hazard.set_physics_process(false)
	level.hazards[0].state = "windup"
	level.hazards[0].clock = 0.5
	level.hazards[0].queue_redraw()
	level.hazards[1].clock = 1.8
	level.hazards[1].queue_redraw()
	var views = [["palace_upper",Vector2(6590,420)],["palace_lower_anchor",Vector2(6880,760)],["palace_return",Vector2(7800,330)],
		["vortex",Vector2(9585,860)],["courtyard_upper",Vector2(13360,380)],["courtyard_lower",Vector2(13880,820)]]
	if "--visual-finish" in OS.get_cmdline_user_args(): views = [["vortex",Vector2(9585,860)]]
	for entry in views:
		level.player.position = entry[1]
		level.player.velocity = Vector2.ZERO
		level.player.cooldowns.dash = 2
		var framing = level.camera_framing()
		level.camera.position = framing.position
		level.camera.zoom = framing.zoom
		level.update_scenery_visibility()
		game.toast_time = 0
		await settle()
		await shot(entry[0])
	print("UPDATE REVIEW captured four story pages, title, HUD, and changed regions")
	root.get_node("GameAudio").quit_game()
