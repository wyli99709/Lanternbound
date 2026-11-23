extends Node2D

const Art = preload("res://scripts/vfx_art.gd")
const Brush = preload("res://scripts/brush_trail.gd")
const GOLD := Color("ffc67b")
const JADE := Color("64d8c2")
const IVORY := Color("fff3cd")

var kind := "impact"
var direction := 1
var strength := 1.0
var age := 0.0
var duration := 0.32
var subject
var image: Sprite2D
var particles: Array[Dictionary] = []
var initial_scale := Vector2.ONE
var radius := 42.0

func _ready() -> void:
	add_to_group("combat_effects")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 5
	if kind == "sigil":
		duration = 4.1
		image = Art.sprite("sigil",Vector2(43,52))
		add_child(image)
		initial_scale = image.scale
		return
	var size := Vector2(112.0,106.0) * strength
	var count := 13
	match kind:
		"burst":
			size = Vector2(216.0,206.0)
			duration = 0.49
			count = 28
		"reflection","wheel_turn":
			size = Vector2(151.0,140.0)
			duration = 0.35
			count = 17
		"cast":
			size = Vector2(129.0,116.0)
			duration = 0.27
			count = 12
		"catch":
			size = Vector2(119.0,107.0)
			duration = 0.27
			count = 12
		"dash_release":
			size = Vector2(176.0,106.0) * strength
			duration = 0.32
			count = 18
		"dash_brake":
			size = Vector2(148.0,101.0) * strength
			duration = 0.29
			count = 14
		_:
			duration = 0.30
	radius = minf(size.x,size.y) * 0.52
	image = Sprite2D.new()
	image.texture = Brush.flash_frame(0.125 if kind == "impact" else 0.0)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	image.flip_h = direction < 0
	initial_scale = size / image.texture.get_size()
	image.scale = initial_scale
	add_child(image)
	for i in count:
		var angle := i * 2.39996
		var velocity := Vector2.from_angle(angle) * float(64 + (i * 47) % 184)
		if kind == "impact":
			velocity.x = absf(velocity.x) * direction
		elif kind in ["dash_release","dash_brake"]:
			velocity.x = -absf(velocity.x) * direction
			velocity.y = -absf(velocity.y) * 0.54
		particles.append({"velocity":velocity,"size":3.0 + (i % 5) * 1.1,
			"life":duration * (0.64 + (i % 7) * 0.055),"tint":JADE if i % 4 == 0 else GOLD.lerp(IVORY,(i % 3) * 0.4)})

func _physics_process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	var p: float = age / duration
	if kind == "sigil":
		if not is_instance_valid(subject) or subject.dead or subject.mark_time <= 0.0:
			queue_free()
			return
		global_position = subject.global_position + Vector2(0,-55 if subject.group == "moth" else -145)
		image.scale = initial_scale * (1.0 + sin(age * 5.0) * 0.035)
		image.modulate.a = minf(1.0,age / 0.08) * minf(1.0,float(subject.mark_time) / 0.3)
		return
	var progress := lerpf(0.125 if kind == "impact" else 0.0,1.0,1.0 - pow(1.0 - p,1.45))
	if kind == "catch":
		progress = 0.69 * (1.0 - p)
	image.texture = Brush.flash_frame(progress)
	image.scale = initial_scale * (0.93 + 0.17 * p)
	image.rotation = direction * (p - 0.29) * (0.42 if kind == "wheel_turn" else 0.19)
	image.modulate.a = (1.0 - smoothstep(0.64,1.0,p)) * (0.93 + 0.07 * sin(PI * p))
	queue_redraw()

func _draw() -> void:
	if kind == "sigil":
		return
	var progress: float = age / duration
	var envelope := sin(PI * pow(progress,0.72))
	var grounded: bool = kind in ["dash_release","dash_brake"]
	if kind != "impact":
		var expanding := (1.0 - progress) if kind == "catch" else progress
		var spread := radius * lerpf(0.42,1.13,expanding)
		var height := spread * (0.27 if grounded else 0.71)
		Brush.halo(self,Vector2.ZERO,Vector2(spread,height),-0.52 + age * 12.0 * direction,
			2.13,JADE if kind in ["catch","wheel_turn"] else GOLD,0.86 * envelope)
		for i in 6:
			var angle := i * TAU / 6.0 - age * 5.0
			var point := Vector2(spread * cos(angle),height * sin(angle))
			Brush.glint(self,point,6.5 * envelope,angle,IVORY,envelope * 0.86)
	for particle in particles:
		if age >= particle.life:
			continue
		var velocity: Vector2 = particle.velocity
		var life: float = 1.0 - age / particle.life
		var travel: float = 0.19 * (1.0 - pow(1.0 - progress,1.48))
		if kind == "catch":
			travel = 0.22 * (1.0 - progress)
		var point := velocity * travel + Vector2(0.0,age * age * 92.0)
		var alpha := smoothstep(0.0,0.026,age) * life
		draw_line(point - velocity.normalized() * (4.0 + life * 9.0),point,
			Color(particle.tint,alpha * 0.61),1.2,true)
		Brush.glint(self,point,particle.size * (0.44 + 0.56 * life),velocity.angle(),particle.tint,alpha)
