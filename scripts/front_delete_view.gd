extends Control
const Art = preload("res://scripts/front_art.gd")
var game
var slot: Dictionary
var cancel_button: Button
var delete_button: Button

func _ready() -> void:
	name = "DeleteSaveConfirmation"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.025,0.06,0.065,0.79)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	Art.image(self,Art.texture("scroll"),Rect2(265,144,750,450))
	Art.label(self,"删除这卷旅程？",Rect2(350,224,580,58),37,Color("68412a"),true)
	var who: String = DB.character_def(slot.character_id).get("display_name","损坏的存档")
	var detail := "存卷 %s · %s" % [str(slot.slot_id).trim_prefix("slot_"),who]
	if int(slot.level)>0:
		detail += " · Lv.%d" % int(slot.level)
	Art.label(self,detail,Rect2(353,302,574,39),24,Color("765631"),true)
	Art.label(self,"确认后将删除这份存档的旅程进度及其备份。",Rect2(335,350,610,51),20,Color("876747"),true)
	cancel_button = Art.button(self,"取消",Rect2(387,444,203,53),game.show_save_slots,"link",Color("6d593c"))
	cancel_button.name = "CancelDelete"
	cancel_button.font_size = 26
	delete_button = Art.button(self,"确认删除",Rect2(674,444,222,53),delete_slot,"link",Color("9a4932"))
	delete_button.name = "ConfirmDelete"
	delete_button.font_size = 26
	cancel_button.grab_focus()

func delete_slot() -> void:
	var removed: bool = Session.delete_slot(slot.slot_id)
	game.show_save_slots("存档已删除。" if removed else Session.save_error)
