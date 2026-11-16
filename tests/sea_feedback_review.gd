extends SceneTree
var game
var output = "res://validation/feedback_20261101_r2/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func settle(count: int=45) -> void:
	for i in count: await process_frame

func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+name_+".png")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var session = root.get_node("Session")
	session.new_game()
	game.show_menu()
	await settle()
	await shot("menu_fresh")
	session.profile.level = 7
	session.profile.cleared_levels = ["level_01","level_02"]
	game.show_menu()
	await settle()
	await shot("menu")
	game.menu_buttons.camp.grab_focus()
	await settle(15)
	await shot("menu_focus")
	game.start_run("level_02")
	var level = game.level
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	level.player.set_physics_process(false)
	level.player.pose("idle")
	for lift in level.lifts: lift.frozen = true
	for view in [["wreck_jump",Vector2(3250,700)],["lower_landing",Vector2(8330,560)],["corridor_drop",Vector2(6850,420)],["ferry_view",Vector2(9190,680)]]:
		level.player.position = view[1]
		level.player.velocity = Vector2.ZERO
		level.player.facing = 1
		await settle(100)
		game.toast_time = 0
		await settle(2)
		await shot(view[0])
	level.player.position = Vector2(12180,620)
	level.boss = level.spawn_sea_enemy("dragon",Vector2(12560,620))
	level.boss.set_physics_process(false)
	level.active = {"id":"sea_boss"}
	level.lock_bounds(Vector2(11720,12900))
	await settle(100)
	level.boss.begin_move("jet",3.0)
	level.boss.set_physics_process(true)
	await settle(2)
	level.boss.set_physics_process(false)
	game.toast_time = 0
	await settle(12)
	await shot("boss_charge")
	level.clear_shots()
	level.boss.begin_move("columns",3.0)
	level.boss.queue_redraw()
	await settle(12)
	await shot("boss_eddy")
	print("FEEDBACK REVIEW captured menu, landings, and natural boss anticipation")
	root.get_node("GameAudio").quit_game()
