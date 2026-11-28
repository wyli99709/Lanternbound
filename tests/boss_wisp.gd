extends Node

var game
var checks := 0
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("BOSS WISP ", "PASS " if ok else "FAIL ", label)

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame

func wisps(level) -> Array:
	var found: Array = []
	for child in level.actors.get_children():
		if child.get("group") == "boss_wisp":
			found.append(child)
	return found

func run() -> void:
	Session.new_game()
	Session.begin_run()
	game.start_run("level_01")
	await frames(5)
	var level = game.level
	level.set_physics_process(false)
	level.player.set_physics_process(false)
	for enemy in level.living:
		enemy.queue_free()
	level.living.clear()
	level.active = {"id":"boss_01"}
	level.boss_started = true
	var boss = level.spawn_enemy("bamboo_guardian", Vector2(700, 620))
	boss.set_physics_process(false)
	await frames(3)
	check(boss.max_hp == 900, "level 1 boss uses the 900 HP threshold base")

	boss.take_damage(180)
	check(boss.wisp_thresholds_triggered == 1, "first 20 percent loss triggers one wave")
	check(boss.phase == "wisp_cast" and wisps(level).is_empty(), "threshold starts a stationary cast before the wisp wave")
	var cast_hp: int = boss.hp
	boss.take_damage(99)
	check(boss.hp == cast_hp, "boss ignores damage during the wisp cast")
	boss.set_physics_process(true)
	await frames(270)
	check(wisps(level).size() == 4, "a wave summons four wisps")
	var first_wave_wisps := wisps(level)
	check(first_wave_wisps[0].global_position.x < boss.global_position.x and first_wave_wisps[2].global_position.x > boss.global_position.x,
		"the wave places wisps on both boss sides")

	# Leave one wisp alive on each side so both mirrored drain effects are required.
	first_wave_wisps[0].take_damage(1)
	first_wave_wisps[2].take_damage(1)
	boss.update_wisp_waves(10.1)
	var drains := get_tree().get_nodes_in_group("soul_drains")
	check(drains.size() == 2, "survivors create one drain effect per occupied side")
	var has_left := false
	var has_right := false
	for drain in drains:
		if drain.scale.x < 0.0:
			has_left = true
		else:
			has_right = true
	check(has_left and has_right, "left drain is flipped and right drain keeps source orientation")
	var hp_before_drain: int = boss.hp
	await frames(150)
	check(boss.hp == hp_before_drain + 65, "each surviving wisp restores 20 percent of missing HP when it lands")
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/boss_wisp"))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://validation/boss_wisp/soul_drain.png")
	await frames(130)
	check(get_tree().get_nodes_in_group("soul_drains").is_empty(), "drain effects clean themselves up")

	# Cross the next threshold and destroy every wisp before the timeout.
	boss.take_damage(245)
	check(boss.wisp_thresholds_triggered == 2, "the next 20 percent loss triggers the next wave")
	await frames(270)
	var second_wave_wisps := wisps(level)
	check(second_wave_wisps.size() == 4, "each threshold creates a fresh four-wisp wave")
	for wisp in second_wave_wisps:
		wisp.take_damage(1)
	boss.update_wisp_waves(10.1)
	check(get_tree().get_nodes_in_group("soul_drains").is_empty(), "no drain starts when every wisp is defeated")

	print("BOSS WISP RESULT: ", checks, " checks, ", failures, " failures")
	GameAudio.quit_game(0 if failures == 0 else 1)
