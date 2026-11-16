extends Node2D

const WaterShader = preload("res://scripts/mountain_water.gdshader")
const DECK_DEPTH := 19.0
const DECK_ART_HEIGHT := 33.0
const DECK_ART_TOP_OFFSET := 2.3
const GROUND_ART_OFFSET := 8.0
const GROUND_ART_DEPTH := 196.0
# 裁去生成图的透明留边，保留可走的台面、水线和岩石轮廓。
const DECK_ART_REGION := Rect2(66,310,2040,102)
const WATER_ART_REGION := Rect2(120,334,1928,80)
const STONE_ART_REGION := Rect2(90,211,1984,341)

var ground_profile := PackedVector2Array()
var decks: Dictionary[String,Rect2] = {}
var water_surfaces: Array[Rect2] = []
var water_materials: Array[ShaderMaterial] = []
var water_walk_scale := 1.0
var flow_time := 0.0
var ground_texture: Texture2D
var deck_texture: Texture2D
var water_texture: Texture2D

func _ready() -> void:
	ground_texture = DB.texture(DB.level.ground)
	deck_texture = DB.texture("assets/environment/mountain_floating_bamboo.png")
	water_texture = DB.texture("assets/environment/mountain_shallow_water.png")
	build_ground()
	build_ford_stone()

	for entry in DB.level.platforms:
		var deck := Rect2(entry.x,entry.y,entry.width,DECK_DEPTH)
		decks[entry.id] = deck
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = deck.size
		collision.shape = shape
		collision.position = deck.get_center()
		collision.one_way_collision = true
		add_surface(collision)

func build_ground() -> void:
	var floor_y := float(DB.level.floor_y)
	water_walk_scale = DB.level.shallow_water.walk_scale
	ground_profile.append(Vector2(0,floor_y))
	for basin in DB.level.shallow_water.basins:
		var left := float(basin.x)
		var right := left+float(basin.width)
		var bank := float(basin.bank_width)
		var bed_y := float(basin.bed_y)
		var surface_y := float(basin.surface_y)
		ground_profile.append_array(PackedVector2Array([
			Vector2(left,floor_y),
			Vector2(left+bank,bed_y),
			Vector2(right-bank,bed_y),
			Vector2(right,floor_y),
		]))
		var dry_bank := bank*inverse_lerp(floor_y,bed_y,surface_y)
		var water := Rect2(left+dry_bank,surface_y,right-left-2.0*dry_bank,bed_y-surface_y)
		water_surfaces.append(water)
		add_water(water,bank-dry_bank)
	ground_profile.append(Vector2(DB.level.world_size[0],floor_y))

	var outline := ground_profile.duplicate()
	outline.append(Vector2(ground_profile[-1].x,DB.level.world_size[1]+80.0))
	outline.append(Vector2(ground_profile[0].x,DB.level.world_size[1]+80.0))
	var ground := CollisionPolygon2D.new()
	ground.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
	ground.polygon = outline
	add_surface(ground)

func build_ford_stone() -> void:
	var stone: Dictionary = DB.level.ford_stone
	var ford_stone := Rect2(stone.x,stone.y,stone.width,stone.height)
	var shoulder := float(stone.shoulder)
	var rock := CollisionPolygon2D.new()
	rock.polygon = PackedVector2Array([
		Vector2(ford_stone.position.x,ford_stone.end.y),
		ford_stone.position+Vector2(shoulder,0),
		Vector2(ford_stone.end.x-shoulder,ford_stone.position.y),
		ford_stone.end,
	])
	add_surface(rock)

	var sprite := Sprite2D.new()
	sprite.texture = DB.texture("assets/environment/mountain_ford_stone.png")
	sprite.region_enabled = true
	sprite.region_rect = STONE_ART_REGION
	sprite.region_filter_clip_enabled = true
	sprite.centered = false
	sprite.position = ford_stone.position-Vector2(0,3)
	sprite.scale = (ford_stone.size+Vector2(0,6))/STONE_ART_REGION.size
	add_child(sprite)

func add_water(area: Rect2, bank_inset: float) -> void:
	# 水面、岸坡和涉水范围共用同一组溪床坐标。
	var points := PackedVector2Array([
		Vector2.ZERO,
		Vector2(area.size.x,0),
		Vector2(area.size.x-bank_inset,area.size.y),
		Vector2(bank_inset,area.size.y),
	])
	var size := water_texture.get_size()
	var region := Vector4(WATER_ART_REGION.position.x/size.x,WATER_ART_REGION.position.y/size.y,
		WATER_ART_REGION.size.x/size.x,WATER_ART_REGION.size.y/size.y)
	for foreground in [false,true]:
		var material := ShaderMaterial.new()
		material.shader = WaterShader
		material.set_shader_parameter("water_paint",water_texture)
		material.set_shader_parameter("paint_region",region)
		material.set_shader_parameter("basin_size",area.size)
		material.set_shader_parameter("bank_inset",bank_inset)
		material.set_shader_parameter("foreground",foreground)
		var water := Polygon2D.new()
		water.position = area.position
		water.polygon = points
		water.material = material
		water.z_index = 1 if foreground else 0
		add_child(water)
		water_materials.append(material)

func _process(delta: float) -> void:
	flow_time += delta
	for material in water_materials:
		material.set_shader_parameter("flow_time",flow_time)

func add_surface(collision: Node2D) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(collision)
	add_child(body)

func walk_scale_at(feet: Vector2) -> float:
	for water in water_surfaces:
		if feet.x >= water.position.x and feet.x < water.end.x and feet.y >= water.position.y and feet.y <= water.end.y+2.0:
			return water_walk_scale
	return 1.0

func _draw() -> void:
	if ground_texture == null:
		return
	draw_ground()
	for deck in decks.values():
		var bamboo := Rect2(deck.position-Vector2(0,DECK_ART_TOP_OFFSET),Vector2(deck.size.x,DECK_ART_HEIGHT))
		draw_texture_rect_region(deck_texture,bamboo,DECK_ART_REGION)

func draw_ground() -> void:
	var tile_width := float(ground_texture.get_width()-2)
	var tile_height := float(ground_texture.get_height())
	# 镜头下移露出溪水时，只拉伸脚下深处的石壁。
	var stone_face_height := 64.0
	for i in range(ground_profile.size()-1):
		var left := ground_profile[i]
		var right := ground_profile[i+1]
		var width := right.x-left.x
		var slope := (right.y-left.y)/width
		draw_set_transform_matrix(Transform2D(Vector2(1,slope),Vector2.DOWN,left-Vector2(0,GROUND_ART_OFFSET)))
		var offset := 0.0
		while offset < width:
			var texture_x := fposmod(left.x+offset,tile_width)
			var span := minf(tile_width-texture_x,width-offset)
			draw_texture_rect_region(ground_texture,Rect2(offset,0,span,stone_face_height),Rect2(texture_x,0,span,stone_face_height))
			draw_texture_rect_region(ground_texture,
				Rect2(offset,stone_face_height,span,GROUND_ART_DEPTH-stone_face_height),
				Rect2(texture_x,stone_face_height,span,tile_height-stone_face_height))
			offset += span
	draw_set_transform(Vector2.ZERO)
