extends Control

var game
var slot_id := ""
var message := ""

func _ready() -> void:
	game.text(self, "选择角色", Vector2(100,66), 40, game.C_GOLD)
	game.text(self, "存档 %s" % slot_id.trim_prefix("slot_"), Vector2(103,123), 20, game.C_TEXT)
	game.action_button(self, "返回选档", Vector2(1001,94), Vector2(180,45), game.show_save_slots, "secondary")
	add_character("ashuo", Vector2(100,182)).grab_focus()
	add_character("shuangzhi", Vector2(655,182))
	if not message.is_empty():
		game.text(self, message, Vector2(100,637), 18, game.C_CORAL)

func add_character(id: String, at: Vector2) -> Button:
	var card: Panel = game.box(self, Rect2(at,Vector2(525,419)), Color("153a35f2"))
	var entry := DB.character_def(id)
	var ranged := id == "shuangzhi"
	var accent: Color = game.C_SKY if ranged else game.C_GOLD
	game.texture_icon(card, DB.pose(entry.art_group, "idle"), Vector2(-23,42), 320)
	game.text(card, entry.display_name, Vector2(262,65), 34, accent)
	game.text(card, "远程 · 弓箭" if ranged else "近战 · 长棍", Vector2(263,115), 19, game.C_TEXT)
	var controls := "J 射箭，按住可连射\nK 跳跃，再按二段跳\n技能与可更换装备待开放" if ranged else "J 三段普攻\nK 跳跃，再按二段跳\n成长中解锁灵技与装备"
	var body: Label = game.text(card, controls, Vector2(263,168), 16, game.C_MUTED)
	body.add_theme_constant_override("line_spacing", 13)
	return game.action_button(card, "选择%s" % entry.display_name, Vector2(25,345), Vector2(475,52),
		game.create_character.bind(slot_id, id), "primary")
