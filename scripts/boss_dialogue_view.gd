extends Control

signal finished

const Art = preload("res://scripts/boss_dialogue_art.gd")
const FrontArt = preload("res://scripts/front_art.gd")
const PAPER_WHITE := Color("fff4d9")
const TYPE_SPEED := 41.0
const REPLY_RECTS := [Rect2(392, 579, 353, 43), Rect2(743, 579, 333, 43)]
enum ButtonRole { SKIP, NEXT, REPLY }

var level_id: String
var pages: Array[Dictionary] = []
var page_index := 0
var page_total := 0
var line_length := 0
var visible_letters := 0.0
var revealing := false
var ending := false
var transition: Tween
var stage: Control
var art: Art
var brush: Texture2D
var handwriting: SystemFont
var speaker: Label
var body: Label
var hint: Label
var skip_button: Button
var next_button: Button
var reply_buttons: Array[Button] = []


func _ready() -> void:
	name = "BossDialogue"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage = Control.new()
	stage.size = Art.SIZE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	add_child(stage)
	resized.connect(_layout_stage)
	_layout_stage()
	art = Art.new()
	art.level_id = level_id
	stage.add_child(art)
	brush = DB.texture(Art.BRUSH_PATH)
	handwriting = SystemFont.new()
	handwriting.font_names = PackedStringArray(["STKaiti", "华文楷体", "Kaiti SC", "KaiTi", "Noto Sans CJK SC", "Microsoft YaHei"])
	_build_labels()
	_build_buttons()

	page_total = pages.size()
	for page in pages:
		if not page.get("replies", []).is_empty():
			# The choice adds the hero's reply and the boss's answer.
			page_total += 2
	_show_line()
	modulate.a = 0.0
	transition = create_tween()
	transition.tween_property(self, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE)


func _layout_stage() -> void:
	var fit := minf(size.x / Art.SIZE.x, size.y / Art.SIZE.y)
	stage.scale = Vector2.ONE * fit
	stage.position = (size - Art.SIZE * fit) * 0.5


func _build_labels() -> void:
	var ink: Color = art.palette.ink
	var chapter := FrontArt.label(stage, DB.level_entry(level_id).title, Rect2(175, 573, 216, 25), 22, ink, true, true)
	chapter.add_theme_color_override("font_outline_color", Color(art.palette.badge, 0.65))
	chapter.add_theme_constant_override("outline_size", 2)
	var underline := AtlasTexture.new()
	underline.atlas = brush
	underline.region = Art.BRUSH_CROP
	underline.filter_clip = true
	FrontArt.image(stage, underline, Rect2(399, 485, 106, 5)).modulate = Color(art.palette.brush, 0.59)
	speaker = FrontArt.label(stage, "", Rect2(402, 444, 490, 46), 35, ink, false, true)
	body = FrontArt.label(stage, "", Rect2(402, 491, 683, 86), 27, ink)
	body.add_theme_font_override("font", handwriting)
	body.add_theme_constant_override("line_spacing", -2)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	hint = FrontArt.label(stage, "", Rect2(403, 582, 390, 32), 17, ink)
	hint.add_theme_font_override("font", handwriting)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _build_buttons() -> void:
	skip_button = _button("Skip", "跳过  Esc", Rect2(945, 442, 123, 34), 18, _finish, ButtonRole.SKIP)
	next_button = _button("Next", "", Rect2(873, 579, 184, 43), 23, _advance, ButtonRole.NEXT)
	for index in REPLY_RECTS.size():
		var reply := _button("Reply%d" % (index + 1), "", REPLY_RECTS[index], 19, _choose.bind(index), ButtonRole.REPLY)
		reply.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var chip := Panel.new()
		chip.position = Vector2(13, 7)
		chip.size = Vector2(24, 29)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _brush_style(art.palette.stamp, 0.0))
		reply.add_child(chip)
		FrontArt.label(chip, str(index + 1), Rect2(Vector2.ZERO, chip.size), 18, PAPER_WHITE, true)
		reply_buttons.append(reply)


func _button(id: String, caption: String, rect: Rect2, text_size: int, callback: Callable, role: ButtonRole) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.position = rect.position
	button.size = rect.size
	button.clip_text = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", handwriting)
	button.add_theme_font_size_override("font_size", text_size)
	var ink: Color = art.palette.ink
	var fill: Color = art.palette.wash
	var margin := 16.0
	var text_color := ink
	match role:
		ButtonRole.SKIP:
			fill = art.palette.badge
		ButtonRole.NEXT:
			fill = art.palette.brush
			text_color = PAPER_WHITE
		ButtonRole.REPLY:
			margin = 44.0
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, text_color)
	button.add_theme_stylebox_override("normal", _brush_style(fill, margin))
	button.add_theme_stylebox_override("hover", _brush_style(fill.lerp(art.palette.halo, 0.23), margin))
	button.add_theme_stylebox_override("pressed", _brush_style(fill.darkened(0.12), margin))
	button.add_theme_stylebox_override("focus", _brush_style(Color(art.palette.halo, 0.33), margin))
	button.pressed.connect(callback)
	stage.add_child(button)
	return button


func _brush_style(pigment: Color, left_margin: float) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = brush
	style.region_rect = Art.BRUSH_CROP
	style.modulate_color = pigment
	style.content_margin_left = left_margin
	style.content_margin_right = 15.0 if left_margin > 0.0 else 0.0
	return style


func _show_line() -> void:
	var page := pages[page_index]
	var is_hero: bool = page.speaker in ["{hero}", "阿烁"]
	speaker.text = Session.character_name() if is_hero else str(page.speaker)
	speaker.add_theme_color_override("font_color", Color("754633") if is_hero else art.palette.ink)
	body.text = str(page.text).replace("{hero}", Session.character_name())
	body.visible_characters = 0
	line_length = body.get_total_character_count()
	visible_letters = 0.0
	revealing = true
	art.show_speaker(is_hero, page_index + 1, page_total)
	for button in reply_buttons:
		button.hide()
	hint.text = "空格、回车或点击推进"
	next_button.text = "显示全文"
	next_button.show()
	next_button.grab_focus()


func _process(delta: float) -> void:
	if not revealing or ending:
		return
	visible_letters += delta * TYPE_SPEED
	if visible_letters >= line_length:
		_reveal_line()
	else:
		body.visible_characters = int(visible_letters)


func _reveal_line() -> void:
	revealing = false
	body.visible_characters = -1
	var replies: Array = pages[page_index].get("replies", [])
	if replies.is_empty():
		next_button.text = "开始战斗  ›" if page_index == pages.size() - 1 else "下一句  ›"
		return
	hint.hide()
	var preserve_skip_focus := skip_button.has_focus()
	next_button.hide()
	for index in mini(replies.size(), reply_buttons.size()):
		var button := reply_buttons[index]
		button.text = str(replies[index].text)
		button.show()
	if not preserve_skip_focus:
		reply_buttons[0].grab_focus()


func _advance() -> void:
	if ending or not next_button.visible:
		return
	if revealing:
		_reveal_line()
	elif page_index == pages.size() - 1:
		_finish()
	else:
		page_index += 1
		_show_line()


func _choose(index: int) -> void:
	if ending or not reply_buttons[index].visible:
		return
	var page := pages[page_index]
	var reply: Dictionary = page.replies[index]
	pages.insert(page_index + 1, {"speaker": "{hero}", "text": reply.text})
	pages.insert(page_index + 2, {"speaker": page.speaker, "text": reply.answer})
	page_index += 1
	hint.show()
	_show_line()


func _finish() -> void:
	if ending:
		return
	ending = true
	transition.kill()
	transition = create_tween()
	transition.tween_property(self, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE)
	transition.finished.connect(func(): finished.emit())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		accept_event()
		if next_button.visible and not ending:
			next_button.pressed.emit()


func handle_input(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return false
	if ending:
		return true
	if event.is_action("ui_focus_next") or event.is_action("ui_focus_prev"):
		return false
	if not event.is_pressed() or event.is_echo():
		return true
	if event.is_action_pressed("ui_cancel"):
		skip_button.pressed.emit()
	elif event.is_action_pressed("ui_accept"):
		var selected := get_viewport().gui_get_focus_owner() as Button
		if selected != null and stage.is_ancestor_of(selected):
			selected.pressed.emit()
		elif next_button.visible:
			next_button.pressed.emit()
	elif reply_buttons[0].visible:
		_reply_input(event)
	return true


func _reply_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
		if key in [KEY_1, KEY_KP_1]:
			reply_buttons[0].pressed.emit()
		elif key in [KEY_2, KEY_KP_2] and reply_buttons[1].visible:
			reply_buttons[1].pressed.emit()
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		reply_buttons[0].grab_focus()
	elif reply_buttons[1].visible and (event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down")):
		reply_buttons[1].grab_focus()
