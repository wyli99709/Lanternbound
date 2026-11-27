extends Node

var game
var checks: Array = []
var failed = 0
var captures: Array[Image] = []
var idle_captures: Array[Image] = []
var out_dir = "res://validation/feedback_v1/"
var held_movement: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok:
		failed+=1
	print("PASS " if ok else "FAIL ",label)

func key(code: int, pressed: bool) -> void:
	if code in [KEY_A,KEY_D]:
		if pressed:
			held_movement[code] = "move_left" if code==KEY_A else "move_right"
		else:
			held_movement.erase(code)
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _process(_delta: float) -> void:
	# A test window losing focus must not truncate the recorded walking cycle.
	for action in held_movement.values():
		if not Input.is_action_pressed(action):
			Input.action_press(action)

func tap(code: int) -> void:
	key(code,true)
	await get_tree().create_timer(0.045).timeout
	key(code,false)
	await get_tree().create_timer(0.045).timeout

func run() -> void:
	Session.new_game()
	game.show_menu()
	await get_tree().process_frame
	game.show_camp()
	await snapshot("camp")
	game.open_character()
	await snapshot("camp_equipment")
	game.close_overlay()
	game.open_skills()
	await snapshot("camp_skills")
	game.close_overlay()
	game.show_shop()
	await snapshot("shop_locked")
	game.close_overlay()
	game.show_menu()
	check(game.map_buttons.size()==3,"three world-map entries")
	var journey_map = game.ui.get_node("JourneyMap")
	check(not journey_map.details.visible,"chapter names are hidden before selection")
	var profile_before = Session.profile.duplicate(true)
	game.map_buttons.level_02.pressed.emit()
	check(journey_map.detail_title.text=="沉灯海渊" and not journey_map.enter_button.visible,"locked map opens details without an entry button")
	check(not game.select_map("level_02") and Session.profile==profile_before and game.mode=="menu","locked map callback cannot enter or alter save")
	journey_map.close_selection()
	await snapshot("map_fresh")
	Session.profile.cleared_levels.append("level_01")
	game.show_menu()
	check(DB.level_unlocked("level_02",Session.profile) and not DB.level_unlocked("level_03",Session.profile),"clearing first map unlocks second only")
	journey_map = game.ui.get_node("JourneyMap")
	game.map_buttons.level_02.pressed.emit()
	check(DB.level_enterable("level_02",Session.profile) and journey_map.enter_button.visible,"unlocked second map offers entry after selection")
	journey_map.close_selection()
	await snapshot("map_after_first_clear")
	Session.rollback()
	game.show_menu()
	journey_map = game.ui.get_node("JourneyMap")
	game.map_buttons.level_01.pressed.emit()
	check(game.mode=="menu" and journey_map.detail_title.text=="青竹山径","first map click reveals its name before entry")
	journey_map.enter_button.pressed.emit()
	check(game.mode=="play","entry button starts the actual level")
	game.level.set_physics_process(false)
	var player = game.level.player
	await get_tree().create_timer(0.1).timeout
	for pair in [[KEY_K,"jump"],[KEY_U,"dash"],[KEY_I,"lantern_wheel"]]:
		var event = InputEventKey.new()
		event.physical_keycode = pair[0]
		event.pressed = true
		check(event.is_action_pressed(pair[1]),"physical key binding "+pair[1])
	var old_space = InputEventKey.new()
	old_space.physical_keycode = KEY_SPACE
	old_space.pressed = true
	check(not old_space.is_action_pressed("jump"),"Space no longer triggers jump")
	key(KEY_D,true)
	await get_tree().create_timer(0.3).timeout
	for i in 8:
		await get_tree().create_timer(0.06).timeout
		await capture_run(i)
	check(player.run_weight>0.9 and player.run_rig.visible,"continuous mesh-skinned run rig active under movement")
	key(KEY_D,false)
	await get_tree().create_timer(0.25).timeout
	check(absf(player.velocity.x)<0.1 and player.run_weight<0.01,"stop settles to idle without a frozen running pose")
	for i in 8:
		await get_tree().create_timer(0.15).timeout
		await capture_idle(i)
	save_idle_strip()
	key(KEY_A,true)
	await get_tree().create_timer(0.25).timeout
	check(player.facing==-1 and player.visual.scale.x<0 and player.collision_layer==2,"left run mirrors only visual and keeps player body intact")
	await snapshot("run_left")
	key(KEY_A,false)
	await get_tree().create_timer(0.25).timeout
	await snapshot("hud_idle")
	var old_dash = player.cooldowns.dash
	await tap(KEY_K)
	check(player.jump_count==1 and player.position.y<610,"K performs ground jump")
	check(player.cooldowns.dash==old_dash,"jump key does not trigger skill one")
	await tap(KEY_J)
	check(player.air_used,"one air attack used before second jump")
	await tap(KEY_K)
	check(player.jump_count==2 and player.velocity.y<0,"fresh K press performs second jump")
	check(player.air_used and player.state!="air","second jump clears attack window without granting another air attack")
	await snapshot("double_jump")
	var before_velocity = player.velocity.y
	await tap(KEY_K)
	check(player.jump_count==2 and player.velocity.y>before_velocity,"third press cannot create a third jump")
	key(KEY_K,true)
	await get_tree().create_timer(1.5).timeout
	check(player.is_on_floor() and player.jump_count==0,"holding K cannot auto-jump after landing")
	key(KEY_K,false)
	await get_tree().create_timer(0.1).timeout
	check(not player.air_used,"landing restores the single air attack")
	await tap(KEY_U)
	check(player.cooldowns.dash>0 and player.jump_count==0,"U triggers grounded skill one without jumping")
	await get_tree().create_timer(0.8).timeout
	# Direct positioning is confined to these isolated collision checks.
	# The complete playthrough regression traverses the real map separately.
	player.position = Vector2(880,620)
	game.level.lock_bounds(Vector2(820,1920))
	var only_colliders: bool = game.level.gates.get_child_count()==2
	for boundary in game.level.gates.get_children():
		only_colliders = only_colliders and boundary is StaticBody2D
	check(only_colliders,"room boundaries contain only two invisible colliders")
	await snapshot("room_gates")
	key(KEY_A,true)
	await get_tree().create_timer(0.5).timeout
	check(player.position.x>=820,"left gate blocks the player during combat")
	key(KEY_A,false)
	player.position = Vector2(1860,620)
	key(KEY_D,true)
	await get_tree().create_timer(0.5).timeout
	check(player.position.x<=1920,"right gate blocks the player during combat")
	key(KEY_D,false)
	game.level.clear_gates()
	await get_tree().process_frame
	check(game.level.gates.get_child_count()==0,"cleared room removes both invisible boundaries")
	player.position = Vector2(880,620)
	key(KEY_A,true)
	await get_tree().create_timer(0.8).timeout
	key(KEY_A,false)
	check(player.position.x<820,"cleared room allows walking back left")
	player.position = Vector2(1860,620)
	key(KEY_D,true)
	await get_tree().create_timer(0.5).timeout
	key(KEY_D,false)
	check(player.position.x>1920,"cleared room allows walking further right")
	await get_tree().create_timer(0.2).timeout
	check(game.hp_bar.modulate == Color.WHITE and is_instance_valid(game.portrait_level)
		and is_instance_valid(game.xp_bar) and game.field_hud.slots.has("dash"),
		"portrait HP skill recovery and EXP HUD all present")
	game.open_bag()
	await snapshot("bag_in_run")
	game.close_overlay()
	game.open_skills()
	await snapshot("skills_in_run")
	game.close_overlay()
	game.show_pause()
	await snapshot("pause")
	game.close_overlay()
	Session.profile.cleared_levels.append("level_01")
	game.show_codex()
	await snapshot("codex")
	game.close_overlay()
	Session.profile.cleared_levels.erase("level_01")
	game.show_pause()
	var before_pos = player.position
	var cooldown = player.cooldowns.dash
	await get_tree().create_timer(0.2,true).timeout
	check(player.position==before_pos and player.cooldowns.dash==cooldown,"new locomotion still respects pause")
	game.close_overlay()
	key(KEY_D,true)
	await get_tree().create_timer(0.25).timeout
	check(player.run_weight>0.9,"running before hurt transition")
	player.invulnerable = 0
	player.take_damage(999)
	key(KEY_D,false)
	await get_tree().process_frame
	check(player.dead and not player.run_rig.visible and player.sprite.modulate.a>0.9 and player.hit==null,"death interrupts running rig and clears attacks immediately")
	save_strip()
	var report = FileAccess.open(out_dir+"checks.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failed":failed,"count":checks.size()},"\t"))
	report.close()
	print("FEEDBACK CHECKS ",checks.size()," failed=",failed)
	game.discard_level()
	GameAudio.quit_game(0 if failed==0 else 1)

func snapshot(id: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir+id+".png")

func capture_run(index: int) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	var p = game.level.player.position
	var crop = image.get_region(Rect2i(int(p.x)-120,405,240,225))
	captures.append(crop)
	if index==3:
		image.save_png(out_dir+"running_game.png")
	crop.save_png(out_dir+"run_%02d.png" % index)

func capture_idle(index: int) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	var p = game.level.player.position
	var crop = image.get_region(Rect2i(int(p.x)-120,405,240,225))
	idle_captures.append(crop)
	crop.save_png(out_dir+"idle_%02d.png" % index)

func save_idle_strip() -> void:
	if idle_captures.is_empty():
		return
	var strip = Image.create(960,450,false,Image.FORMAT_RGBA8)
	for i in idle_captures.size():
		strip.blit_rect(idle_captures[i],Rect2i(0,0,240,225),Vector2i((i%4)*240,(i/4)*225))
	strip.save_png(out_dir+"idle_cycle.png")

func save_strip() -> void:
	if captures.is_empty():
		return
	var strip = Image.create(960,450,false,Image.FORMAT_RGBA8)
	for i in captures.size():
		strip.blit_rect(captures[i],Rect2i(0,0,240,225),Vector2i((i%4)*240,(i/4)*225))
	strip.save_png(out_dir+"run_cycle.png")
