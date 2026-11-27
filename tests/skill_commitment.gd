extends "res://tests/cloud_combat.gd"

var enemy_script: GDScript
var boss_script: GDScript
var strike_script: GDScript
const SKILL_KEYS := {"dash": KEY_U, "lantern_wheel": KEY_I, "tidal_spin": KEY_O, "sunfall": KEY_L, "golden_avatar": KEY_H}
const OUTPUT := "res://validation/cloud_combat_feedback/"

func fresh_field() -> void:
	release()
	for skill: String in SKILL_KEYS:
		Input.action_release(skill)
	game.start_run("level_03")
	bind_level()
	level.set_physics_process(false)
	for enemy in level.living:
		enemy.queue_free()
	level.living.clear()
	level.active = {"id": "skill_fixture", "name": "峰顶"}
	hero.position = Vector2(650, level.summit.position.y - 1.0)
	hero.velocity = Vector2.ZERO
	await frames(7)

func cast(skill: String) -> bool:
	key_event(SKILL_KEYS[skill], true)
	Input.flush_buffered_events()
	await frames(2)
	key_event(SKILL_KEYS[skill], false)
	Input.flush_buffered_events()
	return hero.state == skill and hero.cooldowns[skill] > 0.0

func attacker(kind: String):
	var enemy = enemy_script.new()
	enemy.kind = kind
	enemy.arena = level
	enemy.slot = 0
	enemy.reward_id = "incoming_" + kind
	enemy.lower_limit = float(level.settings.world_size[1])
	enemy.upper_limit = -1000.0
	enemy.position = hero.position + Vector2(-53, 0)
	level.actors.add_child(enemy)
	enemy.set_physics_process(false)
	# Keep the incoming attacker alive if the player's committed skill hits back.
	enemy.hp = 100000
	enemy.max_hp = enemy.hp
	return enemy

func incoming(enemy) -> void:
	if enemy.kind == "banner":
		# A previously released projectile reaches the player during startup.
		level.fire_cloud_shot(enemy, "orb", hero.position + Vector2(-12, -66), Vector2.RIGHT, int(enemy.config.damage))
		await frames(2)
	elif enemy.kind == "crow":
		enemy.position = hero.position + Vector2(-18, -6)
		enemy.wind_up(hero.position)
		enemy.advance_attack()
		enemy.update_crow(hero.position, 1.0 / 60.0)
	else:
		enemy.position = hero.position + Vector2(-53, 0)
		enemy.facing = 1
		enemy.wind_up(hero.position)
		enemy.advance_attack()
		enemy.attack_at(enemy.position + Vector2(enemy.facing * 53.0, -43))

func skill_cases() -> void:
	for skill: String in SKILL_KEYS:
		for kind in ["beast", "banner", "crow"]:
			await fresh_field()
			var target = level.spawn_enemy("wood_puppet", hero.position + Vector2(150, 0), 5000)
			target.set_physics_process(false)
			var enemy = attacker(kind)
			await frames(2)
			var label := "%s hit by %s" % [skill, kind]
			var origin: Vector2 = hero.position
			check(await cast(skill), label + " starts from its actual key with one cooldown")
			var cooldown: float = hero.cooldowns[skill]
			var health: int = hero.hp
			await incoming(enemy)
			check(hero.hp == health - int(enemy.config.damage), label + " still loses the real incoming damage")
			check(hero.state == skill and hero.hurt_lock == 0.0, label + " keeps the cast without hitstun")
			check(hero.cooldowns[skill] > 0.0 and hero.cooldowns[skill] <= cooldown
				and hero.cooldowns[skill] > cooldown - 0.10, label + " neither restarts nor refunds the cooldown")
			var saw_wheel := false
			for i in 230:
				for shot in level.shots.get_children():
					if shot.get("wheel") == true:
						saw_wheel = true
				await physics_frame
			var finished: bool = hero.state == "idle" and not hero.dead and hero.visual.visible and target.hp < 5000
			match skill:
				"dash":
					finished = finished and hero.position.x > origin.x + 70.0
				"lantern_wheel":
					finished = finished and saw_wheel and hero.wheel_spawned and level.shots.get_child_count() == 0
				"sunfall":
					finished = finished and hero.sunfall.cut_index == 5 and hero.sunfall.landed_at >= 0.0
				"golden_avatar":
					finished = finished and hero.awakening.released == 5 and not is_instance_valid(hero.awakening.view)
			check(finished, label + " completes the real attack and damages its target")

func lethal_and_normal_cases() -> void:
	for skill: String in SKILL_KEYS:
		await fresh_field()
		check(await cast(skill), skill + " starts its lethal-damage fixture")
		hero.hp = 1
		hero.take_damage(1)
		await frames(3)
		check(hero.dead and hero.hp == 0 and hero.state == "idle" and hero.hit == null,
			skill + " still terminates on lethal damage")
		check(hero.visual.visible and not is_instance_valid(hero.awakening.view)
			and hero.combat_vfx.ghosts.is_empty(), skill + " clears its body, avatar and trails on death")
	await fresh_field()
	key_event(KEY_J, true)
	await frames(2)
	key_event(KEY_J, false)
	check(hero.state == "attack", "normal attack starts through the actual J key")
	hero.take_damage(1)
	check(hero.state == "idle" and hero.hurt_lock > 0.0, "normal attacks retain their existing hitstun rule")
	check(not hero.try_skill("dash") and hero.cooldowns.dash == 0.0,
		"a skill rejected during existing hitstun consumes no cooldown")

func strike_timing_cases() -> void:
	for kind in ["hoof", "thunder"]:
		await fresh_field()
		var enemy = attacker("banner")
		var health: int = hero.hp
		level.place_strike(enemy, kind, hero.position.x, 148.0, 220.0, 0.40, 17)
		await frames(18)
		check(hero.hp == health, kind + " remains harmless during its unchanged startup delay")
		await frames(12)
		check(hero.hp == health - 17, kind + " still damages during its actual lightning effect")

func render_image(viewport: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func visual_cases() -> void:
	await fresh_field()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(500, 500)
	viewport.world_2d = World2D.new()
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for kind in ["beast", "banner", "crow"]:
		var mob = enemy_script.new()
		mob.kind = kind
		mob.arena = level
		mob.slot = 0
		mob.position = Vector2(250, 440)
		mob.lower_limit = 5030.0
		mob.upper_limit = -1000.0
		viewport.add_child(mob)
		mob.set_physics_process(false)
		mob.sprite.hide()
		mob.wind_up(hero.position)
		mob.show_pose()
		var picture := await render_image(viewport)
		check(not picture.get_used_rect().has_area(), kind + " renders no windup overlay when its artwork is hidden")
		mob.queue_free()
		await frames(2)
	var boss = boss_script.new()
	boss.arena = level
	boss.position = Vector2(250, 440)
	viewport.add_child(boss)
	boss.set_physics_process(false)
	boss.position = Vector2(250, 440)
	boss.sprite.hide()
	boss.state = "idle"
	boss.queue_redraw()
	var plain := await render_image(viewport)
	for move in ["ram", "curtain", "trail", "crosswind"]:
		boss.state = "windup"
		boss.move_name = move
		boss.ram_start = 100.0
		boss.ram_end = 400.0
		boss.safe_gap = Vector2(130, 370)
		boss.queue_redraw()
		var picture := await render_image(viewport)
		check(picture.get_data() == plain.get_data(), move + " adds no boss windup range, line or safe-zone overlay")
	for move in ["curtain", "crosswind"]:
		boss.state = "strike"
		boss.move_name = move
		boss.extra_wave = false
		boss.queue_redraw()
		var picture := await render_image(viewport)
		check(picture.get_data() == plain.get_data(), move + " adds no overlay for its following wave")
	boss.hide()
	for kind in ["hoof", "thunder"]:
		var strike = strike_script.new()
		strike.arena = level
		strike.owner_actor = boss
		strike.kind = kind
		strike.width = 180.0
		strike.height = 360.0
		strike.delay = 0.8
		strike.damage = 17
		strike.position = Vector2(250, 450)
		viewport.add_child(strike)
		var before := await render_image(viewport)
		check(not before.get_used_rect().has_area(), kind + " has zero rendered warning pixels before release")
		before.save_png(OUTPUT + kind + "_before.png")
		while strike.age < strike.delay + 0.035:
			await physics_frame
		var during := await render_image(viewport)
		check(during.get_used_rect().has_area(), kind + " retains its real lightning artwork after release")
		during.save_png(OUTPUT + kind + "_during.png")
		strike.queue_free()
		await frames(2)
	viewport.queue_free()
	await arena_previews()

func arena_previews() -> void:
	await fresh_field()
	hero.position.x = 1050.0
	level.camera.position = Vector2(660, -245)
	level.camera.zoom = Vector2.ONE * 0.95
	level.summit_ground.show()
	level.scenery.update_height(hero.position, 0.0)
	var mobs: Array = []
	for i in 3:
		var mob = attacker(["beast", "banner", "crow"][i])
		mob.hp = int(mob.config.hp)
		mob.max_hp = mob.hp
		mob.position = Vector2(250 + i * 260, 0)
		mob.wind_up(hero.position)
		mob.show_pose()
		mobs.append(mob)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUTPUT + "mobs_startup.png")
	for mob in mobs:
		mob.queue_free()
	await frames(2)
	level.begin_boss_fight()
	var boss = level.boss
	boss.set_physics_process(false)
	boss.position = Vector2(300, 0)
	for i in 4:
		level.clear_shots()
		boss.phase = 1 if i < 3 else 2
		boss.next_move = i if i < 3 else 0
		boss.begin_windup(hero.position.x)
		boss.show_pose()
		await frames(2)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUTPUT + "boss_" + boss.move_name + ".png")

func run() -> void:
	# SceneTree entry scripts run before autoload registration; load gameplay
	# scripts here, after DB and GameAudio are available.
	enemy_script = load("res://scripts/cloud_enemy.gd")
	boss_script = load("res://scripts/cloud_boss.gd")
	strike_script = load("res://scripts/cloud_strike.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	setup("skill_commitment")
	session.profile.learned_skills = ["dash", "lantern_wheel", "tidal_spin", "sunfall", "lamp_mark"]
	session.profile.skill_levels = {"dash": 4, "lantern_wheel": 4, "tidal_spin": 4, "sunfall": 2}
	session.commit()
	if not "--combat-visual-only" in OS.get_cmdline_user_args():
		await skill_cases()
		await lethal_and_normal_cases()
		await strike_timing_cases()
	if DisplayServer.get_name() != "headless":
		await visual_cases()
	release()
	print("SKILL COMMITMENT ", checks, " checks, ", failures, " failures")
	root.get_node("GameAudio").quit_game(0 if failures == 0 else 1)
