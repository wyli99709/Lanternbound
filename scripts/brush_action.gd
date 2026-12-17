extends "res://scripts/result_text_action.gd"

const Front = preload("res://scripts/front_art.gd")
var primary := false
var lettering: Label
var sweep: TextureRect

static func paint(parent: Node, rect: Rect2, color: Color) -> TextureRect:
	var brush := Front.region(DB.texture("art/relight/stroke.png"), [0, 130, 2172, 460])
	var view := Front.image(parent, brush, rect)
	var pigment := ShaderMaterial.new()
	pigment.shader = preload("res://scripts/brush_ink.gdshader")
	pigment.set_shader_parameter("ink", color)
	view.material = pigment
	return view

func setup(parent: Node, caption: String, rect: Rect2, callback: Callable, id: String, accent := false, locked := false) -> Button:
	name = id
	text = caption
	screen_rect = rect
	primary = accent
	disabled = locked
	pressed.connect(callback)
	parent.add_child(self)
	return self

func _ready() -> void:
	super()
	clip_text = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if disabled:
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		focus_mode = Control.FOCUS_NONE
	var tone := Color("a42e19") if primary else Color("252329")
	if disabled:
		tone = Color("494340")
	sweep = paint(self, Rect2(-size.x*0.08, -size.y*0.18, size.x*1.16, size.y*1.36), tone)
	sweep.flip_h = not primary
	sweep.pivot_offset = sweep.size/2
	sweep.rotation = -0.034 if primary else 0.016
	var font_size := mini(roundi(size.y*0.56), int(size.x*0.76/text.length()))
	lettering = Front.label(self, text, Rect2(Vector2.ZERO, size), font_size, Color("ffdf8f") if primary else Color("fff1ce"), true, true)
	lettering.pivot_offset = size/2
	lettering.rotation = -0.035 if primary else -0.018
	lettering.add_theme_color_override("font_shadow_color",Color("200e0bd4"))
	lettering.add_theme_constant_override("shadow_offset_y", 2)
	lettering.add_theme_constant_override("shadow_offset_x", 0)
	if disabled:
		modulate.a = 0.61

func _process(delta: float) -> void:
	if disabled:
		return
	super(delta)
	var zoom: float = 0.95 if button_pressed else 1.0 + hover_amount*0.055
	sweep.scale = Vector2.ONE * zoom
	lettering.scale = sweep.scale
	lettering.position.y = 2.0 if button_pressed else -2.0*hover_amount

func _draw() -> void:
	if hover_amount > 0.001:
		var width: float = size.x*0.86*hover_amount
		draw_texture_rect_region(DB.texture("art/boss_dialogue/button_brush.png"),
			Rect2((size.x-width)*0.5, size.y*0.88, width, size.y*0.13),
			Rect2(63,200,2034,335), Color(1.0,0.72,0.29,hover_amount))
