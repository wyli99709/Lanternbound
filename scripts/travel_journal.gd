extends Control
const Glyph = preload("res://scripts/field_glyph.gd")
const GoldenArt = preload("res://scripts/golden_art.gd")
const GoldenAvatar = preload("res://scripts/golden_avatar.gd")
const INK = Color("493821")
const MUTED = Color("7e6948")
const JADE = Color("386952")
const RED = Color("ac5134")
const GOLD = Color("96631f")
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

func label(value: String, pos: Vector2, font_size: int=18, color: Color=INK, width: float=0) -> Label:
	var node = game.text(self,value,pos,font_size,color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width>0:
		node.size.x = width
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	for i in 3:
		label(["修为","攻击","生命"][i],pos+Vector2(i*spacing,0),13,MUTED)
		label(["Lv.%d" % Session.profile.level,str(st.attack),str(st.hp)][i],pos+Vector2(i*spacing,23),25,[GOLD,RED,JADE][i])

func camp() -> void:
	art("art/travel_journal/camp.png",Rect2(0,0,1280,720))
	ornament("fireflies",Rect2(0,0,1280,720))
	label("行 前 手 记   /   壹",Vector2(220,100),15,GOLD)
	label("修灯人的营地",Vector2(200,143),34)
	ornament("rule",Rect2(115,196,355,5))
	label("歇歇脚，再照亮一段山路。",Vector2(115,215),19)
	var clear = Session.has_cleared("level_01")
	var progress_text = "青竹灯已归藏，旧路仍有新风景。" if Session.has_lamp("level_01") else ("山径已通，青竹灯等待归藏。\n到任务手记领取主线奖励吧。" if clear else "竹影深处的灯火失序了。\n带上行囊，去寻山中那盏灯。")
	label(progress_text,Vector2(115,253),16,MUTED,365)
	stats(Vector2(115,327),115)
	ornament("rule",Rect2(115,393,355,5))
	game.icon(self,"spirit_sand",Vector2(113,411),36)
	label("旅资 · 灵砂",Vector2(158,417),16,MUTED)
	label(str(Session.profile.materials.spirit_sand),Vector2(386,409),25,GOLD)
	button("重游 · 青竹山径" if clear else "出发 · 青竹山径",Vector2(115,473),Vector2(355,49),game.start_run,true).grab_focus()
	button("装备 / 强化  C",Vector2(115,535),Vector2(172,44),game.open_character)
	button("技能修习  V",Vector2(297,535),Vector2(173,44),game.open_skills)
	button("返回主菜单",Vector2(115,593),Vector2(355,37),game.show_menu)
	var hero = game.hero_portrait(self,Vector2(623,238),430)
	var t = hero.create_tween().set_loops()
	t.tween_property(hero,"position:y",234.0,2.0).set_trans(Tween.TRANS_SINE)
	t.tween_property(hero,"position:y",238.0,2.0).set_trans(Tween.TRANS_SINE)
	var note = label("青竹山径已通 · 故地可重游" if clear else "第一章 · 青竹山径",Vector2(735,642),21,Color("ffebbc"))
	note.add_theme_color_override("font_outline_color",Color("3b3020"))
	note.add_theme_constant_override("outline_size",5)
	if clear: button("潜入 · 沉灯海渊",Vector2(735,592),Vector2(300,42),func(): game.start_run("level_02"),true)
	var next = label("下一程 · 沉灯海渊",Vector2(735,679),14,Color("ffebbc"))
	next.add_theme_color_override("font_outline_color",Color("3b3020"))
	next.add_theme_constant_override("outline_size",4)

func book() -> void:
	art("art/travel_journal/book.png",Rect2(0,0,1280,720))
	label("修 灯 人 · 行 前 手 记",Vector2(270,80),12,GOLD)
	label("装备与行囊",Vector2(270,108),32)
	label("灵砂  %d" % Session.profile.materials.spirit_sand,Vector2(850,99),20,GOLD)
	button("关闭  B / Esc",Vector2(949,616),Vector2(205,41),game.close_overlay,true).grab_focus()
	if not Session.save_error.is_empty(): label(Session.save_error,Vector2(605,662),13,RED,540)

func bag() -> void:
	label("好物随身，山路安心。",Vector2(270,153),15,MUTED)
	game.hero_portrait(self,Vector2(210,110),200)
	stats(Vector2(205,298),100)
	var p = Session.profile
	for i in DB.equipment.slots.size():
		var slot: String = DB.equipment.slots[i]
		var id: String = p.equipped[slot]
		var item: Dictionary = DB.items[id]
		var rank = int(p.enhancement_levels.get(slot,0))
		var y = 360+i*90
		if i==0: ornament("rule",Rect2(205,y-12,280,4))
		game.equipment_icon(self,id,Vector2(240,y+4),60)
		var slot_title = preload("res://scripts/equipment_icon.gd").slot_name(slot)
		if slot!="armor": slot_title += "  ·  +%d" % rank
		label(slot_title,Vector2(310,y),12,MUTED)
		label(item.name,Vector2(310,y+17),19,JADE)
		var bonus = "攻击 +%d" % (item.attack+rank*DB.growth.enhancement.weapon_attack_per_level) if i==0 else "生命 +%d" % (item.max_hp+rank*DB.growth.enhancement.charm_hp_per_level)
		label(bonus,Vector2(310,y+41),14,RED)
		var hover = Control.new()
		hover.position = Vector2(205,y)
		hover.size = Vector2(280,65)
		add_child(hover)
		game.attach_equipment_hover(hover,id)
		if slot=="armor":
			continue
		if game.mode=="camp":
			var cost = int(DB.growth.enhancement.cost_by_next_level.get(str(rank+1),0))
			var caption = "已满阶" if rank>=int(DB.growth.enhancement.max_level) else ("五级开放四阶" if p.level<5 else "七级开放五阶") if rank>=Session.rank_cap() else "强化 · %d 灵砂" % cost
			button(caption,Vector2(308,y+64),Vector2(177,24),func():
				if Session.enhance(slot,true): game.adjust_hp(0)
				game.open_bag(),false,rank>=Session.rank_cap() or p.materials.spirit_sand<cost)
		else: label("强化需回营地",Vector2(323,y+65),13,MUTED)
	label("行囊藏品",Vector2(604,153),24)
	label("已拥有 %d 件 · 滚动翻阅" % p.owned_equipment.size(),Vector2(934,160),13,MUTED)
	var scroll = ScrollContainer.new()
	scroll.name = "EquipmentScroll"
	scroll.position = Vector2(600,200)
	scroll.size = Vector2(555,390)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var collection = Control.new()
	collection.custom_minimum_size = Vector2(530,ceilf(p.owned_equipment.size()/2.0)*180)
	scroll.add_child(collection)
	for index in p.owned_equipment.size():
		var id: String = p.owned_equipment[index]
		var item: Dictionary = DB.items[id]
		var tile = Control.new()
		tile.position = Vector2(index%2*270,floori(index/2.0)*180)
		tile.size = Vector2(254,170)
		collection.add_child(tile)
		ornament("wash",Rect2(0,0,254,170),tile)
		game.equipment_icon(tile,id,Vector2(4,21),83)
		game.attach_equipment_hover(tile,id)
		var color = JADE if item.get("rarity","")!="fine" else Color("783a9e")
		if item.get("rarity","")=="spirit": color = GOLD
		var icons = preload("res://scripts/equipment_icon.gd")
		game.text(tile,icons.rarity_name(item.get("rarity",""))+" · "+icons.slot_name(item.slot),Vector2(93,21),12,MUTED)
		game.text(tile,item.name,Vector2(93,46),17,color)
		game.text(tile,"攻击 +%d" % item.attack if item.slot=="weapon" else "生命 +%d" % item.max_hp,Vector2(93,77),14,RED)
		var equipped: bool = p.equipped[item.slot]==id
		button("当前装备" if equipped else "装入行装",Vector2(92,119),Vector2(151,34),func():
			if Session.equip(id): game.adjust_hp(0)
			game.open_bag(),false,equipped,tile)
	button("技能修习  V",Vector2(110,616),Vector2(205,41),game.open_skills)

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
		var techniques := Glyph.techniques_for(cid)
		for index in techniques.size():
			skill_entry(techniques[index], 179 + index * 94)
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
		pic.texture = DB.texture(str(config.get("portrait", "assets/characters/xuanyan/skill_H_02.png")))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(-28, 22)
		pic.size = Vector2(360, 310)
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
		label(str(config.get("description", "")), Vector2(813, 300), 15, INK, 274)
		awakening_control("H", "燃灯觉醒", 389)
		awakening_control("J / 技", "炽焰刀气增伤", 434)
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


func skill_entry(technique: Dictionary, y: int) -> void:
	var id: String = technique.id
	var cid := Session.character_id()
	var data: Dictionary = DB.skill_def(cid, id)
	var learned: bool = id in Session.profile.learned_skills
	var rank := Session.skill_level(id)
	var max_rank := int(DB.growth.skill_upgrade.max_level)
	skill_surface(Rect2(495, y, 609, 86), Glyph.plate(Color("f8edcf") if learned else Color("e8dcc0"), Color("baa77f")))
	skill_surface(Rect2(507, y + 7, 69, 72), Glyph.plate(Color("243831") if learned else Color("454d42"), Color("9d8b60")))
	var icon: TextureRect = game.icon(self, id, Vector2(520, y + 8), 43)
	if not learned:
		icon.modulate = Color("a3aaa2")
	var key := label(technique.key, Vector2(528, y + 53), 13, Color("fff0cc"))
	key.size = Vector2(26, 21)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.add_theme_stylebox_override("normal", Glyph.plate(Color("141e1b"), Color("a59671")))
	label(technique.title, Vector2(592, y + 5), 21)
	label(technique.description, Vector2(593, y + 33), 14, MUTED)
	if learned:
		var base := float(data.get("impact_damage", data.get("damage_multiplier", data.get("damage_multiplier_per_pass", 1.0))))
		var multiplier := base * Session.skill_damage_multiplier(id)
		var damage := "伤害倍率"
		if cid == "ashuo" and id == "lantern_wheel":
			damage = "每程倍率"
		elif (cid == "ashuo" and id == "sunfall") or (cid == "xuanyan" and id == "tidal_spin"):
			damage = "落地倍率"
		label("冷却 %.1f 秒  ·  %s %.2f" % [Session.skill_cooldown(id), damage, multiplier], Vector2(593, y + 57), 14, JADE)
		label("修习 %d / %d" % [rank, max_rank], Vector2(926, y + 7), 13, GOLD)
		for index in max_rank:
			var color := Color("88612b") if index < rank else Color("cdbd98")
			skill_surface(Rect2(927 + index * 30, y + 28, 25, 4), Glyph.plate(color, color))
		var cost := Session.skill_upgrade_cost(id)
		var short_on_sand: bool = cost > Session.profile.materials.spirit_sand
		if short_on_sand:
			label("灵砂不足", Vector2(1015, y + 7), 13, RED)
		var caption := "修习 · %d 灵砂" % cost
		if cost < 0:
			caption = "已臻圆满" if rank >= max_rank else "五级开放四阶" if Session.profile.level < 5 else "七级开放五阶"
		button(caption, Vector2(924, y + 44), Vector2(165, 32), func():
			Session.upgrade_skill(id)
			game.open_skills(), true, cost < 0 or short_on_sand)
	else:
		var can_learn: bool = Session.profile.level >= int(data.learn_level)
		label("尚未习得  ·  角色 %d 级开放" % int(data.learn_level), Vector2(593, y + 57), 14, GOLD)
		if not can_learn:
			Glyph.lock(self, Rect2(924, y + 7, 21, 21), MUTED)
		label("可修习" if can_learn else "未解锁", Vector2(926 if can_learn else 951, y + 8), 14, MUTED)
		button("免费学习", Vector2(924, y + 44), Vector2(165, 32), func():
			Session.learn_skill(id)
			game.open_skills(), true, not can_learn)
