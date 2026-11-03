extends Node2D
## 原人物 PNG 保持不变；运行时去除画在各帧里的短棍，叠加装备与原图手掌。
## 挂在 Sprite2D 下，自动继承跑动帧、朝向、缩放、受伤闪烁和死亡淡出。

const MASK_SHADER = preload("res://scripts/held_weapon.gdshader")
static var masks: Dictionary = {}
static var definitions: Dictionary = {}

var source: Sprite2D
var weapon: Sprite2D
var hands: Sprite2D
var body_material: ShaderMaterial
var hand_material: ShaderMaterial
var item_id = ""
var pose_id = ""
var grip_position = Vector2.ZERO

func setup(actor_sprite: Sprite2D) -> void:
	source = actor_sprite
	if definitions.is_empty():
		definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_visuals.json"))
	body_material = ShaderMaterial.new()
	body_material.shader = MASK_SHADER
	hand_material = ShaderMaterial.new()
	hand_material.shader = MASK_SHADER
	hand_material.set_shader_parameter("hands_only",true)
	weapon = Sprite2D.new()
	weapon.name = "EquippedWeapon"
	weapon.centered = false
	weapon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(weapon)
	hands = Sprite2D.new()
	hands.name = "GripOcclusion"
	hands.centered = false
	hands.material = hand_material
	add_child(hands)
	source.texture_changed.connect(refresh_pose)
	Session.changed.connect(refresh_equipment)
	refresh_equipment()

func refresh_equipment() -> void:
	item_id = Session.profile.get("equipped",{}).get("weapon","repair_staff")
	refresh_pose()

func refresh_pose(force_weapon: bool = false) -> void:
	if source.texture == null:
		return
	pose_id = source.texture.resource_path.get_file().get_basename()
	var active = (definitions.items.has(item_id) or force_weapon) and definitions.poses.has(pose_id)
	visible = active
	# 原始短棍完全走原绘制路径，避免重复显示或改变原角色。
	source.material = body_material if active else null
	if not active:
		return
	var pose_data: Dictionary = definitions.poses[pose_id]
	var item: Dictionary = definitions.items.get(item_id,{"tip":[55,45],"butt":[190,195],"grip":[140,125],"length":220})
	var mask = get_pose_mask(pose_id,pose_data)
	body_material.set_shader_parameter("pose_mask",mask)
	hand_material.set_shader_parameter("pose_mask",mask)
	hands.texture = source.texture
	weapon.texture = DB.texture(DB.items[item_id].icon)
	var tip = point(item.tip)
	var butt = point(item.butt)
	var grip = point(item.grip)
	var direction = point(pose_data.direction).normalized()
	grip_position = point(pose_data.grip)
	# 翻转装饰所在侧，让流苏和丝带避开脸部；棍轴与握持点保持不变。
	var axis = (tip-butt).normalized()
	var across = Vector2(-axis.y,axis.x)
	var target_across = Vector2(-direction.y,direction.x)
	if pose_data.get("flip",false):
		target_across *= -1
	var length_scale = float(item.length)/(tip-butt).length()
	var width_scale = length_scale*float(item.get("width_ratio",1.0))
	# 图片里的棍轴是斜向的：在棍轴的垂直方向收细，保持棍长与手中锚点。
	var placement = Transform2D(
		direction*axis.x*length_scale + target_across*across.x*width_scale,
		direction*axis.y*length_scale + target_across*across.y*width_scale,
		Vector2.ZERO)
	placement.origin = grip_position - placement*grip
	weapon.transform = placement

func spin(progress: float) -> void:
	arc_swing(TAU*progress)

func arc_swing(angle: float) -> void:
	refresh_pose(true)
	if not visible: return
	var turn = Transform2D(angle,Vector2.ZERO)
	var before = weapon.transform
	weapon.transform = Transform2D(turn*before.x,turn*before.y,grip_position+turn*(before.origin-grip_position))

static func point(value: Array) -> Vector2:
	return Vector2(value[0],value[1])

static func get_pose_mask(id: String, data: Dictionary) -> Texture2D:
	if masks.has(id):
		return masks[id]
	var image = Image.create(512,512,false,Image.FORMAT_RGBA8)
	image.fill(Color(0,0,0,1))
	for polygon in data.erase:
		paint_polygon(image,polygon,Color(1,0,0,1))
	# 手掌保护最后绘制：从主体保留，并在武器上方再绘制同一片原图。
	for polygon in data.hands:
		paint_polygon(image,polygon,Color(0,1,0,1))
	var texture = ImageTexture.create_from_image(image)
	masks[id] = texture
	return texture

static func paint_polygon(image: Image, points: Array, color: Color) -> void:
	var polygon = PackedVector2Array()
	for value in points:
		polygon.append(point(value))
	var bounds = Rect2(polygon[0],Vector2.ZERO)
	for value in polygon:
		bounds = bounds.expand(value)
	for y in range(maxi(0,int(floor(bounds.position.y))),mini(512,int(ceil(bounds.end.y))+1)):
		for x in range(maxi(0,int(floor(bounds.position.x))),mini(512,int(ceil(bounds.end.x))+1)):
			if Geometry2D.is_point_in_polygon(Vector2(x+0.5,y+0.5),polygon):
				image.set_pixel(x,y,color)
