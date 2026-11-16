extends Node
var game
var checks = 0
var failures = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",message)

func shot(name: String) -> void:
	await get_tree().create_timer(0.4).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://validation/journal/"+name+".png")

func buttons(prefix: String, root: Node) -> Array:
	var result: Array = []
	for child in root.get_children():
		if child is Button and child.text.begins_with(prefix): result.append(child)
		result.append_array(buttons(prefix,child))
	return result

func run() -> void:
	Session.new_game()
	game.show_camp()
	await shot("camp_fresh")
	game.open_bag()
	await shot("bag_fresh")
	check(buttons("强化",game.overlay).size()==2,"both slots expose camp enhancement")
	game.open_skills()
	await shot("skills_fresh")
	check(buttons("免费学习",game.overlay)[0].disabled,"wheel remains locked before level three")
	game.close_overlay()
	Session.reward(630,200)
	for id in DB.equipment.shop_items:
		if not id in Session.profile.owned_equipment: Session.profile.owned_equipment.append(id)
	Session.profile.cleared_levels.append("level_01")
	Session.commit()
	game.show_camp()
	await shot("camp")
	game.open_bag()
	var sand = Session.profile.materials.spirit_sand
	buttons("强化",game.overlay)[0].pressed.emit()
	check(Session.profile.enhancement_levels.weapon==1 and Session.profile.materials.spirit_sand==sand-8,"camp button enhances weapon for eight sand")
	var scroll = game.overlay.find_child("EquipmentScroll",true,false)
	check(scroll.get_child(0).custom_minimum_size.y>scroll.size.y,"eight items remain scrollable")
	await shot("bag")
	# 真实按钮发出换装操作，槽位强化必须保留。
	var equip_buttons = buttons("装入行装",game.overlay)
	equip_buttons[0].pressed.emit()
	check(Session.profile.equipped.weapon=="bamboo_staff" and Session.profile.enhancement_levels.weapon==1,"collection equips bamboo staff and preserves slot rank")
	game.open_skills()
	buttons("免费学习",game.overlay)[0].pressed.emit()
	check("lantern_wheel" in Session.profile.learned_skills,"free learning button works at eligible level")
	sand = Session.profile.materials.spirit_sand
	buttons("修习 ·",game.overlay)[0].pressed.emit()
	check(Session.skill_level("dash")==2 and Session.profile.materials.spirit_sand==sand-10,"skill upgrade button costs ten sand")
	await shot("skills")
	for dimensions in [Vector2i(960,540),Vector2i(1920,1080)]:
		get_window().size = dimensions
		await shot("skills_%d" % dimensions.x)
		game.open_bag()
		await shot("bag_%d" % dimensions.x)
		game.close_overlay()
		await shot("camp_%d" % dimensions.x)
		game.open_skills()
	get_window().size = Vector2i(1280,720)
	Session.profile.level = 7
	Session.profile.skill_levels.dash = int(DB.growth.skill_upgrade.max_level)
	Session.profile.skill_levels.lantern_wheel = int(DB.growth.skill_upgrade.max_level)
	Session.profile.enhancement_levels.weapon = int(DB.growth.enhancement.max_level)
	Session.profile.enhancement_levels.charm = int(DB.growth.enhancement.max_level)
	Session.commit()
	game.open_skills()
	check(buttons("已臻圆满",game.overlay).size()==2 and buttons("已臻圆满",game.overlay)[0].disabled,"maxed skill buttons disabled")
	await shot("skills_maxed")
	game.open_bag()
	check(buttons("已满阶",game.overlay).size()==2 and buttons("已满阶",game.overlay)[0].disabled,"maxed enhancement buttons disabled")
	await shot("bag_maxed")
	game.close_overlay()
	game.start_run()
	game.open_bag()
	check(get_tree().paused and buttons("强化",game.overlay).is_empty(),"in-run bag pauses game and provides no enhancement")
	game.close_overlay()
	check(not get_tree().paused,"closing journal resumes play")
	game.discard_level()
	print("JOURNAL: ",checks," checks, ",failures," failures")
	GameAudio.quit_game(0 if failures==0 else 1)
