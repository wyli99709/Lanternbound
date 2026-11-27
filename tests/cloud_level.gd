extends SceneTree

const ROUTE := [
	["P02", 467, 623, 2], ["P03", 605, 445, 2], ["P04", 495, 651, 2],
	["P05", 731, 887, 2], ["P06", 838, 682, 2], ["P07", 752, 908, 2],
	["P08", 830, 670, 2], ["P09", 464, 312, 2], ["P10", 495, 642, 2],
	["P11", 791, 947, 2], ["P12", 886, 730, 2], ["P13", 497, 341, 2],
	["P14", 405, 565, 2], ["P15", 782, 938, 2], ["P16", 886, 739, 2],
	["P17", 644, 488, 2], ["P18", 538, 698, 2], ["P19", 775, 931, 2],
	["P20", 882, 722, 2], ["P21", 676, 832, 2], ["P22", 821, 977, 2],
	["P23", 922, 762, 2], ["P24", 659, 659, 2],
]
const INPUTS := ["move_left", "move_right", "jump", "attack", "dash", "lantern_wheel", "tidal_spin", "cloud_descend"]

var game
var session
var level
var hero
var checks := 0
var failures := 0
var visual := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("CLOUD ", "PASS " if ok else "FAIL ", detail)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func release() -> void:
	for action in INPUTS:
		Input.action_release(action)

func bind_level() -> void:
	level = game.level
	hero = level.player

func move_to(x: float, tolerance := 5.0) -> void:
	for i in 250:
		release()
		if hero.dead or absf(hero.position.x - x) <= tolerance:
			return
		Input.action_press("move_right" if hero.position.x < x else "move_left")
		await physics_frame
	release()

func jump_to(id: String, x: float, jumps: int) -> bool:
	var sent := 0
	for i in 140:
		release()
		if hero.dead:
			break
		if sent > 0 and level.floor_platform(hero) == level.platforms[id]:
			return true
		var destination = level.platforms[id]
		var landing_x := x
		if destination.style == "moving":
			landing_x = clampf(hero.position.x, destination.left() + 55.0, destination.right() - 55.0)
		var dx: float = landing_x - hero.position.x
		if absf(dx) > 7.0:
			Input.action_press("move_right" if dx > 0.0 else "move_left")
		if sent == 0 and hero.is_on_floor() or sent == 1 and jumps == 2 and hero.jump_count == 1 and hero.velocity.y >= -15.0:
			Input.action_press("jump")
			sent += 1
		await physics_frame
	release()
	print("CLOUD jump ", id, " at ", hero.position)
	return false

func follow_step(route: Array, jumps_override := 0) -> bool:
	var id: String = route[0]
	var jumps: int = route[3] if jumps_override == 0 else jumps_override
	if id == "P09":
		# Board the moving deck while it crosses the fixed P08 staging position.
		await move_to(600.0)
		for i in 900:
			release()
			if hero.dead or level.floor_platform(hero) != level.platforms.P08:
				return false
			var moving = level.platforms.P09
			if moving.left() < hero.position.x - 80.0 and moving.right() > hero.position.x + 80.0:
				return await jump_to(id, hero.position.x, 2)
			await physics_frame
		return false
	if level.floor_platform(hero) == level.platforms.P09:
		# Ride to the next deck before jumping. No platform phase is overridden.
		for i in 900:
			release()
			if hero.dead or level.floor_platform(hero) != level.platforms.P09:
				return false
			if hero.position.x >= 630.0 and hero.position.x <= 820.0:
				return await jump_to(id, clampf(hero.position.x, 640.0, 810.0), 2)
			await physics_frame
		return false
	await move_to(route[1])
	return await jump_to(id, route[2], jumps)

func capture(id: String) -> void:
	if not visual:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.save_png("res://validation/cloud/" + id + ".png")

func remove_encounter_fixture() -> void:
	# Test the climb with the real hero and collisions. Combat timing is exercised separately.
	for enemy in level.living.duplicate():
		enemy.take_damage(enemy.hp)

func key_event(key: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func tap_drop() -> void:
	release()
	key_event(KEY_S, true)
	await frames(2)
	key_event(KEY_K, true)
	await frames(2)
	key_event(KEY_K, false)
	key_event(KEY_S, false)

func descend_summit() -> bool:
	var cleared_before: Array = level.cleared.duplicate()
	await tap_drop()
	for i in 120:
		await physics_frame
		if level.floor_platform(hero) == level.platforms.P23:
			check(level.cleared == cleared_before and not level.boss_started,
				"S+K returns to uncleared combat without advancing or resetting progress")
			check(not level.summit_ground.visible, "the summit base reveals the lower route after dropping through")
			return true
	return false

func climb() -> bool:
	check(level.platforms.size() == 26 and level.living.size() == 5, "26 platforms and first five enemies")
	check("level_03_rest" in session.profile.shop_flags, "first resting point unlocks spirit gear")
	await capture("01_entrance")
	var start_sand: int = session.profile.materials.spirit_sand
	var enemy = level.living[0]
	enemy.take_damage(enemy.hp)
	var rewarded: int = session.profile.materials.spirit_sand
	hero.fall_into_abyss()
	await frames(4)
	check(game.mode == "dead" and rewarded > start_sand, "fall shows retry and keeps earned reward")
	game.retry()
	bind_level()
	await frames(7)
	check(level.floor_platform(hero) == level.platforms.P01 and level.living.size() == 5, "retry restores the current encounter at P01")
	level.living[0].take_damage(level.living[0].hp)
	check(session.profile.materials.spirit_sand == rewarded, "same enemy pays once per run")
	var encounter_counts := [5, 6, 6, 7]
	var seen := 1
	for route: Array in ROUTE:
		if not level.active.is_empty() and level.active.id != "cloud_crown":
			remove_encounter_fixture()
		var landed := await follow_step(route)
		check(landed, "climb lands on " + route[0])
		if not landed:
			return false
		await frames(3)
		if route[0] in ["P06", "P14", "P20"]:
			check(level.living.size() == encounter_counts[seen], "encounter %d activates on its entry deck" % (seen + 1))
			seen += 1
			if route[0] == "P14":
				await capture("02_mid_cliffs")
		if route[0] == "P20":
			# Preserve one live bird while testing the return from the summit.
			for i in range(0, level.living.size() - 1):
				var mob = level.living[0]
				mob.take_damage(mob.hp)
			level.living[0].set_physics_process(false)
	check(not level.boss_started and level.objective_text() == "清理剩余小怪", "landing on P24 with a live bird never starts the boss")
	check(level.summit_ground.visible, "landing on the summit enables its continuous cloud foundation")
	check(await descend_summit(), "S+K drops through P24 onto P23")
	remove_encounter_fixture()
	check(level.cleared.size() == 4 and not level.boss_started, "clearing below the summit does not spawn the boss")
	await move_to(659)
	return await jump_to("P24", 659, 2)

func clear_and_save() -> void:
	await frames(68)
	check(is_instance_valid(level.boss) and level.boss.hp == 3600, "all four cleared, then landed: boss arrives on P24")
	await tap_drop()
	await frames(4)
	check(level.floor_platform(hero) == level.summit and hero.position.y < 2.0,
		"S+K cannot drop out of an active boss fight")
	var summit_floor_screen_y: float = 360.0 + (level.summit.position.y - level.camera.position.y) * level.camera.zoom.y
	check(level.summit_ground.visible and summit_floor_screen_y > 570.0 and summit_floor_screen_y < 620.0,
		"the grounded summit composition places the arena near the viewport bottom")
	var world_half := 640.0 / float(level.camera.zoom.x)
	check(level.camera.position.x - world_half < level.boss_left and level.camera.position.x + world_half > level.boss_right,
		"summit camera includes both ends of the continuous arena")
	await capture("03_summit")
	hero.take_damage(hero.hp)
	await frames(4)
	check(game.mode == "dead", "boss defeat shows retry screen")
	game.retry()
	bind_level()
	await frames(7)
	check(level.cleared.size() == 4 and level.floor_platform(hero) == level.platforms.P23 and level.living.is_empty(), "boss retry preserves all clears and starts on P23")
	check(await jump_to("P24", 659, 2), "retry can re-enter P24 by double jump")
	await frames(65)
	var boss = level.boss
	var storm_forced := false
	var captured: Array[String] = []
	for i in 3600:
		# Leave the boss scheduler live and observe every move. The separate input-only
		# fight exercises damage and movement. This fixture checks saves and presentation.
		hero.invulnerable = 2.0
		if visual and boss.state == "strike" and not boss.move_name in captured:
			var capture_frame: float = 0.15 if boss.move_name in ["ram", "curtain"] else 0.04
			if boss.state_time >= capture_frame:
				captured.append(boss.move_name)
				await capture("attack_" + boss.move_name)
		if not storm_forced and boss.moves_seen.size() == 3:
			boss.take_damage(2350)
			storm_forced = true
		if boss.phase == 2 and boss.moves_seen.has("crosswind") and (not visual or "crosswind" in captured):
			break
		await physics_frame
	check(boss.phase == 2 and boss.moves_seen.size() == 4, "all four new attacks occur across two phases")
	boss.take_damage(10000)
	await frames(35)
	check(game.mode == "finishing", "boss final blow plays before the portal")
	await capture("05_final_blow")
	await frames(145)
	check(level.lantern.lit and not is_instance_valid(game.world_ceremony) and is_instance_valid(level.exit_portal), "boss result restores the summit and a gold portal without lamp collection")
	await capture("06_portal")
	hero.position = level.exit_portal.position+Vector2(-30,-2)
	await frames(36)
	var enter_portal := InputEventKey.new()
	enter_portal.physical_keycode = KEY_W
	enter_portal.keycode = KEY_W
	enter_portal.pressed = true
	Input.parse_input_event(enter_portal)
	await frames(1)
	var portal_release = enter_portal.duplicate()
	portal_release.pressed = false
	Input.parse_input_event(portal_release)
	await frames(24)
	check(game.mode == "clear" and game.ending_view.index == 2 and session.has_cleared("level_03") and not session.has_lamp("level_03"), "third chapter enters grading through nearby W, with lamp waiting in Tasks")
	await capture("07_result")
	var save := JSON.parse_string(FileAccess.get_file_as_string(session.save_path)) as Dictionary
	check("level_03" in save.profile.cleared_levels and save.checkpoint.boss_defeated, "clear writes to disk")
	var exit := InputEventKey.new()
	exit.physical_keycode = KEY_W
	exit.pressed = true
	Input.parse_input_event(exit)
	await frames(3)
	check(game.mode == "menu" and game.map_buttons.has("level_03"), "W returns to the journey map")

func run() -> void:
	visual = DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/cloud"))
	session = root.get_node("Session")
	session.save_path = "res://validation/cloud/verification.json"
	session.presentation_path = "res://validation/cloud/presentation.json"
	session.presentation.opening_seen = true
	session.new_game()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var map = game.ui.get_node("JourneyMap")
	game.map_buttons.level_03.pressed.emit()
	check(not map.enter_button.visible, "third chapter is locked on the journey map before clearing the sea")
	session.profile.cleared_levels = ["level_01", "level_02"]
	session.profile.level = 7
	session.commit()
	game.show_menu()
	map = game.ui.get_node("JourneyMap")
	game.map_buttons.level_03.pressed.emit()
	check(map.enter_button.visible, "third chapter opens through the real map button")
	map.enter_button.pressed.emit()
	bind_level()
	await frames(8)
	if await climb():
		await clear_and_save()
	else:
		check(false, "continuous climbing route")
	release()
	print("CLOUD ", checks, " checks, ", failures, " failures")
	root.get_node("GameAudio").quit_game(0 if failures == 0 else 1)
