extends Panel
var game
var item_id := ""
var avoid_rect := Rect2()

func _ready() -> void:
	name = "EquipmentTooltip"
	z_index = 200
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(318,258)
	var viewport_size = get_viewport_rect().size
	var x = avoid_rect.end.x+12
	if x+size.x>viewport_size.x-12:
		x = avoid_rect.position.x-size.x-12
	var y = avoid_rect.position.y
	if y>viewport_size.y*0.5:
		y = avoid_rect.position.y-size.y-12
	position = Vector2(clampf(x,12,viewport_size.x-size.x-12),clampf(y,12,viewport_size.y-size.y-12))
	var paper = game.style(Color("f8dfb1"),Color("79512d"))
	paper.set_corner_radius_all(10)
	paper.set_border_width_all(2)
	paper.shadow_color = Color(0.15,0.07,0.025,0.45)
	paper.shadow_size = 12
	paper.shadow_offset = Vector2(3,5)
	add_theme_stylebox_override("panel",paper)
	var trim = preload("res://scripts/paper_border.gd").new()
	trim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(trim)
	var item: Dictionary = DB.items[item_id]
	var rarity: String = item.get("rarity","")
	var accent = Color("66513b")
	match rarity:
		"common": accent = Color("237338")
		"fine": accent = Color("783898")
		"spirit": accent = Color("986009")
	line(item.name,Rect2(22,17,274,32),22,accent)
	line("品质  "+preload("res://scripts/equipment_icon.gd").rarity_name(rarity)+"    类型  "+("武器" if item.slot=="weapon" else "护符"),Rect2(22,57,274,27),15,Color("53351e"))
	var rule = ColorRect.new()
	rule.position = Vector2(22,90)
	rule.size = Vector2(274,1)
	rule.color = Color("c49b61")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	var value = int(item.attack if item.slot=="weapon" else item.max_hp)
	line(("攻击力  +%d" if item.slot=="weapon" else "生命上限  +%d") % value,Rect2(22,102,274,30),20,Color("53351e"))
	var equipped: Dictionary = DB.items[Session.profile.equipped[item.slot]]
	var delta = value-int(equipped.attack if item.slot=="weapon" else equipped.max_hp)
	line("相比已装备：%+d  ·  强化另计" % delta,Rect2(22,137,274,24),13,Color("8c6941"))
	var quote = line("“"+item.description+"”",Rect2(22,169,274,46),15,Color("654a2c"))
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var price = int(item.get("price",0))
	line("%d 灵砂" % price if price>0 else "随身旧物",Rect2(22,218,274,23),15,Color("9e5d16"))

func line(value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label = game.text(self,value,rect.position,font_size,color)
	label.size = rect.size
	label.clip_text = true
	return label
