extends Node2D
## Transient ballistic droplets and water surfaces, with no gameplay RNG calls.
const Art = preload("res://scripts/dragon_vfx_art.gd")
var kind = "impact"
var direction = Vector2.LEFT
var strength = 1.0
var gold = 0.0
var age = 0.0
var duration = 0.8
var p_vel := PackedVector2Array()
var p_life := PackedFloat32Array()
var p_size := PackedFloat32Array()
var p_color := PackedColorArray()
var ring: Sprite2D
var endpoint = Vector2.ZERO
var ghost: Sprite2D
var painted: Sprite2D
var radiance: Sprite2D
var shock: Sprite2D

static func remnant(parent: Node, source: Sprite2D) -> Node2D:
	var fx = new()
	fx.kind = "remnant"
	fx.duration = 0.24
	fx.position = source.global_position
	fx.ghost = source.duplicate()
	fx.ghost.material = source.material.duplicate()
	fx.ghost.position = Vector2.ZERO
	fx.add_child(fx.ghost)
	parent.add_child(fx)
	return fx

static func surface(parent: Node, pos: Vector2, size: Vector2, effect: int) -> Sprite2D:
	var kind_: String = {0:"pearl",1:"jet",2:"wave",3:"column",4:"pool",5:"pearl"}[effect]
	return Art.water(parent,pos,size,kind_)

static func burst(parent: Node, pos: Vector2, type: String, dir: Vector2=Vector2.UP, power: float=1.0, golden: float=0.0) -> Node2D:
	var fx = new()
	fx.position = pos
	fx.kind = type
	fx.direction = dir
	fx.strength = power
	fx.gold = golden
	parent.add_child(fx)
	return fx

func _ready() -> void:
	add_to_group("combat_effects")
	z_index = 6
	if kind=="remnant": return
	var rng = RandomNumberGenerator.new()
	rng.seed = 9187+int(position.x*7)+int(position.y*13)
	var count = 24
	var size = Vector2(230,230)*strength
	if kind=="muzzle": count = 16; duration = 0.24; size = Vector2(80,80)*strength
	if kind in ["dive","emerge","ground"]: count = 36; duration = 0.85; size = Vector2(440,310)*strength
	if kind=="counter": count = 44; duration = 1.05; size = Vector2(350,350)*strength
	if kind=="pearl_burst": count = 36; duration = 0.72; size = Vector2(310,310)*strength
	if kind=="path": count = 0; duration = 0.6
	var palette = [Color("5befff"),Color("16b5e6"),Color("a28cff"),Color("fff3cb"),Color("ffc969")]
	p_vel.resize(count)
	p_life.resize(count)
	p_size.resize(count)
	p_color.resize(count)
	for i in count:
		var angle = rng.randf_range(-PI,PI)
		var velocity_ = Vector2.from_angle(angle)*rng.randf_range(110,380)*strength
		if kind=="muzzle": velocity_ = direction.rotated(rng.randf_range(-0.7,0.7))*rng.randf_range(160,420)*strength
		elif kind in ["dive","emerge","ground"]: velocity_ = Vector2(rng.randf_range(-340,340),-rng.randf_range(160,450))*strength
		p_vel[i] = velocity_
		p_life[i] = rng.randf_range(0.3,duration)
		p_size[i] = rng.randf_range(1.8,5.1)
		p_color[i] = palette[i%palette.size()].lerp(Color("ffe29c"),gold*0.8)
	if kind=="path":
		z_index = -1
		ring = surface(self,Vector2.ZERO,Vector2(230,140),4)
	else:
		radiance = Art.halo(self,Vector2.ZERO,size*1.30,gold>0.5)
		shock = Art.halo(self,Vector2.ZERO,size*1.40,gold>0.5,true)
		if kind in ["dive","emerge","ground"]:
			z_index = -1
			painted = Art.water(self,Vector2.ZERO,size,"splash")
			shock.scale.y *= 0.30
			radiance.scale.y *= 0.60
		else: painted = Art.water(self,Vector2.ZERO,size,"burst")
		painted.material.set_shader_parameter("gold",gold)

func _physics_process(delta: float) -> void:
	age+=delta
	if age>=duration: queue_free(); return
	if ghost:
		ghost.material.set_shader_parameter("opacity",pow(1-age/duration,1.5))
		ghost.material.set_shader_parameter("dissolve",age/duration)
		var prior: Variant = ghost.material.get_shader_parameter("age")
		ghost.material.set_shader_parameter("age", (float(prior) if prior != null else 0.0) + delta)
	if ring:
		var p = age/duration
		ring.position = endpoint*smoothstep(0,1,p)
		ring.material.set_shader_parameter("age",age)
		ring.material.set_shader_parameter("opacity",pow(1-p,1.5))
	if painted:
		var p = age/duration
		painted.material.set_shader_parameter("progress",p)
		painted.material.set_shader_parameter("age",age)
		painted.material.set_shader_parameter("opacity",clampf((1-p)/0.22,0,1)*(0.4 if kind=="muzzle" else 1.0))
		radiance.material.set_shader_parameter("opacity",pow(1-p,1.8))
		shock.material.set_shader_parameter("progress",p)
		shock.material.set_shader_parameter("age",age)
	if kind != "remnant":
		queue_redraw()

func _draw() -> void:
	if kind=="remnant": return
	var cyan = Color("65dbff").lerp(Color("ffe2a0"),gold)
	if kind=="path":
		for lane in 3:
			var points = PackedVector2Array()
			for i in 40:
				var p = float(i)/39
				var pos = endpoint*p
				pos.y += sin(p*PI)*(-12-lane*5)+sin(p*24-age*18+lane)*3
				points.append(pos)
			var alpha = sin(age/duration*PI)*0.48
			draw_polyline(points,Color(cyan,alpha),7-lane*1.7,false)
		return
	for i in p_vel.size():
		var life: float = p_life[i]
		if age>=life: continue
		var velocity_: Vector2 = p_vel[i]
		var pos = velocity_*age+Vector2(0,330*age*age)
		var tangent = (velocity_+Vector2(0,660*age)).normalized()
		var alpha = pow(1-age/life,0.7)
		var sz: float = p_size[i]
		var color: Color = p_color[i]
		draw_line(pos-tangent*(7.0+alpha*14.0),pos,Color(color,alpha),sz,false)
		if sz >= 3.0:
			draw_circle(pos,sz*0.55,Color(0.94,1,1,alpha))
	if age<0.13:
		var alpha = (1-age/0.13)*0.65
		draw_circle(Vector2.ZERO,(8+age*95)*strength,Color(cyan,alpha))
