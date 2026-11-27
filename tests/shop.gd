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

func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func snapshot(name: String) -> void:
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://validation/"+name+".png")

func shop():
	for child in game.ui.get_children():
		if child.get_script() and child.get_script().resource_path.ends_with("shop_view.gd"):
			return child
	return null

func mouse_move(pos: Vector2) -> void:
	var event = InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	Input.parse_input_event(event)
	await settle()

func click(pos: Vector2) -> void:
	await mouse_move(pos)
	for pressed in [true,false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
	await settle()

func key(code: int) -> void:
	for pressed in [true,false]:
		var event = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await settle()

func run() -> void:
	check(Session.save_path.ends_with("shop_verification.json"),"isolated shop save")
	Session.new_game()
	check(DB.equipment.shop_items.size()==9,"nine shop items")
	var initial = Session.profile.duplicate(true)
	check(not Session.purchase_equipment("bamboo_staff") and Session.profile==initial,"shop locked before first clear")
	check(not Session.purchase_equipment("invalid"),"invalid item rejected")
	Session.reward(192,32)
	Session.complete_level()
	check(Session.shop_unlocked() and Session.profile.materials.spirit_sand==32,"first clear opens shop, keeps 32 sand")
	check(not Session.purchase_equipment("mist_staff"),"insufficient funds rejected")
	game.show_shop()
	await settle()
	var view = shop()
	var cards: Array = []
	for child in view.content.get_children():
		if child is Button and str(child.name).begins_with("ShopCard_"):
			cards.append(child)
	check(cards.size()==9,"all nine equipment cards visible")
	var disjoint := true
	for i in cards.size():
		for j in range(i+1,cards.size()):
			disjoint = disjoint and not cards[i].get_global_rect().intersects(cards[j].get_global_rect())
		disjoint = disjoint and not cards[i].get_global_rect().intersects(view.content.get_node("ShopDetail").get_global_rect())
	check(disjoint,"shop cards and detail do not overlap")
	await snapshot("shop_overview")
	for index in [0,1,5]:
		var card = cards[index]
		await mouse_move(Vector2(10,700))
		await mouse_move(card.get_global_rect().get_center())
		check(is_instance_valid(game.equipment_tooltip),"mouse hover shows equipment description "+str(index))
		if is_instance_valid(game.equipment_tooltip):
			var rect = game.equipment_tooltip.get_global_rect()
			check(Rect2(Vector2.ZERO,Vector2(1280,720)).encloses(rect) and not rect.intersects(card.get_global_rect()),"tooltip stays in viewport and avoids hovered item "+str(index))
		await snapshot("shop_hover_"+str(index))
	await mouse_move(Vector2(10,700))
	check(not is_instance_valid(game.equipment_tooltip),"tooltip disappears on mouse exit")
	var button = view.content.get_node("ShopDetail/ShopAction")
	await click(button.get_global_rect().get_center())
	await settle()
	check(Session.profile.materials.spirit_sand==10 and "bamboo_staff" in Session.profile.owned_equipment,"UI purchase deducts exactly 22")
	check(Session.profile.equipped.weapon=="repair_staff","purchase does not auto-equip")
	var before_duplicate = Session.profile.duplicate(true)
	check(not Session.purchase_equipment("bamboo_staff") and Session.profile==before_duplicate,"duplicate purchase no charge")
	view.content.get_node("ShopDetail/ShopAction").pressed.emit()
	await settle()
	check(Session.profile.equipped.weapon=="bamboo_staff" and Session.stats().attack==20,"UI equips purchased weapon")
	await snapshot("shop_purchased")
	Session.reward(0,500)
	Session.profile.enhancement_levels.weapon = 2
	Session.profile.enhancement_levels.charm = 1
	Session.commit()
	check(Session.purchase_equipment("mist_staff") and Session.equip("mist_staff") and Session.stats().attack==27,"weapon switching keeps +2 slot")
	var old_hp = Session.stats().hp
	check(Session.purchase_equipment("bamboo_charm") and Session.equip("bamboo_charm") and Session.stats().hp==old_hp+10,"charm adds ten HP over old charm")
	check(Session.purchase_equipment("mist_peace_knot"),"fine charm purchasable")
	check(not Session.purchase_equipment("returning_light_staff") and not Session.purchase_equipment("everbright_heart_charm"),"saving money cannot bypass third-stage gate")
	Session.profile.cleared_levels.append("level_02")
	check(not Session.shop_item_unlocked("returning_light_staff") and not Session.unlock_spirit_at_rest(),"second clear alone does not unlock spirit tier")
	Session.checkpoint.level_id = "level_03"
	check(Session.unlock_spirit_at_rest(),"future third-level rest hook opens spirit tier")
	check(Session.purchase_equipment("returning_light_staff") and Session.purchase_equipment("everbright_heart_charm"),"spirit items purchasable only after rest flag")
	check(Session.load_game() and Session.shop_item_unlocked("everbright_heart_charm") and Session.profile.owned_equipment.size()==9,"purchases and unlock persist across reload")
	var before_failed_save = Session.profile.duplicate(true)
	# A fresh fixture allows a real transaction to reach the write-failure branch.
	Session.profile.owned_equipment.erase("bamboo_staff")
	var fixture = Session.profile.duplicate(true)
	var path = Session.save_path
	Session.save_path = "res://nonexistent_shop_test_directory/save.json"
	check(not Session.purchase_equipment("bamboo_staff") and Session.profile==fixture,"failed save rolls back money and ownership")
	Session.save_path = path
	Session.profile = before_failed_save
	Session.save_error = ""
	Session.commit()
	game.show_shop()
	await settle()
	view = shop()
	view.selected_id = "mist_staff"
	view.rebuild()
	await snapshot("shop_purple")
	view.selected_id = "everbright_heart_charm"
	view.rebuild()
	await snapshot("shop_gold")
	game.open_bag()
	await settle()
	var scroll: ScrollContainer = game.overlay.find_child("EquipmentScroll",true,false)
	check(scroll!=null and scroll.clip_contents,"full inventory is clipped in scroll container")
	check(scroll.get_child(0).custom_minimum_size.y>scroll.size.y,"owned items use scrollable content")
	await snapshot("shop_inventory_top")
	scroll.scroll_vertical = 300
	await snapshot("shop_inventory_bottom")
	game.close_overlay()
	await settle()
	check(not game.panel_open and shop()!=null,"closing bag returns to shop")
	await key(KEY_B)
	check(game.panel_open,"B key opens bag from shop")
	await key(KEY_ESCAPE)
	check(not game.panel_open and shop()!=null,"Escape key closes bag without leaving shop")
	# Old profiles lack shop_flags: they must remain loadable, retaining old rewards.
	Session.profile.erase("shop_flags")
	Session.profile.equipped.charm = "bamboo_charm"
	Session.commit()
	check(Session.load_game() and Session.profile.equipped.charm=="bamboo_charm" and not Session.shop_item_unlocked("everbright_heart_charm"),"legacy saves preserve gear, default spirit gate locked")
	var before_drop = Session.profile.duplicate(true)
	check(Session.collect_bamboo_charm().get("error",false) and Session.profile==before_drop,"legacy pickup cannot grant gear or five sand")
	game.load_level()
	await settle()
	var arena = game.level
	arena.set_physics_process(false)
	arena.active = {"id":"encounter_c","waves":[[]]}
	arena.wave = 0
	var before_sand = Session.profile.materials.spirit_sand
	arena.advance_wave()
	check(arena.pickups.is_empty() and Session.profile.materials.spirit_sand==before_sand,"C clear spawns neither charm nor bonus sand")
	var current_hp = arena.player.hp
	Session.equip("old_lamp_charm")
	game.adjust_hp(0)
	Session.equip("bamboo_charm")
	game.adjust_hp(0)
	check(arena.player.hp<=current_hp,"switching charm cannot heal player")
	game.discard_level()
	game.show_shop()
	await settle()
	get_window().size = Vector2i(960,540)
	await snapshot("shop_960")
	get_window().size = Vector2i(1920,1080)
	await snapshot("shop_1920")
	var report = FileAccess.open("res://validation/shop_report.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures}, "  "))
	report.close()
	print("SHOP: ",checks," checks, ",failures," failures")
	GameAudio.quit_game(0 if failures==0 else 1)
