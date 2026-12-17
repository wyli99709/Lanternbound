extends Control
const Glyph = preload("res://scripts/field_glyph.gd")
const GoldenArt = preload("res://scripts/golden_art.gd")
const GoldenAvatar = preload("res://scripts/golden_avatar.gd")
const FrontArt = preload("res://scripts/front_art.gd")
const CampAction = preload("res://scripts/camp_action_button.gd")
const EquipmentIcon = preload("res://scripts/equipment_icon.gd")
const INK = Color("493821")
const MUTED = Color("7e6948")
const JADE = Color("386952")
const RED = Color("ac5134")
const GOLD = Color("96631f")
const CAMP_VERBS := {"level_01": "出发", "level_02": "潜入", "level_03": "登顶"}
var game
var page = "camp"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if page=="camp":
		camp()
	elif page=="bag":
		book()
		bag()
	else:
		skills()
	if page=="camp":
		modulate.a = 0
		create_tween().tween_property(self,"modulate:a",1.0,0.25)

func label(value: String, pos: Vector2, font_size: int=18, color: Color=INK, width: float=0, parent: Node=self) -> Label:
	var node = game.text(parent,"" if width>0 else value,pos,font_size,color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width>0:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		node.size.x = width
		node.text = value
	return node

func art(path: String, rect: Rect2) -> TextureRect:
	var image = TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = DB.texture(path)
	image.position = rect.position
	image.size = rect.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)
	return image

func ornament(kind: String, rect: Rect2, parent: Node=self) -> Control:
	var node = preload("res://scripts/journal_ornament.gd").new()
	node.kind = kind
	node.position = rect.position
	node.size = rect.size
	parent.add_child(node)
	return node

func button(value: String, pos: Vector2, side: Vector2, callback: Callable, primary: bool=false, disabled: bool=false, parent: Node=self) -> Button:
	var b = game.button(parent,value,pos,side,callback,disabled)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var fill = Color("ead5aa") if not primary else JADE
		if state=="hover": fill = Color("f7e7c4") if not primary else Color("4c8062")
		if state=="pressed": fill = Color("ceb78b") if not primary else Color("28523f")
		if state=="disabled": fill = Color("d7cbb1")
		var style = game.style(fill,Color("ad8d57"))
		style.set_border_width_all(0)
		style.set_border_width(SIDE_BOTTOM,2)
		style.set_corner_radius_all(5)
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		b.add_theme_stylebox_override(state,style)
	if page in ["skills", "awakening"]:
		var focus := Glyph.plate(Color.TRANSPARENT, Color("634720") if not primary else Color("395b45"))
		focus.set_expand_margin_all(3)
		b.add_theme_stylebox_override("focus", focus)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,Color("fff0cb") if primary else INK)
	b.add_theme_color_override("font_disabled_color",Color("97886d"))
	b.add_theme_font_size_override("font_size",15 if side.y<=34 else 17)
	return b

func stats(pos: Vector2, spacing: float=120) -> void:
	var st = Session.stats()
	var health := str(st.hp)
	if game.mode == "play":
		health = "%d/%d" % [game.level.player.hp, st.hp]
	for i in 3:
		label(["修为","攻击","生命"][i],pos+Vector2(i*spacing,0),13,MUTED)
		label(["Lv.%d" % Session.profile.level,str(st.attack),health][i],pos+Vector2(i*spacing,23),20 if i == 2 and game.mode == "play" else 25,[GOLD,RED,JADE][i])

func camp() -> void:
	art("art/travel_journal/camp.png",Rect2(0,0,1280,720))
	ornament("fireflies",Rect2(0,0,1280,720))
	var heading := label("修灯人的营地", Vector2(192, 113), 40, INK, 306)
	heading.add_theme_font_override("font", FrontArt.brush_font())
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ornament("rule", Rect2(165, 169, 339, 5))
	var destinations: Array[Dictionary] = []
	var next_chapter := ""
	for entry: Dictionary in DB.registry.levels:
		if not DB.level_enterable(entry.id, Session.profile):
			continue
		destinations.append(entry)
		if next_chapter.is_empty() and not Session.has_cleared(entry.id):
			next_chapter = entry.id
	var progress := label(camp_progress_text(next_chapter), Vector2(192, 190), 17, MUTED, 306)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats(Vector2(116, 246), 121)
	ornament("rule", Rect2(115, 310, 389, 5))
	game.icon(self, "spirit_sand", Vector2(114, 321), 32)
	label("旅资 · 灵砂", Vector2(155, 325), 16, MUTED)
	var sand := label(str(Session.profile.materials.spirit_sand), Vector2(353, 317), 25, GOLD)
	sand.size.x = 145.0
	sand.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	camp_actions(destinations, next_chapter)
	var hero = game.hero_portrait(self,Vector2(623,238),430)
	var t = hero.create_tween().set_loops()
	t.tween_property(hero,"position:y",234.0,2.0).set_trans(Tween.TRANS_SINE)
	t.tween_property(hero,"position:y",238.0,2.0).set_trans(Tween.TRANS_SINE)


func camp_progress_text(next_chapter: String) -> String:
	match next_chapter:
		"level_01":
			return "竹影深处的灯火失序了。\n带上行囊，去寻山中那盏灯。"
		"level_02":
			if Session.has_lamp("level_01"):
				return "青竹灯已归藏，下一盏还沉在海渊。"
			return "山径已通，海渊已开放。\n青竹灯可在任务手记领取。"
		"level_03":
			return "海渊已通，云顶的灯还等着被点亮。"
	return "三关皆通，可重游山径、海渊与云顶。" if Session.has_cleared("level_03") else "歇歇脚，再踏上归途。"


func camp_actions(destinations: Array[Dictionary], next_chapter: String) -> void:
	var focus: Button
	var top := 355.0 + maxf(0.0, 3.0 - destinations.size()) * 28.0
	for index in destinations.size():
		var entry := destinations[index]
		var id: String = entry.id
		var action := CampAction.new()
		action.name = "CampRoute_" + id
		action.art_id = id
		action.action_title = entry.title
		action.verb = "重游" if Session.has_cleared(id) else CAMP_VERBS.get(id, "前往")
		action.position = Vector2(110, top + index * 60.0)
		action.size = Vector2(408, 58)
		action.pressed.connect(game.select_map.bind(id))
		add_child(action)
		if focus == null or id == next_chapter:
			focus = action

	camp_shortcut("CampEquipment", "装备强化", "equipment", "C",
		Rect2(121, 537, 191, 46), game.open_character)
	camp_shortcut("CampSkills", "技能修习", "skills", "V",
		Rect2(326, 537, 191, 46), game.open_skills)
	var leave := camp_shortcut("CampReturn", "返回主菜单", "return_map", "",
		Rect2(150, 584, 338, 44), game.show_menu)
	(focus if focus != null else leave).grab_focus()


func camp_shortcut(id: String, title: String, art_id: String, key: String, rect: Rect2, callback: Callable) -> Button:
	var action := CampAction.new()
	action.name = id
	action.action_title = title
	action.art_id = art_id
	action.key_hint = key
	action.position = rect.position
	action.size = rect.size
	action.pressed.connect(callback)
	add_child(action)
	return action

func book() -> void:
	art("art/travel_journal/book.png",Rect2(0,0,1280,720))
	label("修 灯 人 · 行 前 手 记",Vector2(270,80),12,GOLD)
	label("装备与行囊",Vector2(270,108),32)
	label("灵砂  %d" % Session.profile.materials.spirit_sand,Vector2(850,99),20,GOLD)
	button("关闭  B / Esc",Vector2(949,616),Vector2(205,41),game.close_overlay,true).grab_focus()
	if not Session.save_error.is_empty(): label(Session.save_error,Vector2(605,662),13,RED,540)

func bag() -> void:
	game.hero_portrait(self,Vector2(210,110),200)
	stats(Vector2(205,298),100)
	var p = Session.profile
	for i in DB.equipment.slots.size():
		var slot: String = DB.equipment.slots[i]
		var id: String = p.equipped[slot]
		var item: Dictionary = DB.items[id]
		var can_enhance: bool = p.enhancement_levels.has(slot)
		var rank := int(p.enhancement_levels.get(slot, 0))
		var y = 357+i*79
		if i==0: ornament("rule",Rect2(205,y-12,280,4))
		game.equipment_icon(self,id,Vector2(240,y+4),60)
		var slot_title := EquipmentIcon.slot_name(slot)
		if can_enhance: slot_title += "  ·  +%d" % rank
		label(slot_title,Vector2(310,y),12,MUTED)
		label(item.name,Vector2(310,y+17),19,JADE)
		var bonus := EquipmentIcon.stat_text(item, Session.enhancement_bonus(slot))
		label(bonus,Vector2(310,y+41),14,RED)
		var hover = Control.new()
		hover.position = Vector2(205,y)
		hover.size = Vector2(280,65)
		add_child(hover)
		game.attach_equipment_hover(hover,id)
		if not can_enhance:
			continue
		if game.mode=="camp":
			var cost = int(DB.growth.enhancement.cost_by_next_level.get(str(rank+1),0))
			var caption = "已满阶" if rank>=int(DB.growth.enhancement.max_level) else ("五级开放四阶" if p.level<5 else "七级开放五阶") if rank>=Session.rank_cap() else "强化 · %d 灵砂" % cost
			var upgrade := button(caption,Vector2(321,y+58),Vector2(164,24),func():
				if Session.enhance(slot,true): game.adjust_hp(0)
				game.open_bag(),false,rank>=Session.rank_cap() or p.materials.spirit_sand<cost)
			upgrade.name = "Enhance_" + slot
			if slot == "weapon":
				upgrade.tooltip_text = "每阶攻击 +%d" % DB.growth.enhancement.weapon_attack_per_level
			elif slot == "armor":
				upgrade.tooltip_text = "每阶生命 +%d" % DB.growth.enhancement.armor_hp_per_level
		else: label("强化需回营地",Vector2(323,y+61),13,MUTED)
	label("行囊藏品",Vector2(604,153),24)
	label("装备 %d 件 · 点击穿戴" % p.owned_equipment.size(),Vector2(934,160),13,MUTED)
	var has_supplies := false
	for id in Session.SUPPLIES:
		if Session.supply_count(id) > 0:
			supply_tile(id, 870 if has_supplies else 600)
			has_supplies = true
	var scroll = ScrollContainer.new()
	scroll.name = "EquipmentScroll"
	scroll.position = Vector2(600,300 if has_supplies else 200)
	scroll.size = Vector2(555,290 if has_supplies else 390)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var collection = Control.new()
	collection.custom_minimum_size = Vector2(530,ceilf(p.owned_equipment.size()/2.0)*180)
	scroll.add_child(collection)
	for index in p.owned_equipment.size():
		var id: String = p.owned_equipment[index]
		var item: Dictionary = DB.items[id]
		var equipped: bool = p.equipped[item.slot] == id
		var tile_rect := Rect2(index % 2 * 270, floori(index / 2.0) * 180, 254, 170)
		var tile: Button = game.button(collection, "", tile_rect.position, tile_rect.size, func():
			equip_from_bag(id, scroll.scroll_vertical))
		tile.name = "Equip_" + id
		tile.accessibility_name = ("当前装备 " if equipped else "装备 ") + item.name
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "focus"]:
			var fill := Color("dfc93b", 0.14) if equipped else Color.TRANSPARENT
			if state == "hover" or state == "pressed":
				fill = Color("ffe2a382")
			var plate: StyleBoxFlat = game.style(fill, Color("ae853a") if equipped or state != "normal" else Color.TRANSPARENT)
			plate.set_corner_radius_all(6)
			tile.add_theme_stylebox_override(state, plate)
		ornament("wash",Rect2(0,0,254,170),tile)
		game.equipment_icon(tile,id,Vector2(4,21),83)
		game.attach_equipment_hover(tile,id)
		var color = JADE if item.get("rarity","")!="fine" else Color("783a9e")
		if item.get("rarity","")=="spirit": color = GOLD
		game.text(tile,EquipmentIcon.rarity_name(item.get("rarity",""))+" · "+EquipmentIcon.slot_name(item.slot),Vector2(93,21),12,MUTED)
		game.text(tile,item.name,Vector2(93,46),17,color)
		game.text(tile,EquipmentIcon.stat_text(item),Vector2(93,77),14,RED)
		game.text(tile, "当前装备" if equipped else "点击装备", Vector2(93, 116), 15, JADE if equipped else MUTED)
	button("技能修习  V",Vector2(110,616),Vector2(205,41),game.open_skills)

func supply_tile(id: String, x: int) -> void:
	var item: Dictionary = Session.SUPPLIES[id]
	var heal := id == "dew"
	var playing: bool = game.mode == "play"
	var hint := "闯关时按 E 使用" if heal else "倒下后燃翎复活"
	var usable := false
	if playing and heal:
		hint = game.heal_block_reason()
		usable = hint.is_empty()
		if usable:
			hint = "点击使用 · 本局余 %d 次" % Session.heals_left()
	var tile := button("", Vector2(x,194), Vector2(254,94), game.use_dew, false, not usable)
	tile.name = "Supply_" + id
	tile.accessibility_name = "%s ×%d  %s" % [item.name, Session.supply_count(id), hint]
	game.icon_path(tile, item.icon, Vector2(11,4), 58).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var count := label("×%d" % Session.supply_count(id), Vector2(1,62), 15, INK, 0, tile)
	count.size.x = 78
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(item.name, Vector2(82,9), 19, JADE if heal else RED, 0, tile)
	var effect := "回复" if heal else "复活"
	label("%s %d%% 生命" % [effect, item.percent], Vector2(82,37), 14, INK, 0, tile)
	label(hint, Vector2(82,61), 13, JADE if usable else MUTED, 0, tile)

func equip_from_bag(id: String, scroll_position: int) -> void:
	var slot: String = DB.items[id].slot
	if Session.profile.equipped[slot] == id:
		return
	if Session.equip(id):
		game.adjust_hp(0)
	game.open_bag()
	var scroll := game.overlay.find_child("EquipmentScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.set_deferred("scroll_vertical", scroll_position)
		var tile := scroll.find_child("Equip_" + id, true, false) as Button
		if tile != null:
			tile.grab_focus()

func skills() -> void:
	var shade := ColorRect.new()
	shade.color = Color("0d1b18d8")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var paper := Glyph.plate(Color("efdfbc"), Color("ac9261"))
	paper.shadow_color = Color("000000b3")
	paper.shadow_size = 18
	paper.shadow_offset = Vector2(0, 9)
	skill_surface(Rect2(142, 74, 996, 572), paper)
	skill_surface(Rect2(155, 87, 981, 546), Glyph.plate(Color.TRANSPARENT, Color("ba9f70")))
	skill_cover()

	var in_awakening: bool = page == "awakening"
	var cid := Session.character_id()
	var points := Session.awakening_points()
	var required := int(DB.awakening_def(cid).unlock_points)
	var unlocked := points >= required
	label("觉醒心法" if in_awakening else "灵技图谱", Vector2(495, 100), 30)
	label("每次升阶获得 1 点" if in_awakening else "招式、修习阶位与消耗", Vector2(497, 143), 14, MUTED)
	awakening_meter(points, required)
	game.icon(self, "spirit_sand", Vector2(881, 107), 24)
	label("灵砂 %d" % Session.profile.materials.spirit_sand, Vector2(908, 110), 14, GOLD)
	var tab := button("返回招式" if in_awakening else "心法", Vector2(1000, 104),
		Vector2(104, 40), game.open_skills if in_awakening else game.open_awakening, unlocked and not in_awakening)
	tab.name = "SkillsTab" if in_awakening else "AwakeningTab"
	if in_awakening:
		awakening_page(points, required)
	else:
		skill_grid(cid)
	ornament("rule", Rect2(495, 557, 609, 4))
	if not Session.save_error.is_empty():
		label(Session.save_error, Vector2(498, 583), 13, RED, 410)
	elif not in_awakening:
		label("学习招式免费，进阶消耗灵砂", Vector2(498, 590), 14, MUTED)
	button("关闭  V / Esc", Vector2(944, 577), Vector2(160, 40), game.close_overlay, true).grab_focus()


func awakening_meter(points: int, required: int) -> void:
	var x := 691.0
	var met := points >= required
	var edge := Color("948054") if met else Color("ba9f70")
	skill_surface(Rect2(x, 101, 176, 51), Glyph.plate(Color("e8d3a5"), edge, 4))
	var readout := label("觉醒点 %d / %d" % [points, required], Vector2(x + 12.0, 108.0), 16,
		JADE if met else INK)
	readout.name = "AwakeningPoints"
	var width := 151.0
	var gap := 3.0
	var segment := width / required
	for i in required:
		var shade := Color("956a36") if i < points else Color("c9b58c")
		skill_surface(Rect2(x + 12.0 + i * segment, 135, segment - gap, 4), Glyph.plate(shade, shade, 1))


func awakening_page(points: int, required: int) -> void:
	var unlocked := points >= required
	var cid := Session.character_id()
	var config: Dictionary = DB.awakening_def(cid)
	skill_surface(Rect2(495, 179, 609, 368), Glyph.plate(Color("f7eacc"), Color("b79c6e")))
	var portrait_plate := skill_surface(Rect2(505, 189, 289, 348), Glyph.plate(Color("1b302c"), Color("9f8854")))
	portrait_plate.clip_contents = true
	if cid == "xuanyan":
		var pic := TextureRect.new()
		pic.name = "AwakeningIllustration"
		pic.texture = DB.texture(str(config.get("portrait", "assets/characters/xuanyan/skill_H_02.png")))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(5, 5)
		pic.size = portrait_plate.size - Vector2(10, 10)
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait_plate.add_child(pic)
	else:
		var portrait := GoldenAvatar.new()
		portrait.position = Vector2(157, 309)
		portrait.scale = Vector2.ONE * 0.79
		portrait_plate.add_child(portrait)
		portrait.display(GoldenArt.Pose.READY, 1, 1.0, 1.24, 0.0)

	label(config.name, Vector2(812, 202), 31)
	var badge_fill := Color("dbdfc3") if unlocked else Color("ecdcaf")
	skill_surface(Rect2(812, 253, 272, 34), Glyph.plate(badge_fill, Color("baa77f")))
	var status := label("已解锁" if unlocked else "还需 %d 点解锁" % (required - points),
		Vector2(824, 260), 16, JADE if unlocked else GOLD)
	status.name = "AwakeningStatus"
	if cid == "xuanyan":
		var description := label(str(config.get("description", "")), Vector2(813, 300), 15, INK, 274)
		description.name = "AwakeningDescription"
		awakening_control("H", "燃灯觉醒", 403)
		awakening_control("J / 技", "炽焰刀气增伤", 446)
	else:
		label("从随身提灯中唤出金身。\n随阿烁横移，向面前连出五拳。", Vector2(813, 305), 16)
		awakening_control("H", "召出金身", 389)
		awakening_control("A / D", "移动和回身", 434)
	label("基础冷却 %.0f 秒" % float(config.cooldown), Vector2(813, 491), 14, MUTED)


func awakening_control(key: String, action: String, y: int) -> void:
	var keycap := label(key, Vector2(812, y), 14, Color("fff0cb"))
	keycap.size = Vector2(58, 30)
	keycap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keycap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	keycap.add_theme_stylebox_override("normal", Glyph.plate(Color("29443a"), Color("a3844c")))
	label(action, Vector2(881, y + 4), 16)


func skill_cover() -> void:
	var cover := skill_surface(Rect2(144, 76, 324, 568), Glyph.plate(Color("20352e"), Color("99865d")))
	cover.clip_contents = true
	var painting := art("assets/opening/03_workshop.png", Rect2(0, 0, 324, 341))
	painting.reparent(cover, false)
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.28, 0.68, 1.0])
	var shade := Color("20352e")
	fade.colors = PackedColorArray([Color("151e1bc9"), Color("151e1b55"), Color(shade, 0.0), shade])
	var wash := GradientTexture2D.new()
	wash.gradient = fade
	wash.fill_to = Vector2.DOWN
	var overlay_wash := TextureRect.new()
	overlay_wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay_wash.texture = wash
	overlay_wash.size = Vector2(324, 342)
	overlay_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(overlay_wash)
	skill_surface(Rect2(156, 88, 300, 544), Glyph.plate(Color.TRANSPARENT, Color("ad9a6a")))
	var pale := Color("f8eacf")
	var gold := Color("e6c68c")
	label("修 灯 人 手 记   /   技 法 卷", Vector2(176, 109), 14, gold)
	var heading := label("灯下修习", Vector2(172, 137), 42, pale)
	var brush := SystemFont.new()
	brush.font_names = PackedStringArray(["KaiTi", "STKaiti", "Noto Serif CJK SC", "Microsoft YaHei UI", "sans-serif"])
	heading.add_theme_font_override("font", brush)
	var mark_def := DB.lamp_mark_def(Session.character_id())
	skill_surface(Rect2(174, 402, 264, 132), Glyph.plate(Color("172a24"), Color("786c50")))
	game.icon(self, "lamp_mark", Vector2(185, 411), 31)
	label(str(mark_def.get("name", "灯印连携")), Vector2(224, 412), 19, pale)
	label("已习得" if "lamp_mark" in Session.profile.learned_skills else "角色 2 级自动习得", Vector2(224, 442), 13, gold)
	label(str(mark_def.get("description", "普攻第三击留下灯印。\n灵技命中带印敌人时，引爆灯印。")), Vector2(187, 474), 13, Color("d1ddce"), 240)
	button("打开背包", Vector2(174, 577), Vector2(264, 40), game.open_bag)


func skill_surface(rect: Rect2, style_box: StyleBoxFlat) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style_box)
	add_child(panel)
	return panel


func skill_grid(cid: String) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "SkillCards"
	scroll.position = Vector2(495, 179)
	scroll.size = Vector2(609, 375)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 9)
	scroll.add_child(grid)
	for technique: Dictionary in Glyph.techniques_for(cid):
		skill_entry(grid, technique, cid)


func skill_entry(grid: GridContainer, technique: Dictionary, cid: String) -> void:
	var id: String = technique.id
	var data: Dictionary = DB.skill_def(cid, id)
	var learned: bool = id in Session.profile.learned_skills
	var card := PanelContainer.new()
	card.name = id
	card.custom_minimum_size.y = 178
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border := Glyph.plate(Color("f8edcf") if learned else Color("e8dcc0"), Color("baa77f"))
	border.content_margin_left = 11
	border.content_margin_right = 11
	border.content_margin_top = 8
	border.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", border)
	grid.add_child(card)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	card.add_child(content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 9)
	content.add_child(header)
	var icon_plate := Panel.new()
	icon_plate.custom_minimum_size = Vector2(39, 39)
	icon_plate.add_theme_stylebox_override("panel",
		Glyph.plate(Color("243831") if learned else Color("454d42"), Color("9d8b60")))
	header.add_child(icon_plate)
	var icon: TextureRect = game.icon(icon_plate, id, Vector2(3, 3), 33)
	if not learned:
		icon.modulate = Color("a3aaa2")
	var title := label(technique.title, Vector2.ZERO, 21, INK, 0, header)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var key := label(technique.key, Vector2.ZERO, 14, Color("fff0cc"), 0, header)
	key.custom_minimum_size = Vector2(25, 23)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.add_theme_stylebox_override("normal", Glyph.plate(Color("2b4137"), Color("a59671")))

	var description := label(str(technique.description).replace("\n", ""), Vector2.ZERO, 14, MUTED, 0, content)
	description.name = "Description"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var details := label(skill_details(id, cid, data) if learned else "尚未习得  ·  角色 %d 级开放" % int(data.learn_level),
		Vector2.ZERO, 13, JADE if learned else GOLD, 0, content)
	details.name = "Details"

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	content.add_child(footer)
	var action: Button
	if learned:
		var rank := Session.skill_level(id)
		var max_rank := int(DB.growth.skill_upgrade.max_level)
		var cost := Session.skill_upgrade_cost(id)
		var short_on_sand: bool = cost > Session.profile.materials.spirit_sand
		skill_rank_display(footer, rank, max_rank, short_on_sand)
		var caption := "修习 · %d 灵砂" % cost
		if cost < 0:
			caption = "已臻圆满" if rank >= max_rank else "五级开放四阶" if Session.profile.level < 5 else "七级开放五阶"
		action = button(caption, Vector2.ZERO, Vector2(120, 31), func():
			Session.upgrade_skill(id)
			game.open_skills(), true, cost < 0 or short_on_sand, footer)
	else:
		var can_learn: bool = Session.profile.level >= int(data.learn_level)
		var availability := label("可修习" if can_learn else "未解锁", Vector2.ZERO, 14, MUTED, 0, footer)
		availability.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		availability.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		action = button("免费学习", Vector2.ZERO, Vector2(120, 31), func():
			Session.learn_skill(id)
			game.open_skills(), true, not can_learn, footer)
	action.name = "SkillAction"
	action.custom_minimum_size = Vector2(120, 31)


func skill_details(id: String, cid: String, data: Dictionary) -> String:
	var base := float(data.get("impact_damage", data.get("damage_multiplier", data.get("damage_multiplier_per_pass", 1.0))))
	var multiplier := base * Session.skill_damage_multiplier(id)
	var damage := "伤害倍率"
	if cid == "ashuo" and id == "lantern_wheel":
		damage = "每程倍率"
	elif (cid == "ashuo" and id == "sunfall") or (cid == "xuanyan" and id == "tidal_spin"):
		damage = "落地倍率"
	return "冷却 %.1f 秒  ·  %s %.2f" % [Session.skill_cooldown(id), damage, multiplier]


func skill_rank_display(footer: HBoxContainer, rank: int, max_rank: int, short_on_sand: bool) -> void:
	var progress := VBoxContainer.new()
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_theme_constant_override("separation", 3)
	footer.add_child(progress)
	var text_row := HBoxContainer.new()
	text_row.add_theme_constant_override("separation", 6)
	progress.add_child(text_row)
	label("修习 %d / %d" % [rank, max_rank], Vector2.ZERO, 13, GOLD, 0, text_row)
	if short_on_sand:
		label("灵砂不足", Vector2.ZERO, 13, RED, 0, text_row)
	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 4)
	progress.add_child(marks)
	for index in max_rank:
		var mark := ColorRect.new()
		mark.color = Color("88612b") if index < rank else Color("cdbd98")
		mark.custom_minimum_size = Vector2(15, 3)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marks.add_child(mark)
