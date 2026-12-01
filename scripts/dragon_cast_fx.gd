extends Node2D
const Fx = preload("res://scripts/dragon_vfx.gd")
const Art = preload("res://scripts/dragon_vfx_art.gd")
const Layout = preload("res://scripts/dragon_cast_layout.gd")
var subject
var charge: Sprite2D
var ground: Sprite2D
var progress = 0.0
var charge_glow: Sprite2D
var charge_alpha = 0.0
var was_drawing := false

func _ready() -> void:
	z_index = 3
	charge_glow = Art.halo(self,Vector2.ZERO,Vector2(170,170))
	charge = Fx.surface(self,Vector2.ZERO,Vector2(132,132),5)
	ground = Fx.surface(self,Vector2(0,-4),Vector2(280,170),4)
	ground.z_index = -4
	charge.hide()
	charge_glow.hide()
	ground.hide()

func refresh() -> void:
	if subject.dead: hide(); return
	var windup: bool = subject.state=="windup"
	progress = clampf(1.0-subject.timer/maxf(subject.windup_duration,0.001),0,1)
	charge_alpha = 0
	charge.visible = windup and subject.move_name in ["pearl","jet"]
	charge_glow.visible = charge.visible
	ground.visible = (windup and subject.move_name in ["columns","wave","dive"]) or subject.state=="dive"
	if charge.visible:
		charge.position = Layout.charge_socket(subject.mouth_offset(),progress,subject.facing)
		charge_glow.position = charge.position
		charge.scale = Vector2.ONE*66*(0.25+0.75*pow(progress,0.75))
		var opacity_ = smoothstep(0,0.2,progress)
		charge.material.set_shader_parameter("age",subject.clock)
		charge.material.set_shader_parameter("progress",progress)
		charge.material.set_shader_parameter("opacity",opacity_)
		charge_alpha = opacity_
		charge_glow.material.set_shader_parameter("opacity",progress*0.8*opacity_)
	if ground.visible:
		ground.material.set_shader_parameter("age",subject.clock)
		ground.material.set_shader_parameter("progress",progress)
		ground.material.set_shader_parameter("opacity",0.55+progress*0.45)
	var active_draw: bool = charge.visible or subject.phase == 2
	if active_draw or was_drawing:
		queue_redraw()
	was_drawing = active_draw

func _draw() -> void:
	if subject.dead: return
	var t: float = subject.clock
	if charge.visible:
		var mouth: Vector2 = charge.position
		var thread = PackedVector2Array()
		for i in 12:
			var u = float(i)/11
			var point = subject.mouth_offset().lerp(charge.position,u)
			point.y += sin(t*9+u*8)*sin(u*PI)*2
			thread.append(point)
		draw_polyline(thread,Color(0.55,0.91,0.97,0.32*charge_alpha),1.2,true)
		for i in 30:
			var travel = fposmod(t*(0.7+i%3*0.13)+i*0.618,1.0)
			var radius = (1-travel)*(60+progress*50)+16
			var angle = i*2.39996+t*3+travel*2
			var pos = mouth+Vector2.from_angle(angle)*radius*Vector2(1,0.72)
			if subject.facing*(pos.x-subject.mouth_offset().x)<18: continue
			var alpha = sin(travel*PI)*(0.35+progress*0.5)*charge_alpha
			var tint = Color("f5c474") if i%5==0 else (Color("a799ff") if i%3==0 else Color("7df6ff"))
			draw_line(pos,pos+Vector2.from_angle(angle+0.7)*12,Color(tint,alpha),2.2,true)
	if subject.phase==2:
		var chest = Vector2(subject.facing*60,-83)
		for i in 9:
			var a = i*TAU/9+t*1.8
			var pos = chest+Vector2.from_angle(a)*Vector2(22,30)
			draw_circle(pos,1.3,Color(1,0.83,0.39,0.4+sin(t*4+i)*0.2))
