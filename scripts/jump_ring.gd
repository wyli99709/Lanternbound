extends Node2D
var age = 0.0

func _process(delta: float) -> void:
	age += delta
	if age>=0.28:
		visible = false
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t = clampf(age/0.28,0,1)
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.25))
	draw_arc(Vector2.ZERO,18+38*t,0,TAU,32,Color(0.98,0.8,0.4,0.8*(1-t)),maxf(1,3*(1-t)),true)
	draw_set_transform(Vector2.ZERO)
