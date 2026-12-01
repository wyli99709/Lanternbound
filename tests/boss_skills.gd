extends Node

## Verifies all three Bamboo Guardian skills (wisp_cast, mortar, slam) and
## captures rendered gameplay screenshots into validation/boss_skills/ when not headless.

var game
var checks := 0
var failures := 0
var sfx_seen: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameAudio.sfx_played.connect(func(id: StringName) -> void: sfx_seen[id] = int(sfx_seen.get(id, 0)) + 1)
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("BOSS SKILLS ", "PASS " if ok else "FAIL ", label)

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/boss_skills"))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://validation/boss_skills/" + name + ".png")

func run() -> void:
	Session.new_game()
	Session.begin_run()
	game.start_run("level_01")
	await frames(5)
	var level = game.level
	level.active = {"id": "boss_01"}
	level.boss_started = true
	level.lock_bounds(Vector2(8000, 9100))
	level.player.position = Vector2(8320, 620)
	level.player.set_physics_process(false)
	var boss = level.spawn_enemy("bamboo_guardian", Vector2(8730, 620))
	level.boss = boss
	level.camera.position = Vector2(8550, 360)
	await frames(4)

	# 1. Skill 1: Wisp Cast (sigil + pose + wisps + pop)
	check(game.boss_title.text == "竹甲守卫", "top UI boss title shows Bamboo Guardian for stage 1")
	boss.take_damage(180)
	check(boss.phase == "wisp_cast", "wisp cast triggers at 20% threshold")
	check(get_tree().get_nodes_in_group("boss_sigil_vfx").size() == 1, "ground sigil spawns beneath boss")
	check(is_instance_valid(game.boss_bar_thresholds) and game.boss_bar_thresholds.thresholds.size() == 4 and game.boss_bar_thresholds.size.x >= 400.0, "top UI boss bar renders 4 wisp threshold boundary lines")
	await frames(45)
	await capture("01_wisp_windup_sigil")
	await frames(75)
	await capture("02_wisp_summon_sigil")
	await frames(55)
	var wisps: Array = []
	for c in level.actors.get_children():
		if c.get("group") == "boss_wisp":
			wisps.append(c)
	check(wisps.size() == 4, "wisp cast summons 4 sprite wisps")
	var wisp_start_x: float = wisps[2].global_position.x
	await frames(18)
	check(wisps[2].global_position.x > wisp_start_x + 5.0, "wisps actively flee away from the player")
	wisps[0].take_damage(1)
	await frames(4)
	await capture("03_wisp_wave_and_pop")

	# Verify heavy burst crossing multiple thresholds never queues an endless wisp_cast loop
	for c in level.actors.get_children():
		if c.get("group") == "boss_wisp":
			c.queue_free()
	boss.wisp_waves.clear()
	boss.phase = "wait"
	boss.take_damage(420)
	check(boss.phase == "wisp_cast" and boss.wisp_thresholds_triggered >= 3, "heavy burst triggers single wisp cast cleanly")
	await frames(170)
	check(boss.phase != "wisp_cast", "boss exits wisp_cast back to combat instead of looping")

	# 2. Skill 2: Bamboo Mortar (cannon poses + telegraph + parabolic arc + burst)
	for c in level.actors.get_children():
		if c.get("group") == "boss_wisp":
			c.queue_free()
	boss.wisp_waves.clear()
	var prev_hp: int = boss.hp
	boss.hp = boss.max_hp
	boss.phase = "windup"
	boss.move_name = "mortar"
	boss.mortar_aimed = false
	boss.slam_wave_spawned = false
	boss.phase_time = float(boss.config.mortar.windup)
	await frames(32)
	check(boss.mortar_aimed, "mortar aims and spawns ground telegraph during windup")
	check(level.shots.get_child_count() == 2, "phase 1 mortar fires 2 shells (+1 from baseline 1)")
	await capture("04_mortar_aim_telegraph")
	await frames(36)
	check(boss.phase == "active" and boss.move_name == "mortar", "mortar enters active fire phase")
	await frames(16)
	check(level.shots.get_child_count() >= 2, "mortar fires airborne projectiles into arena shots")
	await capture("05_mortar_flight_arc")
	await frames(54)
	await capture("06_mortar_ground_burst")
	await frames(40)
	level.clear_shots()
	boss.hp = prev_hp
	boss.phase = "windup"
	boss.move_name = "mortar"
	boss.mortar_aimed = false
	boss.phase_time = float(boss.config.mortar.windup)
	await frames(32)
	check(level.shots.get_child_count() == 3, "phase 2 mortar below 50% HP fires 3 shells (+1 from baseline 2)")
	level.clear_shots()

	# 3. Skill 3: Ground Slam & Bamboo Spike Wave (slam_windup -> slam_impact + spikes)
	level.clear_shots()
	boss.phase = "windup"
	boss.move_name = "slam"
	boss.mortar_aimed = false
	boss.slam_wave_spawned = false
	boss.facing = -1
	boss.phase_time = float(boss.config.slam.windup)
	await frames(25)
	await capture("07_slam_windup")
	await frames(26)
	check(boss.slam_wave_spawned, "slam spawns staggered bamboo spike wave on impact")
	check(level.shots.get_child_count() >= 3, "slam creates 3 spike segments")
	await frames(14)
	await capture("08_slam_impact_spikes")

	# Verify jumping player clears ground slam & spike heights cleanly
	level.player.position = Vector2(8635, 515)
	var jump_hp: int = level.player.hp
	await frames(25)
	check(level.player.hp == jump_hp, "jumping player clears slam and ground spike hitboxes")
	check(sfx_seen.has(&"boss_wisp_cast") and sfx_seen.has(&"boss_mortar_fire") and sfx_seen.has(&"boss_mortar_impact") and sfx_seen.has(&"boss_slam_spikes"), "all four custom boss skill sounds trigger properly")

	print("BOSS SKILLS RESULT: ", checks, " checks, ", failures, " failures")
	GameAudio.quit_game(0 if failures == 0 else 1)
