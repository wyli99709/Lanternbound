extends Control
const Art = preload("res://scripts/front_art.gd")
var game
var slot_id := ""
var message := ""
var selected_id := ""
var choices: Dictionary = {}
var confirm_button: Button
var description: Label
var controls: Label
var note: Label

func _ready() -> void:
	name = "CharacterSelectView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Art.backdrop(self,0.33,0.9)
	Art.label(self,"择一人，续灯火",Rect2(327,39,626,58),43,Color("f6e4bd"),true)
	Art.label(self,"新建旅程 · 存卷 %s" % slot_id.trim_prefix("slot_"),Rect2(400,98,480,29),17,Color("c3bea6"),true)
	var back := Art.button(self,"← 返回存卷",Rect2(1056,51,166,42),game.show_save_slots)
	back.name = "BackToSaves"
	var ids := DB.selectable_character_ids()
	for i in ids.size():
		var choice = preload("res://scripts/front_character_option.gd").new()
		choice.character_id = ids[i]
		choice.position = Vector2(152+i*508,143)
		choice.chosen.connect(select_character)
		add_child(choice)
		choices[ids[i]] = choice
	description = Art.label(self,"",Rect2(173,584,641,36),24,Color("e5d0a0"))
	controls = Art.label(self,"",Rect2(173,622,641,56),17,Color("cdd0be"))
	controls.add_theme_constant_override("line_spacing",5)
	confirm_button = Art.button(self,"",Rect2(846,592,278,70),confirm_choice,"ink")
	confirm_button.name = "ConfirmCharacter"
	confirm_button.font_size = 29
	note = Art.label(self,"",Rect2(215,688,850,23),15,Color("b6c0af"),true)
	if not message.is_empty():
		Art.label(self,message,Rect2(256,128,768,29),17,Color("f0a77c"),true)
	if not ids.is_empty():
		select_character(ids[0])
		choices[ids[0]].grab_focus()
		for i in ids.size():
			var option: Button = choices[ids[i]]
			option.focus_neighbor_left = option.get_path_to(choices[ids[maxi(0,i-1)]])
			option.focus_neighbor_right = option.get_path_to(choices[ids[mini(ids.size()-1,i+1)]])
			option.focus_neighbor_bottom = option.get_path_to(confirm_button)
		confirm_button.focus_neighbor_top = confirm_button.get_path_to(choices[ids[0]])

func select_character(id: String) -> void:
	selected_id = id
	for key in choices:
		choices[key].set_selected(key == id)
	if confirm_button == null:
		return
	var entry: Dictionary = DB.character_def(id)
	var info: Dictionary = Art.data().characters.get(id,{})
	description.text = info.get("description",entry.selection_label)
	controls.text = info.get("controls",entry.controls)
	confirm_button.text = "以%s启程" % str(entry.display_name)
	note.text = "灯火所向，故事从此刻开始。" if bool(entry.get("supports_equipment",false)) else str(entry.get("profile_note",""))
	confirm_button.focus_neighbor_top = confirm_button.get_path_to(choices[id])

func confirm_choice() -> void:
	if not selected_id.is_empty():
		game.create_character(slot_id,selected_id)
