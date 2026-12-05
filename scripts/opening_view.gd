extends Control
## This is a manual comic. elapsed is decorative only and never changes page_index.
const Art = preload("res://scripts/front_art.gd")
signal watched
signal departed
var game
var can_skip := true
var elapsed := 0.0
var page_index := 0
var completed := false
var departure_enabled := false
var data: Dictionary
var painting: TextureRect
var veil: Control
var heading: Label
var body: Label
var page_number: Label
var skip_button: Button
var previous_button: Button
var next_button: Button
var begin_button: Button
var ending_layer: Control

func _ready() -> void:
	name = "OpeningView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	data = DB.read_json("opening")
	painting = Art.image(self,DB.texture(data.pages[0].art),Rect2(0,0,1280,720))
	veil = Control.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.draw.connect(draw_foreground)
	add_child(veil)
	var header := Art.label(self,"序章 · 归途微光",Rect2(38,22,320,31),19,Color("f3dfb8"))
	Art.shadow(header,1)
	heading = Art.label(self,"",Rect2(64,548,1110,42),30,Color("f5d598"))
	body = Art.label(self,"",Rect2(64,594,1152,65),23,Color("f4e9d0"))
	body.add_theme_constant_override("line_spacing",5)
	Art.shadow(heading)
	Art.shadow(body,1)
	skip_button = Art.button(self,"跳过序章 · Esc",Rect2(1061,22,183,37),request_skip)
	skip_button.name = "SkipOpening"
	skip_button.font_size = 18
	skip_button.visible = can_skip
	previous_button = Art.button(self,"← 上一页",Rect2(48,673,152,35),previous_page)
	previous_button.name = "PreviousPage"
	previous_button.font_size = 18
	next_button = Art.button(self,"下一页 →",Rect2(1080,673,152,35),next_page)
	next_button.name = "NextPage"
	next_button.font_size = 18
	page_number = Art.label(self,"",Rect2(484,676,312,30),16,Color("d3c39f"),true)
	ending_layer = Control.new()
	ending_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ending_layer)
	var cover := Art.image(ending_layer,Art.texture("cover"),Rect2(0,0,1280,720))
	cover.material = Art.shade_material(0.18,0.43)
	var title := Art.label(ending_layer,data.title,Rect2(320,194,640,143),112,Color("f6da9f"),true,true)
	Art.shadow(title,3)
	var motto := Art.label(ending_layer,data.motto,Rect2(260,342,760,53),25,Color("f1e2c2"),true)
	Art.shadow(motto)
	begin_button = preload("res://scripts/front_button.gd").new()
	begin_button.name = "Depart"
	begin_button.text = "灯已在手，前路可行"
	begin_button.art_id = "departure"
	begin_button.position = Vector2(333,512)
	begin_button.size = Vector2(614,189)
	begin_button.pressed.connect(request_departure)
	ending_layer.add_child(begin_button)
	Art.button(ending_layer,"← 返回序章",Rect2(37,25,166,37),previous_page)
	refresh()
	next_button.grab_focus()

func _process(delta: float) -> void:
	if get_window().has_focus() or DisplayServer.get_name() == "headless":
		advance(delta)

func advance(delta: float) -> void:
	elapsed += maxf(0.0,delta)
	veil.queue_redraw()

func refresh() -> void:
	completed = page_index >= data.pages.size()
	ending_layer.visible = completed
	previous_button.visible = not completed
	next_button.visible = not completed
	page_number.visible = not completed
	heading.visible = not completed
	body.visible = not completed
	skip_button.visible = can_skip and not completed
	if completed:
		begin_button.disabled = not departure_enabled
		return
	var page: Dictionary = data.pages[page_index]
	painting.texture = DB.texture(page.art)
	heading.text = ["壹","贰","叁","肆"][page_index] + " · " + str(page.title)
	body.text = str(page.body).replace("{hero}",Session.character_name())
	body.visible_characters = -1
	previous_button.disabled = page_index == 0
	next_button.text = "尾声 →" if page_index == data.pages.size()-1 else "下一页 →"
	page_number.text = "%d / %d    ·    手动翻页" % [page_index+1,data.pages.size()]

func next_page() -> void:
	if completed:
		return
	page_index += 1
	refresh()
	if completed:
		watched.emit()
	else:
		next_button.grab_focus()

func previous_page() -> void:
	if page_index <= 0:
		return
	page_index -= 1
	departure_enabled = false
	refresh()
	next_button.grab_focus()

func authorize_departure() -> void:
	departure_enabled = true
	begin_button.disabled = false
	if completed:
		begin_button.grab_focus()

func request_skip() -> void:
	if can_skip:
		departed.emit()

func request_departure() -> void:
	if completed and departure_enabled:
		departed.emit()

func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.is_echo():
		return false
	var key := event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		request_skip()
	elif key == KEY_LEFT:
		previous_page()
	elif key == KEY_RIGHT:
		if not completed: next_page()
	elif key in [KEY_ENTER,KEY_SPACE]:
		# Let a focused button retain its normal keyboard activation, including Skip/Back.
		if get_viewport().gui_get_focus_owner() is BaseButton:
			return false
		if completed: request_departure()
		else: next_page()
	else:
		return false
	return true

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("08171d"))

func draw_foreground() -> void:
	var points := PackedVector2Array([Vector2(0,483),Vector2(1280,483),Vector2(1280,720),Vector2(0,720)])
	veil.draw_polygon(points,PackedColorArray([Color(0.015,0.035,0.04,0.0),Color(0.015,0.035,0.04,0.0),Color(0.015,0.035,0.04,0.98),Color(0.015,0.035,0.04,0.98)]))
	veil.draw_rect(Rect2(0,0,1280,11),Color("112126"))
	veil.draw_rect(Rect2(0,709,1280,11),Color("112126"))
