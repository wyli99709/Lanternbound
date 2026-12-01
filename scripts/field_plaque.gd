extends Button
## Scale the illustrated plaques from the title screen to field actions.

var art_index := 0
var subtitle := ""
var title_size := 22
var atlas: AtlasTexture
var layout: Dictionary


func _ready() -> void:
	var menu: Dictionary = DB.read_json("field_plaques")
	layout = menu.buttons[art_index]
	var region: Array = layout.region
	atlas = AtlasTexture.new()
	atlas.atlas = DB.texture(menu.texture)
	atlas.region = Rect2(region[0], region[1], region[2], region[3])
	atlas.filter_clip = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	add_theme_color_override("font_outline_color", Color.TRANSPARENT)
	for changed in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		changed.connect(queue_redraw)


func _draw() -> void:
	if atlas == null:
		return
	var scale_factor := size.x / atlas.region.size.x
	var art_height := atlas.region.size.y * scale_factor
	var face_y := size.y * 0.48
	var lift := 2.0 if button_pressed else -2.0 if is_hovered() else 0.0
	var art_top := face_y - (float(layout.face_y) - atlas.region.position.y) * scale_factor
	var tint := Color(1.15, 1.10, 1.02) if is_hovered() else Color.WHITE
	draw_texture_rect(atlas, Rect2(0, art_top + lift, size.x, art_height), false, tint)

	var font := get_theme_font("font")
	var center := float(layout.text_x) * scale_factor
	var baseline := face_y + lift + title_size * 0.13
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var at := Vector2(center - text_width * 0.5, baseline)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 3, Color("101610"))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Color("fff0cd"))
	if not subtitle.is_empty():
		var small_size := maxi(12, title_size - 7)
		var width := font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size).x
		var caption := Vector2(center - width * 0.5, baseline + small_size + 3)
		draw_string_outline(font, caption, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size, 3, Color("101610"))
		draw_string(font, caption, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size, Color("e5cd9b"))
	if has_focus():
		for direction in [-1, 1]:
			var pin := Vector2(center + direction * (text_width * 0.5 + 9), baseline - title_size * 0.32)
			draw_colored_polygon(PackedVector2Array([pin + Vector2.UP * 3, pin + Vector2.RIGHT * 3,
				pin + Vector2.DOWN * 3, pin + Vector2.LEFT * 3]), Color("ffdf90"))
