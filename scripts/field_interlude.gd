extends Control

const FRAME := Vector2(816, 486)
const LIGHT := Color("fff1d7")
const SECONDARY := Color("c4d2c8")
const EMBER := Color("f1ad91")
const INFO := Rect2(48, 164, 720, 104)
const PRIMARY := Rect2(48, 336, 334, 65)
const RETURN := Rect2(434, 336, 334, 65)

# Each region is padded inside the transparent gutters of its atlas.
const QINGZHU_ART := {
	"atlas": preload("res://art/field_interlude/qingzhu_pause_atlas.png"),
	"relief": Rect2(42, 3, 1438, 484),
	"crest": Rect2(7, 560, 356, 395),
	"resume": Rect2(369, 568, 390, 366),
	"camp": Rect2(772, 567, 398, 375),
	"retry": Rect2(1186, 551, 339, 388),
}
const SEA_ART := {
	"atlas": preload("res://art/field_interlude/chen_deng_pause_atlas.png"),
	"relief": Rect2(124, 12, 1287, 404),
	"crest": Rect2(31, 529, 324, 424),
	"resume": Rect2(401, 566, 340, 328),
	"camp": Rect2(767, 538, 382, 359),
	"retry": Rect2(1165, 551, 353, 344),
}
const CLOUD_ART := {
	"atlas": preload("res://assets/cloud/props.png"),
	"relief": Rect2(826, 581, 443, 611),
	"crest": Rect2(42, 3, 568, 551),
	"resume": Rect2(44, 584, 483, 606),
	"camp": Rect2(42, 3, 568, 551),
	"retry": Rect2(649, 53, 655, 493),
}

var game
var sea := false
var cloud := false
var defeated := false
var chapter_art: Dictionary
var accent: Color
var surface: Color
var face := SystemFont.new()
var body := SystemFont.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -FRAME.x * 0.5
	offset_top = -FRAME.y * 0.5
	offset_right = FRAME.x * 0.5
	offset_bottom = FRAME.y * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sea = game.current_level_id == "level_02"
	cloud = game.current_level_id == "level_03"
	chapter_art = SEA_ART if sea else QINGZHU_ART
	accent = Color("9bd9d2") if sea else Color("e7bf81")
	surface = Color("263f43") if sea else Color("3d3226")
	if cloud:
		chapter_art = CLOUD_ART
		accent = Color("f2cc8f")
		surface = Color("46384f")
	face.font_names = PackedStringArray(["STXinwei", "华文新魏", "KaiTi", "Noto Sans SC", "Microsoft YaHei UI", "sans-serif"])
	body.font_names = PackedStringArray(["Noto Sans SC", "Microsoft YaHei UI", "Microsoft YaHei", "sans-serif"])
	body.font_weight = 500
	build_text()
	build_actions()


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, FRAME)
	for index in 8:
		var depth := 17.0 - index * 2.0
		var shadow := bounds.grow(depth)
		shadow.position.y += 7
		draw_colored_polygon(Etch.edges(shadow, 24 + depth), Color(0.015, 0.019, 0.017, 0.07))
	Etch.bevel(self, bounds, 25, surface.darkened(0.5), accent.darkened(0.28))
	Etch.bevel(self, bounds.grow(-9), 18, surface, accent.darkened(0.56))
	Etch.grain(self, Rect2(23, 22, 770, 442), accent)
	Etch.bevel(self, INFO, 10, surface.darkened(0.5), accent.darkened(0.61))
	draw_line(Vector2(54, 178), Vector2(54, 254), Color(accent, 0.56), 2.0, true)
	Etch.stitch(self, 145, 48, 768, accent)
	if not defeated:
		Etch.stitch(self, 425, 48, 768, accent)
	for point in [Vector2(27, 28), Vector2(789, 28), Vector2(27, 458), Vector2(789, 458)]:
		draw_circle(point, 4.3, accent.darkened(0.58), true, -1, true)
		draw_line(point + Vector2(-2, 1), point + Vector2(2, -1), accent.darkened(0.16), 1.0, true)
	Etch.bevel(self, Rect2(46, 47, 80, 80), 15, surface.darkened(0.54), accent.darkened(0.31))
	Etch.draw_sprite(self, chapter_art.atlas, chapter_art.crest, Rect2(49, 48, 74, 78))
	Etch.draw_sprite(self, chapter_art.atlas, chapter_art.relief, Rect2(510, 24, 258, 111))


func build_text() -> void:
	var chapter: String = ["第一关   青竹山径", "第二关   沉灯海渊", "第三关   云顶归灯"][game.chapter_index()]
	label(chapter, Vector2(140, 43), 16, accent)
	label("挑战结束" if defeated else "旅程暂停", Vector2(136, 67), 52, LIGHT, face)
	if defeated:
		var record: Dictionary = Session.committed.get("profile", Session.profile)
		label("已保存的旅程记录", Vector2(73, 181), 15, EMBER)
		label("修为  Lv.%d     ·     灵砂  %d" % [int(record.level), int(record.materials.spirit_sand)],
			Vector2(72, 212), 23, LIGHT)
		label("重试起点", Vector2(489, 181), 15, accent)
		var retry_at := "最近的安全落脚点" if sea else "青竹山径入口"
		if cloud:
			retry_at = game.level.retry_point_text()
		label(retry_at, Vector2(488, 216), 19, LIGHT)
		label("已保存的经验、装备与修习进度会保留。", Vector2(49, 281), 16, SECONDARY)
	else:
		label("当前目标", Vector2(73, 181), 15, accent)
		label(game.current_objective(), Vector2(72, 212), 24, LIGHT)
		label("回营会结束本次关卡，已保存的成长与物品会保留。", Vector2(49, 281), 16, SECONDARY)
	if not Session.save_error.is_empty():
		label(Session.save_error, Vector2(49, 307), 15, EMBER)


func build_actions() -> void:
	var resume: Callable = game.retry if defeated else game.close_overlay
	action("重试" if defeated else "继续旅程", "retry" if defeated else "resume", PRIMARY, resume, true).grab_focus()
	action("返回营地", "camp", RETURN, game.show_camp)
	if defeated:
		return

	var key := label("Esc", Vector2(49, 441), 13, LIGHT)
	key.size = Vector2(38, 25)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.add_theme_stylebox_override("normal", style_key())
	label("继续旅程", Vector2(99, 441), 15, SECONDARY)
	var shake := ShakeSwitch.new()
	shake.position = Vector2(568, 438)
	shake.size = Vector2(200, 34)
	shake.accent = accent
	shake.toggle_mode = true
	shake.set_pressed_no_signal(game.shake_enabled)
	shake.add_theme_font_override("font", body)
	shake.toggled.connect(func(enabled: bool):
		game.shake_enabled = enabled
		game.level.shake_enabled = enabled)
	add_child(shake)


func label(value: String, at: Vector2, font_size: int, color: Color, font: Font = null) -> Label:
	var node: Label = game.text(self, value, at, font_size, color)
	node.add_theme_font_override("font", font if font != null else body)
	return node


func style_key() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = surface.darkened(0.53)
	style.border_color = accent.darkened(0.43)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func action(caption: String, mark: String, rect: Rect2, callback: Callable, primary: bool = false) -> Button:
	var button := InscribedButton.new()
	button.text = caption
	button.icon_atlas = chapter_art.atlas
	button.icon_source = chapter_art[mark]
	button.accent = EMBER if defeated and primary else accent
	button.face_color = surface
	button.primary = primary
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_override("font", body)
	button.pressed.connect(callback)
	add_child(button)
	return button


class PaintedButton extends Button:
	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
			add_theme_color_override(state, Color.TRANSPARENT)
		for changed in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
			changed.connect(queue_redraw)


class InscribedButton extends PaintedButton:
	var icon_atlas: Texture2D
	var icon_source: Rect2
	var accent: Color
	var face_color: Color
	var primary := false

	func _draw() -> void:
		var fill := face_color.lerp(accent, 0.21) if primary else face_color.darkened(0.21)
		if is_hovered():
			fill = fill.lightened(0.14)
		if button_pressed:
			fill = fill.darkened(0.23)
		var edge := accent if primary or is_hovered() else accent.darkened(0.33)
		Etch.bevel(self, Rect2(Vector2.ZERO, size), 12, fill.darkened(0.40), edge)
		Etch.bevel(self, Rect2(Vector2(4, 4), size - Vector2(8, 9)), 8, fill, edge.darkened(0.37))
		Etch.draw_sprite(self, icon_atlas, icon_source, Rect2(12, 6, 52, 53))
		var font := get_theme_font("font")
		draw_string(font, Vector2(69, 40), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, LIGHT)
		if has_focus():
			var outline := Etch.edges(Rect2(Vector2(-3, -3), size + Vector2(6, 6)), 14)
			outline.append(outline[0])
			draw_polyline(outline, Color("ffe5ac"), 1.5, true)


class ShakeSwitch extends PaintedButton:
	var accent: Color

	func _ready() -> void:
		super()
		toggled.connect(update_caption)
		update_caption(button_pressed)

	func update_caption(enabled: bool) -> void:
		text = "镜头震动  " + ("已开启" if enabled else "已关闭")
		queue_redraw()

	func _draw() -> void:
		var ink := accent if is_hovered() or has_focus() else accent.darkened(0.41)
		Etch.bevel(self, Rect2(Vector2.ZERO, size), 7, Color("15241f"), ink)
		var font := get_theme_font("font")
		draw_string(font, Vector2(12, 22), "镜头震动", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, LIGHT)
		var track := Rect2(size.x - 77, 6, 64, 22)
		var fill := accent.darkened(0.64) if button_pressed else Color("393e39")
		Etch.bevel(self, track, 6, fill, accent.darkened(0.56))
		var notch := Vector2(track.end.x - 13 if button_pressed else track.position.x + 13, 17)
		draw_colored_polygon(Etch.edges(Rect2(notch - Vector2(6, 6), Vector2(12, 12)), 3), accent)
		draw_string(font, Vector2(track.position.x + (14 if button_pressed else 37), 22),
			"开" if button_pressed else "关", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, LIGHT)


class Etch:
	static func edges(rect: Rect2, cut: float) -> PackedVector2Array:
		var p := rect.position
		var q := rect.end
		return PackedVector2Array([
			p + Vector2(cut, 0), Vector2(q.x - cut, p.y), Vector2(q.x, p.y + cut),
			q - Vector2(0, cut), q - Vector2(cut, 0), Vector2(p.x + cut, q.y),
			Vector2(p.x, q.y - cut), p + Vector2(0, cut),
		])

	static func bevel(canvas: CanvasItem, rect: Rect2, cut: float, fill: Color, edge: Color) -> void:
		var outline := edges(rect, cut)
		var colors := PackedColorArray()
		for p in outline:
			var t := (p.y - rect.position.y) / rect.size.y
			colors.append(fill.lightened(0.09).lerp(fill.darkened(0.27), t))
		canvas.draw_polygon(outline, colors)
		outline.append(outline[0])
		canvas.draw_polyline(outline, edge, 1.0, true)

	static func grain(canvas: CanvasItem, rect: Rect2, ink: Color) -> void:
		var noise := RandomNumberGenerator.new()
		noise.seed = 7245
		for index in 240:
			var x := noise.randf_range(0, rect.size.x - 26)
			var y := noise.randf_range(0, rect.size.y - 5)
			var point := rect.position + Vector2(x, y)
			var length := noise.randf_range(3.0, 24.0)
			var light := Color(ink, 0.04) if index % 3 != 0 else Color(0.0, 0.0, 0.0, 0.08)
			canvas.draw_line(point, point + Vector2(length, -1.0), light, 1.0, true)

	static func stitch(canvas: CanvasItem, y: float, left: float, right: float, ink: Color) -> void:
		canvas.draw_line(Vector2(left, y), Vector2(right, y), Color(ink, 0.36), 1.0, true)
		for x in [left, right]:
			var p := Vector2(x, y)
			canvas.draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 3, p + Vector2.RIGHT * 3,
				p + Vector2.DOWN * 3, p + Vector2.LEFT * 3]), Color(ink, 0.86))

	static func draw_sprite(canvas: CanvasItem, atlas: Texture2D, source: Rect2, frame: Rect2) -> void:
		var scale_factor := minf(frame.size.x / source.size.x, frame.size.y / source.size.y)
		var sprite_size := source.size * scale_factor
		var target := Rect2(frame.get_center() - sprite_size * 0.5, sprite_size)
		canvas.draw_texture_rect_region(atlas, target, source)
