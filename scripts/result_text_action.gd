extends Button
## The words are authored in the result artwork; this is their real hit target.
var screen_rect: Rect2
var hover_amount = 0.0

func _ready() -> void:
	position = screen_rect.position
	size = screen_rect.size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)
	add_theme_constant_override("outline_size",0)

func _process(delta: float) -> void:
	hover_amount = move_toward(hover_amount,1.0 if is_hovered() or has_focus() else 0.0,delta*9)
	queue_redraw()

func _draw() -> void:
	if hover_amount > 0.001:
		# Keep the painted parchment untouched; only underline the text action.
		var alpha = hover_amount * (0.6 if button_pressed else 1.0)
		draw_line(Vector2(25,size.y-1),Vector2(size.x-25,size.y-1),Color(0.20,0.10,0.02,alpha),4,true)
		draw_line(Vector2(25,size.y-3),Vector2(size.x-25,size.y-3),Color(1,0.86,0.32,alpha),2,true)
