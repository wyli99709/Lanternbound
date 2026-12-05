extends Node2D
## One growing cloud-rock cluster. All clusters in a stomp share their hit ledger.

const Art = preload("res://scripts/cloud_stag_stomp_art.gd")
const GOLD = preload("res://scripts/cloud_stag_crystal.gdshader")
const CORE = preload("res://scripts/cloud_stag_crystal_core.gdshader")

var arena
var owner_actor: Node2D
var width := 100.0
var height := 80.0
var delay := 0.0
var damage := 34
var rise := 0.14
var hold := 0.22
var fall := 0.22
var age := 0.0
var wave_hits: Dictionary = {}
var collision_sections: Array[ConvexPolygonShape2D] = []
var broad_shape: RectangleShape2D
var variant := 0
var bearing := 1
var erupted := false
var core: Sprite2D
var gold: Sprite2D
var gleam: Node2D
var gold_material: ShaderMaterial
var core_material: ShaderMaterial

func _ready() -> void:
	z_index = 2
	variant = posmod(roundi(position.x / 110.0),3)
	bearing = int(owner_actor.facing)
	var points := profile(1.0)
	for i in points.size() - 1:
		if points[i].y >= 0.0 and points[i+1].y >= 0.0:
			continue
		var section := PackedVector2Array([Vector2(points[i].x, 0)])
		if points[i].y < 0.0:
			section.append(points[i])
		if points[i + 1].y < 0.0:
			section.append(points[i + 1])
		section.append(Vector2(points[i + 1].x, 0))
		var shape := ConvexPolygonShape2D.new()
		shape.points = section
		collision_sections.append(shape)
	broad_shape = RectangleShape2D.new()
	broad_shape.size = Vector2(width,height)
	core = Sprite2D.new()
	core.centered = false
	core.texture = Art.crystal(variant)
	core_material = ShaderMaterial.new()
	core_material.shader = CORE
	core.material = core_material
	add_child(core)
	gold = Sprite2D.new()
	gold.centered = false
	gold.texture = core.texture
	gold.z_index = 1
	gold_material = ShaderMaterial.new()
	gold_material.shader = GOLD
	gold.material = gold_material
	add_child(gold)
	var texture: AtlasTexture = core.texture
	var region: Rect2 = texture.region
	var atlas_size := texture.atlas.get_size()
	var uv_rect := Vector4(region.position.x/atlas_size.x,region.position.y/atlas_size.y,region.size.x/atlas_size.x,region.size.y/atlas_size.y)
	core_material.set_shader_parameter("atlas_rect",uv_rect)
	gold_material.set_shader_parameter("atlas_rect",uv_rect)
	gleam = Node2D.new()
	gleam.z_index = 2
	gleam.draw.connect(draw_gleam)
	add_child(gleam)
	update_visual()

func growth() -> float:
	var time := age - delay
	if time < 0.0:
		return 0.0
	if time < rise:
		return 1.0 - pow(1.0 - time / rise, 3.0)
	if time < rise + hold:
		return 1.0
	return 1.0 - smoothstep(0.0, fall, time - rise - hold)

func _physics_process(delta: float) -> void:
	if arena.player.dead or arena.cutscene_active or not is_instance_valid(owner_actor) or owner_actor.dead:
		queue_free()
		return
	age += delta
	var time := age - delay
	if time >= rise + hold + fall:
		queue_free()
		return
	if time >= 0.0 and not erupted:
		erupted = true
		var effects = owner_actor.get("stomp_vfx")
		if is_instance_valid(effects):
			effects.spike_erupted(self)
	update_visual()
	# The same current silhouette determines collision and rendering height.
	if time >= 0.0 and time < rise + hold:
		var amount := growth()
		var visible_height := height * amount
		if visible_height >= 3.0:
			var query := PhysicsShapeQueryParameters2D.new()
			query.transform = global_transform.scaled_local(Vector2(1, amount))
			query.collision_mask = 8
			query.collide_with_areas = true
			query.collide_with_bodies = false
			# One broad query skips the detailed painted outline when nobody is near it.
			query.shape = broad_shape
			query.transform = query.transform.translated_local(Vector2(0,-height*0.5))
			if get_world_2d().direct_space_state.intersect_shape(query,8).is_empty():
				return
			query.transform = global_transform.scaled_local(Vector2(1,amount))
			for section in collision_sections:
				query.shape = section
				for result in get_world_2d().direct_space_state.intersect_shape(query, 8):
					var target = result.collider.get_parent()
					var id: int = target.get_instance_id()
					if not wave_hits.has(id) and not target.dead:
						if target.take_damage(damage, 1 if target.position.x >= owner_actor.position.x else -1):
							wave_hits[id] = true
							var effects = owner_actor.get("stomp_vfx")
							if is_instance_valid(effects):
								effects.confirmed_hit(target.global_position + Vector2(0,-54))
							GameAudio.play_sfx(&"boss_hit",1.12)

func profile(amount: float) -> PackedVector2Array:
	var outline := PackedVector2Array()
	var data: Array = Art.settings().spikes.variants[variant].contour
	for point: Array in data:
		outline.append(Vector2((float(point[0])-0.5)*width*bearing,-float(point[1])*height*amount))
	if bearing < 0:
		outline.reverse()
	return outline

func update_visual() -> void:
	var amount := growth()
	core.visible = amount > 0.001
	gold.visible = core.visible
	if not core.visible:
		gleam.queue_redraw()
		return
	var size_ := core.texture.get_size()
	core.offset = Vector2(-size_.x*0.5,-size_.y)
	var sinking := age-delay >= rise+hold
	core.scale = Vector2(width/size_.x*bearing,height*(1.0 if sinking else amount)/size_.y)
	core.position.y = height*(1.0-amount) if sinking else 0.0
	gold.offset = core.offset
	gold.scale = core.scale
	gold.position = core.position
	core_material.set_shader_parameter("clip_bottom",amount if sinking else 1.0)
	gold_material.set_shader_parameter("clip_bottom",amount if sinking else 1.0)
	var outro := 1.0-smoothstep(rise+hold,rise+hold+fall,age-delay)
	gold_material.set_shader_parameter("strength",(0.76 if owner_actor.phase == 2 else 0.56)*outro)
	gold_material.set_shader_parameter("flow",age-delay)
	gleam.queue_redraw()

func draw_gleam() -> void:
	var amount := growth()
	if amount <= 0.001:
		return
	var outline := profile(amount)
	var tip := Vector2.ZERO
	for point in outline:
		if point.y < tip.y:
			tip = point
	var alpha := 1.0-smoothstep(rise+hold,rise+hold+fall,age-delay)
	var radius := 4.0 + sin(age*38.0)*1.2
	gleam.draw_circle(tip,6.0,Color(1.0,0.65,0.21,alpha*0.12))
	gleam.draw_line(tip-Vector2(radius*1.6,0),tip+Vector2(radius*1.6,0),Color(1.0,0.94,0.72,alpha*0.75),1.0,true)
	gleam.draw_line(tip-Vector2(0,radius),tip+Vector2(0,radius),Color(1.0,0.98,0.85,alpha*0.8),0.8,true)
