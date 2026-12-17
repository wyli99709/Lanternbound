extends Control

signal closed

const Art = preload("res://scripts/front_art.gd")
const GOLD := Color("f0d1a0")
const PAPER := Color("f4ead8")
const INK := Color("0a1721")

var return_label := "查看结算"
var page_index := 0
var pages: Array
var painting: TextureRect
var heading: Label
var narration: Label
var page_number: Label
var previous_button: Button
var next_button: Button
var skip_button: Button
var transition: Tween

func _ready() -> void:
	name = "EndingComic"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var story := DB.read_json("ending_comic")
	pages = story.pages
	painting = Art.image(self, null, Rect2(0, 0, 1280, 720))
	painting.name = "ComicPainting"
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var shade := Control.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.draw.connect(func(): draw_chrome(shade))
	add_child(shade)

	var header := Art.label(self, "终章 · " + str(story.title), Rect2(50, 23, 338, 37), 23, GOLD, false, true)
	Art.shadow(header, 1)
	heading = Art.label(self, "", Rect2(58, 519, 1164, 54), 39, GOLD, false, true)
	heading.name = "ComicHeading"
	Art.shadow(heading)
	narration = Art.label(self, "", Rect2(60, 575, 1160, 89), 23, PAPER)
	narration.name = "ComicNarration"
	narration.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	narration.add_theme_constant_override("line_spacing", 3)
	Art.shadow(narration, 1)
	page_number = Art.label(self, "", Rect2(540, 674, 200, 32), 17, Color("c7b899"), true)
	page_number.name = "ComicPageNumber"

	previous_button = Art.button(self, "← 上一页", Rect2(50, 670, 166, 38), previous_page)
	previous_button.name = "ComicPrevious"
	next_button = Art.button(self, "下一页 →", Rect2(1026, 670, 206, 38), next_page)
	next_button.name = "ComicNext"
	skip_button = Art.button(self, "跳过终章 · Esc", Rect2(1044, 21, 188, 39), close)
	skip_button.name = "SkipEndingComic"
	refresh()
	next_button.grab_focus()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), INK)

func draw_chrome(canvas: Control) -> void:
	var clear := Color(INK, 0.0)
	canvas.draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 117), Vector2(0, 117)]),
		PackedColorArray([Color(INK, 0.92), Color(INK, 0.92), clear, clear]))
	canvas.draw_polygon(
		PackedVector2Array([Vector2(0, 441), Vector2(1280, 441), Vector2(1280, 629), Vector2(0, 629)]),
		PackedColorArray([clear, clear, Color(INK, 0.97), Color(INK, 0.97)]))
	canvas.draw_rect(Rect2(0, 629, 1280, 91), Color(INK, 0.97))
	canvas.draw_rect(Rect2(50, 666, 1180, 1), Color(GOLD, 0.25))
	canvas.draw_rect(Rect2(50, 63, 33, 1), Color(GOLD, 0.60))

func refresh() -> void:
	var page: Dictionary = pages[page_index]
	var last_page := page_index == pages.size() - 1
	var artwork := ResourceLoader.load(page.art) as Texture2D
	painting.texture = artwork
	if artwork != null:
		# Keep both panels of wide spreads and give their captions a clear margin below.
		var fitted_height := 1280.0 * artwork.get_height() / artwork.get_width()
		painting.position.y = minf(0.0, 70.0 - (720.0 - fitted_height) * 0.5)
	heading.text = page.title
	narration.text = str(page.body).replace("{hero}", Session.character_name())
	page_number.text = "%d / %d" % [page_index + 1, pages.size()]
	previous_button.disabled = page_index == 0
	next_button.text = return_label if last_page else "下一页 →"
	skip_button.visible = not last_page
	if transition != null:
		transition.kill()
	painting.modulate.a = 0.68
	transition = create_tween()
	transition.tween_property(painting, "modulate:a", 1.0, 0.23).set_trans(Tween.TRANS_SINE)

func previous_page() -> void:
	if page_index > 0:
		page_index -= 1
		refresh()
		if previous_button.disabled:
			next_button.grab_focus()

func next_page() -> void:
	if page_index == pages.size() - 1:
		close()
		return
	page_index += 1
	refresh()
	next_button.grab_focus()

func close() -> void:
	closed.emit()

func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.is_echo():
		return false
	var key := event.keycode if event.keycode != 0 else event.physical_keycode
	match key:
		KEY_ESCAPE:
			close()
		KEY_LEFT:
			previous_page()
		KEY_RIGHT:
			if page_index < pages.size() - 1:
				next_page()
		KEY_ENTER, KEY_SPACE:
			if get_viewport().gui_get_focus_owner() is BaseButton:
				return false
			next_page()
		_:
			return false
	return true
