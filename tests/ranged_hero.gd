extends Node

var game
var level
var hero
var out := ""
var chapter := "ui"
var checks: Array[Dictionary] = []
var failures := 0
var graphical := false
var recording := ""
var recorded := 0

func check(ok: bool, label: String, details: Dictionary = {}) -> void:
	checks.append({"chapter": chapter, "check": label, "passed": ok, "details": details})
	if not ok:
		failures += 1
	print("RANGED ", "PASS " if ok else "FAIL ", chapter, " ", label, " ", details)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	graphical = "--ranged-visible" in OS.get_cmdline_user_args()
	out = Session.slot_root.get_base_dir() + "/evidence/"
	DirAccess.make_dir_recursive_absolute(out)
	if graphical and DisplayServer.get_name() == "headless":
		check(false, "visible renderer available")
		finish()
		return
	await ticks(3)
	await ui_fixture()
	if Session.active_slot_id.is_empty():
		finish()
		return
	for id in ["level_01", "level_02", "level_03"]:
		chapter = id
		if not await enter(id):
			continue
		await locomotion()
		match id:
			"level_01": await mountain()
			"level_02": await sea()
			"level_03": await clouds()
		await boss_fight(id)
	finish()

func finish() -> void:
	release()
	var file := FileAccess.open(out + "report.json", FileAccess.WRITE)
	if file == null:
		push_error("Cannot write ranged test report to " + out)
		get_tree().quit(1)
		return
	file.store_string(JSON.stringify({
		"graphical":graphical, "checks":checks, "failures":failures,
		"fixture":"New level 1 Shuangzhi with level_01 and level_02 cleared flags. "
			+ "Direct staging at selected coordinates/checkpoints and boss states is recorded in the runbook. "
			+ "Arrow and incoming hit assertions observe HP changes from real gameplay collisions."
	}, "  "))
	file.close()
	print("RANGED RESULT ", checks.size(), " checks; ", failures, " failures; ", out)
	GameAudio.quit_game(0 if failures == 0 else 1)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func release() -> void:
	for action in ["move_left", "move_right", "jump", "attack", "cloud_descend", "interact"]:
		if InputMap.has_action(action):
			Input.action_release(action)

func tap(action: String) -> void:
	Input.action_press(action)
	await ticks(2)
	Input.action_release(action)

func snapshot(label: String) -> void:
	if graphical:
		var was_paused := get_tree().paused
		get_tree().paused = true
		await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png(out + label + ".png") == OK, "saved frame " + label)
		get_tree().paused = was_paused

func start_record(label: String) -> void:
	if graphical:
		recording = label
		recorded = 0
		DirAccess.make_dir_recursive_absolute(out + label)

func _process(_delta: float) -> void:
	if recording.is_empty() or Engine.get_process_frames() % 3 != 0:
		return
	var image := get_viewport().get_texture().get_image()
	if image != null:
		image.resize(768, 432, Image.INTERPOLATE_BILINEAR)
		image.save_png(out + recording + "/%04d.png" % recorded)
		recorded += 1

func ui_fixture() -> void:
	check(game.mode == "save_slots" and Session.list_slots().size() == 3, "startup shows three slots")
	await snapshot("01_slots")
	game.show_character_select("slot_02")
	check(game.mode == "character_select", "empty slot opens character choice")
	await snapshot("02_character_choice")
	game.create_character("slot_02", "shuangzhi")
	check(Session.active_slot_id == "slot_02" and Session.character_id() == "shuangzhi", "created via character choice")
	if Session.active_slot_id.is_empty():
		return
	if game.mode == "opening":
		game.opening_view.advance(29.0)
		check("霜枝" in game.opening_view.body.text and "她" in game.opening_view.body.text, "opening uses Shuangzhi story")
		await snapshot("03_opening")
		game.opening_view.advance(60.0)
		game.opening_view.request_departure()
	check(game.mode == "menu", "opening leads to journey map")
	game.open_bag()
	check(game.panel_open, "character page opens")
	await snapshot("04_character_page")
	game.close_overlay()
	game.open_skills()
	check(game.panel_open, "ability page opens")
	game.close_overlay()
	game.show_camp()
	check(game.mode == "camp", "camp opens for empty equipment profile")
	game.show_shop()
	check(game.mode == "shop", "shop shows staged capabilities")
	game.show_achievements()
	game.show_tasks()
	game.show_menu()
	Session.profile.cleared_levels = ["level_01", "level_02"]
	check(Session.commit(), "fixture grants only chapter unlock flags")

func enter(id: String) -> bool:
	release()
	game.start_run(id)
	level = game.level
	var entered: bool = is_instance_valid(level) and is_instance_valid(level.player)
	check(entered, "production start_run creates the player")
	if not entered:
		return false
	hero = level.player
	await ticks(8)
	check(hero.group == "shuangzhi" and is_instance_valid(hero.run_rig) and hero.held_weapon == null,
		"correct art, run rig and fixed bow")
	check(game.field_hud.slots.size() == 2, "HUD offers only bow and jump")
	await snapshot(id + "_entry")
	return true

func settle(at: Vector2, count := 7) -> void:
	release()
	hero.clear_action(true)
	hero.position = at
	hero.velocity = Vector2.ZERO
	await ticks(count)

func locomotion() -> void:
	var start: Vector2 = hero.position
	check(hero.is_on_floor(), "spawn feet meet walkable surface")
	start_record(chapter + "_run_jump")
	Input.action_press("move_right")
	await ticks(12)
	var right: float = hero.position.x
	var used_run: bool = hero.run_rig.visible and hero.run_rig.frame_step > 0
	Input.action_release("move_right")
	await ticks(8)
	var stopped: bool = not hero.run_rig.visible
	Input.action_press("move_left")
	await ticks(8)
	check(right > start.x + 20 and hero.position.x < right and hero.facing == -1 and hero.visual.scale.x < 0
		and used_run and stopped, "run right, idle and mirrored movement left")
	Input.action_release("move_left")
	await ticks(5)
	var floor_y: float = hero.position.y
	await tap("jump")
	await ticks(20)
	check(hero.jump_count == 1 and hero.position.y < floor_y - 75, "first jump ascends")
	var second_at: float = hero.position.y
	await tap("jump")
	await ticks(9)
	check(hero.jump_count == 2 and hero.position.y < second_at - 25, "second jump adds height")
	await ticks(68)
	check(hero.is_on_floor() and absf(hero.position.y - floor_y) < 3.0, "land back on surface")
	recording = ""

func texture_is(clip: String) -> bool:
	for i in range(1,7):
		if hero.sprite.texture == DB.pose("shuangzhi", "%s_%02d" % [clip,i]):
			return true
	return false

func count_arrows() -> int:
	var count := 0
	for shot in level.shots.get_children():
		if is_arrow(shot):
			count += 1
	return count

func is_arrow(shot: Node) -> bool:
	var script: Script = shot.get_script()
	return script != null and script.resource_path == "res://scripts/ranged_arrow.gd"

func arrows_for(ticks_to_watch: int, held := false) -> int:
	var seen := {}
	Input.action_press("attack")
	for i in ticks_to_watch:
		if not held and i == 2:
			Input.action_release("attack")
		for shot in level.shots.get_children():
			if is_arrow(shot):
				seen[shot.get_instance_id()] = true
		await ticks(1)
	Input.action_release("attack")
	return seen.size()

func wait_for_hit(target, previous: int, limit: int) -> int:
	for i in limit:
		if not is_instance_valid(target):
			return 0
		if target.hp < previous:
			break
		await ticks(1)
	return target.hp if is_instance_valid(target) else 0

func mountain() -> void:
	level.active = {"id":"ranged_fixture", "waves":[[]]}
	await settle(Vector2(560,619))
	start_record("mountain_shoot")
	var before: Vector2 = hero.position
	Input.action_press("attack")
	Input.action_press("move_right")
	await ticks(12)
	check(texture_is("shoot") and hero.position.distance_to(before) < 1.0 and count_arrows() == 0,
		"ground draw stays in place and does not release early")
	Input.action_release("attack")
	Input.action_release("move_right")
	await tap("jump")
	await ticks(28)
	check(count_arrows() == 0 and hero.jump_count == 1, "jump cancels ground shot before release")
	await ticks(35)
	check(await arrows_for(101, true) == 3, "held J releases exactly once per cycle")
	await ticks(54)
	recording = ""
	await settle(Vector2(940,619))
	start_record("mountain_air_shoot")
	Input.action_press("move_right")
	await tap("jump")
	await tap("attack")
	check(texture_is("shoot_air_up"), "rising attack uses dedicated frames")
	await ticks(24)
	var moved: bool = hero.position.x > 1000
	check(moved and count_arrows() > 0, "air shooting permits movement and releases")
	await ticks(55)
	await settle(Vector2(940,619))
	await tap("jump")
	await ticks(31)
	await tap("attack")
	check(texture_is("shoot_air_down"), "falling attack uses dedicated frames")
	await ticks(42)
	check(hero.is_on_floor() and count_arrows() == 0, "landing cancels an unreleased falling shot")
	await settle(Vector2(940,212), 5)
	hero.velocity.y = 125.0
	await tap("attack")
	check(texture_is("shoot_air_down"), "falling from high entry uses falling shot")
	await ticks(26)
	check(count_arrows() == 1, "falling shot releases before deep landing")
	await ticks(66)
	recording = ""
	await settle(Vector2(2122,667))
	var water_speed: float = level.ground_walk_scale(hero.position)
	check(water_speed < 1.0 and hero.is_on_floor(), "shallow water scales movement", {"factor":water_speed})
	await settle(Vector2(2935,619))
	await tap("jump")
	await ticks(20)
	await tap("jump")
	await ticks(55)
	check(hero.is_on_floor() and absf(hero.position.y - 464.0) < 3.0, "double jump lands on bamboo deck")
	await settle(Vector2(560,619))
	level.cleared.append("tutorial")
	var mummy = level.spawn_enemy("wood_puppet", Vector2(770,620), 30)
	mummy.set_physics_process(false)
	await ticks(3)
	var hp: int = mummy.hp
	await tap("attack")
	var struck := await wait_for_hit(mummy, hp, 55)
	check(hp - struck == roundi(Session.stats().attack * 1.6), "arrow hits bamboo puppet", {"before":hp, "after":struck})
	mummy.set_physics_process(true)
	mummy.phase_time = 20.0
	await ticks(10)
	await tap("attack")
	await ticks(75)
	check(level.total_kills > 0 and not level.pickups.is_empty(), "arrow kill runs normal drop and reward path")
	level.active = {"id":"ranged_fixture", "waves":[[]]}
	var moth = level.spawn_enemy("lantern_moth", hero.position + Vector2(165,-104))
	moth.set_physics_process(false)
	hero.facing = 1
	await ticks(3)
	hp = moth.hp
	await tap("attack")
	struck = await wait_for_hit(moth, hp, 56)
	check(struck < hp, "arrow hits flying lamp moth", {"before":hp, "after":struck})
	await ticks(17)
	await tap("jump")
	await ticks(20)
	await tap("attack")
	moth.position = hero.position + Vector2(32,-55)
	level.spawn_projectile(moth)
	start_record("mountain_air_hurt")
	await incoming(moth, 21, "lamp moth projectile", "hurt_air")
	await ticks(24)
	check(count_arrows() == 0, "accepted airborne hit cancels unreleased arrow")
	recording = ""
	moth.queue_free()
	await ticks(32)
	await settle(Vector2(560,619))
	var attacker = level.spawn_enemy("wood_puppet", Vector2(640,620))
	attacker.facing = -1
	attacker.phase_time = 0.0
	await incoming(attacker, 95, "wood puppet", "hurt_light")
	hero.hp = 1
	hero.invulnerable = 0.0
	attacker.phase = "wait"
	attacker.phase_time = 0.0
	attacker.position.x = hero.position.x + 75
	start_record("mountain_death_retry")
	await ticks(100)
	await death_retry(Vector2(160,620))
	recording = ""

func incoming(attacker, limit: int, name_: String, pose := "") -> void:
	var before: int = hero.hp
	var after := await wait_for_hit(hero, before, limit)
	check(after < before and is_instance_valid(attacker), name_ + " damages player", {"before":before, "after":after})
	if not pose.is_empty():
		await ticks(2)
		check(texture_is(pose), "selected " + pose + " on accepted hit")
		if graphical:
			await snapshot(chapter + "_" + pose)

func death_retry(expected: Vector2) -> void:
	check(hero.dead and game.mode == "dead" and count_arrows() == 0, "death overlay and shot cleanup")
	await snapshot(chapter + "_dead")
	game.retry()
	level = game.level
	hero = level.player
	await ticks(6)
	check(not hero.dead and game.mode == "play" and hero.hp == Session.stats().hp
		and hero.position.distance_to(expected) < 3.0, "retry restores correct entry and health",
		{"expected":str(expected), "actual":str(hero.position)})
	await snapshot(chapter + "_retry")

func sea() -> void:
	level.active = {"id":"ranged_fixture"}
	var stage: Vector2 = Vector2(level.stages[1].spawn[0],level.stages[1].spawn[1])
	await settle(stage)
	check(hero.is_on_floor(), "higher landing remains traversable", {"position":str(hero.position)})
	await settle(Vector2(2650,699))
	Input.action_press("move_right")
	await ticks(45)
	release()
	check(hero.position.x < 2700, "closed tide gate blocks traversal")
	await settle(Vector2(1650,179))
	await tap("interact")
	check(level.mechanisms[0].opened, "E opens tide gate from its detour")
	var vortex = level.hazards[1]
	vortex.clock = 1.2
	await settle(vortex.position + Vector2(-94,0), 3)
	var x: float = hero.position.x
	await ticks(8)
	check(level.environment_current(hero).x > 0.0 and hero.position.x > x, "vortex moves an idle player")
	await settle(Vector2(14825,619))
	var crab = level.spawn_sea_enemy("crab", Vector2(15005,620))
	crab.set_physics_process(false)
	hero.facing = 1
	var wall: StaticBody2D = level.wall(Vector2(14910,534), Vector2(12,172), level.gates)
	await ticks(4)
	var hp: int = crab.hp
	await tap("attack")
	await ticks(55)
	check(crab.hp == hp, "solid terrain blocks arrow before crab")
	wall.queue_free()
	await ticks(6)
	await tap("attack")
	var struck := await wait_for_hit(crab, hp, 60)
	check(struck < hp, "unblocked arrow hits crab", {"before":hp, "after":struck})
	crab.position.x = hero.position.x + 48
	crab.set_physics_process(true)
	start_record("sea_hurt_retry")
	await incoming(crab, 150, "crab", "hurt_light")
	level.cleared = ["sea_0"]
	level.save_landing(1)
	await settle(Vector2(stage.x,1055), 4)
	await death_retry(stage)
	recording = ""
	check(level.mechanisms[0].opened, "retry retains opened tide gate")

func clouds() -> void:
	# Cancel the initial encounter scheduler while testing isolated cloud surfaces.
	for enemy in level.living:
		enemy.queue_free()
	level.living.clear()
	level.active = {"id":"ranged_fixture", "name":"云台"}
	var p01 = level.platforms.P01
	var p02 = level.platforms.P02
	await settle(Vector2(467,p01.position.y - 1))
	Input.action_press("move_right")
	await tap("jump")
	await ticks(20)
	await tap("jump")
	for i in 66:
		if hero.position.x >= 623:
			Input.action_release("move_right")
		if level.floor_platform(hero) == p02:
			break
		await ticks(1)
	check(level.floor_platform(hero) == p02, "double jump bridges P01 to P02")
	release()
	Input.action_press("cloud_descend")
	await tap("jump")
	release()
	await ticks(12)
	check(hero.position.y > p02.position.y + 10.0, "S plus K drops through a one-way cloud")
	var moving = level.platforms.P09
	moving.motion_time = 2.6
	await ticks(2)
	await settle(moving.position + Vector2(0,-1))
	var x: float = hero.position.x
	await ticks(28)
	check(level.floor_platform(hero) == moving and absf(hero.position.x - x) > 20 and not hero.run_rig.visible,
		"moving platform carries player without a run pose")
	var dispersing = level.platforms.P04
	await settle(dispersing.position + Vector2(0,-1))
	await ticks(81)
	check(dispersing.state == "dispersed" and hero.position.y > dispersing.position.y, "weighted cloud disperses")
	var section: Dictionary = level.settings.encounters[0]
	level.active = section
	await settle(Vector2(660,p02.position.y - 1))
	level.spawn_cloud_enemy("beast", Vector2(820,p02.position.y - 1), 0)
	var beast = level.living.back()
	beast.set_physics_process(false)
	hero.facing = 1
	var hp: int = beast.hp
	await tap("attack")
	var struck := await wait_for_hit(beast, hp, 56)
	check(struck < hp, "arrow hits cloud beast", {"before":hp, "after":struck})
	beast.queue_free()
	await ticks(8)
	level.spawn_cloud_enemy("crow", hero.position + Vector2(185,-70), 1)
	var crow = level.living.back()
	crow.set_physics_process(false)
	hp = crow.hp
	await tap("attack")
	struck = await wait_for_hit(crow, hp, 56)
	check(struck < hp, "arrow hits flying crow", {"before":hp, "after":struck})
	crow.set_physics_process(true)
	hero.invulnerable = 0.0
	await incoming(crow, 240, "crow")
	level.remember_landing("cloud_valley", "P06", 520)
	var expected := Vector2(520,level.platforms.P06.position.y)
	await settle(Vector2(550, float(level.settings.world_size[1]) + 10), 3)
	await death_retry(expected)

func boss_fight(id: String) -> void:
	if id == "level_03":
		level.cleared = level.settings.encounters.map(func(entry): return entry.id)
		hero.position = Vector2(455,level.summit.position.y - 1)
	elif id == "level_02":
		hero.position = Vector2(14860,619)
	else:
		hero.position = Vector2(7900,619)
	hero.velocity = Vector2.ZERO
	level.start_boss()
	if game.dialogue_open:
		game.finish_dialogue()
	await ticks(8)
	var boss = level.boss
	if not is_instance_valid(boss):
		check(false, "boss fixture attaches actual boss")
		return
	match id:
		"level_01":
			hero.position = boss.position + Vector2(-113,0)
			boss.phase_time = 0.0
		"level_02":
			boss.position = Vector2(15160,620)
			hero.position = boss.position + Vector2(-178,0)
			boss.facing = -1
			boss.move_name = "wave"
			boss.execute_move()
		"level_03":
			await ticks(65)
			hero.position = boss.position + Vector2(150,0)
			boss.next_move = 0
			boss.begin_windup(hero.position.x)
	await incoming(boss, 115, "boss", "hurt_heavy" if id == "level_03" else "hurt_light")
	await ticks(13)
	boss.set_physics_process(false)
	level.clear_shots()
	hero.invulnerable = 0.0
	var side := 1 if boss.position.x > level.boss_left + 340 else -1
	await settle(boss.position + Vector2(-side*215,0), 4)
	hero.facing = side
	if id == "level_03":
		boss.enter("recover", 30.0)
	elif id == "level_02":
		boss.state = "recover"
	else:
		boss.phase = "recover"
	var hp: int = boss.hp
	await tap("attack")
	var struck := await wait_for_hit(boss, hp, 59)
	check(struck < hp, "bow connects in boss's damageable window", {"before":hp, "after":struck})
	boss.hp = 1
	await ticks(15)
	start_record(chapter + "_victory")
	await tap("attack")
	for i in 540:
		if is_instance_valid(game.victory_portal):
			break
		await ticks(1)
	check(level.boss_done and is_instance_valid(game.victory_portal), "real last arrow reaches finishing sequence and portal")
	if is_instance_valid(game.victory_portal):
		hero.position = game.victory_portal.position
		await ticks(37)
		game.enter_victory_portal()
		await ticks(22)
		check(game.mode == "clear", "victory portal reaches results")
		check(Session.claim_quest(id) and Session.chapter_record(id).size() > 0, "task reward saves real battle result")
	recording = ""
