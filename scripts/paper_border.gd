extends Control
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var brown = Color("a0713d")
	var light = Color("f8deb0")
	var r = Rect2(Vector2(5,5),size-Vector2(10,10))
	draw_style_box(_frame(brown,1),r)
	draw_style_box(_frame(light,1),Rect2(Vector2(8,8),size-Vector2(16,16)))
	for corner in [Vector2(13,13),Vector2(size.x-13,13),Vector2(13,size.y-13),size-Vector2(13,13)]:
		var sign_x = 1.0 if corner.x<size.x*0.5 else -1.0
		var sign_y = 1.0 if corner.y<size.y*0.5 else -1.0
		draw_line(corner,corner+Vector2(13*sign_x,0),brown,2,true)
		draw_line(corner,corner+Vector2(0,13*sign_y),brown,2,true)
		draw_arc(corner+Vector2(5*sign_x,5*sign_y),4,0,TAU,16,brown,1,true)

func _frame(color: Color, width: int) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color.TRANSPARENT
	s.border_color = color
	s.set_border_width_all(width)
	s.set_corner_radius_all(9)
	return s
