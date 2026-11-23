extends Node

const OUTPUT := "res://validation/sunfall/"
var game
var checks := 0
var failures := 0
var capture := false
var sounds: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	capture = DisplayServer.get_name() != "headless"
	GameAudio.sfx_played.connect(func(id: StringName): sounds.append(id))
	run.call_deferred()


func expect(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("SUNFALL ", "PASS " if ok else "FAIL ", reason)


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


func capture_frame(path: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		var saved := get_viewport().get_texture().get_image().save_png(OUTPUT + path)
		if saved != OK:
			push_error("Could not save " + path)


func learn_buttons(parent: Node) -> Array[Button]:
	var matches: Array[Button] = []
	for child in parent.get_children():
		if child is Button and child.text == "免费学习":
			matches.append(child)
		matches.append_array(learn_buttons(child))
	return matches


func run() -> void:
	Session.new_game()
	Session.profile.level = 5
	Session.profile.skill_levels.erase("sunfall")
	expect(Session.commit(), "saved a profile with the older skill list")
	Session.load_game()
	expect(Session.skill_level("sunfall") == 0, "older save loads with the new skill locked")
	expect(not Session.learn_skill("sunfall"), "level five cannot learn the ultimate")
	game.start_run()
	await ticks(6)
	var field = game.level
	var hero = field.player
	key(KEY_P, true)
	await ticks(2)
	key(KEY_P, false)
	expect(hero.state == "idle" and hero.cooldowns.sunfall == 0.0, "physical P respects the lock")
	if capture:
		await ticks(365)

	Session.profile.level = 6
	Session.profile.cleared_levels = ["level_01", "level_02"]
	Session.learn_skill("lantern_wheel")
	Session.learn_skill("tidal_spin")
	key(KEY_V, true)
	await ticks(1)
	key(KEY_V, false)
	expect(game.panel_open and get_tree().paused, "physical V opens the skill panel")
	var buttons := learn_buttons(game.overlay) if is_instance_valid(game.overlay) else []
	expect(buttons.size() == 1 and not buttons[0].disabled, "the fourth skill is available to learn")
	if buttons.is_empty():
		GameAudio.quit_game(1)
		return
	var sand: int = int(Session.profile.materials.spirit_sand)
	buttons[0].pressed.emit()
	Session.load_game()
	expect(Session.skill_level("sunfall") == 1 and Session.profile.materials.spirit_sand == sand,
		"free learning persists through reload")
	await capture_frame("skills.png")
	game.close_overlay()
	await ticks(2)
	expect(game.field_hud.slots.has("sunfall") and game.status_frame.skill_states == [1, 1, 1, 1, -1],
		"skill slot and readiness pips include P")

	field.set_physics_process(false)
	hero.position = Vector2(555.0, 620.0)
	var ahead = training_target(field, hero.position + Vector2(108.0, 0.0))
	var behind = training_target(field, hero.position + Vector2(-101.0, 0.0))
	var outside = training_target(field, hero.position + Vector2(392.0, 0.0))
	await ticks(5)
	await cast_and_check(hero, ahead, behind, outside)
	if not capture:
		await check_interruption(hero)

	for chapter in ["level_02", "level_03"]:
		await check_floor(chapter)
	print("SUNFALL: ", checks, " checks, ", failures, " failures")
	GameAudio.quit_game(0 if failures == 0 else 1)


func training_target(field, at: Vector2):
	var target = field.spawn_enemy("wood_puppet", at, 1600)
	target.set_physics_process(false)
	return target


func cast_and_check(hero, ahead, behind, outside) -> void:
	var ahead_hits: Array[int] = []
	var behind_hits: Array[int] = []
	var floors: Array[bool] = []
	var poses := {}
	var start_y: float = hero.global_position.y
	var min_y := start_y
	var saw_blade := false
	var hidden_in_air := true
	var saw_contact := false
	var revealed_on_contact := false
	var ahead_hp: int = ahead.hp
	var behind_hp: int = behind.hp
	var outside_hp: int = outside.hp
	ahead.mark_time = 4.0
	var sound_start := sounds.size()
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT + "frames"))
		await capture_frame("frames/000.png")
	key(KEY_P, true)
	for i in range(1, 147):
		await ticks(1)
		if i == 2:
			key(KEY_P, false)
			expect(hero.state == "sunfall" and hero.cooldowns.sunfall > 21.9 and hero.visual.is_visible_in_tree(),
				"physical P starts the cooldown and the visible windup")
		if i == 30 and not capture:
			var hp: int = hero.hp
			expect(not hero.take_damage(hp + 1) and hero.state == "sunfall" and hero.hp == hp,
				"the blade phase rejects even lethal damage")
			var time: float = hero.action_time
			key(KEY_V, true)
			await ticks(3)
			key(KEY_V, false)
			expect(get_tree().paused and hero.action_time == time, "opening the journal freezes the cast")
			game.close_overlay()
		if hero.state == "sunfall" and not hero.is_on_floor():
			saw_blade = true
			hidden_in_air = hidden_in_air and not hero.visual.is_visible_in_tree() \
				and not hero.held_weapon.is_visible_in_tree() and hero.combat_vfx.is_visible_in_tree()
		if not saw_contact and hero.sunfall.landed_at >= 0.0:
			saw_contact = true
			revealed_on_contact = hero.is_on_floor() and hero.current_pose == "sun_land" and hero.visual.is_visible_in_tree()
		poses[hero.current_pose] = true
		min_y = minf(min_y, hero.global_position.y)
		if ahead.hp < ahead_hp:
			ahead_hits.append(ahead_hp - ahead.hp)
			floors.append(hero.is_on_floor())
			ahead_hp = ahead.hp
		if behind.hp < behind_hp:
			behind_hits.append(behind_hp - behind.hp)
			behind_hp = behind.hp
		if i % 2 == 0 and capture:
			await capture_frame("frames/%03d.png" % i)
	expect(start_y - min_y > 105.0 and poses.has_all(["sun_coil","sun_rise","sun_sweep",
		"sun_reverse","sun_cross","sun_brace","sun_dive","sun_land","staff_ready","idle"]),
		"the cast rises, uses every authored pose and recovers")
	expect(saw_blade and hidden_in_air, "the body and weapon stay hidden during the full airborne cut")
	expect(saw_contact and revealed_on_contact, "the body reappears in the landing pose on floor contact")
	expect(ahead_hits.size() == 7 and behind_hits.size() == 6 and outside.hp == outside_hp,
		"five repeatable AoE cuts, one launch and one landing hit inside their ranges")
	expect(floors.size() == 7 and floors[-1] and floors.slice(1, 6).count(false) == 5,
		"the finishing blow is applied on actual floor contact")
	expect(not ahead_hits.is_empty() and ahead_hits[-1] == ahead_hits.max() and ahead.bursts == 1,
		"the landing blow is the strongest and a mark only detonates once")
	expect(behind.velocity.x < 0 and ahead.velocity.x > 0, "impact knocks ground targets outward")
	var cast_sounds := sounds.slice(sound_start)
	expect(cast_sounds.count(&"sunfall_charge") == 1 and cast_sounds.count(&"sunfall_cut") == 5
		and cast_sounds.count(&"sunfall_impact") == 1, "audio matches each step of the cast")
	key(KEY_P, true)
	await ticks(2)
	key(KEY_P, false)
	expect(hero.state == "idle" and hero.cooldowns.sunfall > 19.0, "a second press cannot skip the cooldown")


func check_interruption(hero) -> void:
	hero.cooldowns.sunfall = 0.0
	expect(hero.try_skill("sunfall"), "can start a new fixture cast on the ground")
	var hp: int = hero.hp
	expect(hero.take_damage(1) and hero.hp == hp - 1 and hero.state == "sunfall"
		and hero.hurt_lock == 0.0 and hero.visual.is_visible_in_tree(),
		"windup damage costs HP without cancelling the committed cast")
	await ticks(130)
	expect(hero.state == "idle" and hero.sunfall.cut_index == 5 and hero.sunfall.landed_at >= 0.0,
		"a hit during startup still allows all cuts and the landing blow")
	hero.cooldowns.sunfall = 0.0
	expect(hero.try_skill("sunfall"), "a separate fixture cast can start after the first finishes")
	await ticks(21)
	expect(not hero.visual.is_visible_in_tree(), "the second fixture reaches the blade phase")
	hero.clear_action(true)
	expect(hero.state == "idle" and hero.visual.is_visible_in_tree(),
		"interrupting the blade phase restores the body immediately")


func check_floor(chapter: String) -> void:
	game.start_run(chapter)
	await ticks(10)
	var hero = game.level.player
	expect(hero.is_on_floor(), chapter + " begins on its actual floor")
	hero.facing = -1
	key(KEY_P, true)
	await ticks(2)
	key(KEY_P, false)
	await ticks(88)
	expect(hero.sunfall.cut_index == 5 and hero.sunfall.landed_at >= DB.combat.skills.sunfall.dive_at
		and hero.is_on_floor() and hero.visual.scale.x < 0.0 and hero.visual.is_visible_in_tree(),
		chapter + " reappears on the actual floor and mirrors left")
	if chapter == "level_03" and not capture:
		var hp: int = hero.hp
		expect(hero.state == "sunfall" and hero.take_damage(1) and hero.hp == hp - 1 and hero.state == "sunfall",
			"landing recovery takes damage while retaining the committed action")
	await ticks(37)
	expect(hero.state == "idle", chapter + " recovers on the ground")
