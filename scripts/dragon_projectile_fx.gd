extends Node2D
const Fx = preload("res://scripts/dragon_vfx.gd")
var subject
var body: Sprite2D
var warning_ring: Sprite2D
var history: Array[Vector2] = []
var activated = false

func _ready() -> void:
	z_index = 2
	var effect = {"pearl":0,"jet":1,"wave":2,"column":3}.get(subject.kind,0)
	body = Fx.surface(self,Vector2.ZERO,Vector2(58,58),effect)
	if subject.kind=="column":
		body.position = Vector2(0,-175)
		body.scale = Vector2(150,380)/2
		warning_ring = Fx.surface(self,Vector2(0,-3),Vector2(112,32),4)
	elif subject.kind=="wave":
		body.position = Vector2(0,-22)
		body.scale = Vector2(120,92)/2
	refresh()

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(subject.owner_actor) or subject.owner_actor.dead: return
	var ready_: bool = subject.clock>=subject.warning
	if ready_ and not activated:
		activated = true
		var type = "ground" if subject.kind in ["wave","column"] else "muzzle"
		var origin: Vector2 = subject.position
		if subject.kind=="column": origin = subject.position
		elif subject.kind=="wave": origin = subject.position+Vector2(0,20)
		Fx.burst(subject.arena.shots,origin,type,subject.direction,0.55 if type=="muzzle" else 0.6)
	if ready_ and subject.kind in ["pearl","wave"]:
		history.append(subject.position)
		if history.size()>22: history.pop_front()
	refresh()
	queue_redraw()

func refresh() -> void:
	if body==null: return
	var ready_: bool = subject.clock>=subject.warning
	body.visible = ready_
	if warning_ring:
		warning_ring.visible = not ready_
		warning_ring.material.set_shader_parameter("age",subject.clock)
		warning_ring.material.set_shader_parameter("progress",clampf(subject.clock/maxf(subject.warning,0.001),0,1))
	if subject.kind=="jet":
		body.position = subject.direction*subject.length*0.5
		body.scale = Vector2(subject.length,118)/2
	body.material.set_shader_parameter("age",subject.clock)
	body.material.set_shader_parameter("facing",subject.direction.x)
	body.material.set_shader_parameter("gold",1.0 if subject.reflected else 0.0)

func reflect() -> void:
	Fx.burst(subject.arena.shots,subject.position,"impact",subject.direction,0.7,1.0)

func impact(point: Vector2) -> void:
	Fx.burst(subject.arena.shots,point,"impact",subject.direction,0.7,1.0 if subject.reflected else 0.0)

func dissipate() -> void:
	if subject.kind in ["jet","column"]: Fx.remnant(subject.arena.shots,body)

func _draw() -> void:
	var t: float = subject.clock
	var ready_: bool = t>=subject.warning
	var cyan = Color("7debf6").lerp(Color("ffda8b"),1.0 if subject.reflected else 0.0)
	if history.size()>1:
		for i in range(1,history.size()):
			var p = float(i)/history.size()
			var a = history[i-1]-subject.position
			var b = history[i]-subject.position
			if subject.kind=="wave":
				a.y += 17+sin(t*15+i*0.6)*2
				b.y += 17+sin(t*15+i*0.6+0.6)*2
				for lane in 2:
					var offset = Vector2(0,-lane*6)
					draw_line(a+offset,b+offset,Color(cyan,p*0.38),2.6-lane,true)
			else:
				draw_line(a,b,Color(cyan,p*p*0.27),p*21+1,true)
				var offset_a = Vector2(0,sin(t*18+(i-1)*0.6)*p*4)
				var offset_b = Vector2(0,sin(t*18+i*0.6)*p*4)
				draw_line(a+offset_a,b+offset_b,Color(cyan,p*0.8),p*5+0.5,true)
	if subject.kind=="column" and not ready_:
		var p = clampf(t/maxf(subject.warning,0.001),0,1)
		for i in 9:
			var rise = fposmod(t*(0.8+i%3*0.2)+i*0.618,1.0)
			var pos = Vector2(sin(i*2.4+t*3)*32*(1-rise),-rise*(18+p*32))
			draw_circle(pos,1.4+rise,Color(0.6,0.95,1,sin(rise*PI)*p*0.6))
	if ready_ and subject.kind in ["jet","column"]:
		for i in 18:
			var travel = fposmod(t*(2.8+i%4*0.4)+i*0.618,1.0)
			var pos: Vector2
			var tangent: Vector2
			if subject.kind=="jet":
				pos = subject.direction*subject.length*travel+Vector2(0,sin(i*2.4+t*8)*27)
				tangent = subject.direction*14
			else:
				pos = Vector2(sin(i*2.4+t*6)*36,-travel*350)
				tangent = Vector2(0,-13)
			draw_line(pos-tangent,pos,Color(0.8,1,1,sin(travel*PI)*0.75),1.3+i%2,true)
	if ready_ and subject.kind=="wave":
		for i in 8:
			var travel = fposmod(t*3+i*0.618,1.0)
			var pos = Vector2(-subject.direction.x*travel*66,-sin(travel*PI)*(10+i%3*7))
			draw_circle(pos,1.6,Color(0.8,1,1,(1-travel)*0.65))
