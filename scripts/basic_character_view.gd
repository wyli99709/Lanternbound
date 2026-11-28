extends Control

var game
var page := "character"
var back: Callable

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("0d201fc2")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var card: Panel = game.box(self, Rect2(177,108,926,503), Color("163a35"))
	var headings := {"character":"行旅人物", "camp":"营地整备", "skills":"灵技与觉醒", "shop":"灯市"}
	var entry := DB.character_def(Session.character_id())
	game.text(card, headings[page], Vector2(29,22), 28, game.C_GOLD)
	game.action_button(card, "返回", Vector2(742,24), Vector2(152,42), back, "secondary").grab_focus()
	game.texture_icon(card, DB.pose(entry.art_group, "idle"), Vector2(-6,63), 393)
	game.text(card, "%s  ·  Lv.%d" % [Session.character_name(), Session.profile.level], Vector2(382,92), 29, game.C_TEXT)
	var stats := Session.stats()
	game.stat_chip(card, "生命上限", str(stats.hp), Vector2(382,150), 150, game.C_MINT)
	game.stat_chip(card, "攻击", str(stats.attack), Vector2(551,150), 150, game.C_SKY)
	game.stat_chip(card, "灵砂", str(Session.profile.materials.spirit_sand), Vector2(720,150), 150)
	var next: int = DB.growth.xp_to_next_level.get(str(int(Session.profile.level)), 0)
	var growth := "经验 %d / %d" % [Session.profile.xp, next] if next > 0 else "已达最高等级"
	game.text(card, growth, Vector2(382,239), 17, game.C_GOLD)
	game.text(card, entry.get("controls", ""), Vector2(382,284), 17, game.C_TEXT)
	var details := {
		"character":entry.get("profile_note", ""),
		"camp":"营地可查看旅程成长。装备更换和强化将在后续开放。",
		"skills":"%s的灵技、心法与觉醒将在后续开放。" % Session.character_name(),
		"shop":"%s的装备交易将在后续开放，所得灵砂会保存在当前存档。" % Session.character_name(),
	}
	game.text(card, details[page], Vector2(30,459), 17, game.C_MUTED)
