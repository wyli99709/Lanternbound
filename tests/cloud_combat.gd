extends "res://tests/cloud_level.gd"

var last_attack := -60
var trail_side := 0
var fight_tick := 0
var last_jump := -60

func place_hero(at: Vector2) -> void:
	release()
	hero.position = at
	hero.velocity = Vector2.ZERO
	hero.clear_action()
	await frames(7)

func platform_checks() -> void:
	for test in [
		["P04", 681, "P02"], ["P16", 696, "P14"], ["P21", 774, "P20"],
		["R01", 838, "P02"], ["R02", 244, "P17"],
	]:
		var platform = level.platforms[test[0]]
		await place_hero(Vector2(test[1], platform.position.y - 1.0))
		if platform.style == "dispersing":
			check(level.floor_platform(hero) == platform and platform.state == "solid", test[0] + " supports the hero while condensed")
			await frames(58)
			check(platform.state == "thinning" and not platform.collider.disabled, test[0] + " visibly thins before losing collision")
			await frames(61)
			check(platform.state == "dispersed" and platform.collider.disabled and level.floor_platform(hero) == level.platforms[test[2]],
				test[0] + " releases the hero to " + test[2])
			await frames(91)
			check(platform.state == "solid" and not platform.collider.disabled, test[0] + " condenses again")
		else:
			Input.action_press("move_left")
			await frames(22)
			Input.action_release("move_left")
			# Auxiliary decks now sit on readable tiers; wait for the actual lower
			# landing instead of the former layout's shorter fall duration.
			for i in 180:
				await physics_frame
				if level.floor_platform(hero) == level.platforms[test[2]]:
					break
			check(level.floor_platform(hero) == level.platforms[test[2]], test[0] + " drops back to " + test[2])

func encounter_fixture(index: int) -> void:
	game.start_run("level_03")
	bind_level()
	for i in index:
		level.cleared.append(level.settings.encounters[i].id)
	var current: Dictionary = level.settings.encounters[index]
	await place_hero(Vector2(current.rest_x, level.platforms[current.entry].position.y - 1.0))

func mob_checks() -> void:
	await encounter_fixture(0)
	var beast = level.living[0]
	beast.position.x = 601.0
	await place_hero(Vector2(709, level.platforms.P02.position.y - 1.0))
	beast.state = "recover"
	beast.timer = 1.6
	beast.take_damage(1, -1, 150.0)
	await frames(64)
	check(beast.is_on_floor() and level.floor_platform(beast) == level.platforms.P01 and beast.hp == beast.max_hp - 1,
		"a heavy hit pushes the beast from P02 to P01 and preserves HP")
	beast.position = Vector2(1088, float(level.settings.world_size[1]) + 6.0)
	await frames(12)
	check(level.floor_platform(beast) == level.platforms.P02 and beast.hp == beast.max_hp - 1,
		"a fallen beast that misses the lower decks returns to its home deck with its current HP")

	await encounter_fixture(0)
	var banner = level.living[1]
	banner.position.x = 735.0
	for mob in level.living:
		if mob != banner:
			mob.set_physics_process(false)
	await place_hero(Vector2(475, level.platforms.P03.position.y - 1.0))
	var crossed := false
	for i in 185:
		for shot in level.shots.get_children():
			if "kind" in shot and shot.kind == "orb" and shot.owner_actor == banner and shot.direction.y < -0.2:
				crossed = true
		if crossed:
			break
		await physics_frame
	check(crossed, "the banner spirit fires its own wind pellet diagonally across decks")

	await encounter_fixture(3)
	while level.living.size() > 1:
		var mob = level.living[0]
		mob.take_damage(mob.hp)
	await place_hero(Vector2(1020, level.platforms.P22.position.y - 1.0))
	var crow = level.living[0]
	var lowest: float = crow.position.y
	for i in 1600:
		release()
		if crow.dead or hero.dead:
			break
		lowest = maxf(lowest, crow.position.y)
		var dx: float = crow.position.x - hero.position.x
		if crow.state == "windup" and absf(hero.position.x - crow.locked.x) < 89.0:
			var safe: float = crow.locked.x + (105.0 if crow.locked.x < 1060.0 else -105.0)
			press_move(clampf(safe, 930.0, 1218.0))
		elif crow.state == "recover":
			press_move(clampf(crow.position.x - signf(dx) * 92.0, 925.0, 1225.0), 7.0)
			if absf(dx) < 151.0 and signf(dx) == hero.facing and hero.state == "idle" and i > last_attack + 19:
				Input.action_press("attack")
				last_attack = i
		await physics_frame
	release()
	check(crow.dead and not hero.dead and level.cleared.size() == 4 and lowest > level.platforms.P22.position.y - 75.0,
		"the last crow crosses tiers, dives to melee height, and can be cleared using normal attacks")

func setup(save_name := "combat_verification", enter_cloud := true) -> void:
	session = root.get_node("Session")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/cloud"))
	session.save_path = "res://validation/cloud/" + save_name + ".json"
	session.presentation_path = "res://validation/cloud/" + save_name + "_presentation.json"
	session.presentation.opening_seen = true
	session.new_game()
	session.profile.level = 7
	session.profile.cleared_levels = ["level_01", "level_02"]
	session.profile.owned_equipment.append_array(["mist_staff", "mist_peace_knot"])
	session.profile.equipped = {"weapon": "mist_staff", "charm": "mist_peace_knot"}
	session.profile.enhancement_levels = {"weapon": 2, "charm": 2}
	session.profile.learned_skills = ["dash", "lantern_wheel", "tidal_spin", "lamp_mark"]
	session.profile.skill_levels = {"dash": 2, "lantern_wheel": 2, "tidal_spin": 2}
	session.commit()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	if enter_cloud:
		game.start_run("level_03")
		bind_level()

func press_move(x: float, distance := 8.0) -> void:
	if absf(hero.position.x - x) > distance:
		Input.action_press("move_right" if hero.position.x < x else "move_left")

func press_jump() -> void:
	if fight_tick - last_jump >= 3:
		last_jump = fight_tick
		Input.action_press("jump")

func press_attacks(tick: int, dx: float, allowed: bool, dash_allowed: bool) -> void:
	if not allowed or hero.hurt_lock > 0.0:
		return
	var facing_enemy: bool = signf(dx) == hero.facing
	var gap := absf(dx)
	if hero.state == "attack" and hero.combo < 2 and hero.action_time > 0.15 and not hero.queued and tick > last_attack + 3:
		Input.action_press("attack")
		last_attack = tick
	elif hero.state != "idle":
		return
	elif gap < 194.0 and hero.cooldowns.tidal_spin <= 0.0:
		Input.action_press("tidal_spin")
	elif dash_allowed and hero.is_on_floor() and facing_enemy and gap < 210.0 and gap > 96.0 and hero.cooldowns.dash <= 0.0:
		Input.action_press("dash")
	elif facing_enemy and gap < 183.0 and tick > last_attack + 9:
		Input.action_press("attack")
		last_attack = tick
	elif hero.is_on_floor() and facing_enemy and gap >= 183.0 and gap < 390.0 and hero.cooldowns.lantern_wheel <= 0.0:
		Input.action_press("lantern_wheel")

func dodge_boss(boss) -> bool:
	var position_: Vector2 = hero.position
	if boss.move_name == "curtain" and boss.state in ["windup", "strike"]:
		var gap: Vector2 = boss.safe_gap
		press_move((gap.x + gap.y) * 0.5, 18.0)
		return true
	if boss.move_name == "ram":
		if boss.state in ["windup", "strike"]:
			var distance: float = (position_.x - boss.position.x) * boss.facing
			var speed := 910.0 if boss.phase == 2 else 820.0
			var until_hit := maxf(0.0, (distance - 153.0) / speed)
			if boss.state == "windup":
				until_hit += boss.timer
			var will_cross: bool = (boss.ram_end - position_.x) * boss.facing > -145.0
			if hero.is_on_floor() and distance > -27.0 and will_cross and until_hit < 0.34:
				press_jump()
			elif hero.jump_count == 1 and hero.velocity.y > -80.0 and distance > -45.0 and distance < 235.0:
				press_jump()
			elif not hero.is_on_floor() and distance > -75.0:
				press_move(position_.x - boss.facing * 96.0)
			return true
	if boss.move_name == "trail" and boss.state in ["windup", "strike"]:
		if trail_side == 0:
			trail_side = 1 if position_.x < 660.0 else -1
		press_move(position_.x + trail_side * 100.0)
		if hero.is_on_floor() and boss.state == "windup" and boss.timer < 0.58:
			press_jump()
		elif hero.jump_count == 1 and hero.velocity.y >= -30.0:
			press_jump()
		return true
	trail_side = 0
	for shot in level.shots.get_children():
		if "kind" in shot and shot.kind == "blade":
			var lead: float = (position_.x - shot.position.x) * shot.direction.x
			if shot.position.y > -100.0 and lead > 0 and lead < 226.0 and hero.is_on_floor():
				press_jump()
	if boss.move_name == "crosswind" and boss.state in ["windup", "strike"]:
		return true
	return false

func fight_stag() -> void:
	# A summit-only fixture. From the P23 checkpoint on, damage and motion use real inputs.
	var keys: Array = []
	for encounter: Dictionary in level.settings.encounters:
		keys.append(encounter.id)
	session.checkpoint.cleared_encounter_ids = keys
	session.checkpoint.checkpoint_id = "cloud_stag"
	# Load the former layout's absolute coordinate to exercise logical migration.
	session.checkpoint.spawn = [659, 185]
	session.checkpoint.cloud_layout_version = 1
	game.retry()
	bind_level()
	await frames(6)
	check(level.floor_platform(hero) == level.platforms.P23 and session.checkpoint.spawn[1] == level.platforms.P23.position.y,
		"the former summit checkpoint migrates to the new P23 height")
	check(await jump_to("P24", 659, 2), "fight starts by jumping through the summit deck")

func beat_stag() -> bool:
	await frames(55)
	var boss = level.boss
	if not is_instance_valid(boss):
		check(false, "the summit encounter spawns")
		return false
	var moves_before: Dictionary = {}
	var damage_taken: Dictionary = {}
	var hp_before: int = hero.hp
	last_jump = -60
	last_attack = -60
	var ticks := 0
	for tick in 18000:
		ticks = tick
		fight_tick = tick
		release()
		if hero.dead or boss.dead:
			break
		var dx: float = boss.position.x - hero.position.x
		if not dodge_boss(boss):
			var attacking: bool = boss.state == "recover" or (boss.state == "idle" and boss.timer >= 0.32)
			var approach: float = boss.position.x - signf(dx) * (115.0 if attacking else 160.0)
			press_move(clampf(approach, 65.0, 1255.0), 11.0)
			press_attacks(tick, dx, attacking, true)
		if hero.hp < hp_before:
			damage_taken[boss.move_name] = damage_taken.get(boss.move_name, 0) + hp_before - hero.hp
		hp_before = hero.hp
		if boss.moves_seen != moves_before:
			moves_before = boss.moves_seen.duplicate()
		await physics_frame
	release()
	var beaten: bool = not hero.dead and boss.dead
	check(beaten and moves_before.size() == 4, "normal inputs beat both phases using sea equipment")
	print("CLOUD INPUT boss frames=", ticks, " hero_level=", session.profile.level, " hero_hp=", hero.hp,
		" boss_hp=", boss.hp, " moves=", moves_before, " damage=", damage_taken)
	if boss.dead:
		await frames(180)
		check(session.has_cleared("level_03") and is_instance_valid(level.exit_portal), "input-only boss clear saves completion and opens a portal")
		for step in 240:
			press_move(level.exit_portal.position.x,20.0)
			if level.exit_portal.can_enter():
				break
			await physics_frame
		release()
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
		check(game.mode == "clear", "walking to portal and W opens grading after the input-only boss clear")
	return beaten

func run() -> void:
	setup()
	await frames(7)
	level.active = {"id": "terrain_fixture", "name": "云台"}
	for enemy in level.living:
		enemy.queue_free()
	level.living.clear()
	await platform_checks()
	await mob_checks()
	await fight_stag()
	await beat_stag()
	release()
	print("CLOUD COMBAT ", checks, " checks, ", failures, " failures")
	root.get_node("GameAudio").quit_game(0 if failures == 0 else 1)
