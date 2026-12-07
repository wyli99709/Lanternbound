extends Button
## A complete painted scene per button. Keep the original three atlas cuts intact.
var menu_id = "equipment"
var subtitle = ""
var atlas: AtlasTexture
var artwork: Dictionary
var art_rect: Rect2
var face_rect: Rect2
var title_baseline: Vector2
var subtitle_baseline: Vector2
var title_size = 19
var subtitle_size = 12
var hover_amount = 0.0
var debug_geometry = false
static var menu_data: Dictionary = {}

static func artwork_data() -> Dictionary:
	if menu_data.is_empty():
		menu_data = DB.read_json("menu_ui")
	return menu_data

func rectangle(values: Array) -> Rect2:
	return Rect2(values[0],values[1],values[2],values[3])

func _ready() -> void:
	var data := artwork_data()
	artwork = data.buttons[menu_id]
	var layout: Dictionary = data.layout
	atlas = AtlasTexture.new()
	atlas.atlas = DB.texture(artwork.path)
	atlas.region = rectangle(artwork.region)
	atlas.filter_clip = true
	var height = float(layout.art_height)
	var sx = size.x/atlas.region.size.x
	var sy = height/atlas.region.size.y
	art_rect = Rect2(0,float(layout.face_baseline)-float(artwork.face_y)*sy,size.x,height)
	var face = rectangle(artwork.face_bounds)
	face_rect = Rect2(art_rect.position+face.position*Vector2(sx,sy),face.size*Vector2(sx,sy))
	var center_x = float(artwork.text_x)*sx
	title_baseline = Vector2(center_x,layout.title_y)
	subtitle_baseline = Vector2(center_x,layout.subtitle_y)
	title_size = int(layout.title_size)
	subtitle_size = int(layout.subtitle_size)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)
	add_theme_color_override("font_outline_color",Color.TRANSPARENT)

func _process(delta: float) -> void:
	var next := move_toward(hover_amount, 1.0 if is_hovered() or has_focus() else 0.0, delta * 7.0)
	if next != hover_amount:
		hover_amount = next
		queue_redraw()

func lettering(value: String, baseline: Vector2, font: Font, font_size: int, color: Color) -> void:
	var width = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var at = baseline-Vector2(width/2,0)
	draw_string(font,at+Vector2(1,1.5),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("130d08"))
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw() -> void:
	if atlas == null:
		return
	var offset = Vector2(0,3.0 if button_pressed else -3.0*hover_amount)
	var tint = Color.WHITE.lerp(Color(1.18,1.12,1.03),hover_amount)
	if disabled:
		tint = Color("a6b8b0")
	draw_texture_rect(atlas,Rect2(art_rect.position+offset,art_rect.size),false,tint)
	lettering(text,title_baseline+offset,get_theme_font("font"),title_size,Color("fff0ce").lerp(Color("ffdc8c"),hover_amount))
	lettering(subtitle,subtitle_baseline+offset,get_theme_default_font(),subtitle_size,Color("e0cf9e"))
	if has_focus():
		draw_line(Vector2(title_baseline.x-32,108)+offset,Vector2(title_baseline.x+32,108)+offset,Color("f4c66c"),1.5,true)
	if debug_geometry:
		draw_rect(face_rect,Color("ff5767"),false,1)
		draw_rect(art_rect,Color("5de6d2"),false,1)
		draw_line(Vector2(88,title_baseline.y),Vector2(172,title_baseline.y),Color("a7d9ff"),1)
		draw_line(Vector2(88,subtitle_baseline.y),Vector2(172,subtitle_baseline.y),Color("ffe56b"),1)
