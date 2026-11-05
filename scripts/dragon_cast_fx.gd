extends Node2D
const Fx = preload("res://scripts/dragon_vfx.gd")
var subject
var charge: Sprite2D
var ground: Sprite2D
var progress = 0.0

func _ready() -> void:
	z_index = 3
	charge = Fx.surface(self,Vector2.ZERO,Vector2(86,86),5)
	ground = Fx.surface(self,Vector2(0,-4),Vector2(180,45),4)
	charge.hide()
	ground.hide()

func refresh() -> void:
	if subject.dead: hide(); return
	var windup: bool = subject.state=="windup"
	progress = clampf(1.0-subject.timer/maxf(subject.windup_duration,0.001),0,1)
	charge.visible = windup and subject.move_name in ["pearl","jet"]
	ground.visible = (windup and subject.move_name in ["columns","wave","dive"]) or subject.state=="dive"
	if charge.visible:
		charge.position = subject.mouth_offset()
		charge.material.set_shader_parameter("age",subject.clock)
		charge.material.set_shader_parameter("progress",progress)
		charge.material.set_shader_parameter("opacity",smoothstep(0,0.2,progress))
	if ground.visible:
		ground.material.set_shader_parameter("age",subject.clock)
		ground.material.set_shader_parameter("progress",progress)
		ground.material.set_shader_parameter("opacity",0.25+progress*0.55)
	queue_redraw()

func _draw() -> void:
	if subject.dead: return
	var t: float = subject.clock
	if charge.visible:
		var mouth: Vector2 = charge.position
		for i in 18:
			var travel = fposmod(t*(0.7+i%3*0.13)+i*0.618,1.0)
			var radius = (1-travel)*(40+progress*38)+9
			var angle = i*2.39996+t*3+travel*2
			var pos = mouth+Vector2.from_angle(angle)*radius*Vector2(1,0.72)
			var alpha = sin(travel*PI)*(0.35+progress*0.5)
			draw_line(pos,pos+Vector2.from_angle(angle+0.7)*7,Color(0.55,0.95,1,alpha),1.7,true)
	if subject.phase==2:
		var chest = Vector2(subject.facing*60,-83)
		for i in 9:
			var a = i*TAU/9+t*1.8
			var pos = chest+Vector2.from_angle(a)*Vector2(22,30)
			draw_circle(pos,1.3,Color(1,0.83,0.39,0.4+sin(t*4+i)*0.2))
