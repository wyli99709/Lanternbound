extends Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(104,112)

func _draw() -> void:
	var center = Vector2(52,52)
	draw_circle(center,51,Color("101b19"))
	draw_arc(center,49,0,TAU,64,Color("b59a57"),3,true)
	draw_circle(center,46,Color("294b43"))
	var vertices = PackedVector2Array()
	var uv = PackedVector2Array()
	for i in 48:
		var unit = Vector2.from_angle(i*TAU/48)
		vertices.append(center+unit*44)
		uv.append((Vector2(293,234)+unit*98)/512.0)
	draw_polygon(vertices,PackedColorArray([Color.WHITE]),uv,DB.pose("hero","idle"))
	draw_circle(Vector2(21,94),19,Color("111b18"))
	draw_arc(Vector2(21,94),18,0,TAU,32,Color("b59a57"),2,true)
