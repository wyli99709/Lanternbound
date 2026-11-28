extends Control

var game
var slot_id := ""
var message := ""

func _ready() -> void:
	game.text(self, "选择角色", Vector2(100,66), 40, game.C_GOLD)
	game.text(self, "存档 %s" % slot_id.trim_prefix("slot_"), Vector2(103,123), 20, game.C_TEXT)
	game.action_button(self, "返回选档", Vector2(1001,94), Vector2(180,45), game.show_save_slots, "secondary")
	var ids := DB.selectable_character_ids()
	for i in ids.size():
		var button := add_character(ids[i], Vector2(100 + i * 555,182))
		if i == 0: button.grab_focus()
	if not message.is_empty():
		game.text(self, message, Vector2(100,637), 18, game.C_CORAL)

func add_character(id: String, at: Vector2) -> Button:
	var card: Panel = game.box(self, Rect2(at,Vector2(525,419)), Color("153a35f2"))
	var entry := DB.character_def(id)
	var accent := Color(entry.get("accent", "e9b85f"))
	game.texture_icon(card, DB.pose(entry.art_group, "idle"), Vector2(-23,42), 320)
	game.text(card, entry.display_name, Vector2(262,65), 34, accent)
	game.text(card, entry.get("selection_label", ""), Vector2(263,115), 19, game.C_TEXT)
	var controls: String = entry.get("controls", "")
	var body: Label = game.text(card, controls, Vector2(263,168), 16, game.C_MUTED)
	body.add_theme_constant_override("line_spacing", 13)
	return game.action_button(card, "选择%s" % entry.display_name, Vector2(25,345), Vector2(475,52),
		game.create_character.bind(slot_id, id), "primary")
