extends Button

const Art = preload("res://scripts/front_art.gd")
const ROUTES := "art/travel_journal/camp_buttons/routes.png"
const MOUNTAIN_REEF := "art/travel_journal/camp_buttons/mountain_reef.png"
const COMMANDS := "art/travel_journal/camp_buttons/commands.png"
const CREAM := Color("fff0ce")
const GOLD := Color("f4c66c")
# Keep the illustrated ends in proportion. The middle of each plaque carries the label.
const PLAQUES := {
	"level_01": {
		"sheet": MOUNTAIN_REEF, "region": Rect2(25, 2, 2127, 346),
		"ends": Vector2(1000, 240), "caption_y": 0.56,
	},
	"level_02": {
		"sheet": MOUNTAIN_REEF, "region": Rect2(25, 374, 2117, 340),
		"ends": Vector2(942, 285), "caption_y": 0.55,
	},
	"level_03": {
		"sheet": ROUTES, "region": Rect2(23, 628, 1622, 299),
		"ends": Vector2(747, 214), "caption_y": 0.55,
	},
	"equipment": {
		"sheet": "art/travel_journal/camp_buttons/equipment_armor.png",
		"region": Rect2(15, 9, 2150, 669),
		"ends": Vector2(781, 240), "caption_y": 0.55,
	},
	"skills": {
		"sheet": COMMANDS, "region": Rect2(840, 77, 813, 368),
		"ends": Vector2(375, 140), "caption_y": 0.56,
	},
	"return_map": {
		"sheet": COMMANDS, "region": Rect2(25, 501, 1620, 390),
		"ends": Vector2(615, 225), "caption_y": 0.56,
	},
}

var art_id := ""
var action_title := ""
var verb := ""
var key_hint := ""
var artwork: Texture2D
var plaque: Dictionary
var hover := 0.0


func _ready() -> void:
	text = "%s %s" % [verb, action_title] if not verb.is_empty() else action_title
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	plaque = PLAQUES.get(art_id, {})
	if plaque.is_empty():
		return
	artwork = DB.texture(plaque.sheet)
	Art.empty_button_styles(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	var next := move_toward(hover, 1.0 if is_hovered() or has_focus() else 0.0, delta * 8.0)
	if next != hover:
		hover = next
		queue_redraw()


func _draw() -> void:
	if artwork == null:
		return
	var offset := Vector2(0, 2.0 if button_pressed else -1.8 * hover)
	var tint := Color.WHITE.lerp(Color(1.15, 1.10, 1.04), hover)
	_draw_plaque(offset, tint)
	var center_line := offset.y + size.y * float(plaque.caption_y)
	var highlight := CREAM.lerp(Color("ffdc99"), hover)
	if verb.is_empty():
		_draw_command(center_line, highlight)
	else:
		_draw_route(center_line, highlight)


func _draw_plaque(offset: Vector2, tint: Color) -> void:
	var source: Rect2 = plaque.region
	var ends: Vector2 = plaque.ends
	var scale := size.y / source.size.y
	var center := size.x - (ends.x + ends.y) * scale
	var source_widths := [ends.x, source.size.x - ends.x - ends.y, ends.y]
	var display_widths := [ends.x * scale, center, ends.y * scale]
	for i in 3:
		var sample := Rect2(source.position, Vector2(source_widths[i], source.size.y))
		var face := Rect2(offset, Vector2(display_widths[i], size.y))
		draw_texture_rect_region(artwork, face, sample, tint, false, false)
		source.position.x += sample.size.x
		offset.x += face.size.x


func _draw_route(center_line: float, highlight: Color) -> void:
	_letter(Art.heading_font(), verb, 18, Vector2(168, center_line), Color("e9cf99"))
	_letter(Art.brush_font(), action_title, 28, Vector2(224, center_line), highlight)
	var arrow := Vector2(size.x - 60.0 + 4.0 * hover, center_line)
	draw_polyline(PackedVector2Array([arrow + Vector2(-3, -4), arrow + Vector2(3, 0),
		arrow + Vector2(-3, 4)]), GOLD.lerp(CREAM, hover), 1.6, true)


func _draw_command(center_line: float, highlight: Color) -> void:
	var font := Art.heading_font()
	var font_size := 19
	var text_width := font.get_string_size(action_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var key_width := 0.0 if key_hint.is_empty() else 19.0
	var center_x := size.x * 0.61
	var start := Vector2(center_x - (text_width + key_width) * 0.5, center_line)
	_letter(font, action_title, font_size, start, highlight)
	if not key_hint.is_empty():
		_letter(font, key_hint, 13, start + Vector2(text_width + 8.0, 0), GOLD)


func _letter(font: Font, caption: String, font_size: int, center_line: Vector2, color: Color) -> void:
	center_line.y += (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, center_line + Vector2(0, 1.3), caption, HORIZONTAL_ALIGNMENT_LEFT,
		-1, font_size, Color("1b0f09d9"))
	draw_string(font, center_line, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
