extends Node

const OUTPUT := "res://validation/awakening/original_wind/"
const Art = preload("res://scripts/golden_art.gd")
const Punch = preload("res://scripts/golden_punch.gd")

var game
var capture := false
var checks := 0
var failures := 0
var sounds: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	capture = DisplayServer.get_name() != "headless"
	GameAudio.sfx_played.connect(func(id: StringName): sounds.append(id))
	run.call_deferred()


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("AWAKENING ", "PASS " if ok else "FAIL ", label)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	key(code, true)
	await ticks(2)
	key(code, false)


func screenshot(path: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		var error := get_viewport().get_texture().get_image().save_png(OUTPUT + path)
		if error != OK:
			push_error("Could not save " + path)


func upgrades(branch: Node) -> Array[Button]:
	var result: Array[Button] = []
	for node in branch.get_children():
		if node is Button and node.text.begins_with("修习 ·"):
			result.append(node)
		result.append_array(upgrades(node))
	return result


func prepare_profile() -> void:
	expect(Session.new_game() and Session.awakening_points() == 0, "fresh file begins at zero awakening points")
	Session.profile.level = 7
	Session.profile.materials.spirit_sand = 1000
	Session.profile.cleared_levels = ["level_01", "level_02"]
	expect(Session.upgrade_skill("dash") and Session.awakening_points() == 1,
		"an upgrade grants its point even before learning the other skills")
	for id in ["lantern_wheel", "tidal_spin", "sunfall"]:
		Session.learn_skill(id)
	expect(Session.awakening_points() == 1, "learning a skill is distinct from advancing a rank")
	var targets := {"dash": 4, "lantern_wheel": 4, "tidal_spin": 3, "sunfall": 2}
	for id in targets:
		for step in targets[id] - Session.skill_level(id):
			Session.upgrade_skill(id)
	expect(Session.load_game() and Session.awakening_points() == 9 and not Session.awakening_unlocked(),
		"saved ranks reconstruct nine points and H stays locked")


func check_journal() -> bool:
	await tap(KEY_V)
	var meter: Label = game.overlay.find_child("AwakeningPoints", true, false)
	var tab: Button = game.overlay.find_child("AwakeningTab", true, false)
	expect(is_instance_valid(meter) and meter.text == "觉醒点 9 / 10" and is_instance_valid(tab),
		"V opens the skill ledger with the meter and the awakening button")
	if not is_instance_valid(tab):
		return false
	tab.pressed.emit()
	var status: Label = game.overlay.find_child("AwakeningStatus", true, false)
	expect(is_instance_valid(status) and status.text == "还需 1 点解锁", "the awakening page shows the remaining point")
	await screenshot("awakening_locked.png")
	var back: Button = game.overlay.find_child("SkillsTab", true, false)
	if not is_instance_valid(back):
		return false
	back.pressed.emit()
	var buttons := upgrades(game.overlay)
	if buttons.is_empty():
		return false
	buttons.back().pressed.emit()
	meter = game.overlay.find_child("AwakeningPoints", true, false)
	expect(Session.awakening_unlocked() and meter.text == "觉醒点 10 / 10",
		"the existing upgrade button grants the tenth point and unlocks automatically")
	await screenshot("skills.png")
	tab = game.overlay.find_child("AwakeningTab", true, false)
	tab.pressed.emit()
	status = game.overlay.find_child("AwakeningStatus", true, false)
	expect(status.text == "已解锁" and Session.load_game() and Session.awakening_points() == 10
		and Session.awakening_unlocked(), "the unlocked page and save agree")
	await screenshot("awakening.png")
	game.close_overlay()
	return true


func run() -> void:
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT + "frames"))
	prepare_profile()
	game.start_run()
	await ticks(9)
	var field = game.level
	var hero = field.player
	await tap(KEY_H)
	expect(hero.state == "idle" and hero.cooldowns.golden_avatar == 0.0, "physical H respects the nine point gate")
	if capture:
		await ticks(370)
	if not await check_journal():
		GameAudio.quit_game(1)
		return
	await ticks(2)
	expect(game.field_hud.slots.has_all(["sunfall", "golden_avatar"])
		and game.status_frame.skill_states == [1, 1, 1, 1, 1], "L and H have separate ready slots")
	await tap(KEY_L)
	expect(hero.state == "sunfall" and hero.cooldowns.sunfall > 0.0 and hero.cooldowns.golden_avatar == 0.0,
		"physical L activates Sunfall only")
	await ticks(118)
	field.set_physics_process(false)
	hero.position = Vector2(575, 620)
	hero.facing = 1
	var near_right = target(field, Vector2(781, 620))
	var near_left = target(field, Vector2(427, 620))
	var outside = target(field, Vector2(1449, 620))
	await ticks(5)
	await cast(hero, [near_right, near_left, outside])
	await check_punch_front("level_01", hero)
	for id in ["level_02", "level_03"]:
		await check_ground(id)
	print("AWAKENING: ", checks, " checks, ", failures, " failures")
	GameAudio.quit_game(0 if failures == 0 else 1)


func target(field, at: Vector2):
	var enemy = field.spawn_enemy("wood_puppet", at, 1800)
	enemy.set_physics_process(false)
	return enemy


func cast(hero, targets: Array) -> void:
	var movements := {19: KEY_D, 33: 0, 37: KEY_A, 59: 0, 70: KEY_D, 89: 0,
		100: KEY_A, 119: 0, 132: KEY_D, 154: 0}
	var holding: Key = 0
	var faces: Array[int] = []
	var all_poses := {}
	var following := true
	var keeps_shot_direction := false
	var initial_x: float = hero.position.x
	var min_x := initial_x
	var max_x := initial_x
	var recorded_hits := [[], [], []]
	var health: Array = [targets[0].hp, targets[1].hp, targets[2].hp]
	var first_sound := sounds.size()
	await screenshot("frames/000.png")
	key(KEY_H, true)
	for frame in range(1, 221):
		await ticks(1)
		if frame == 2:
			key(KEY_H, false)
			expect(hero.state == "golden_avatar" and hero.cooldowns.sunfall > 0.0
				and hero.cooldowns.golden_avatar > 33.9, "physical H casts while L is on its independent cooldown")
		if movements.has(frame):
			if holding != 0:
				key(holding, false)
			holding = movements[frame]
			if holding != 0:
				key(holding, true)
		if frame == 45 and not capture:
			var hp: int = hero.hp
			expect(hero.take_damage(1) and hero.hp == hp - 1 and hero.state == "golden_avatar",
				"the formed avatar withstands stagger and takes damage")
		if frame == 64 and not capture:
			var time: float = hero.action_time
			game.open_awakening()
			await ticks(4)
			expect(get_tree().paused and hero.action_time == time, "the heart page pauses the cast")
			game.close_overlay()
		if is_instance_valid(hero.awakening.view):
			var view: Node2D = hero.awakening.view
			all_poses[view.pose_frame] = true
			following = following and view.global_position.is_equal_approx(hero.global_position)
			min_x = minf(min_x, hero.position.x)
			max_x = maxf(max_x, hero.position.x)
			var released: int = hero.awakening.released
			if released > faces.size():
				faces.append(hero.awakening.strike_facing)
			if released == 1 and hero.action_time < 0.68 and hero.facing == -1:
				keeps_shot_direction = view.face == 1 and hero.awakening.strike_facing == 1
		for index in targets.size():
			if targets[index].hp < health[index]:
				recorded_hits[index].append(health[index] - targets[index].hp)
				health[index] = targets[index].hp
		if capture and frame % 2 == 0:
			await screenshot("frames/%03d.png" % frame)
	expect(all_poses.size() == Art.Pose.size(), "all eight custom poses appear during the sequence")
	expect(following and max_x - min_x > 62.0, "the avatar follows real horizontal movement")
	expect(faces == [1, -1, 1, -1, 1] and keeps_shot_direction,
		"each new punch follows the new direction and a launched punch keeps its direction")
	expect(recorded_hits[0].size() == 3 and recorded_hits[1].size() == 2 and recorded_hits[2].is_empty(),
		"all five moving pulses hit the correct side, once per target, inside their reach")
	expect(not recorded_hits[0].is_empty() and recorded_hits[0][-1] == recorded_hits[0].max(),
		"the last hit is the strongest")
	expect(hero.state == "idle" and not is_instance_valid(hero.awakening.view), "the avatar clears after recovery")
	var sequence := sounds.slice(first_sound)
	expect(sequence.count(&"avatar_summon") == 1 and sequence.count(&"avatar_punch") == 4
		and sequence.count(&"avatar_finisher") == 1, "the summon and five releases emit their audio")
	await tap(KEY_H)
	expect(hero.state == "idle" and hero.cooldowns.golden_avatar > 28.0,
		"pressing H again respects the independent cooldown")


func check_ground(chapter: String) -> void:
	game.start_run(chapter)
	await ticks(12)
	var hero = game.level.player
	expect(hero.is_on_floor(), chapter + " begins on terrain")
	await tap(KEY_H)
	key(KEY_D, true)
	await ticks(36)
	key(KEY_D, false)
	expect(hero.state == "golden_avatar" and hero.awakening.released == 1 and hero.visual.visible,
		chapter + " supports movement, visible hero and first punch")
	await screenshot(chapter + "_straight.png")
	await ticks(51)
	await screenshot(chapter + "_uppercut.png")
	await ticks(29)
	await screenshot(chapter + "_slam.png")
	await ticks(37)
	await screenshot(chapter + "_finisher.png")
	await ticks(49)
	expect(hero.state == "idle" and not is_instance_valid(hero.awakening.view),
		chapter + " completes all stages and releases the avatar")
	await check_punch_front(chapter, hero)


func check_punch_front(chapter: String, hero) -> void:
	var field = hero.arena
	field.set_physics_process(false)
	for enemy in field.living:
		enemy.set_physics_process(false)
	field.clear_shots()
	var origin: Vector2 = hero.position
	var far_y := origin.y
	if chapter == "level_03":
		var entry: Array = field.settings.platforms.P01
		origin = Vector2(float(entry[0]) + 25.0, float(entry[2]) - 0.1)
		far_y = float(field.settings.platforms.P02[2])
	elif chapter == "level_02":
		var spawn: Array = DB.level.spawn
		origin = Vector2(spawn[0], spawn[1] - 0.1)
		far_y = origin.y
	hero.position = origin
	hero.velocity = Vector2.ZERO
	hero.facing = 1
	hero.cooldowns.golden_avatar = 0.0
	var near_enemy = target(field, origin + Vector2(362.0, 0.0))
	var outside = target(field, Vector2(origin.x + 585.0, far_y))
	await ticks(18)
	var near_shape: CollisionShape2D = near_enemy.hurtbox.get_child(0)
	var near_box := near_shape.shape as RectangleShape2D
	var hurt_edge := near_shape.global_position.x - near_box.size.x * 0.5
	var starting_hp: int = near_enemy.hp
	await tap(KEY_H)
	var wave: Node2D
	var saw_before := false
	var aligned := false
	var hit_at := 0.0
	var tip_at_hit := 0.0
	for i in 43:
		await ticks(1)
		if not is_instance_valid(wave):
			for node in field.get_children():
				if node.get_script() == Punch and not node.target_hit:
					wave = node
					break
		if not is_instance_valid(wave) or hero.awakening.released != 1:
			continue
		var tip := wave.global_position.x + Punch.front_at(wave.fist, wave.move, wave.age).x
		if near_enemy.hp == starting_hp and tip < hurt_edge:
			saw_before = true
		if near_enemy.hp < starting_hp:
			hit_at = hero.action_time
			tip_at_hit = tip
			aligned = tip >= hurt_edge and is_equal_approx(hero.global_position.x, origin.x)
			break
	print("WAVE TRACE ", chapter, " HP ", starting_hp, " -> ", near_enemy.hp,
		", first hit at %.3fs" % hit_at, ", target edge %.1f" % hurt_edge, ", visible front %.1f" % tip_at_hit,
		", outside HP ", outside.hp)
	expect(saw_before and aligned and outside.hp == 1800, chapter + " damage starts when the punch front reaches the target")
	await ticks(178)
