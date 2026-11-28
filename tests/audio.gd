extends Node
## Event integration checks use a separate save and real physics/damage paths.
var game
var failures: int = 0
var checks: int = 0
var events: Array[StringName] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameAudio.sfx_played.connect(func(id: StringName) -> void: events.append(id))
	call_deferred("run")

func check(passed: bool, label: String) -> void:
	checks += 1
	if not passed: failures += 1
	print("AUDIO ","PASS " if passed else "FAIL ",label)

func frames(count: int) -> void:
	for i in count: await get_tree().physics_frame

func check_music_loops() -> void:
	var paths := {
		&"menu": "res://assets/audio/bgm/menu.mp3",
		&"level_01": "res://assets/audio/bgm/level.mp3",
		&"level_02": "res://assets/audio/bgm/level_02.mp3",
		&"level_03": "res://assets/audio/bgm/level_03.mp3",
	}
	for id in paths:
		GameAudio.play_music(id)
		var stream: AudioStreamMP3 = GameAudio.music_player.stream
		check(GameAudio.MUSIC[id].resource_path == paths[id] and stream.loop, "correct looping music resource for " + id)
		GameAudio.play_music(id)
		check(GameAudio.music_player.stream == stream, "same music continues without restarting " + id)
		GameAudio.music_player.seek(stream.get_length() - 0.10)
		await get_tree().create_timer(0.6).timeout
		check(GameAudio.music_player.playing and GameAudio.music_player.get_playback_position() < 2.0, "music wraps to the beginning after the end " + id)

func run() -> void:
	check(GameAudio.SOUNDS.size() == 35 and
		GameAudio.SOUNDS.values().all(func(s: AudioStream) -> bool: return s.get_length() > 0),
		"all 35 active sound mappings load with nonzero duration")
	check(GameAudio.SOUNDS[&"tidal_spin"].resource_path == "res://assets/audio/sfx2/08.wav", "new sound 08 replaces O skill release")
	check(GameAudio.SOUNDS[&"dragon_wave_cast"].resource_path == "res://assets/audio/sfx2/13.wav", "sound 13 is enabled for wave release as requested")
	check(GameAudio.MUSIC.size() == 4 and GameAudio.MUSIC.values().all(func(s: AudioStream) -> bool: return s.get_length() > 0), "all four delivered music tracks load")
	await check_music_loops()
	check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0 and AudioServer.get_bus_index("UI") >= 0, "music, effects, and UI use separate audio buses")
	Session.new_game()
	game.show_opening(true)
	check(GameAudio.current_music == &"menu" and GameAudio.music_player.stream.loop, "opening uses looping earth music")
	game.show_menu()
	var menu_stream: AudioStream = GameAudio.music_player.stream
	game.show_camp()
	game.show_menu()
	check(GameAudio.music_player.stream == menu_stream, "map and camp preserve the same music stream")
	var ui_button: Button = game.button(game.ui,"Audio test",Vector2.ZERO,Vector2(180,50),func(): pass)
	ui_button.pressed.emit()
	check(events.count(&"ui_click") == 1, "UI button activation produces exactly one click")
	check(game.select_map("level_01"), "first level starts")
	check(GameAudio.current_music == &"level_01" and GameAudio.music_player.stream.loop, "first map switches to looping wood music")
	var level = game.level
	level.set_physics_process(false)
	var player = level.player
	await frames(8)
	events.clear()
	Input.action_press("move_right")
	await frames(45)
	Input.action_release("move_right")
	await frames(15)
	check(events.has(&"step_left") and events.has(&"step_right"), "ground movement triggers both footstep variants from run frames")
	events.clear()
	await frames(10)
	check(events.is_empty(), "standing still produces no footsteps")
	player.perform_jump(false)
	await frames(8)
	player.perform_jump(true)
	await frames(90)
	check(events.count(&"jump") == 2 and events.count(&"land") == 1, "double jump plays twice and actual landing plays once")
	player.set_physics_process(false)
	for index in 3:
		events.clear()
		player.start_combo(index)
		player.action_time = float(player.action.active[0]) + 0.01
		player.update_action()
		check(events == [StringName("swing_%d" % (index + 1))], "combo %d misses play swing only" % (index + 1))
		player.clear_action()
	var target = level.spawn_enemy("bamboo_guardian", player.position + Vector2(65,0))
	target.set_physics_process(false)
	await frames(3)
	events.clear()
	player.combo = 2
	var impacts_before: int = level.procedural_hit_vfx.impacts.size()
	player.start_action("air", DB.combat.air_attack)
	check(events == [&"swing_1"], "air attack plays its swing before contact")
	check(level.procedural_hit_vfx.impacts.size() == impacts_before, "air attack startup does not emit a hit effect")
	player.action_time = float(player.action.active[0]) + 0.01
	player.update_action()
	player.update_action()
	check(events == [&"swing_1", &"hit_1"], "air attack plays one impact sound on actual damage")
	check(level.procedural_hit_vfx.impacts.size() == impacts_before + 1 and not level.procedural_hit_vfx.impacts.back().heavy,
		"air attack emits one light hit effect even after the third ground combo")
	player.clear_action()
	for index in 3:
		events.clear()
		player.start_combo(index)
		player.action_time = float(player.action.active[0]) + 0.01
		player.update_action()
		player.update_action()
		check(events.count(StringName("hit_%d" % (index + 1))) == 1, "combo %d actual damage plays one hit per target" % (index + 1))
		player.clear_action()
	target.position = Vector2(2000,620)
	events.clear()
	check(not player.try_skill("lantern_wheel") and events.is_empty(), "unlearned skill has no release sound")
	for skill in ["lantern_wheel","tidal_spin"]:
		Session.profile.learned_skills.append(skill)
	for skill in ["dash","tidal_spin","lantern_wheel"]:
		events.clear()
		check(player.try_skill(skill) and events == [StringName(skill)], "successful skill release plays " + skill)
		if skill == "lantern_wheel":
			player.action_time = 0.13
			player.update_action()
		player.clear_action()
		events.clear()
		check(not player.try_skill(skill) and events.is_empty(), "cooldown prevents repeated release sound " + skill)
	await frames(100)
	check(events.count(&"wheel_catch") == 1, "wheel catches once when it returns to its owner")
	events.clear()
	level.spawn_wheel(player)
	var wheel = level.shots.get_child(level.shots.get_child_count() - 1)
	wheel.lifetime = 0.001
	await frames(3)
	check(not events.has(&"wheel_catch"), "an expired wheel does not make a catch sound")
	events.clear()
	target.phase = "windup"
	target.phase_time = 0
	target.move_name = "charge"
	target.ground_ai(1.0/60.0)
	target.ground_ai(1.0/60.0)
	check(events.count(&"boss_charge") == 1, "first boss charge plays once on active transition")
	await check_first_level_audio(level, player, target)
	events.clear()
	GameAudio.play_sfx(&"tidal_spin")
	game.show_pause()
	await frames(3)
	check(GameAudio.sfx_players.any(func(p: AudioStreamPlayer) -> bool: return p.stream_paused), "pause suspends active gameplay sounds")
	var count_before: int = events.size()
	GameAudio.play_sfx(&"dash")
	check(events.size() == count_before, "paused gameplay cannot start new effects")
	game.overlay.find_children("*","Button",true,false)[0].pressed.emit()
	check(events.has(&"ui_click"), "pause menu button keeps its click sound")
	game.close_overlay()
	Session.profile.cleared_levels = ["level_01"]
	game.show_shop()
	check(GameAudio.current_music == &"menu", "leaving a level for the shop restores menu music")
	game.start_run("level_02")
	check(GameAudio.current_music == &"level_02" and GameAudio.music_player.stream.loop, "second map switches to looping water music")
	await check_sea_audio()
	await check_cloud_audio()
	game.show_menu()
	check(GameAudio.current_music == &"menu" and GameAudio.sfx_players.all(func(p: AudioStreamPlayer) -> bool: return not p.playing), "return to menu restores earth music and stops leftover combat sounds")
	print("AUDIO CHECKS ",checks," failed=",failures)
	game.discard_level()
	GameAudio.quit_game(0 if failures == 0 else 1)

func check_first_level_audio(level, player, boss) -> void:
	player.hp = 10000
	player.invulnerable = 0
	for move in ["sweep", "charge"]:
		boss.position = player.position + Vector2(60, 0)
		boss.facing = -1
		boss.phase = "windup"
		boss.phase_time = 0
		boss.move_name = move
		events.clear()
		boss.ground_ai(0.016)
		check(events.count(&"boss_cast") == 1, "first boss release sound for " + move)
		await frames(2)
		player.invulnerable = 0
		events.clear()
		boss.ground_ai(0.016)
		boss.ground_ai(0.016)
		check(events.count(&"boss_hit") == 1 and not events.has(&"mob_hit"), "first boss hit sound is distinct and deduplicated " + move)
	var mob = level.spawn_enemy("wood_puppet", player.position + Vector2(40, 0))
	mob.set_physics_process(false)
	mob.facing = -1
	mob.phase = "windup"
	mob.phase_time = 0
	mob.ground_ai(0.016)
	await frames(2)
	player.invulnerable = 0
	events.clear()
	mob.ground_ai(0.016)
	check(events.count(&"mob_hit") == 1, "first level melee enemy hit uses sound 14")
	var moth = level.spawn_enemy("lantern_moth", player.position + Vector2(100,-80))
	moth.set_physics_process(false)
	level.spawn_projectile(moth)
	var shot = level.shots.get_child(level.shots.get_child_count()-1)
	shot.set_physics_process(false)
	shot.position = player.position + Vector2(0,-60)
	shot.direction = Vector2.RIGHT
	await frames(2)
	player.invulnerable = 0
	events.clear()
	shot._physics_process(0.016)
	check(events.count(&"mob_hit") == 1, "first level moth projectile uses sound 14")
	player.clear_action()
	player.hurt_lock = 0
	player.invulnerable = 0
	player.cooldowns = {"dash":0.01,"lantern_wheel":0.01,"tidal_spin":0.0}
	events.clear()
	player._physics_process(0.016)
	player._physics_process(0.016)
	check(events.count(&"cooldown_ready") == 1, "cooldown completion chimes once and simultaneous completions merge")
	player.cooldowns.dash = 0.01
	game.show_pause()
	events.clear()
	await frames(3)
	check(player.cooldowns.dash == 0.01 and not events.has(&"cooldown_ready"), "paused cooldown does not complete or chime")
	game.close_overlay()
	player._physics_process(0.016)
	check(events.count(&"cooldown_ready") == 1, "resumed cooldown chimes on actual completion")

func check_sea_audio() -> void:
	var level = game.level
	level.set_physics_process(false)
	var hero = level.player
	hero.set_physics_process(false)
	hero.position = Vector2(14800,620)
	hero.hp = 10000
	hero.clear_action()
	level.lock_bounds(Vector2(14320,15500))
	for enemy in level.living: enemy.set_physics_process(false)
	var boss = level.spawn_sea_enemy("dragon",Vector2(15100,620))
	boss.set_physics_process(false)
	await frames(3)
	for kind in ["column", "wave", "jet", "pearl"]:
		events.clear()
		var pos: Vector2 = hero.position if kind in ["column", "wave"] else hero.position + Vector2(0,-70)
		var shot = boss.make_attack(kind,pos,Vector2.LEFT,0,4,20)
		shot.set_physics_process(false)
		shot.speed = 0
		# Jet rebinds to the mouth; position the boss so the cone covers the hero.
		if kind == "jet":
			boss.position = hero.position + Vector2(100,0)
			boss.facing = -1
			boss.update_visual(0)
		hero.invulnerable = 0
		shot._physics_process(0.016)
		check(events.count(StringName("dragon_"+kind+"_hit")) == 1 and not events.has(&"mob_hit"), "second boss actual hit uses distinct sound " + kind)
		check(events.count(StringName("dragon_"+kind+"_cast")) == 1, "second boss actual release plays " + kind)
		if not shot.is_queued_for_deletion(): shot._physics_process(0.016)
		if kind == "wave":
			check(events.count(&"dragon_wave_cast") == 1, "wave release sound does not repeat on later frames")
		check(events.count(StringName("dragon_"+kind+"_hit")) == 1, "second boss hit cannot repeat for " + kind)
		shot.queue_free()
		await frames(2)
	# Rejected damage and distant pearl explosions must remain silent.
	for kind in ["column", "wave", "jet", "pearl"]:
		hero.invulnerable = 99
		var shot = boss.make_attack(kind,hero.position+Vector2(0,-70),Vector2.LEFT,0,4,20)
		shot.set_physics_process(false)
		events.clear()
		shot._physics_process(0.016)
		check(not events.has(StringName("dragon_"+kind+"_hit")), "invulnerability prevents false impact sound " + kind)
		shot.queue_free()
		await frames(2)
	events.clear()
	boss.begin_move("jet",1.0)
	boss.countered()
	await frames(3)
	check(not events.has(&"dragon_jet_cast"), "interrupted telegraph does not play release sound")
	events.clear()
	boss.begin_move("dive",0.1)
	boss.execute_move()
	check(events.count(&"dragon_dive_cast") == 1, "dive release plays sound 10")
	var crab = level.spawn_sea_enemy("crab",hero.position+Vector2(60,0))
	crab.set_physics_process(false)
	hero.invulnerable = 0
	level.shake = 0.0
	var hp_before: int = hero.hp
	events.clear()
	crab.begin_move("claw",0.25)
	await frames(12)
	check(hero.hp == hp_before and not events.has(&"mob_hit"), "claw warning stays silent before damage")
	await frames(24)
	check(hero.hp == hp_before - int(crab.config.damage) and events.count(&"mob_hit") == 1 and level.shake >= 1.3,
		"new sea crab claw keeps its shake and plays one hit sound after damage")
	for kind in ["spear", "column"]:
		var shot = crab.make_attack(kind,hero.position+Vector2(0,-60),Vector2.LEFT,0,4,10)
		shot.set_physics_process(false)
		hero.invulnerable = 0
		events.clear()
		shot._physics_process(0.016)
		check(events.count(&"mob_hit") == 1, "sea small enemy projectile uses sound 14 " + kind)
		shot.queue_free()
		await frames(2)

func check_cloud_audio() -> void:
	Session.profile.cleared_levels = ["level_01", "level_02"]
	var entered: bool = game.select_map("level_03")
	check(entered, "third chapter opens after the sea clear with audio installed")
	if not entered:
		return
	check(GameAudio.current_music == &"level_03" and GameAudio.music_player.stream.loop, "third map switches to looping Sumeru music")
	var level = game.level
	var hero = level.player
	await frames(8)
	level.set_physics_process(false)
	for enemy in level.living:
		enemy.set_physics_process(false)
	events.clear()
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	await frames(62)
	check(events.count(&"jump") == 1 and events.count(&"land") == 1, "cloud entry uses shared real jump and landing sounds")

	var beast = level.living[0]
	var before: int = hero.hp
	hero.invulnerable = 0.0
	events.clear()
	beast.wind_up(hero.position)
	beast.advance_attack()
	for i in 2:
		beast.attack_at(hero.position + Vector2(0, -57))
	check(hero.hp == before - int(beast.config.damage) and events.count(&"mob_hit") == 1, "cloud beast melee plays one sound for actual damage")

	var banner = level.living[1]
	var damage: int = banner.config.damage
	before = hero.hp
	events.clear()
	level.fire_cloud_shot(banner, "orb", hero.position + Vector2(-24, -60), Vector2.RIGHT, damage)
	await frames(4)
	check(hero.hp == before and not events.has(&"mob_hit"), "cloud orb stays silent during invulnerability")
	hero.invulnerable = 0.0
	level.fire_cloud_shot(banner, "orb", hero.position + Vector2(-24, -60), Vector2.RIGHT, damage)
	await frames(4)
	check(hero.hp == before - damage and events.count(&"mob_hit") == 1, "cloud orb plays one sound after actual damage")
