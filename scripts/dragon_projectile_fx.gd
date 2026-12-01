extends Node2D
const Fx = preload("res://scripts/dragon_vfx.gd")
const Art = preload("res://scripts/dragon_vfx_art.gd")
var subject
var body: Sprite2D
var warning_ring: Sprite2D
var history: Array[Vector2] = []
var activated = false
var halo: Sprite2D

func _ready() -> void:
	z_index = 2
	var effect = {"pearl":0,"jet":1,"wave":2,"column":3}.get(subject.kind,0)
	body = Fx.surface(self,Vector2.ZERO,Vector2(132,132),effect)
	body.z_index = -3
	halo = Art.halo(self,Vector2.ZERO,Vector2(210,210))
	halo.z_index = -4
	if subject.kind=="column":
		body.scale = Vector2(250,480)/2
		halo.position = Vector2(0,-170)
		halo.scale = Vector2(360,510)/2
		warning_ring = Fx.surface(self,Vector2(0,-3),Vector2(190,140),4)
		warning_ring.z_index = -3
	elif subject.kind=="wave":
		body.position = Vector2(0,20)
		body.scale = Vector2(260,240)/2
		halo.position = Vector2(0,-70)
		halo.scale = Vector2(330,290)/2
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
		Fx.burst(subject.arena.shots,origin,type,subject.direction,0.75 if type=="muzzle" else 0.7)
		if subject.kind=="column":
			Fx.burst(subject.arena.shots,origin+Vector2(0,-330),"muzzle",Vector2.UP,0.55)
			subject.arena.shake = maxf(subject.arena.shake,2.2)
	if ready_ and subject.kind in ["pearl","wave"]:
		history.append(subject.position)
		if history.size()>14: history.pop_front()
	refresh()
	queue_redraw()

func refresh() -> void:
	if body==null: return
	var ready_: bool = subject.clock>=subject.warning
	body.visible = ready_
	halo.visible = ready_
	halo.material.set_shader_parameter("age",subject.clock)
	halo.material.set_shader_parameter("tint",Color(1,0.65,0.18,0.48) if subject.reflected else Color(0.06,0.44,1,0.42))
	if warning_ring:
		warning_ring.visible = not ready_
		warning_ring.material.set_shader_parameter("age",subject.clock)
		warning_ring.material.set_shader_parameter("progress",clampf(subject.clock/maxf(subject.warning,0.001),0,1))
		var anticipation = clampf(subject.clock/maxf(subject.warning,0.001),0,1)
		warning_ring.modulate = Color(1,1,1,0.65+anticipation*0.35)
	if subject.kind=="jet":
		body.position = subject.direction*subject.length*0.5
		body.scale = Vector2(subject.length,210)/2
		halo.position = body.position
		halo.scale = Vector2(subject.length*1.15,250)/2
	body.material.set_shader_parameter("age",subject.clock)
	body.material.set_shader_parameter("facing",subject.direction.x)
	body.material.set_shader_parameter("gold",1.0 if subject.reflected else 0.0)

func reflect() -> void:
	Fx.burst(subject.arena.shots,subject.position,"impact",subject.direction,0.9,1.0)

func impact(point: Vector2) -> void:
	Fx.burst(subject.arena.shots,point,"impact",subject.direction,0.8,1.0 if subject.reflected else 0.0)

func dissipate() -> void:
	if subject.kind in ["jet","column"]: Fx.remnant(subject.arena.shots,body)

func _draw() -> void:
	var t: float = subject.clock
	var ready_: bool = t>=subject.warning
	var cyan = Color("28d9f7").lerp(Color("ffd173"),1.0 if subject.reflected else 0.0)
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
				draw_line(a,b,Color(0.20,0.14,0.85,p*p*0.40),p*55+1,false)
				draw_line(a,b,Color(cyan,p*p*0.70),p*29+1,false)
				var offset_a = Vector2(0,sin(t*18+(i-1)*0.6)*p*4)
				var offset_b = Vector2(0,sin(t*18+i*0.6)*p*4)
				draw_line(a+offset_a,b+offset_b,Color(0.85,1,1,p*0.9),p*7+0.5,false)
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
