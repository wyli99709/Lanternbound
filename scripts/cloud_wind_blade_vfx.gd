extends Node2D
## A moving blade, with a stable cutting core and cosmetic wind stored in world space.
const Art = preload("res://scripts/cloud_stag_blade_art.gd")
const Burst = preload("res://scripts/cloud_wind_burst.gd")
const CORE = preload("res://scripts/cloud_stag_blade_core.gdshader")
var shot
var controller
var variant := 0
var age := 0.0
var core: Sprite2D
var core_material: ShaderMaterial
var trail: Array[Dictionary] = []
var motes: Array[Dictionary] = []
var previous := Vector2.ZERO
var trail_distance := 0.0
var mote_distance := 0.0
var serial := 0
var finished := false

func _ready() -> void:
	variant = 1 if shot.global_position.y-shot.owner_actor.global_position.y < -100 else 0
	previous = shot.global_position
	controller = shot.owner_actor.get("blade_vfx")
	var rect: Array = Art.settings().vfx.core_rect
	var texture := Art.blade(variant)
	core = Sprite2D.new()
	core.centered = false
	core.texture = texture
	core.position = Vector2(rect[0],rect[1])
	core.scale = Vector2(rect[2],rect[3])/texture.get_size()
	core_material = ShaderMaterial.new()
	core_material.shader = CORE
	var atlas_size := texture.atlas.get_size()
	var region: Rect2 = texture.region
	core_material.set_shader_parameter("atlas_rect",Vector4(region.position.x/atlas_size.x,region.position.y/atlas_size.y,region.size.x/atlas_size.x,region.size.y/atlas_size.y))
	core.material = core_material
	add_child(core)
	if is_instance_valid(controller):
		controller.blade_released(shot)

func sync(delta: float) -> void:
	age += delta
	var settings: Dictionary = Art.settings().vfx
	for i in range(trail.size()-1,-1,-1):
		trail[i].age += delta
		if trail[i].age >= float(settings.trail_lifetime):
			trail.remove_at(i)
	for i in range(motes.size()-1,-1,-1):
		motes[i].age += delta
		motes[i].position += motes[i].velocity*delta
		if motes[i].age >= 0.24:
			motes.remove_at(i)
	var current: Vector2 = shot.global_position
	var moved := current.distance_to(previous)
	var spacing := float(settings.trail_spacing)
	var distance := spacing-trail_distance
	while moved > 0.001 and distance <= moved:
		serial += 1
		trail.append({"position":previous.lerp(current,distance/moved),"age":0.0,"index":serial})
		distance += spacing
		if trail.size() > int(settings.trail_budget):
			trail.pop_front()
	trail_distance = fposmod(trail_distance+moved,spacing)
	mote_distance += moved
	while mote_distance >= 48:
		mote_distance -= 48
		var normal: Vector2 = shot.direction.orthogonal()
		var at: Vector2 = current-shot.direction*52+normal*sin(serial*2.1)*19
		motes.append({"position":at,"velocity":shot.direction*55+normal*cos(serial*1.7)*32,"age":0.0,"rotation":serial*1.8})
	previous = current
	core_material.set_shader_parameter("flow",age)
	queue_redraw()

func spawn_burst(mode: String,at: Vector2) -> void:
	if not is_instance_valid(shot.owner_actor) or shot.owner_actor.dead or shot.arena.player.dead or shot.arena.cutscene_active:
		return
	var parent: Node2D = shot.get_parent()
	var burst := Burst.new()
	burst.arena = shot.arena
	burst.owner_actor = shot.owner_actor
	burst.mode = mode
	burst.variant = variant
	burst.travel = shot.direction
	burst.position = parent.to_local(at)
	parent.add_child(burst)

func finish(damaged: bool,at: Vector2) -> void:
	if finished:
		return
	finished = true
	spawn_burst("hit" if damaged else "fade",at)
	if damaged and is_instance_valid(controller):
		controller.confirmed_hit()

func paint(key: String,at: Vector2,size_: Vector2,alpha: float,rotation_: float = 0.0) -> void:
	draw_set_transform(at,rotation_)
	draw_texture_rect(Art.effect(key),Rect2(-size_*0.5,size_),false,Color(1,1,1,clampf(alpha,0,1)))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if finished:
		return
	var data: Dictionary = Art.settings().vfx
	# The broad sheath is translucent; the only solid cutting edge is the registered core.
	paint("tail",Vector2(-113,0),Vector2(220,49),0.32)
	paint("wrap",Vector2(18,0),Vector2(151,67),0.24+sin(age*18)*0.025,sin(age*7)*0.04)
	for lane in [-2,-1,1,2]:
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for item in trail:
			var p: float = item.age/float(data.trail_lifetime)
			var point := to_local(item.position)
			point.y += lane*(4+p*5)+sin(item.index*0.8+age*20)*p*7
			points.append(point)
			var color := Color(0.69,0.96,1.0) if absi(lane) == 2 else Color(1.0,0.89,0.61)
			color.a = (1-p)*0.40
			colors.append(color)
		if points.size() >= 2:
			draw_polyline_colors(points,colors,0.85 if absi(lane) == 2 else 1.2,true)
	for i in range(0,trail.size(),3):
		var item: Dictionary = trail[i]
		var p: float = item.age/float(data.trail_lifetime)
		var point := to_local(item.position)
		paint("tail",point+Vector2(-43,sin(item.index)*6),Vector2(85+p*25,25+p*15),(1-p)*0.10)
	for mote in motes:
		var p: float = mote.age/0.24
		paint("shard",to_local(mote.position),Vector2(5,13),(1-p)*0.40,mote.rotation)
