extends Control
var kind = "rule"
var age = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if kind=="fireflies":
		age += delta
		queue_redraw()

func _draw() -> void:
	if kind=="fireflies":
		for i in 18:
			var p = Vector2(660+fmod(i*73.0,550.0),260+fmod(i*83.0,340.0))
			p += Vector2(sin(age*0.6+i)*18,cos(age*0.8+i)*14)
			var a = 0.2+0.2*sin(age*1.5+i)
			draw_circle(p,6,Color(1,0.76,0.26,a*0.12))
			draw_circle(p,1.6,Color(1,0.86,0.43,a))
	elif kind=="wash":
		draw_colored_polygon(PackedVector2Array([Vector2(7,4),Vector2(size.x-12,0),Vector2(size.x,9),Vector2(size.x-5,size.y-7),Vector2(20,size.y),Vector2(0,size.y-11)]),Color(0.58,0.37,0.15,0.075))
	elif kind=="seal":
		draw_circle(size*0.5,size.x*0.46,Color(0.72,0.24,0.16,0.13))
		draw_arc(size*0.5,size.x*0.43,0,TAU,64,Color("ac5134"),1.5,true)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(0,2),Vector2(size.x*0.68,0),Vector2(size.x,2),Vector2(size.x*0.3,4)]),Color(0.52,0.33,0.16,0.34))
