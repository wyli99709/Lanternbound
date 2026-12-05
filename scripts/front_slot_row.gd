extends Button
const Art = preload("res://scripts/front_art.gd")
var game
var slot: Dictionary
var hover_amount := 0.0
var delete_button: Button

func _ready() -> void:
	name = str(slot.slot_id)
	size = Vector2(876,110)
	Art.empty_button_styles(self)
	var empty: bool = slot.status == "empty"
	var broken: bool = slot.status == "corrupt"
	var number := str(slot.slot_id).trim_prefix("slot_").to_int()-1
	Art.label(self,["壹","贰","叁"][clampi(number,0,2)],Rect2(22,26,57,57),36,Color("805b35"),true)
	if empty:
		text = "新建旅程"
		Art.label(self,"＋",Rect2(110,25,65,58),40,Color("a58750"),true)
		Art.label(self,"新建旅程",Rect2(208,18,360,39),30,Color("513824"))
		Art.label(self,"选择行旅者 · 开启新的故事",Rect2(209,62,405,27),17,Color("836b46"))
		Art.label(self,"择人启程 →",Rect2(654,42,188,38),24,Color("77502d"),true)
		pressed.connect(game.show_character_select.bind(slot.slot_id))
		return
	if broken:
		text = "存档损坏"
		Art.label(self,"存卷暂不可读",Rect2(111,19,468,37),27,Color("994f38"))
		var detail := Art.label(self,str(slot.error),Rect2(112,58,550,34),16,Color("836b46"))
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		disabled = true
	else:
		var entry: Dictionary = DB.character_def(slot.character_id)
		text = "继续%s的旅程" % entry.display_name
		var face := Art.image(self,Art.portrait(slot.character_id),Rect2(94,3,106,106))
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		Art.label(self,entry.display_name,Rect2(208,12,117,42),30,Color("513824"))
		Art.label(self,"Lv.%d" % int(slot.level),Rect2(329,17,100,34),21,Color("836034"))
		var progress := "已通关 %d / 3 章" % int(slot.cleared_count)
		if slot.status == "recovered": progress += " · 可从备份恢复"
		Art.label(self,progress,Rect2(209,51,465,27),17,Color("7a6240"))
		Art.label(self,"记录于 " + Art.local_timestamp(slot.updated_at_utc),Rect2(209,80,440,20),14,Color("967c53"))
		Art.label(self,"继续旅程 →",Rect2(654,48,188,38),24,Color("77502d"),true)
		pressed.connect(game.activate_slot.bind(slot.slot_id))
	delete_button = Art.button(self,"删除",Rect2(775,7,76,34),game.confirm_delete_slot.bind(slot),"link",Color("9b573e"))
	delete_button.name = "DeleteSlot"
	delete_button.font_size = 16

func _process(delta: float) -> void:
	hover_amount = move_toward(hover_amount,1.0 if not disabled and (is_hovered() or has_focus()) else 0.0,delta*8.0)
	queue_redraw()

func _draw() -> void:
	var outline := PackedVector2Array([Vector2(0,10),Vector2(9,1),Vector2(862,2),Vector2(875,10),Vector2(873,99),Vector2(863,109),Vector2(11,108),Vector2(1,99)])
	draw_colored_polygon(outline,Color("d9bb84").lerp(Color("f6e6be"),hover_amount*0.85))
	outline.append(outline[0])
	draw_polyline(outline,Color("846442"),1.8,true)
	draw_arc(Vector2(51,54),28,0,TAU,48,Color("9d7a4d"),1.3,true)
	for at in [Vector2(9,10),Vector2(865,10),Vector2(9,99),Vector2(865,99)]:
		draw_circle(at,2,Color("87603d"))
