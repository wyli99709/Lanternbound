extends Node
const Rules = preload("res://scripts/journey_rules.gd")
const OUT = "res://validation/boss_finish_20261127/regression/"
var game
var checks = 0
var failures = 0
var graphical = false
var screenshots: Array = []
var motion_frames: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PROGRESS PASS " if ok else "PROGRESS FAIL ",message)

func frames(count: int = 3) -> void:
	for i in count:
		await get_tree().process_frame

func motion(id: String) -> void:
	if not graphical:
		return
	await RenderingServer.frame_post_draw
	var path = OUT+"motion/"+id+".png"
	get_viewport().get_texture().get_image().save_png(path)
	motion_frames.append(path)

func wait_for_portal(record: bool = false) -> void:
	for i in 240:
		if game.mode != "finishing":
			return
		await frames(1)
		if record and graphical and i%6 == 0:
			await motion("finish_%03d" % i)
	check(false,"boss finisher finishes within its bounded duration")

func use_portal() -> void:
	var portal = game.level.exit_portal
	game.level.player.position = portal.position+Vector2(-30,-2)
	await frames(36)
	await key(KEY_W)
	await frames(22)

func shot(id: String) -> void:
	await frames()
	if not graphical:
		return
	if game.mode == "clear" and game.ending_view.modulate.a < 0.999:
		await get_tree().create_timer(0.3,true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT+id+".png")
	screenshots.append(id)

func key(code: int) -> void:
	for pressed in [true,false]:
		var e = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await frames()

func click_at(point: Vector2) -> void:
	var move = InputEventMouseMotion.new()
	move.position = point
	Input.parse_input_event(move)
	await frames(2)
	for pressed in [true,false]:
		var event = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(3)

func grading() -> void:
	for entry in Rules.data().chapters:
		check(Rules.evaluate(entry.id,entry.times[0],80,100,0).grade == "至尊",entry.id+" supreme inclusive boundaries")
		check(Rules.evaluate(entry.id,entry.times[0]+0.01,100,100,0).grade == "甲",entry.id+" time above supreme falls to A")
		check(Rules.evaluate(entry.id,entry.times[0],79,100,0).grade == "甲",entry.id+" HP below supreme falls to A")
		check(Rules.evaluate(entry.id,entry.times[1],50,100,1).grade == "甲",entry.id+" A inclusive boundaries")
		check(Rules.evaluate(entry.id,entry.times[1]+0.01,50,100,1).grade == "乙",entry.id+" time above A falls to B")
		check(Rules.evaluate(entry.id,entry.times[0],100,100,2).grade == "乙",entry.id+" deaths affect rank despite fast time and full HP")
		check(Rules.evaluate(entry.id,entry.times[2],20,100,3).grade == "乙",entry.id+" B inclusive boundaries")
		check(Rules.evaluate(entry.id,entry.times[2]+0.01,100,100,0).grade == "丙",entry.id+" slow clear remains C")
		check(Rules.evaluate(entry.id,1,19,100,0).grade == "丙" and Rules.evaluate(entry.id,1,100,100,4).grade == "丙",entry.id+" status thresholds independently enforced")
	check(Rules.format_time(240.01)=="04:01","display rounds up so nonqualifying time never looks equal to threshold")

func clock_and_hits() -> void:
	game.start_run()
	await frames(5)
	var arena = game.level
	arena.set_physics_process(false)
	arena.player.set_physics_process(false)
	var before = Session.run_stats.seconds
	await frames(6)
	check(Session.run_stats.seconds > before,"active play advances run clock")
	game.open_bag()
	before = Session.run_stats.seconds
	await frames(5)
	check(Session.run_stats.seconds == before,"equipment panel pauses run clock")
	game.close_overlay()
	game.dialogue_open = true
	before = Session.run_stats.seconds
	await frames(5)
	check(Session.run_stats.seconds == before,"boss dialogue excluded from clock")
	game.dialogue_open = false
	var target = arena.spawn_enemy("bamboo_guardian",Vector2(500,620))
	target.set_physics_process(false)
	target.hp = 5000
	arena.player.action = {}
	var hit = preload("res://scripts/hit.gd").new(Vector2(100,100),16)
	arena.player.deal_hit(target,1,false,false,hit)
	arena.player.deal_hit(target,1,false,false,hit)
	check(Session.run_stats.chain == 2 and Session.run_stats.max_combo == 2,"confirmed real damage increments highest combo")
	arena.player.invulnerable = 0
	arena.player.take_damage(1)
	check(Session.run_stats.chain == 0 and Session.run_stats.max_combo == 2,"actual damage breaks combo without deleting maximum")
	Session.note_hit()
	Session.tick_run(2.51)
	check(Session.run_stats.chain == 0,"combo expires after active 2.5 second gap")
	before = Session.run_stats.seconds
	arena.player.invulnerable = 0
	arena.player.take_damage(10000)
	await frames(5)
	check(game.mode == "dead" and Session.run_stats.deaths == 1,"actual death counted once")
	check(Session.run_stats.seconds >= before,"time accrued before death retained")
	before = Session.run_stats.seconds
	await frames(4)
	check(Session.run_stats.seconds == before,"death menu excluded from time")
	game.retry()
	await frames(3)
	check(Session.run_stats.deaths == 1 and Session.run_stats.seconds >= before,"retry preserves cumulative time and death count")
	game.show_menu()

func chapter_flow(id: String, ordinal: int) -> void:
	game.start_run(id)
	await frames(4)
	var arena = game.level
	arena.set_physics_process(false)
	arena.actors.process_mode = Node.PROCESS_MODE_DISABLED
	arena.player.set_physics_process(false)
	var gate_point = arena.victory_exit_position()
	arena.player.position = gate_point+Vector2(-340,-2)
	arena.camera.position = Vector2((arena.victory_walk_bounds().x+arena.victory_walk_bounds().y)*0.5,gate_point.y-260)
	arena.camera.zoom = Vector2.ONE
	arena.camera.force_update_scroll()
	Session.run_stats.seconds = [180.0,600.0,1000.0][ordinal]
	Session.run_stats.deaths = [0,1,4][ordinal]
	Session.run_stats.max_combo = 12+ordinal
	arena.player.hp = Session.stats().hp
	arena.begin_boss_fight()
	check(is_instance_valid(arena.boss),id+" real boss instantiated")
	var before = Session.profile.materials.spirit_sand
	if id == "level_03":
		# Arrival is deliberately invulnerable; test the actual damage path in recovery.
		arena.boss.state = "recover"
	arena.boss.take_damage(100000)
	await frames(12)
	check(game.mode == "finishing" and arena.cutscene_active and not is_instance_valid(game.ending_view),id+" lethal boss damage starts final-blow sequence before results")
	check(Session.run_stats.frozen and arena.process_mode == Node.PROCESS_MODE_DISABLED,id+" last-hit score and world simulation freeze together")
	await key(KEY_W)
	await key(KEY_ENTER)
	check(game.mode == "finishing",id+" W and Enter cannot bypass the final-blow sequence")
	await shot(id+"_finisher")
	await wait_for_portal(ordinal == 0)
	check(game.mode == "play" and arena.victory_finished and is_instance_valid(arena.exit_portal),id+" final blow restores the arena with a ground portal")
	check(not is_instance_valid(game.ending_view),id+" portal does not open results automatically")
	var frozen_at_portal = Session.run_stats.seconds
	var saved_result = Session.run_result.duplicate(true)
	var portal = arena.exit_portal
	check(portal.position.distance_to(arena.victory_exit_position()) < 1,id+" portal stands on its own boss arena floor")
	check(not arena.player.take_damage(9999),id+" the completed arena cannot invalidate victory through damage")
	await key(KEY_W)
	await key(KEY_ENTER)
	check(game.mode == "play",id+" distant W and Enter do not open results or return to map")
	var x_before = arena.player.position.x
	Input.action_press("move_right")
	await frames(24)
	Input.action_release("move_right")
	check(arena.player.position.x > x_before+40,id+" character can walk toward the portal after the sequence")
	if ordinal == 0:
		arena.player.position = portal.position+Vector2(-65,-2)
		for sample in 18:
			await frames(6)
			await motion("portal_%03d" % sample)
	await shot(id+"_portal")
	if graphical and ordinal == 0:
		for dims in [Vector2i(960,540),Vector2i(1920,1080)]:
			get_window().size = dims
			await frames(12)
			await shot("portal_"+str(dims.x))
		get_window().size = Vector2i(1280,720)
		await frames(8)
	var age_before = portal.material_fx.get_shader_parameter("age")
	await frames(20)
	check(float(portal.material_fx.get_shader_parameter("age")) > float(age_before),id+" portal flames and spark phases advance continuously")
	check(Session.run_stats.seconds == frozen_at_portal and Session.run_result == saved_result,id+" walking and waiting do not change the recorded grade or life")
	var clears_before = Session.chapter_record(id).clears
	var stored = JSON.parse_string(FileAccess.get_file_as_string(Session.save_path))
	var stored_result = stored.profile.journey_progress.results[id].last
	check(id in stored.profile.cleared_levels and stored_result.grade == saved_result.grade and is_equal_approx(float(stored_result.seconds),float(saved_result.seconds)) and stored_result.hp == saved_result.hp and stored_result.max_combo == saved_result.max_combo and stored_result.deaths == saved_result.deaths,id+" clear and frozen result are already committed before W")
	Session.run_result = {}
	game.load_level()
	arena = game.level
	await frames(5)
	check(game.mode == "play" and is_instance_valid(arena.exit_portal) and Session.chapter_record(id).clears == clears_before,id+" rebuilding a completed arena restores its portal without duplicate credit")
	check(Session.run_result == saved_result,id+" reload restores the same committed result")
	await use_portal()
	check(game.mode == "clear",id+" nearby W enters the original rating screen")
	if not is_instance_valid(game.ending_view):
		return
	check(not is_instance_valid(game.world_ceremony) and game.ending_view.get_script().resource_path.ends_with("ending_view.gd"),id+" no overhead collection or automatic homecoming")
	check(Session.has_cleared(id) and not Session.has_lamp(id),id+" clear saved separately from task lamp")
	check(Session.profile.materials.spirit_sand == before,id+" result grants no implicit sand")
	check(Session.run_result.grade == ["至尊","甲","丙"][ordinal],id+" actual result uses recorded run status")
	var frozen = Session.run_stats.seconds
	await frames(4)
	check(Session.run_stats.seconds == frozen,id+" clock frozen at victory")
	if ordinal < 2:
		check(DB.level_unlocked("level_0%d" % (ordinal+2),Session.profile),id+" next chapter unlocks before reward claim")
	await shot(id+"_result")
	game.show_codex()
	var codex = game.overlay.get_child(0)
	codex.select_lamp(ordinal)
	check(not codex.artifacts[ordinal].lit and "任务" in codex.detail_body.text,id+" codex accurately marks unclaimed lamp")
	game.close_overlay()
	game.show_tasks(id)
	var view = game.overlay.get_child(0)
	check(not view.artifacts[ordinal].lit and view.get_node_or_null("ClaimTask") != null,id+" task reward is available with unlit lamp")
	await frames()
	var expected_intro := str(Rules.chapter(id).intro).replace("{hero}", Session.character_name())
	var intros: Array = view.get_children().filter(func(node): return node is Label and node.text == expected_intro)
	var intro: Label = intros.front() if not intros.is_empty() else null
	check(intro != null and intro.size.x <= 550 and intro.get_line_count() > 1
		and intro.position.y + intro.size.y <= 345, id+" task introduction wraps within its page")
	await shot(id+"_task_ready")
	view.get_node("ClaimTask").pressed.emit()
	await frames(4)
	check(game.mode == "reward" and Session.has_lamp(id) and Session.quest_claimed(id),id+" reward claim saves lamp before ceremony")
	check(Session.profile.materials.spirit_sand == before+int(Rules.chapter(id).reward_sand),id+" task sand granted exactly once")
	check(game.ending_view.lamp.index == ordinal and not is_instance_valid(game.world_ceremony),id+" only chapter-correct homecoming scene plays")
	check(no_hero_texture(game.ending_view),id+" reward ceremony contains no hero renderer")
	if graphical:
		await get_tree().create_timer(4.9,true).timeout
	await shot(id+"_reward")
	await key(KEY_ENTER)
	check(game.mode == "menu" and is_instance_valid(game.overlay),id+" skip or finish returns to Tasks")
	check(game.overlay.get_child(0).artifacts[ordinal].lit,id+" task shrine shows claimed lamp")
	var saved = Session.profile.duplicate(true)
	check(not Session.claim_quest(id) and Session.profile == saved,id+" duplicate reward blocked")
	game.close_overlay()

func persistence_and_failures() -> void:
	check(Session.lamp_count()==3 and Session.all_lamps_lit(),"three claimed chapters light three stored lamps")
	var save_path = Session.save_path
	Session.begin_run()
	Session.run_stats.seconds = 9000.0
	Session.run_stats.deaths = 5
	Session.freeze_run(10,100)
	var before = Session.profile.duplicate(true)
	Session.save_path = "res://missing_progress_test_folder/save.json"
	check(not Session.complete_level() and Session.profile == before,"failed result save rolls back clear and best record")
	Session.save_path = save_path
	check(Session.complete_level(),"frozen result can be saved on retry")
	check(Session.chapter_record("level_01").best.grade == "至尊" and Session.chapter_record("level_01").last.grade == "丙","replay updates last without lowering best rank")
	var once = Session.profile.duplicate(true)
	check(Session.complete_level() and Session.profile == once,"repeated completion does not count a second clear")
	check(Session.load_game() and Session.lamp_count()==3 and Session.chapter_record("level_01").best.grade == "至尊","reload preserves lamps and best grades")
	# Old profiles contain clears but no new progress object. Never remove their lamps.
	var legacy = Session.committed.duplicate(true)
	legacy.profile.erase("journey_progress")
	var file = FileAccess.open(save_path,FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(Session.load_game() and Session.lamp_count()==3,"legacy migration preserves previously collected lamps")
	check(Session.chapter_record("level_01").is_empty(),"legacy migration does not invent historical grades")
	before = Session.profile.duplicate(true)
	Session.save_path = "res://missing_progress_test_folder/save.json"
	check(not Session.claim_quest("level_01") and Session.profile == before,"failed task claim gives neither lamp nor sand")
	Session.save_path = save_path
	game.show_menu()
	game.show_tasks()
	game.overlay.get_child(0).get_node("ClaimTask").pressed.emit()
	check(game.mode == "menu" and Session.quest_claimed("level_01"),"legacy sand claim does not repeat an already collected lamp ceremony")
	game.close_overlay()
	# Actual UI for failed victory save and its retry action.
	game.start_run("level_01")
	game.level.set_physics_process(false)
	Session.save_path = "res://missing_progress_test_folder/save.json"
	game.level.begin_victory_cutscene()
	await wait_for_portal()
	check(game.mode == "save_error" and game.level.pending_victory and game.ending_view.kind == "save_error","failed victory commit has visible retry screen")
	await shot("result_save_error")
	Session.save_path = save_path
	game.ending_view.completion.get_node("RetryVictorySave").pressed.emit()
	await frames(4)
	check(game.mode == "play" and not game.level.pending_victory and is_instance_valid(game.level.exit_portal),"UI retry commits same frozen result and enables the portal")
	await use_portal()
	check(game.mode == "clear","save retry still requires nearby W before results")
	game.show_menu()

func achievements() -> void:
	Session.profile.level = 10
	Session.profile.learned_skills = ["dash","lantern_wheel","tidal_spin","sunfall","lamp_mark"]
	Session.profile.skill_levels = {"dash":4,"lantern_wheel":4,"tidal_spin":4,"sunfall":2}
	for id in ["copper_armor","silver_armor","gold_armor"]:
		if not id in Session.profile.owned_equipment:
			Session.profile.owned_equipment.append(id)
	Session.profile.equipped.armor = "gold_armor"
	for entry in Rules.data().chapters:
		Session.profile.journey_progress.results[entry.id] = {"best":Rules.evaluate(entry.id,100,100,100,0),"no_death":true}
	Session.profile.journey_progress.lamps = ["level_01","level_02","level_03"]
	Session.commit()
	var path = Session.save_path
	var before = Session.profile.duplicate(true)
	Session.save_path = "res://missing_progress_test_folder/save.json"
	check(not Session.claim_achievement("clear_01") and Session.profile == before,"failed achievement claim rolls back points")
	Session.save_path = path
	game.show_achievements()
	await shot("achievements_ready")
	var achievement_view = game.overlay.get_child(0)
	achievement_view.find_child("ClaimAchievement_clear_01",true,false).pressed.emit()
	check(Session.achievement_points()==10,"achievement button claims its matching entry")
	for entry in Rules.data().achievements:
		if entry.id != "clear_01":
			check(Session.claim_achievement(entry.id),"achievement ready and claimable: "+entry.id)
		check(not Session.claim_achievement(entry.id),"achievement cannot be claimed twice: "+entry.id)
	check(Session.achievement_points()==180,"twelve claimed achievements total 180 points")
	before = Session.profile.duplicate(true)
	Session.save_path = "res://missing_progress_test_folder/save.json"
	check(not Session.claim_milestone(40) and Session.profile == before,"failed milestone save gives no sand")
	Session.save_path = path
	game.show_achievements()
	var view = game.overlay.get_child(0)
	view.category = "战斗"
	view.rebuild()
	await shot("achievements_combat")
	view.rewards_tab = true
	view.rebuild()
	await shot("achievement_rewards_ready")
	var sand = Session.profile.materials.spirit_sand
	for entry in Rules.data().milestones:
		view.find_child("ClaimMilestone_%d" % int(entry.points),true,false).pressed.emit()
		check(str(int(entry.points)) in Session.profile.journey_progress.milestone_claims,"milestone button claims matching threshold: "+str(entry.points))
		check(not Session.claim_milestone(entry.points),"milestone cannot be claimed twice: "+str(entry.points))
	check(Session.profile.materials.spirit_sand == sand+72,"all three milestones grant exactly 72 sand")
	check(Session.load_game() and Session.achievement_points()==180 and Session.profile.journey_progress.milestone_claims.size()==3,"reload preserves achievement and milestone claims")
	var reloaded = Session.profile.duplicate(true)
	check(not Session.claim_milestone(40) and not Session.claim_milestone(90) and not Session.claim_milestone(150) and Session.profile == reloaded,"reloaded milestones cannot grant sand again")
	view.rebuild()
	await shot("achievement_rewards_claimed")
	game.close_overlay()
	game.show_menu()
	await shot("menu_all_features")
	game.show_tasks("level_03")
	await shot("tasks_three_lamps")
	game.close_overlay()
	game.start_run("level_03")
	game.level.set_physics_process(false)
	Session.run_stats.seconds = 300
	game.level.begin_victory_cutscene()
	await wait_for_portal()
	await use_portal()
	await shot("result_gold_armor")
	if graphical:
		for dims in [Vector2i(960,540),Vector2i(1920,1080)]:
			get_window().size = dims
			await shot("result_"+str(dims.x))
			game.show_tasks("level_03")
			await shot("tasks_"+str(dims.x))
			game.close_overlay()
		get_window().size = Vector2i(1280,720)
	game.show_menu()
	Session.new_game()
	check(Session.achievement_points()==0 and Session.lamp_count()==0 and Session.profile.journey_progress.quest_claims.is_empty(),"new journey resets all new progression")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"motion"))
	graphical = DisplayServer.get_name() != "headless"
	check(Session.save_path != "user://journey.json","isolated verification save")
	grading()
	Session.new_game()
	game.show_menu()
	check(game.menu_buttons.size()==9 and game.menu_buttons.has("tasks") and game.menu_buttons.has("achievements"),"menu exposes seven peer features plus new and quit")
	var buttons: Array = []
	for id in ["equipment","skills","camp","tasks","achievements","shop","codex"]:
		buttons.append(game.menu_buttons[id].get_global_rect())
	check(buttons.all(func(rect):return rect.position.x >= 0 and rect.end.x <= 1280),"all feature buttons fit viewport")
	var art_keys: Array = []
	var original_regions = {"skills":Rect2(0,550,512,330),"camp":Rect2(512,170,512,330),"shop":Rect2(1024,170,512,330)}
	for id in ["equipment","skills","camp","tasks","achievements","shop","codex"]:
		var item = game.menu_buttons[id]
		if original_regions.has(id):
			check(item.atlas.atlas.resource_path == "res://assets/menu/menu_plaques_v2.png" and item.atlas.region == original_regions[id],id+" preserves its exact original painted atlas cut")
		else:
			check(item.menu_id == id and item.atlas.atlas.resource_path == "res://art/menu_buttons_v4/"+id+".png" and item.atlas.region.position == Vector2.ZERO,id+" uses its own complete repainted button")
		check(item.title_baseline.y == 80 and item.subtitle_baseline.y == 101 and item.title_size == 19 and item.subtitle_size == 12 and "STXinwei" in item.get_theme_font("font").font_names,id+" restores original lettering style and baseline")
		check(item.face_rect.size.y >= 54 and item.face_rect.size.y <= 65 and item.art_rect.size == Vector2(178,145),id+" painted plaque stays within original visible height range")
		var title_width = item.get_theme_font("font").get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,item.title_size).x
		var subtitle_width = item.get_theme_default_font().get_string_size(item.subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,item.subtitle_size).x
		check(item.title_baseline.x-title_width/2 >= item.face_rect.position.x and item.title_baseline.x+title_width/2 <= item.face_rect.end.x and item.subtitle_baseline.x-subtitle_width/2 >= item.face_rect.position.x and item.subtitle_baseline.x+subtitle_width/2 <= item.face_rect.end.x,id+" title and subtitle fit the clear painted writing area")
		art_keys.append(item.atlas.atlas.resource_path+str(item.atlas.region))
	check(art_keys.all(func(path):return art_keys.count(path)==1),"all seven complete button paintings are distinct, including skills and codex")
	await menu_art_review()
	for feature in ["equipment","skills"]:
		game.menu_buttons[feature].pressed.emit()
		check(is_instance_valid(game.overlay),"menu button opens "+feature)
		game.close_overlay()
	game.menu_buttons.tasks.pressed.emit()
	check(game.overlay.get_child(0).page == "tasks","Tasks menu callback opens task page")
	var tasks_texture = game.overlay.get_child(0).background.texture.resource_path
	check(tasks_texture == "res://art/ui_journey_v2/tasks_page.png","task page uses dedicated notice-board background")
	game.overlay.get_child(0).get_node("Task_level_03").pressed.emit()
	check(game.overlay.get_child(0).selected == "level_03","task navigation selects its matching chapter")
	game.close_overlay()
	game.menu_buttons.achievements.pressed.emit()
	check(game.overlay.get_child(0).page == "achievements","Achievements menu callback opens achievement page")
	check(game.overlay.get_child(0).background.texture.resource_path == "res://art/ui_journey_v2/achievements_page.png" and game.overlay.get_child(0).background.texture.resource_path != tasks_texture,"achievement page has its own award-hall background")
	game.close_overlay()
	var saved = Session.profile.duplicate(true)
	check(not Session.claim_quest("level_03") and not Session.claim_achievement("supreme") and not Session.claim_milestone(40) and Session.profile == saved,"unearned rewards cannot be claimed")
	game.show_tasks("level_03")
	await shot("task_locked")
	game.close_overlay()
	await clock_and_hits()
	for i in 3:
		await chapter_flow("level_0%d" % (i+1),i)
	await persistence_and_failures()
	await achievements()
	await rank_visuals()
	var report = {"checks":checks,"failures":failures,"graphical":graphical,"screenshots":screenshots,"motion_frames":motion_frames,"chapters":Rules.data().chapters,"achievement_total":180,"milestones":Rules.data().milestones,"lamp_flow":"boss_final_blow -> gold_portal -> nearby_W -> result -> task_claim -> saved_lamp_and_sand -> homecoming_only"}
	var file = FileAccess.open(OUT+"report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("PROGRESS RESULT ",checks," checks, ",failures," failures")
	GameAudio.quit_game(0 if failures == 0 else 1)

func no_hero_texture(node: Node) -> bool:
	if node is Sprite2D or node is TextureRect:
		if node.texture != null and "characters/hero" in node.texture.resource_path:
			return false
	for child in node.get_children():
		if not no_hero_texture(child):
			return false
	return true

func menu_art_review() -> void:
	if not graphical:
		return
	var ids = ["equipment","skills","camp","tasks","achievements","shop","codex"]
	var measurements: Array = []
	for dims in [Vector2i(1280,720),Vector2i(960,540),Vector2i(1920,1080)]:
		get_window().size = dims
		game.show_menu()
		var move = InputEventMouseMotion.new()
		move.position = Vector2(640,170)
		Input.parse_input_event(move)
		await frames(15)
		await shot("menu_"+str(dims.x))
		await RenderingServer.frame_post_draw
		var screen = get_viewport().get_texture().get_image()
		var factor = screen.get_width()/1280.0
		var region = Rect2i(0,roundi(550*factor),screen.get_width(),roundi(160*factor))
		screen.get_region(region).save_png(OUT+"menu_strip_"+str(dims.x)+".png")
		var layout: Array = []
		for id in ids:
			var item = game.menu_buttons[id]
			layout.append({"id":id,"artwork":item.atlas.atlas.resource_path,"kind":item.artwork.kind,"source_region":[item.atlas.region.position.x,item.atlas.region.position.y,item.atlas.region.size.x,item.atlas.region.size.y],"painted_face":[item.face_rect.position.x,item.face_rect.position.y,item.face_rect.size.x,item.face_rect.size.y],"art_rect":[item.art_rect.position.x,item.art_rect.position.y,item.art_rect.size.x,item.art_rect.size.y],"title_baseline":[item.title_baseline.x,item.title_baseline.y],"subtitle_baseline":[item.subtitle_baseline.x,item.subtitle_baseline.y],"title_size":item.title_size,"subtitle_size":item.subtitle_size})
		measurements.append({"window":[dims.x,dims.y],"capture":[screen.get_width(),screen.get_height()],"buttons":layout})
	get_window().size = Vector2i(1280,720)
	game.show_menu()
	for id in ids:
		game.menu_buttons[id].debug_geometry = true
	await shot("menu_geometry")
	var file = FileAccess.open(OUT+"menu_metrics.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(measurements,"\t"))
	file.close()
	for id in ids:
		game.show_menu()
		await frames(3)
		await click_at(game.menu_buttons[id].get_global_rect().get_center())
		var opened = false
		match id:
			"equipment": opened = is_instance_valid(game.overlay) and game.overlay.get_child(0).page == "bag"
			"skills": opened = is_instance_valid(game.overlay) and game.overlay.get_child(0).page == "skills"
			"camp": opened = game.mode == "camp"
			"tasks": opened = is_instance_valid(game.overlay) and game.overlay.get_child(0).page == "tasks"
			"achievements": opened = is_instance_valid(game.overlay) and game.overlay.get_child(0).page == "achievements"
			"shop": opened = game.mode == "shop" if Session.shop_unlocked() else is_instance_valid(game.overlay)
			"codex": opened = is_instance_valid(game.overlay) and game.overlay.get_child(0).get_script().resource_path.ends_with("lantern_codex.gd")
		check(opened,"actual mouse opens the matching menu entry: "+id)
	game.show_menu()

func rank_visuals() -> void:
	for i in 4:
		game.start_run("level_01")
		game.level.set_physics_process(false)
		Session.run_stats.seconds = [180.0,300.0,420.0,900.0][i]
		Session.run_stats.deaths = [0,1,2,4][i]
		Session.run_stats.max_combo = 14-i*3
		game.level.player.hp = maxi(1,int(Session.stats().hp*[0.9,0.65,0.35,0.15][i]))
		game.level.begin_victory_cutscene()
		await wait_for_portal()
		await use_portal()
		var view = game.ending_view
		check(view.result.grade == ["至尊","甲","乙","丙"][i],"visual fixture computes live grade "+str(i))
		var seal = view.completion.get_node("PaintedGrade")
		check(seal.texture.atlas.resource_path == "res://art/ui_journey_v2/result_ranks.png" and seal.texture.region.position == Vector2((i%2)*627,(i/2)*627),"grade selects its own painted atlas cell "+str(i))
		check(view.completion.get_node("ClearTime").get_theme_font("font").font_weight == 700,"live result figures use bold sans serif "+str(i))
		check(view.completion.get_node_or_null("ResultAgain") != null and view.completion.get_node_or_null("ResultMap") != null,"reference-layout result has two painted action hit targets "+str(i))
		await shot("rank_"+["supreme","a","b","c"][i])
		if i == 0:
			view.completion.get_node("RatingRules").pressed.emit()
			check(is_instance_valid(game.overlay),"rating rules open separately from main result composition")
			await shot("rating_rules")
			await key(KEY_ESCAPE)
			check(game.mode == "clear" and not is_instance_valid(game.overlay),"closing rating rules returns to result")
		if graphical and i in [0,1]:
			await click_at(Vector2(1026,573) if i == 0 else Vector2(747,573))
			check(game.mode == ("menu" if i == 0 else "play"),"actual mouse click reaches painted "+("return map" if i == 0 else "challenge again"))
		game.show_menu()
