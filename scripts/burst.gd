extends Node2D

var age = 0.0

func _process(delta: float) -> void:
	age += delta
	if age>=0.36:
		visible = false
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var fraction = clampf(age/0.36,0,1)
	var color = Color(1,0.75,0.28,1-fraction)
	draw_arc(Vector2.ZERO,18+70*fraction,0,TAU,36,color,maxf(0.8,4*(1-fraction)),true)
	for i in 8:
		var direction = Vector2.from_angle(i*TAU/8)
		draw_line(direction*(10+45*fraction),direction*(24+65*fraction),color,3,true)
