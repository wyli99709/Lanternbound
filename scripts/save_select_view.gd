extends Control

var game
var message := ""

func _ready() -> void:
	game.text(self, "归灯记", Vector2(78,57), 46, game.C_GOLD)
	game.text(self, "选择旅程存档", Vector2(80,124), 24, game.C_TEXT)
	game.action_button(self, "退出", Vector2(1075,88), Vector2(127,42), GameAudio.quit_game, "secondary")
	var first: Button
	var slots := Session.list_slots()
	for i in slots.size():
		var action := add_slot(slots[i], Vector2(80+i*379,191))
		if first == null and not action.disabled:
			first = action
	if first != null:
		first.grab_focus()
	if not Session.legacy_import_error.is_empty():
		var error: Label = game.text(self, Session.legacy_import_error, Vector2(80,605), 16, game.C_CORAL)
		error.size.x = 895
		error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		game.action_button(self, "重试接入旧档", Vector2(1008,598), Vector2(189,45), func():
			Session.import_legacy_if_needed()
			game.show_save_slots(), "secondary")
	elif Session.legacy_import_recovered:
		game.text(self, "已从旧备份接入阿烁的旅程。", Vector2(80,610), 16, game.C_MINT)
	if not message.is_empty():
		var notice: Label = game.text(self, message, Vector2(80,655), 16, game.C_TEXT)
		notice.size.x = 1100
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func add_slot(slot: Dictionary, at: Vector2) -> Button:
	var card: Panel = game.box(self, Rect2(at, Vector2(360,384)), Color("153a35f2"))
	game.text(card, "存档 %s" % slot.slot_id.trim_prefix("slot_"), Vector2(22,17), 18, game.C_GOLD)
	if slot.status == "empty":
		game.text(card, "空槽", Vector2(22,131), 29, game.C_TEXT)
		game.text(card, "选择角色并开启旅程", Vector2(22,184), 16, game.C_MUTED)
		return game.action_button(card, "创建存档", Vector2(22,309), Vector2(316,52),
			game.show_character_select.bind(slot.slot_id), "primary")
	if slot.status == "corrupt":
		game.text(card, "存档损坏", Vector2(22,129), 26, game.C_CORAL)
		var detail: Label = game.text(card, slot.error, Vector2(22,179), 15, game.C_MUTED)
		detail.size.x = 316
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return game.action_button(card, "删除", Vector2(220,309), Vector2(118,52),
			game.confirm_delete_slot.bind(slot), "danger")
	var character := DB.character_def(slot.character_id)
	game.texture_icon(card, DB.pose(character.art_group, "idle"), Vector2(11,45), 180)
	game.text(card, character.display_name, Vector2(185,98), 32, game.C_TEXT)
	game.text(card, "Lv.%d  ·  %d / 3 章" % [slot.level, slot.cleared_count], Vector2(185,151), 16, game.C_GOLD)
	game.text(card, "存于 %s UTC" % str(slot.updated_at_utc).replace("T", " ").trim_suffix("Z"), Vector2(22,247), 16, game.C_MUTED)
	if slot.status == "recovered":
		game.text(card, "可从有效备份恢复", Vector2(22,277), 14, game.C_MINT)
	game.action_button(card, "删除", Vector2(252,309), Vector2(86,52),
		game.confirm_delete_slot.bind(slot), "secondary")
	return game.action_button(card, "继续旅程", Vector2(22,309), Vector2(211,52),
		game.activate_slot.bind(slot.slot_id), "primary")
