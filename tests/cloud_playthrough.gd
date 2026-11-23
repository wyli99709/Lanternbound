extends "res://tests/cloud_combat.gd"

var retries := 0

func nearest_ground_enemy(deck):
	var enemy
	var nearest := INF
	for mob in level.living:
		if mob.kind == "crow" or level.floor_platform(mob) != deck:
			continue
		var distance := absf(mob.position.x - hero.position.x)
		if distance < nearest:
			nearest = distance
			enemy = mob
	return enemy

func fight_on_deck(deck, target) -> void:
	last_attack = -60
	last_jump = -60
	var bird: bool = target.kind == "crow"
	var left: float = deck.left() + 27.0
	var right: float = deck.right() - 27.0
	for tick in 1900:
		fight_tick = tick
		release()
		if hero.dead or not is_instance_valid(target) or target.dead or hero.position.y > deck.position.y + 7.0:
			return
		if not bird and target.position.y > deck.position.y + 25.0:
			return
		var dx: float = target.position.x - hero.position.x
		var dy: float = target.position.y - hero.position.y
		if bird and target.state == "windup" and target.timer < 0.32:
			var shift := 109.0 if target.locked.x < deck.position.x else -109.0
			press_move(clampf(target.locked.x + shift, left, right))
			if absf(target.locked.x - hero.position.x) < 58.0 and hero.is_on_floor():
				press_jump()
		elif target.kind == "beast" and target.state == "windup" and target.timer < 0.31 and hero.state == "idle" and hero.is_on_floor():
			press_jump()
		else:
			var gap := 66.0 if bird else 87.0
			var goal := clampf(target.position.x - signf(dx) * gap, left, right)
			if bird and target.state == "seek":
				goal = clampf(hero.position.x, left + 25.0, right - 25.0)
			if absf(dx) < 188.0 and signf(dx) != hero.facing:
				press_move(target.position.x, 1.0)
			else:
				press_move(goal, 6.0)
			if absf(dy) < 105.0 and tick % 2 == 0:
				var dash_end: float = hero.position.x + hero.facing * 155.0
				press_attacks(tick, dx, true, not bird and dash_end > left and dash_end < right)
		await physics_frame
	release()

func walk_off(deck, destination) -> void:
	var x: float = destination.position.x
	var direction := "move_left" if x < deck.position.x else "move_right"
	release()
	Input.action_press(direction)
	for i in 245:
		if hero.dead or hero.position.y > deck.position.y + 6.0:
			break
		await physics_frame
	release()
	for i in 120:
		if hero.dead or level.floor_platform(hero) != null:
			break
		var goal := clampf(hero.position.x, destination.left() + 20.0, destination.right() - 20.0)
		press_move(goal, 5.0)
		await physics_frame
		release()

func ascend() -> bool:
	for i in 180:
		release()
		if hero.dead:
			retries += 1
			if retries > 5:
				return false
			print("CLOUD PLAYTHROUGH retry ", retries, " at ", level.retry_point_text())
			game.retry()
			bind_level()
			await frames(8)
		if level.boss_started:
			return true
		var deck = level.floor_platform(hero)
		if deck == null:
			await frames(6)
			continue
		var mob = nearest_ground_enemy(deck)
		if is_instance_valid(mob):
			await fight_on_deck(deck, mob)
			continue
		if deck.width >= 300.0 and deck != level.summit and deck.style not in ["moving", "dispersing"]:
			for enemy in level.living:
				if enemy.kind == "crow":
					mob = enemy
					break
			if is_instance_valid(mob):
				await fight_on_deck(deck, mob)
				continue
		if deck.name in [&"R01", &"R02"]:
			await walk_off(deck, level.platforms.P02 if deck.name == &"R01" else level.platforms.P17)
			continue
		var below
		for enemy in level.living:
			if enemy.position.y > deck.position.y + 26.0 and (below == null or enemy.position.y < below.position.y):
				below = enemy
		if below != null and level.floor_platform(below) != null:
			await walk_off(deck, level.floor_platform(below))
			continue
		var index := str(deck.name).substr(1).to_int() - 1
		if index >= ROUTE.size():
			await frames(5)
			continue
		var step: Array = ROUTE[index]
		if hero.state != "idle" or hero.hurt_lock > 0.0:
			await frames(18)
		await follow_step(step, 2)
		await frames(4)
	return false

func jump_to(id: String, x: float, jumps: int) -> bool:
	var sent := 0
	for i in 140:
		release()
		if hero.dead:
			return false
		if sent > 0 and level.floor_platform(hero) == level.platforms[id]:
			return true
		var destination = level.platforms[id]
		var landing_x := x
		if destination.style == "moving":
			landing_x = clampf(hero.position.x, destination.left() + 55.0, destination.right() - 55.0)
		press_move(landing_x, 7.0)
		if hero.hurt_lock <= 0.0 and hero.state in ["idle", "air"]:
			if sent == 0 and hero.is_on_floor() or sent == 1 and jumps == 2 and hero.jump_count == 1 and hero.velocity.y >= -15.0:
				Input.action_press("jump")
				sent += 1
		await physics_frame
	return false

func run() -> void:
	setup("playthrough_verification", false)
	game.map_buttons.level_03.pressed.emit()
	game.ui.get_node("JourneyMap").enter_button.pressed.emit()
	bind_level()
	await frames(8)
	var reached := await ascend()
	check(reached and level.cleared.size() == 4 and level.claimed.size() == 24, "all four encounters cleared with regular inputs")
	if reached and await beat_stag():
		var save := JSON.parse_string(FileAccess.get_file_as_string(session.save_path)) as Dictionary
		check("level_03" in save.profile.cleared_levels and save.checkpoint.boss_defeated, "full run saves the third lamp")
		var exit := InputEventKey.new()
		exit.physical_keycode = KEY_W
		exit.pressed = true
		Input.parse_input_event(exit)
		await frames(3)
		check(game.mode == "menu", "W returns to the journey map")
	release()
	print("CLOUD PLAYTHROUGH ", checks, " checks, ", failures, " failures, ", retries, " retries")
	root.get_node("GameAudio").quit_game(0 if failures == 0 else 1)
