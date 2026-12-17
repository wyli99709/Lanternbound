extends Control

const FrontArt = preload("res://scripts/front_art.gd")
const C_PAPER := Color("f9edcf")
const C_GOLD := Color("efc681")

var select_save: Button
var quit: Button

func build(game, title_font: Font) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var save_art := artwork("select_save", Vector2(2172, 724), Rect2(5, 52, 2162, 556))
	var quit_art := artwork("quit", Vector2(1882, 836), Rect2(71, 91, 1726, 642))
	var slot_caption := "选择存档" if Session.uses_slots() else "开始新旅程"
	select_save = action(game, slot_caption, Rect2(651, 38, 166, 52), save_art, title_font, 44, game.confirm_new)
	select_save.name = "SelectSave"
	quit = action(game, "退出", Rect2(826, 40, 112, 48), quit_art, title_font, 35, GameAudio.quit_game)
	quit.name = "Quit"
	draw_profile(game, title_font)

func artwork(file: String, source_size: Vector2, crop: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = DB.texture("art/menu_header/" + file + ".png")
	# Match the illustrated bounds after Godot's texture import scales the source.
	var ratio := atlas.atlas.get_size() / source_size
	atlas.region = Rect2(crop.position * ratio, crop.size * ratio)
	atlas.filter_clip = true
	return atlas

func action(game, caption: String, rect: Rect2, art: Texture2D, font: Font, left: float, callback: Callable) -> Button:
	var view: Button = game.button(self, caption, rect.position, rect.size, callback)
	view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.clip_text = true
	view.add_theme_font_override("font", font)
	view.add_theme_font_size_override("font_size", 21)
	view.add_theme_color_override("font_color", C_PAPER)
	view.add_theme_color_override("font_hover_color", Color("fff9e6"))
	view.add_theme_color_override("font_focus_color", Color("fff1c0"))
	view.add_theme_color_override("font_pressed_color", C_GOLD)
	view.add_theme_color_override("font_hover_pressed_color", C_GOLD)
	view.add_theme_color_override("font_disabled_color", Color("b5ac98"))
	view.add_theme_color_override("font_outline_color", Color("152923"))
	view.add_theme_constant_override("outline_size", 3)
	var tints := {
		"normal": Color.WHITE,
		"hover": Color(1.16, 1.15, 1.07),
		"pressed": Color(0.78, 0.78, 0.71),
		"disabled": Color(0.63, 0.66, 0.62),
	}
	const RIGHT := 11.0
	for state in tints:
		var style := StyleBoxTexture.new()
		style.texture = art
		style.modulate_color = tints[state]
		style.content_margin_left = left
		style.content_margin_right = RIGHT
		style.content_margin_top = 1
		style.content_margin_bottom = 0
		view.add_theme_stylebox_override(state, style)
	view.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var focus_line := ColorRect.new()
	focus_line.name = "FocusLine"
	focus_line.color = C_GOLD
	focus_line.mouse_filter = MOUSE_FILTER_IGNORE
	focus_line.position = Vector2((rect.size.x + left - RIGHT) * 0.5 - 12, rect.size.y * 0.5 + 14)
	focus_line.size = Vector2(24, 1)
	focus_line.hide()
	view.add_child(focus_line)
	view.focus_entered.connect(focus_line.show)
	view.focus_exited.connect(focus_line.hide)
	return view

func draw_profile(game, title_font: Font) -> void:
	var art := artwork("traveler_status", Vector2(2172, 724), Rect2(1, 192, 2166, 333))
	var status := FrontArt.image(self, art, Rect2(950, 40, 283, 48))
	status.name = "TravelerStatus"
	var traveler := profile_label(status, "TravelerName", Session.character_name(), Rect2(20, 0, 52, 48), 21, C_PAPER)
	traveler.add_theme_font_override("font", title_font)
	profile_label(status, "Level", "Lv.%d" % Session.profile.level, Rect2(75, 0, 64, 48), 18, C_GOLD)
	game.icon(status, "spirit_sand", Vector2(140, 11), 26)
	var sand := str(Session.profile.materials.spirit_sand)
	var sand_width := FrontArt.heading_font().get_string_size(sand, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	const SAND_WIDTH := 86.0
	var sand_size := clampi(floori(20.0 * SAND_WIDTH / maxf(1.0, sand_width)), 9, 20)
	profile_label(status, "SpiritSand", sand, Rect2(169, 0, SAND_WIDTH, 48), sand_size, C_PAPER)
	if Session.recovered_backup:
		var notice := FrontArt.label(self, "已从上一份有效存档恢复", Rect2(950, 92, 283, 20), 14, C_PAPER, true)
		notice.name = "RecoveredSave"
		FrontArt.shadow(notice)

func profile_label(parent: Node, role: String, value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := FrontArt.label(parent, value, rect, font_size, color)
	label.name = role
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	FrontArt.shadow(label, 1)
	return label
