extends Control

const Glyph = preload("res://scripts/field_glyph.gd")
const Plaque = preload("res://scripts/field_plaque.gd")
const PARCHMENT := Color("f5e9d1")
const QUIET := Color("b2bcb1")
const LOCKED := Color("9ba79f")
const TRACK_WIDTH := 91.0
var game
var slots: Dictionary = {}
var character_id: String
var techniques: Array
var supply_status: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var entries := [
		{"id": "attack", "key": "J", "title": "普攻", "role": "三段连击", "color": Color("e3bf8a")},
		{"id": "jump", "key": "K", "title": "跳跃", "role": "二段跳跃", "color": Color("c5d0a0")},
	]
	character_id = Session.character_id()
	var ranged := character_id == "shuangzhi"
	var basic := not Session.supports_equipment()
	if ranged:
		entries[0].title = "射箭"
		entries[0].role = "按住连射"
	elif not basic:
		game.icon_path(self, Session.SUPPLIES.dew.icon, Vector2(23,153), 38).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		supply_status = game.text(self, "", Vector2(65,161), 14, PARCHMENT)
		supply_status.add_theme_color_override("font_outline_color", Color("081917"))
		supply_status.add_theme_constant_override("outline_size", 5)
		techniques = Glyph.techniques_for(character_id)
		entries.append_array(techniques)
		entries.append(Glyph.awakening_for(character_id))
	for index in entries.size():
		add_slot(entries[index], Vector2(23 + index * 122, 639))
	access_button(1, "人物" if basic else "背包", "B", Vector2(875, 614), game.open_bag)
	access_button(3, "能力" if basic else "技能", "V", Vector2(1070, 614), game.open_skills)
	var escape: Label = game.text(self, "Esc  暂停", Vector2(1184, 603), 13, PARCHMENT)
	escape.add_theme_color_override("font_outline_color", Color("0a1819"))
	escape.add_theme_constant_override("outline_size", 4)


func add_slot(entry: Dictionary, at: Vector2) -> void:
	var accent: Color = entry.color
	var tile := WoodSlot.new()
	tile.sea = game.current_level_id == "level_02"
	tile.position = at
	tile.size = Vector2(116, 62)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tile)
	var icon: Control
	if entry.id == "jump" or (entry.id == "attack" and not Session.supports_equipment()):
		var glyph := "➶" if Session.character_id() == "shuangzhi" else ("刀" if Session.character_id() == "xuanyan" else "剑")
		var arrow: Label = game.text(tile, "↑" if entry.id == "jump" else glyph, Vector2(10, 9), 28, PARCHMENT)
		arrow.size = Vector2(29, 36)
		arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon = arrow
	else:
		if entry.id == "attack" and Session.character_id() == "xuanyan":
			var wpn_id: String = Session.profile.get("equipped", {}).get("weapon", "cantie_dao")
			var wpn_path: String = DB.items.get(wpn_id, {}).get("icon", "assets/ui/wpn_cantie_dao.png")
			icon = game.icon_path(tile, wpn_path, Vector2(7, 10), 35)
		else:
			var image_id: String = "staff" if entry.id == "attack" else entry.id
			icon = game.icon(tile, image_id, Vector2(7, 10), 35)
	var lock := Glyph.lock(tile, Rect2(29, 33, 12, 12), PARCHMENT)
	lock.hide()
	game.text(tile, entry.title, Vector2(42, 12), 12, PARCHMENT)
	keycap(tile, entry.key, Vector2(95, 11))
	var status: Label = game.text(tile, entry.role, Vector2(43, 30), 11, QUIET)
	var track := ColorRect.new()
	track.position = Vector2(14, 50)
	track.size = Vector2(TRACK_WIDTH, 2)
	track.color = Color("141410")
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(track)
	var fill := ColorRect.new()
	fill.size = track.size
	fill.color = accent
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	slots[entry.id] = {"icon": icon, "lock": lock, "status": status, "fill": fill, "accent": accent}


func update_cooldowns(cooldowns: Dictionary, awakening_points: int, avatar_remaining: float) -> void:
	if not slots.has("golden_avatar"):
		return
	var available := mini(Session.heals_left(), Session.supply_count("dew"))
	supply_status.text = "E  青露葫   ·   本局可用 %d 次" % available
	for technique in techniques:
		var id: String = technique.id
		var learned: bool = id in Session.profile.learned_skills
		var seconds: float = cooldowns.get(id, 0.0)
		var required := int(DB.skill_def(character_id, id).learn_level)
		var locked := "可修习" if Session.profile.level >= required else "%d级可学" % required
		update_slot(id, learned, locked, seconds, Session.skill_cooldown(id))
	var aw := DB.awakening_def(character_id)
	var needed := int(aw.unlock_points)
	var avatar_cd: float = cooldowns.get("golden_avatar", 0.0)
	update_slot("golden_avatar", awakening_points >= needed, "觉醒 %d/%d" % [awakening_points, needed],
		avatar_cd, float(aw.cooldown))
	if avatar_remaining > 0.0:
		var slot: Dictionary = slots.golden_avatar
		var status := "%s %.1fs" % ["燃灯" if character_id == "xuanyan" else "金身", avatar_remaining]
		if slot.status.text != status:
			slot.status.text = status
		slot.fill.size.x = TRACK_WIDTH * clampf(avatar_remaining / float(aw.duration), 0.0, 1.0)


func update_slot(id: String, learned: bool, locked: String, seconds: float, total: float) -> void:
	var slot: Dictionary = slots[id]
	if slot.get("learned") != learned:
		slot.learned = learned
		slot.icon.modulate = Color.WHITE if learned else Color("afb6b8d4")
		slot.lock.visible = not learned
		slot.status.add_theme_color_override("font_color", slot.accent if learned else LOCKED)
	var next_status := ("冷却 %.1fs" % seconds if seconds > 0.0 else "就绪") if learned else locked
	if slot.status.text != next_status:
		slot.status.text = next_status
	var fraction := 1.0 - seconds / total if learned and seconds > 0.0 else float(learned)
	var next_width := TRACK_WIDTH * clampf(fraction, 0.0, 1.0)
	if absf(slot.fill.size.x - next_width) > 0.25:
		slot.fill.size.x = next_width


func keycap(parent: Node, caption: String, at: Vector2) -> void:
	var key: Label = game.text(parent, caption, at, 10, PARCHMENT)
	key.size = Vector2(16, 16)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.add_theme_stylebox_override("normal", Glyph.plate(Color("142420"), Color("7a826c"), 2))


func access_button(art: int, caption: String, key: String, at: Vector2, action: Callable) -> void:
	var b := Plaque.new()
	b.art_index = art
	b.text = caption
	b.subtitle = key
	b.title_size = 19
	b.position = at
	b.size = Vector2(184, 100)
	b.tooltip_text = "打开%s（%s）" % [caption, key]
	b.pressed.connect(action)
	add_child(b)


class WoodSlot extends Control:
	const WOOD = preload("res://assets/menu/menu_plaques_v2.png")
	var sea := false

	func _draw() -> void:
		var sample := Rect2(277, 241, 231, 159)
		if sea:
			sample = Rect2(1315, 240, 211, 171)
		var corner := Rect2(sample.end.x - 74, sample.position.y, 74, sample.size.y)
		var grain := Rect2(sample.position, Vector2(sample.size.x - corner.size.x, sample.size.y))
		draw_texture_rect_region(WOOD, Rect2(26, 0, size.x - 52, size.y), grain)
		draw_texture_rect_region(WOOD, Rect2(size.x - 26, 0, 26, size.y), corner)
		draw_set_transform(Vector2(26, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(WOOD, Rect2(0, 0, 26, size.y), corner)
