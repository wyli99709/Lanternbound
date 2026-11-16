extends Button
## Painted wooden menu plaques; the engine draws editable, readable type.
var art_index = 0
var subtitle = ""
var atlas: AtlasTexture
var config: Dictionary
var hover_amount = 0.0

func _ready() -> void:
	var data = DB.read_json("menu_ui")
	config = data.buttons[art_index]
	var r = config.region
	atlas = AtlasTexture.new()
	atlas.atlas = DB.texture(data.texture)
	atlas.region = Rect2(r[0],r[1],r[2],r[3])
	atlas.filter_clip = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)
	add_theme_color_override("font_outline_color",Color.TRANSPARENT)

func _process(delta: float) -> void:
	hover_amount = move_toward(hover_amount,1.0 if is_hovered() or has_focus() else 0.0,delta*7)
	queue_redraw()

func _draw() -> void:
	if atlas==null: return
	var r = config.region
	var height = 145.0
	var dy = 3.0 if button_pressed else -3.0*hover_amount
	var rect = Rect2(Vector2(0,76-(config.face_y-r[1])*height/r[3]+dy),Vector2(size.x,height))
	var tint = Color.WHITE.lerp(Color(1.18,1.12,1.03),hover_amount)
	if disabled: tint = Color(0.65,0.72,0.69)
	draw_texture_rect(atlas,rect,false,tint)
	var font = get_theme_font("font")
	var center_x = float(config.text_x)/float(r[2])*size.x
	var color = Color("fff0ce").lerp(Color("ffdc8c"),hover_amount)
	var font_size = 19
	var text_width = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var location = Vector2(center_x-text_width*0.5,80+dy)
	draw_string(font,location+Vector2(1,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(0.05,0.08,0.06,0.9))
	draw_string(font,location,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
	var subtitle_font := get_theme_default_font()
	var small_width = subtitle_font.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	draw_string(subtitle_font,Vector2(center_x-small_width*0.5,101+dy),subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("c8c8a1"))
	if has_focus():
		for x in [-1,1]: draw_circle(Vector2(center_x+x*(text_width*0.5+10),72+dy),2.1,Color("f4c66c"))
