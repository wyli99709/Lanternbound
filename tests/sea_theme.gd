extends Node
var game
var checks = 0
var failures = 0

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",message)

func delay(seconds: float) -> void:
	await get_tree().create_timer(seconds,true).timeout

func shot(name_: String) -> void:
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://validation/sea/theme_"+name_+".png")

func key(code: int) -> void:
	for pressed in [true,false]:
		var e = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame

func fixture():
	game.start_run("level_02")
	var arena = game.level
	arena.set_physics_process(false)
	arena.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	arena.player.position = Vector2(14780,620)
	arena.camera.position = Vector2(14900,360)
	arena.victory_boss_position = Vector2(15160,620)
	return arena

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await delay(0.1)
	check(Session.save_path.begins_with("res://validation/sea/"),"isolated sea theme save")
	check(DB.items.mist_staff.name=="镇潮玄杖" and "海潮" in DB.items.mist_staff.description,"sea weapon name and review")
	check(DB.items.mist_peace_knot.name=="沧海平安结" and "断崖" in DB.items.mist_peace_knot.description,"sea charm name and review")
	check(DB.items.mist_staff.attack==7 and DB.items.mist_staff.price==46 and DB.items.mist_peace_knot.max_hp==30 and DB.items.mist_peace_knot.price==40,"existing prices and stats preserved")
	Session.profile.owned_equipment.append("mist_staff")
	Session.equip("mist_staff")
	check(Session.load_game() and Session.profile.equipped.weapon=="mist_staff","legacy equipment ID still loads and equips")
	game.show_shop()
	await delay(0.3)
	await shot("shop")
	var arena = fixture()
	var xp = Session.profile.xp
	var sand = Session.profile.materials.spirit_sand
	arena.begin_victory_cutscene()
	await delay(0.8)
	check(game.mode=="ceremony" and not game.hud.visible and not arena.player.is_physics_processing(),"sea ceremony freezes combat and hides HUD")
	check(game.world_ceremony.index==1 and game.world_ceremony.incoming.index==1 and game.world_ceremony.target==Vector2(640,214),"sea lamp flies into second slot")
	await delay(2.3)
	check(game.world_ceremony.artifacts[0].lit and game.world_ceremony.artifacts[1].lit and not game.world_ceremony.artifacts[2].lit,"collection lights first two lamps only")
	await shot("scroll")
	await delay(1.1)
	check(is_instance_valid(game.ending_view) and game.ending_view.index==1 and game.ending_view.lamp.index==1,"sea homecoming uses sea lantern")
	await shot("homecoming")
	await delay(4.8)
	check(game.mode=="clear" and Session.has_lamp("level_02") and arena.victory_finished,"full ceremony commits second lamp")
	check(Session.profile.xp==xp and Session.profile.materials.spirit_sand==sand,"ceremony adds no repeated rewards")
	check("海灯" in game.ending_view.heading.text,"sea result has theme-specific text")
	await delay(0.6)
	await shot("result")
	game.show_codex()
	await delay(0.5)
	var codex = game.overlay.get_child(0)
	check(codex.artifacts[1].sprite.texture.resource_path.ends_with("lamp_02_sea.png"),"codex uses redesigned sea lantern")
	codex.select_lamp(1)
	await shot("codex")
	await key(KEY_ESCAPE)
	check(game.mode=="clear" and is_instance_valid(game.ending_view) and not is_instance_valid(game.overlay),"Escape from codex returns to sea result")
	game.revisit_cleared_path()
	check(game.world_ceremony.final_state and game.world_ceremony.index==1,"sea revisit shows correct collection")
	await key(KEY_ENTER)
	await key(KEY_W)
	check(game.mode=="menu","W exits sea result")
	arena = fixture()
	arena.begin_victory_cutscene()
	await delay(0.1)
	await key(KEY_ENTER)
	check(game.mode=="clear" and Session.profile.cleared_levels.count("level_02")==1,"Enter skips replay without duplicating lamp")
	await key(KEY_W)
	Session.profile.cleared_levels = ["level_01"]
	Session.commit()
	arena = fixture()
	arena.begin_victory_cutscene()
	var path = Session.save_path
	Session.save_path = "res://missing_sea_theme_save/save.json"
	arena.skip_victory_cutscene()
	check(arena.pending_victory and not Session.has_lamp("level_02") and game.ending_view.index==1 and game.ending_view.kind=="save_error","save failure stays on sea themed retry screen")
	Session.save_path = path
	game.ending_view.completion.get_node("RetryVictorySave").pressed.emit()
	await delay(0.7)
	check(Session.has_lamp("level_02") and game.mode=="clear" and not arena.pending_victory,"retry commits sea lamp once")
	for dimensions in [Vector2i(960,540),Vector2i(1920,1080)]:
		get_window().size = dimensions
		await shot("result_"+str(dimensions.x))
	game.show_menu()
	print("SEA THEME: ",checks," checks, ",failures," failures")
	GameAudio.quit_game(0 if failures==0 else 1)
