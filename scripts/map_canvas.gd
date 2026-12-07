extends Control

const TILE_SIZE := Vector2(352, 156)
const STATION_OFFSET := Vector2(176, 138)
const DETAIL_SIZE := Vector2(282, 68)
const CHAPTER_MARKS := ["壹", "贰", "叁"]
const IVORY := Color("f8ecd3")
const GOLD := Color("e4c28a")
const MIST := Color("c1d9c9")

var game
var title_font: Font
var buttons: Dictionary = {}
var selected_id := ""
var details: Panel
var detail_title: Label
var detail_status: Label
var enter_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for entry: Dictionary in DB.registry.levels:
		build_tile(entry)
	build_details()


func _draw() -> void:
	var levels: Array = DB.registry.levels
	for index in range(1, levels.size()):
		var from := station(levels[index - 1])
		var to := station(levels[index])
		var bend := Vector2((to.x - from.x) * 0.42, 0)
		var route := PackedVector2Array()
		for step in 49:
			route.append(from.bezier_interpolate(from + bend, to - bend, to, step / 48.0))
		var open_route := DB.level_enterable(levels[index].id, Session.profile)
		draw_polyline(route, Color("123934b3"), 6.0, true)
		draw_polyline(route, Color("ebd39be8") if open_route else Color("b1cbbcbd"), 2.4, true)

	for entry: Dictionary in levels:
		# The shadow stays on the map as the tile rises above it.
		draw_set_transform(station(entry) + Vector2(0, -17), 0, Vector2(1, 0.12))
		for radius in [127.0, 110.0, 91.0, 69.0]:
			draw_circle(Vector2.ZERO, radius, Color(0.035, 0.15, 0.16, 0.075), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func station(entry: Dictionary) -> Vector2:
	return Vector2(entry.map_position[0], entry.map_position[1])


func build_tile(entry: Dictionary) -> void:
	var id: String = entry.id
	var tile := ChapterTile.new()
	tile.name = "Map_" + id
	tile.text = entry.title
	tile.position = station(entry) - STATION_OFFSET
	tile.size = TILE_SIZE
	tile.pressed.connect(show_selection.bind(entry))

	var piece := Control.new()
	piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piece.size = TILE_SIZE
	piece.pivot_offset = STATION_OFFSET
	tile.piece = piece
	tile.add_child(piece)

	var available := DB.level_enterable(id, Session.profile)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = DB.texture(entry.map_art)
	art.position = Vector2(0, 2)
	art.size = Vector2(TILE_SIZE.x, 119)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.modulate = Color.WHITE if available else Color("dbe4e3")
	piece.add_child(art)

	var plate: StyleBoxFlat = game.style(Color("17352fe8"), GOLD if available else Color("a5b9ab"))
	plate.set_corner_radius_all(18)
	plate.content_margin_left = 0
	plate.content_margin_right = 0
	plate.content_margin_top = 0
	plate.content_margin_bottom = 0
	var marker: Label = game.text(piece, CHAPTER_MARKS[int(entry.chapter_number) - 1],
		STATION_OFFSET - Vector2(17, 17), 19, IVORY)
	marker.size = Vector2(34, 34)
	marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marker.add_theme_font_override("font", title_font)
	marker.add_theme_stylebox_override("normal", plate)
	tile.marker = marker

	if not available:
		var tag: Label = game.text(piece, "筹备中" if not entry.enabled else "未解锁",
			STATION_OFFSET + Vector2(24, -12), 13, MIST)
		var tag_style: StyleBoxFlat = game.style(Color("14322fdc"), Color("8cae9a"))
		tag_style.content_margin_left = 8
		tag_style.content_margin_right = 8
		tag_style.content_margin_top = 3
		tag_style.content_margin_bottom = 3
		tag.add_theme_stylebox_override("normal", tag_style)

	buttons[id] = tile
	add_child(tile)


func build_details() -> void:
	details = game.box(self, Rect2(Vector2.ZERO, DETAIL_SIZE), Color("15332eef"))
	details.name = "ChapterDetails"
	details.mouse_filter = Control.MOUSE_FILTER_STOP
	details.z_index = 2
	var frame: StyleBoxFlat = details.get_theme_stylebox("panel")
	frame.border_color = Color("b99559")
	detail_title = game.text(details, "", Vector2(13, 6), 27, IVORY)
	detail_title.add_theme_font_override("font", title_font)
	detail_status = game.text(details, "", Vector2(14, 40), 13, MIST)
	enter_button = game.action_button(details, "进入关卡", Vector2(180, 18), Vector2(89, 32),
		func(): game.select_map(selected_id))
	enter_button.name = "EnterLevel"
	enter_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	enter_button.add_theme_font_size_override("font_size", 15)
	details.hide()


func show_selection(entry: Dictionary) -> void:
	var same_tile: bool = selected_id == entry.id
	close_selection()
	if same_tile:
		return

	selected_id = entry.id
	var tile: ChapterTile = buttons[selected_id]
	var available := DB.level_enterable(selected_id, Session.profile)
	details.position = station(entry) + Vector2(-DETAIL_SIZE.x / 2.0, 25)
	detail_title.text = entry.title
	detail_status.text = status_for(entry, available)
	enter_button.visible = available
	if available:
		game.preview_level(entry.id)
		tile.focus_next = tile.get_path_to(enter_button)
		tile.focus_neighbor_bottom = tile.focus_next
		enter_button.focus_previous = enter_button.get_path_to(tile)
		enter_button.focus_neighbor_top = enter_button.focus_previous
	details.show()


func status_for(entry: Dictionary, available: bool) -> String:
	if available:
		if entry.id in Session.profile.cleared_levels:
			return "已归藏 · 可重游"
		return ["从山径出发", "潜入海渊", "循云登顶"][int(entry.chapter_number) - 1]
	if not entry.enabled:
		return "内容筹备中"
	if not DB.level_unlocked(entry.id, Session.profile):
		return "通关上一关后解锁"
	return "内容筹备中"


func close_selection() -> void:
	if selected_id.is_empty():
		return
	var tile: ChapterTile = buttons[selected_id]
	var restore_focus := enter_button.has_focus()
	tile.focus_next = NodePath()
	tile.focus_neighbor_bottom = NodePath()
	selected_id = ""
	details.hide()
	if restore_focus:
		tile.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not selected_id.is_empty() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_selection()


class ChapterTile extends Button:
	var piece: Control
	var marker: Label
	var motion: Tween

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color",
			"font_disabled_color", "font_focus_color", "font_outline_color"]:
			add_theme_color_override(key, Color.TRANSPARENT)
		mouse_entered.connect(lift.bind(true))
		mouse_exited.connect(lift.bind(false))
		focus_entered.connect(set_marker_focus.bind(true))
		focus_exited.connect(set_marker_focus.bind(false))

	func set_marker_focus(focused: bool) -> void:
		var plate := marker.get_theme_stylebox("normal") as StyleBoxFlat
		plate.set_border_width(SIDE_BOTTOM, 2 if focused else 1)

	func lift(raised: bool) -> void:
		if motion != null and motion.is_valid():
			motion.kill()
		z_index = 1 if raised else 0
		motion = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_property(piece, "position:y", -26.0 if raised else 0.0, 0.19)
		motion.tween_property(piece, "scale", Vector2.ONE * (1.04 if raised else 1.0), 0.19)
