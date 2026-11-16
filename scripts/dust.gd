extends Node2D
## 跑动落脚尘点：纯绘制，不依赖新贴图。

var age := 0.0
var life := 0.32
var water := false

func _ready() -> void:
	z_index = 1

func _process(delta: float) -> void:
	age += delta
	if age >= life:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t := clampf(age/life,0.0,1.0)
	var fade := 1.0-t
	if water:
		draw_set_transform(Vector2.ZERO,0.0,Vector2(1.0,0.34))
		draw_arc(Vector2.ZERO,3.0+18.0*t,0.0,TAU,16,Color(0.70,0.95,0.88,0.72*fade),1.5,true)
		return
	for i in 3:
		var drift := Vector2(-5.0-i*5.0,-2.0-i*1.0)*t
		var point := Vector2(0,-2)+drift
		draw_circle(point,2.6*fade+0.8,Color(0.86,0.83,0.72,0.30*fade))
	draw_line(Vector2(-10,-2),Vector2(-24-6*t,-2),Color(0.9,0.86,0.72,0.26*fade),1.5,true)
