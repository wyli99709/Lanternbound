extends Control
const Art = preload("res://scripts/front_art.gd")
var game
var message := ""
var rows: Array[Button] = []

func _ready() -> void:
	name = "SaveSelectView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Art.backdrop(self,0.40,0.15)
	Art.image(self,Art.texture("scroll"),Rect2(108,10,1064,700))
	Art.label(self,"行旅存卷",Rect2(359,118,562,61),45,Color("513923"),true,true)
	Art.label(self,"一卷一程，灯火长明",Rect2(368,180,544,30),18,Color("8a6c44"),true)
	var back := Art.button(self,"返回封面 ↗",Rect2(962,175,154,36),game.show_title,"link",Color("785535"))
	back.name = "BackToCover"
	back.font_size = 19
	var slots := Session.list_slots()
	for i in slots.size():
		var row = preload("res://scripts/front_slot_row.gd").new()
		row.game = game
		row.slot = slots[i]
		row.position = Vector2(202,217+i*125)
		add_child(row)
		rows.append(row)
	for row in rows:
		if not row.disabled:
			row.grab_focus()
			break
		elif row.delete_button != null:
			row.delete_button.grab_focus()
			break
	var notice := message
	var error: String = Session.legacy_import_error
	if not error.is_empty():
		notice = error
		var retry := Art.button(self,"重试接入旧档",Rect2(202,175,188,36),func():
			Session.import_legacy_if_needed()
			game.show_save_slots(),"link",Color("8b5431"))
		retry.name = "RetryLegacyImport"
		retry.font_size = 18
	elif Session.legacy_import_recovered and notice.is_empty():
		notice = "已从旧备份接入阿烁的旅程。"
	if notice.is_empty():
		Art.label(self,"旧卷续行，新卷择人。",Rect2(340,588,600,31),18,Color("89704b"),true)
	else:
		var notice_rect := Rect2(344,582,592,45) if not error.is_empty() else Rect2(201,582,879,45)
		var line := Art.label(self,notice,notice_rect,16,Color("915339") if not error.is_empty() else Color("6f633f"),true)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
