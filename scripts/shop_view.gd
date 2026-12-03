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
	if not items.is_empty() and not selected_id in items:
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
	for row in DB.equipment.slots.size():
		label_at(content,EquipmentIcon.slot_name(DB.equipment.slots[row]),
			Rect2(149,179+row*151,80,20),12,MUTED)
	var shop_list := Session.shop_items()
	if not shop_list.is_empty() and not selected_id in shop_list:
		selected_id = shop_list[0]
	for index in shop_list.size():
		build_card(shop_list[index], index)
	build_detail()
	var footer_note = label_at(content,note if not note.is_empty() else "掌柜：好东西不赊账，老朋友也一样。",Rect2(180,643,550,28),14,Color("ffe7b1"))
	footer_note.add_theme_color_override("font_outline_color",Color("5b351f"))
	footer_note.add_theme_constant_override("outline_size",3)
	paper_button(content,"行囊  B",Vector2(757,641),Vector2(150,38),game.open_bag,"secondary")
	paper_button(content,"返回地图  Esc",Vector2(925,641),Vector2(204,38),game.show_menu,"quiet")

func build_card(id: String, index: int) -> void:
	var item: Dictionary = DB.items[id]
	var accent = rarity_ink(item.rarity)
	var pos = Vector2(150+(index%3)*194,199+floori(index/3.0)*151)
	var card = game.button(content,"",pos,Vector2(180,140),func():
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
	card.mouse_entered.connect(func(): game.show_equipment_tooltip(id,card.get_global_rect()))
	card.mouse_exited.connect(game.hide_equipment_tooltip)
	item_icon(card,id,Vector2(47,-1),86)
	var name_label = label_at(card,item.name,Rect2(8,83,164,27),17,accent)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var stat = "攻击 +%d" % item.attack if item.slot=="weapon" else "生命 +%d" % item.max_hp
	var owned: bool = id in Session.profile.owned_equipment
	var status = "已装备" if Session.profile.equipped[item.slot]==id else ("已拥有" if owned else ("暂未解锁" if not Session.shop_item_unlocked(id) else "%d 灵砂" % item.price))
	var summary = label_at(card,stat+"  ·  "+status,Rect2(4,112,172,24),11,MUTED if not owned else GOLD)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func build_detail() -> void:
	var item: Dictionary = DB.items[selected_id]
	var accent = rarity_ink(item.rarity)
	var pane = game.box(content,Rect2(748,160,388,471),Color("f2d7a8"))
	pane.name = "ShopDetail"
	var s = game.style(Color("f4deb7"),Color("a27841"))
	s.set_corner_radius_all(12)
	s.shadow_color = Color(0.22,0.12,0.04,0.25)
	s.shadow_size = 7
	s.shadow_offset = Vector2(2,4)
	pane.add_theme_stylebox_override("panel",s)
	paper_trim(pane)
	label_at(pane,EquipmentIcon.rarity_name(item.rarity)+"  /  "+EquipmentIcon.slot_name(item.slot),Rect2(26,18,336,25),14,accent)
	item_icon(pane,selected_id,Vector2(84,28),220)
	label_at(pane,item.name,Rect2(26,246,336,38),27,accent)
	var quote = label_at(pane,"“"+item.description+"”",Rect2(26,288,336,44),15,INK)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var value = int(item.attack if item.slot=="weapon" else item.max_hp)
	var equipped: Dictionary = DB.items[Session.profile.equipped[item.slot]]
	var previous = int(equipped.attack if item.slot=="weapon" else equipped.max_hp)
	label_at(pane,("攻击力 +%d" if item.slot=="weapon" else "生命上限 +%d") % value,Rect2(26,337,336,28),20,INK)
	var comparison = "相比当前装备：%+d" % (value-previous)
	if item.slot == "armor":
		comparison += "   ·   局内显示穿戴"
	elif item.slot == "weapon" and Session.character_id() == "xuanyan":
		comparison += "   ·   局内换刀与刀光同步变化 · 强化保留"
	else:
		comparison += "   ·   槽位强化保留"
	label_at(pane,comparison,Rect2(26,372,336,20),13,MUTED)
	var owned: bool = selected_id in Session.profile.owned_equipment
	var unlocked: bool = Session.shop_item_unlocked(selected_id)
	var equipped_now: bool = Session.profile.equipped[item.slot]==selected_id
	var affordable: bool = Session.profile.materials.spirit_sand>=item.price
	var caption = "已装备" if equipped_now else ("立即装备" if owned else ("第三关休整点解锁" if not unlocked else ("购买  ·  %d 灵砂" % item.price)))
	if not owned and unlocked and not affordable:
		caption = "灵砂不足  ·  需要 %d" % item.price
	var action = paper_button(pane,caption,Vector2(26,414),Vector2(336,40),transact,"primary",equipped_now or (not owned and (not unlocked or not affordable)))
	action.name = "ShopAction"
	action.tooltip_text = "购买后永久拥有，可选择立即装备；不会自动换装或回血。"
	if not owned and not unlocked:
		label_at(content,"抵达云顶归灯的崖口后解锁。",Rect2(767,553,350,18),11,MUTED)

func transact() -> void:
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
