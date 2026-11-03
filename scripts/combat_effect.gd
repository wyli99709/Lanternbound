extends Node2D
const Art = preload("res://scripts/vfx_art.gd")
var kind = "impact"
var direction = 1
var strength = 1.0
var age = 0.0
var duration = 0.32
var subject
var image: Sprite2D
var ring: Sprite2D
var particles: Array = []
var initial_scale = Vector2.ONE

func _ready() -> void:
	add_to_group("combat_effects")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 5
	var size = Vector2.ONE*80*strength
	if kind=="burst":
		size = Vector2.ONE*205
		duration = 0.5
	elif kind=="sigil":
		size = Vector2(43,52)
		duration = 4.1
	elif kind=="reflection":
		size = Vector2.ONE*120
		duration = 0.4
	elif kind in ["cast","catch"]:
		size = Vector2.ONE*78
		duration = 0.26
	image = Art.sprite("sigil" if kind=="sigil" else ("burst" if kind=="burst" else "impact"),size)
	add_child(image)
	initial_scale = image.scale
	if kind=="burst":
		ring = Art.sprite("sigil",Vector2.ONE*110)
		ring.modulate.a = 0.65
		add_child(ring)
	var count = 30 if kind=="burst" else (20 if kind=="reflection" else 10)
	for i in count:
		var a = i*2.39996
		var v = Vector2(cos(a),sin(a))*float(70+(i*43)%170)
		if kind=="impact": v.x = absf(v.x)*direction
		particles.append({"v":v,"size":1.3+(i%3)*0.65,"life":0.2+(i%5)*0.045})

func _physics_process(delta: float) -> void:
	age+=delta
	if age>=duration:
		queue_free()
		return
	var p = age/duration
	if kind=="sigil":
		if not is_instance_valid(subject) or subject.dead or subject.mark_time<=0:
			queue_free()
			return
		global_position = subject.global_position+Vector2(0,-55 if subject.group=="moth" else -145)
		image.scale = initial_scale*(1.0+sin(age*5)*0.035)
		image.modulate.a = minf(1,age/0.08)*minf(1,float(subject.mark_time)/0.3)
	else:
		var size_curve = 0.35+0.65*sin(minf(1,p*2)*PI/2)
		image.scale = initial_scale*size_curve
		image.rotation = direction*(p-0.25)*0.12
		image.modulate.a = pow(1-p,0.6)
		image.material.set_shader_parameter("dissolve",maxf(0,(p-0.45)/0.55))
		if ring:
			ring.rotation = age*2
			ring.scale = Vector2.ONE*lerpf(0.1,0.4,p)
			ring.modulate.a = (1-p)*0.6
	queue_redraw()

func _draw() -> void:
	if kind=="sigil": return
	for p in particles:
		if age>p.life: continue
		var pos: Vector2 = p.v*age+Vector2(0,age*age*50)
		var alpha = 1.0-age/p.life
		var color = Color(0.45,0.95,1,alpha) if int(p.size*10)%3==0 else Color(1,0.78,0.26,alpha)
		draw_line(pos,pos-p.v.normalized()*(4+alpha*10),color,p.size,true)
