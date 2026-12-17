extends Control
const EquipmentIcon = preload("res://scripts/equipment_icon.gd")
var game
var selected_id := "bamboo_staff"
var note := ""
var content: Control
const INK = Color("492c19")
const MUTED = Color("82623d")
const GOLD = Color("985517")

func rarity_ink(rarity: String) -> Color:
	match rarity:
		"common": return Color("28703c")
		"fine": return Color("783a9e")
		"spirit": return Color("995c0a")
	return INK

func paper_trim(parent: Control) -> void:
	var trim = preload("res://scripts/paper_border.gd").new()
	trim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(trim)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var items := Session.shop_items()
	if not items.is_empty() and not selected_id in items and not selected_id in Session.SUPPLIES:
		selected_id = items[0]
	rebuild()

func label_at(parent: Node, value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label = game.text(parent,value,rect.position,font_size,color)
	label.size = rect.size
	label.clip_text = true
	return label

func item_icon(parent: Node, id: String, pos: Vector2, side: float) -> void:
	var image = EquipmentIcon.new()
	image.item_id = id
	image.display_side = side
	image.position = pos
	parent.add_child(image)

func purchase_block_reason(id: String) -> String:
	var lock_reason := Session.shop_item_lock_reason(id)
	if not lock_reason.is_empty():
		return lock_reason
	return "灵砂不足" if Session.profile.materials.spirit_sand < DB.items[id].price else ""

func rebuild() -> void:
	game.hide_equipment_tooltip()
	if is_instance_valid(content):
		remove_child(content)
		content.queue_free()
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	var bg = TextureRect.new()
	bg.texture = DB.texture("art/shop/market_background.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color.WHITE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(bg)
	var heading = label_at(content,"山 径 灯 市",Rect2(420,34,440,60),36,Color("ffe3a0"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_outline_color",Color("4e2717"))
	heading.add_theme_constant_override("outline_size",3)
	label_at(content,"一盏灯照归途，一件好物伴远行。",Rect2(190,128,570,28),15,MUTED)
	label_at(content,"灵砂  %d" % Session.profile.materials.spirit_sand,Rect2(958,124,180,34),21,GOLD)

	for col in 3:
		var rarity: String = ["common","fine","spirit"][col]
		var title = label_at(content,EquipmentIcon.rarity_name(rarity),Rect2(150+col*194,160,180,26),15,rarity_ink(rarity))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var shop_list := Session.shop_items()
	if not shop_list.is_empty() and not selected_id in shop_list and not selected_id in Session.SUPPLIES:
		selected_id = shop_list[0]
	for index in shop_list.size():
		build_card(shop_list[index], index)
	for i in Session.SUPPLIES.size():
		build_supply_card(Session.SUPPLIES.keys()[i], i)
	build_detail()
	var footer_note = label_at(content,note if not note.is_empty() else "掌柜：好东西不赊账，老朋友也一样。",Rect2(180,643,550,28),14,Color("ffe7b1"))
	footer_note.add_theme_color_override("font_outline_color",Color("5b351f"))
	footer_note.add_theme_constant_override("outline_size",3)
	paper_button(content,"行囊  B",Vector2(757,641),Vector2(150,38),game.open_bag,"secondary")
	paper_button(content,"返回地图  Esc",Vector2(925,641),Vector2(204,38),game.show_menu,"quiet")

func build_card(id: String, index: int) -> void:
	var item: Dictionary = DB.items[id]
	var accent = rarity_ink(item.rarity)
	var pos = Vector2(150+(index%3)*194,191+floori(index/3.0)*124)
	var card = game.button(content,"",pos,Vector2(180,115),func():
		selected_id = id
		note = ""
		rebuild())
	card.name = "ShopCard_"+id
	for state in ["normal","hover","pressed","focus"]:
		var fill = Color("efd09c") if id!=selected_id else Color("f9e2b7")
		if state=="hover":
			fill = Color("ffe9bd")
		var s = game.style(fill,accent if id==selected_id else Color("a37c48"))
		s.set_corner_radius_all(10)
		s.shadow_color = Color(0.25,0.13,0.04,0.20)
		s.shadow_size = 4
		s.shadow_offset = Vector2(0,3)
		card.add_theme_stylebox_override(state,s)
	paper_trim(card)
	label_at(card, EquipmentIcon.slot_name(item.slot), Rect2(28,18,34,21), 12, MUTED)
	card.mouse_entered.connect(func(): game.show_equipment_tooltip(id,card.get_global_rect()))
	card.mouse_exited.connect(game.hide_equipment_tooltip)
	item_icon(card,id,Vector2(63,1),54)
	var name_label = label_at(card,item.name,Rect2(8,53,164,25),17,accent)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var stat := EquipmentIcon.stat_text(item)
	var owned: bool = id in Session.profile.owned_equipment
	var status := "%d 灵砂" % item.price
	if owned:
		status = "已装备" if Session.profile.equipped[item.slot] == id else "已拥有"
	var summary_text := "%s  ·  %s" % [stat, status]
	var summary_rect := Rect2(4, 80, 172, 24)
	var reason := "" if owned else purchase_block_reason(id)
	if not reason.is_empty() and reason != "灵砂不足":
		summary_text = reason.trim_prefix("通关").replace("后解锁","解锁") + " · " + status
	var summary = label_at(card,summary_text,summary_rect,11,GOLD if owned else MUTED)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func build_supply_card(id: String, index: int) -> void:
	var item: Dictionary = Session.SUPPLIES[id]
	var accent := Color("206451") if id == "dew" else Color("963d21")
	var card = game.button(content, "", Vector2(150 + index * 291, 562), Vector2(277, 69), func():
		selected_id = id
		note = ""
		rebuild())
	card.name = "ShopCard_" + id
	for state in ["normal","hover","pressed","focus"]:
		var fill := Color("ffe9bd") if state == "hover" or selected_id == id else Color("efd09c")
		card.add_theme_stylebox_override(state, game.style(fill, accent if selected_id == id else Color("a37c48")))
	paper_trim(card)
	game.icon_path(card, item.icon, Vector2(15, 7), 54).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label_at(card, item.name, Rect2(83, 9, 90, 27), 18, accent)
	label_at(card, "%d 灵砂" % item.price, Rect2(184, 11, 90, 26), 15, GOLD)
	var effect := "回血" if id == "dew" else "复活"
	label_at(card, "%s %d%%   ·   持有 %d" % [effect, item.percent, Session.supply_count(id)], Rect2(83, 37, 188, 23), 14, MUTED)

func supply_detail(pane: Panel) -> void:
	var item: Dictionary = Session.SUPPLIES[selected_id]
	var heal := selected_id == "dew"
	var accent := Color("206451") if heal else Color("963d21")
	label_at(pane, "随身消耗品   /   持有 %d" % Session.supply_count(selected_id), Rect2(26,18,336,25), 15, accent)
	game.icon_path(pane, item.icon, Vector2(94, 42), 200).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label_at(pane, item.name, Rect2(26,246,336,38), 27, accent)
	var description := "闯关时按 E 或点击行囊中的青露葫。\n每局最多用 %d 次，复活后次数延续。" % Session.HEAL_LIMIT
	if not heal:
		description = "倒下后 %d 秒内燃翎复活，获得 %d 秒保护。\n每次消耗一枚，携带与使用次数不限。" % [Session.REVIVE_SECONDS, Session.PROTECTION_SECONDS]
	label_at(pane, description, Rect2(26,293,340,60), 16, INK)
	var effect := "回复" if heal else "复活后拥有"
	label_at(pane, "%s %d%% 生命 · 当前 %d 点" % [effect, item.percent, Session.recovery_amount(selected_id)], Rect2(26,361,336,32), 19, accent)
	var poor: bool = Session.profile.materials.spirit_sand < item.price
	var caption := ("灵砂不足" if poor else "购买一件") + "  ·  %d 灵砂" % item.price
	var action := paper_button(pane, caption, Vector2(26,414), Vector2(336,40), transact, "primary", poor)
	action.name = "ShopAction"

func build_detail() -> void:
	var pane = game.box(content,Rect2(748,160,388,471),Color("f2d7a8"))
	pane.name = "ShopDetail"
	var s = game.style(Color("f4deb7"),Color("a27841"))
	s.set_corner_radius_all(12)
	s.shadow_color = Color(0.22,0.12,0.04,0.25)
	s.shadow_size = 7
	s.shadow_offset = Vector2(2,4)
	pane.add_theme_stylebox_override("panel",s)
	paper_trim(pane)
	if selected_id in Session.SUPPLIES:
		supply_detail(pane)
		return
	var item: Dictionary = DB.items[selected_id]
	var accent = rarity_ink(item.rarity)
	label_at(pane,EquipmentIcon.rarity_name(item.rarity)+"  /  "+EquipmentIcon.slot_name(item.slot),Rect2(26,18,336,25),14,accent)
	item_icon(pane,selected_id,Vector2(84,28),220)
	label_at(pane,item.name,Rect2(26,246,336,38),27,accent)
	var quote = label_at(pane,"“"+item.description+"”",Rect2(26,288,336,44),15,INK)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var equipped: Dictionary = DB.items[Session.profile.equipped[item.slot]]
	label_at(pane,EquipmentIcon.stat_text(item),Rect2(26,337,336,28),20,INK)
	var comparison := "相比当前装备：%s" % EquipmentIcon.stat_comparison(item, equipped)
	if item.slot == "armor":
		comparison += "   ·   局内显示穿戴 · 强化保留"
	elif item.slot == "weapon" and Session.character_id() == "xuanyan":
		comparison += "   ·   局内换刀与刀光同步变化 · 强化保留"
	elif item.slot == "weapon":
		comparison += "   ·   槽位强化保留"
	label_at(pane,comparison,Rect2(26,372,336,20),13,MUTED)
	var owned: bool = selected_id in Session.profile.owned_equipment
	var equipped_now: bool = Session.profile.equipped[item.slot]==selected_id
	var reason := "" if owned else purchase_block_reason(selected_id)
	var caption := "购买  ·  %d 灵砂" % item.price
	if owned:
		caption = "已装备" if equipped_now else "立即装备"
	elif not reason.is_empty():
		caption = reason
		label_at(pane,"售价  %d 灵砂" % item.price,Rect2(26,393,336,18),12,MUTED)
	var action = paper_button(pane,caption,Vector2(26,414),Vector2(336,40),transact,"primary",equipped_now or not reason.is_empty())
	action.name = "ShopAction"
	action.tooltip_text = "购买后永久拥有，可选择立即装备；不会自动换装或回血。"

func transact() -> void:
	if selected_id in Session.SUPPLIES:
		if Session.purchase_supply(selected_id):
			note = "%s已收入行囊，现有 %d 件。" % [Session.SUPPLIES[selected_id].name, Session.supply_count(selected_id)]
		else:
			note = Session.save_error
		rebuild()
		return
	var item: Dictionary = DB.items[selected_id]
	if selected_id in Session.profile.owned_equipment:
		var old_hp = Session.stats().hp
		if Session.equip(selected_id):
			game.adjust_hp(old_hp)
			note = "已装备 "+item.name+"。"
		else:
			note = Session.save_error
	elif Session.purchase_equipment(selected_id):
		note = "已购得 "+item.name+"！点击“立即装备”即可换上。"
	else:
		note = Session.save_error if not Session.save_error.is_empty() else "购买未完成，请检查灵砂与解锁条件。"
	rebuild()

func paper_button(parent: Node, caption: String, pos: Vector2, dims: Vector2, callback: Callable, _variant: String="primary", disabled: bool=false) -> Button:
	var b = game.button(parent,caption,pos,dims,callback,disabled)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var fill = Color("be853d") if state!="hover" else Color("d99d43")
		if state=="disabled":
			fill = Color("c6b18a")
		var s = game.style(fill,Color("6a4120"))
		s.set_corner_radius_all(9)
		b.add_theme_stylebox_override(state,s)
	b.add_theme_color_override("font_color",Color("fff0c9"))
	b.add_theme_color_override("font_disabled_color",Color("775f40"))
	return b
