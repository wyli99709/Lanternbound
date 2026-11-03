extends Control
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
	else:
		book()
		if page=="bag": bag()
		else: skills()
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
	var clear = Session.has_lamp("level_01")
	label("青竹灯已归藏，旧路仍有新风景。" if clear else "竹影深处的灯火失序了。\n带上行囊，去寻山中那盏灯。",Vector2(115,253),16,MUTED,365)
	stats(Vector2(115,327),115)
	ornament("rule",Rect2(115,393,355,5))
	game.icon(self,"spirit_sand",Vector2(113,411),36)
	label("旅资 · 灵砂",Vector2(158,417),16,MUTED)
	label(str(Session.profile.materials.spirit_sand),Vector2(386,409),25,GOLD)
	button("重游 · 青竹山径" if clear else "出发 · 青竹山径",Vector2(115,473),Vector2(355,49),game.start_run,true).grab_focus()
	button("装备 / 强化  C",Vector2(115,535),Vector2(172,44),game.open_character)
	button("技能修习  V",Vector2(297,535),Vector2(173,44),game.open_skills)
	button("返回主菜单",Vector2(115,593),Vector2(355,37),game.show_menu)
	var hero = art(DB.art.actors.hero.frames.idle.path,Rect2(623,238,430,430))
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var t = hero.create_tween().set_loops()
	t.tween_property(hero,"position:y",234.0,2.0).set_trans(Tween.TRANS_SINE)
	t.tween_property(hero,"position:y",238.0,2.0).set_trans(Tween.TRANS_SINE)
	var note = label("青竹灯已明 · 故地可重游" if clear else "第一章 · 青竹山径",Vector2(735,642),21,Color("ffebbc"))
	note.add_theme_color_override("font_outline_color",Color("3b3020"))
	note.add_theme_constant_override("outline_size",5)
	if clear: button("潜入 · 沉灯海渊",Vector2(735,592),Vector2(300,42),func(): game.start_run("level_02"),true)
	var next = label("下一程 · 沉灯海渊",Vector2(735,679),14,Color("ffebbc"))
	next.add_theme_color_override("font_outline_color",Color("3b3020"))
	next.add_theme_constant_override("outline_size",4)

func book() -> void:
	art("art/travel_journal/book.png",Rect2(0,0,1280,720))
	label("修 灯 人 · 行 前 手 记",Vector2(270,80),12,GOLD)
	label("装备与行囊" if page=="bag" else "灯下修习",Vector2(270,108),32)
	label("灵砂  %d" % Session.profile.materials.spirit_sand,Vector2(850,99),20,GOLD)
	button("关闭  B / Esc" if page=="bag" else "关闭  V / Esc",Vector2(949,616),Vector2(205,41),game.close_overlay,true).grab_focus()
	if not Session.save_error.is_empty(): label(Session.save_error,Vector2(605,662),13,RED,540)

func bag() -> void:
	label("好物随身，山路安心。",Vector2(270,153),15,MUTED)
	art(DB.art.actors.hero.frames.idle.path,Rect2(245,171,150,150))
	stats(Vector2(205,309),100)
	var p = Session.profile
	for i in 2:
		var slot: String = ["weapon","charm"][i]
		var id: String = p.equipped[slot]
		var item: Dictionary = DB.items[id]
		var rank = int(p.enhancement_levels[slot])
		var y = 383+i*115
		if i==0: ornament("rule",Rect2(205,y-12,280,4))
		game.equipment_icon(self,id,Vector2(240,y+4),60)
		label(("随身武器" if i==0 else "护身信物")+"  ·  +%d" % rank,Vector2(310,y),13,MUTED)
		label(item.name,Vector2(310,y+23),21,JADE)
		var bonus = "攻击 +%d" % (item.attack+rank*DB.growth.enhancement.weapon_attack_per_level) if i==0 else "生命 +%d" % (item.max_hp+rank*DB.growth.enhancement.charm_hp_per_level)
		label(bonus,Vector2(310,y+55),15,RED)
		var hover = Control.new()
		hover.position = Vector2(205,y)
		hover.size = Vector2(280,65)
		add_child(hover)
		game.attach_equipment_hover(hover,id)
		if game.mode=="camp":
			var cost = int(DB.growth.enhancement.cost_by_next_level.get(str(rank+1),0))
			var caption = "已满阶" if rank>=int(DB.growth.enhancement.max_level) else ("五级开放四阶" if p.level<5 else "七级开放五阶") if rank>=Session.rank_cap() else "强化 · %d 灵砂" % cost
			button(caption,Vector2(308,y+82),Vector2(177,28),func():
				if Session.enhance(slot,true): game.adjust_hp(0)
				game.open_bag(),false,rank>=Session.rank_cap() or p.materials.spirit_sand<cost)
		else: label("强化需回营地",Vector2(323,y+72),13,MUTED)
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
		game.text(tile,preload("res://scripts/equipment_icon.gd").rarity_name(item.get("rarity",""))+" · "+("武器" if item.slot=="weapon" else "护符"),Vector2(93,21),12,MUTED)
		game.text(tile,item.name,Vector2(93,46),17,color)
		game.text(tile,"攻击 +%d" % item.attack if item.slot=="weapon" else "生命 +%d" % item.max_hp,Vector2(93,77),14,RED)
		var equipped: bool = p.equipped[item.slot]==id
		button("当前装备" if equipped else "装入行装",Vector2(92,119),Vector2(151,34),func():
			if Session.equip(id): game.adjust_hp(0)
			game.open_bag(),false,equipped,tile)
	button("技能修习  V",Vector2(110,616),Vector2(205,41),game.open_skills)

func skills() -> void:
	label("灯火有法，勤习自明。",Vector2(270,153),15,MUTED)
	ornament("seal",Rect2(201,214,185,185))
	game.icon(self,"lantern_wheel",Vector2(220,233),147)
	label("以灯引路 · 以技护身",Vector2(260,424),21,JADE)
	label("普攻第三击留下灯印，\n再以灵技点燃，化作破敌之光。",Vector2(260,472),15,MUTED,250)
	stats(Vector2(260,540),80)
	label("灵 技 篇",Vector2(604,151),24)
	for i in 3:
		var id: String = ["dash","lantern_wheel","tidal_spin"][i]
		var y = 194+i*125
		ornament("wash",Rect2(600,y,554,118))
		game.icon(self,id,Vector2(616,y+20),64)
		var learned: bool = id in Session.profile.learned_skills
		var lv = Session.skill_level(id)
		label(["踏灯击","回灯轮","回潮旋舞"][i],Vector2(696,y+8),22)
		label(["U · 向前突进，破开敌阵。","I · 灯轮往返，两程皆可命中。","O · 挥舞武器，同时打击左右两侧。"][i],Vector2(696,y+39),14,MUTED)
		label("修习 %d / 5" % lv if learned else "尚未习得 · 角色%d级可学" % int(DB.combat.skills[id].learn_level),Vector2(696,y+62),14,GOLD)
		if learned:
			var base = float(DB.combat.skills[id].get("damage_multiplier",DB.combat.skills[id].get("damage_multiplier_per_pass",1.0)))
			label("冷却 %.1fs · 伤害倍率 %.2f" % [Session.skill_cooldown(id),base*Session.skill_damage_multiplier(id)],Vector2(616,y+94),13,MUTED)
			var cost = Session.skill_upgrade_cost(id)
			var caption = "已臻圆满" if lv>=int(DB.growth.skill_upgrade.max_level) else ("五级开放四阶" if Session.profile.level<5 else "七级开放五阶") if cost<0 else "修习 · %d 灵砂" % cost
			button(caption,Vector2(965,y+79),Vector2(175,30),func():
				if Session.upgrade_skill(id): game.open_skills(),true,cost<0 or Session.profile.materials.spirit_sand<cost)
		else:
			button("免费学习",Vector2(965,y+79),Vector2(175,30),func():
				if Session.learn_skill(id): game.open_skills(),true,Session.profile.level<int(DB.combat.skills[id].learn_level))
	ornament("rule",Rect2(605,575,545,4))
	game.icon(self,"lamp_mark",Vector2(603,580),34)
	label("灯印连携 · "+("已习得" if Session.profile.level>=2 else "二级自动习得"),Vector2(650,580),15,JADE)
	label("第三击施印 → 灵技命中引爆",Vector2(650,602),12,MUTED)
	button("行囊  B",Vector2(110,616),Vector2(205,41),game.open_bag)
