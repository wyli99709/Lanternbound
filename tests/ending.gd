extends Node
var game
var checks := 0
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ",title)

func wait_frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func delay(seconds: float) -> void:
	await get_tree().create_timer(seconds,true).timeout

func snapshot(name: String) -> void:
	await wait_frames()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://validation/ending_"+name+".png")

func key(code: int) -> void:
	for pressed in [true,false]:
		var event = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_frames()

func fixture():
	Session.begin_run()
	game.load_level()
	var arena = game.level
	arena.set_physics_process(false)
	arena.cleared = ["tutorial","encounter_a","encounter_b","encounter_c"]
	arena.player.position = Vector2(5280,620)
	arena.camera.position = Vector2(5320,360)
	arena.victory_boss_position = Vector2(5500,620)
	return arena

func run() -> void:
	check(Session.save_path.ends_with("ending_verification.json"),"isolated ending save")
	Session.new_game()
	game.show_codex()
	await delay(0.5)
	var codex = game.overlay.get_child(0)
	check(codex.artifacts.size()==3 and not codex.artifacts[0].lit,"zero-lamp codex has three unlit artifacts")
	check("竹影深处" in codex.detail_body.text,"zero-lamp description does not claim a lamp was collected")
	await snapshot("codex_empty")
	codex.get_node("CodexLamp_2").pressed.emit()
	check(codex.selected==2 and "通关云顶归灯后归藏" in codex.detail_body.text,"locked chapter can be inspected without entering")
	await key(KEY_ESCAPE)
	check(not is_instance_valid(game.overlay) and game.mode=="menu","Escape closes codex from map")
	Session.profile.cleared_levels = ["level_01"]
	Session.commit()
	game.show_codex()
	await delay(0.5)
	codex = game.overlay.get_child(0)
	check(codex.artifacts[0].lit and not codex.artifacts[1].lit,"first clear lights exactly first codex artifact")
	await snapshot("codex_one")
	Session.profile.cleared_levels = ["level_01","level_02","level_03"]
	game.close_overlay()
	game.show_codex()
	await delay(0.5)
	codex = game.overlay.get_child(0)
	check(codex.artifacts[0].lit and codex.artifacts[1].lit and codex.artifacts[2].lit,"all three collected state")
	await snapshot("codex_all")
	game.close_overlay()
	Session.new_game()
	Session.reward(192,32)
	var xp = Session.profile.xp
	var sand = Session.profile.materials.spirit_sand
	var arena = fixture()
	arena.begin_victory_cutscene()
	await delay(0.8)
	check(game.mode=="ceremony" and not game.hud.visible and not arena.player.is_physics_processing(),"ceremony hides HUD and freezes combat")
	check(is_instance_valid(game.world_ceremony),"overhead scroll unfolds in real level")
	var frame: TextureRect = game.world_ceremony.get_node("VictoryScrollFrame")
	check(frame.size==Vector2(820,339),"scroll uses intended size instead of source texture minimum")
	check(Rect2(Vector2.ZERO,Vector2(1280,720)).encloses(frame.get_global_rect()) and frame.get_global_rect().end.y<400,"overhead frame stays inside viewport and above the actor")
	await snapshot("overhead_arrival")
	await delay(2.3)
	check(game.world_ceremony.artifacts[0].lit and not game.world_ceremony.artifacts[1].lit,"arrival lights one scroll slot")
	await snapshot("overhead_lit")
	await delay(1.0)
	check(is_instance_valid(game.ending_view) and not is_instance_valid(game.world_ceremony),"overhead scene transitions to homecoming")
	await snapshot("homecoming_flight")
	await delay(2.8)
	await snapshot("homecoming_light")
	await delay(2.8)
	check(game.mode=="clear" and arena.victory_finished and Session.has_lamp("level_01"),"full ceremony reaches saved result")
	check(Session.profile.xp==xp and Session.profile.materials.spirit_sand==sand,"visual ceremony grants no extra XP or sand")
	check(not game.hud.visible and game.toast_time==0.0,"result has no combat HUD or toast overlap")
	await snapshot("result")
	game.show_codex()
	await delay(0.5)
	check(get_tree().paused,"result codex pauses underlying level")
	await snapshot("codex_from_result")
	await key(KEY_ESCAPE)
	check(game.mode=="clear" and not is_instance_valid(game.overlay) and not get_tree().paused,"codex closes back to result")
	game.revisit_cleared_path()
	await delay(0.5)
	check(game.mode=="play" and game.world_ceremony.final_state and not game.hud.visible,"revisit returns to level with clean overhead codex")
	await snapshot("revisit")
	await key(KEY_ENTER)
	check(game.mode=="clear","Enter returns from cleared path to result")
	var saved = Session.profile.duplicate(true)
	arena.finish_victory_cutscene()
	check(Session.profile==saved and Session.lamp_count()==1,"repeated completion is idempotent")
	await key(KEY_W)
	check(game.mode=="menu" and Session.load_game() and Session.has_lamp("level_01"),"W returns to map with persisted lamp")
	arena = fixture()
	arena.begin_victory_cutscene()
	await delay(0.15)
	await key(KEY_ENTER)
	check(game.mode=="clear" and Session.lamp_count()==1,"Enter skips ceremony safely on replay")
	await key(KEY_W)
	arena = fixture()
	arena.begin_victory_cutscene()
	await delay(0.15)
	await key(KEY_W)
	check(game.mode=="menu" and Session.lamp_count()==1,"W skips to map and preserves one lamp")
	Session.new_game()
	Session.reward(192,32)
	arena = fixture()
	arena.begin_victory_cutscene()
	var path = Session.save_path
	Session.save_path = "res://nonexistent_ending_test_directory/save.json"
	arena.skip_victory_cutscene()
	await wait_frames()
	check(arena.pending_victory and not Session.has_lamp("level_01") and not arena.player.is_physics_processing(),"save failure preserves uncommitted profile and frozen world")
	check(game.ending_view.kind=="save_error","save failure has a visible retry screen")
	await snapshot("save_retry")
	Session.save_path = path
	game.ending_view.completion.get_node("RetryVictorySave").pressed.emit()
	await delay(0.7)
	check(game.mode=="clear" and not arena.pending_victory and Session.has_lamp("level_01"),"save retry commits once and restores result")
	get_window().size = Vector2i(960,540)
	await snapshot("result_960")
	game.show_codex()
	await delay(0.5)
	await snapshot("codex_960")
	game.close_overlay()
	get_window().size = Vector2i(1920,1080)
	await snapshot("result_1920")
	game.show_codex()
	await delay(0.5)
	await snapshot("codex_1920")
	game.close_overlay()
	game.show_menu()
	check(DB.level_entry("level_02").enabled and DB.level_entry("level_03").enabled and not DB.level_enterable("level_03", Session.profile),"the cloud chapter requires the sea clear")
	var report = FileAccess.open("res://validation/ending_report.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures},"  "))
	report.close()
	print("ENDING: ",checks," checks, ",failures," failures")
	GameAudio.quit_game(0 if failures==0 else 1)
