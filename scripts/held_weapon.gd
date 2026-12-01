extends Node2D
## 原人物 PNG 保持不变；布衣使用原手掌，整套防具从穿戴帧读取手掌。
## 挂在 Sprite2D 下，自动继承跑动帧、朝向、缩放、受伤闪烁和死亡淡出。

const MASK_SHADER = preload("res://scripts/held_weapon.gdshader")
const REPAIR_STAFF_RECT := Rect2(289,320,1596,85)
const REPAIR_STAFF := {"tip":[1584,42],"butt":[12,43],"grip":[655,43],"length":230,"width_ratio":1.55}
static var masks: Dictionary = {}
static var definitions: Dictionary = {}
static var repair_sprite: AtlasTexture

var source: Sprite2D
var weapon: Sprite2D
var hands: Sprite2D
var body_material: ShaderMaterial
var hand_material: ShaderMaterial
var combat_hand_material: ShaderMaterial
var item_id = ""
var pose_id = ""
var grip_position = Vector2.ZERO
var combat_frame: Dictionary = {}
var combat_axis := Vector2.RIGHT
var combat_behind := false

func setup(actor_sprite: Sprite2D) -> void:
	source = actor_sprite
	if definitions.is_empty():
		definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_visuals.json"))
	body_material = ShaderMaterial.new()
	body_material.shader = MASK_SHADER
	hand_material = ShaderMaterial.new()
	hand_material.shader = MASK_SHADER
	hand_material.set_shader_parameter("hands_only",true)
	combat_hand_material = ShaderMaterial.new()
	combat_hand_material.shader = MASK_SHADER
	combat_hand_material.set_shader_parameter("combat_grip",true)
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

func refresh_pose() -> void:
	if source.texture == null:
		return
	if not combat_frame.is_empty():
		refresh_combat_weapon()
		return
	pose_id = source.texture.resource_path.get_file().get_basename()
	var outfit = source.get_node_or_null("EquippedArmor")
	var full_outfit: bool = outfit != null and outfit.skin_texture != null
	var active = definitions.poses.has(pose_id) and (definitions.items.has(item_id) or (full_outfit and item_id == "repair_staff"))
	visible = active
	# 布衣的原始短棍保留原绘制；整套防具的武器与手掌独立绘制。
	source.material = body_material if active and not full_outfit else null
	if not active:
		return
	var pose_data: Dictionary = definitions.poses[pose_id]
	var item: Dictionary = definitions.items.get(item_id,REPAIR_STAFF)
	grip_position = point(pose_data.grip)
	if full_outfit:
		grip_position = outfit.anchor("grip",grip_position)
		use_outfit_hands(outfit,Vector2(18,18))
	else:
		var mask = get_pose_mask(pose_id,pose_data)
		body_material.set_shader_parameter("pose_mask",mask)
		hand_material.set_shader_parameter("pose_mask",mask)
		hands.material = hand_material
		hands.texture = source.texture
	hands.visible = true
	weapon.z_index = 0
	set_weapon_texture()
	place_weapon(item, point(pose_data.direction).normalized(), pose_data.get("flip",false))

func set_combat_frame(frame: Dictionary, staff_axis: Vector2, behind: bool) -> void:
	combat_frame = frame
	combat_axis = staff_axis
	combat_behind = behind
	if source.texture != frame.texture:
		source.texture = frame.texture
	else:
		refresh_combat_weapon()

func refresh_combat_weapon() -> void:
	var texture: AtlasTexture = combat_frame.texture
	var atlas_size := texture.atlas.get_size()
	var grip := point(combat_frame.grip)
	pose_id = combat_frame.id
	grip_position = grip - texture.region.position
	var outfit = source.get_node_or_null("EquippedArmor")
	var full_outfit: bool = outfit != null and outfit.skin_texture != null
	if full_outfit:
		grip_position = outfit.anchor("grip",grip_position)
	visible = true
	source.material = null
	if full_outfit:
		use_outfit_hands(outfit,point(combat_frame.hand))
	else:
		hands.material = combat_hand_material
		hands.texture = texture
	hands.visible = not combat_behind
	if not full_outfit:
		combat_hand_material.set_shader_parameter("hand_uv", grip / atlas_size)
		combat_hand_material.set_shader_parameter("hand_radius", point(combat_frame.hand) / atlas_size)
		combat_hand_material.set_shader_parameter("other_hand_uv", point(combat_frame.get("other_grip", [-100, -100])) / atlas_size)
	weapon.z_index = -1 if combat_behind else 0
	set_weapon_texture()
	var item: Dictionary = definitions.items.get(item_id,REPAIR_STAFF)
	var shorten := combat_axis.length()
	place_weapon(item,combat_axis.normalized(),combat_axis.x > 0.0,shorten,1.0 / source.scale.x)

func use_outfit_hands(outfit, radius: Vector2) -> void:
	hands.material = combat_hand_material
	hands.texture = outfit.skin_texture
	var size: Vector2 = outfit.skin_texture.get_size()
	combat_hand_material.set_shader_parameter("hand_uv",grip_position/size)
	combat_hand_material.set_shader_parameter("hand_radius",radius/size)
	combat_hand_material.set_shader_parameter("other_hand_uv",outfit.anchor("other_grip",Vector2(-100,-100))/size)

func set_weapon_texture() -> void:
	if item_id == "repair_staff":
		if repair_sprite == null:
			repair_sprite = AtlasTexture.new()
			repair_sprite.atlas = DB.texture("assets/characters/hero/combat/repair_staff.png")
			repair_sprite.region = REPAIR_STAFF_RECT
			repair_sprite.filter_clip = true
		weapon.texture = repair_sprite
	else:
		weapon.texture = DB.texture(DB.items[item_id].icon)

func place_weapon(item: Dictionary, direction: Vector2, flip: bool, foreshorten := 1.0, pose_scale := 1.0) -> void:
	var tip = point(item.tip)
	var butt = point(item.butt)
	var grip = point(item.grip)
	# 翻转装饰所在侧，让流苏和丝带避开脸部；棍轴与握持点保持不变。
	var axis = (tip-butt).normalized()
	var across = Vector2(-axis.y,axis.x)
	var target_across = Vector2(-direction.y,direction.x)
	if flip:
		target_across *= -1
	var base_scale = pose_scale * float(item.length)/(tip-butt).length()
	var length_scale = base_scale * foreshorten
	var width_scale = base_scale * float(item.get("width_ratio",1.0)) * lerpf(0.72,1.0,foreshorten)
	# 图片里的棍轴是斜向的：在棍轴的垂直方向收细，保持棍长与手中锚点。
	var placement = Transform2D(
		direction*axis.x*length_scale + target_across*across.x*width_scale,
		direction*axis.y*length_scale + target_across*across.y*width_scale,
		Vector2.ZERO)
	placement.origin = grip_position - placement*grip
	weapon.transform = placement

func staff_tip() -> Vector2:
	var item: Dictionary = definitions.items.get(item_id,REPAIR_STAFF)
	return weapon.to_global(point(item.tip))

func casting_palm() -> Vector2:
	var palm: Vector2 = point(combat_frame.palm) - combat_frame.texture.region.position
	var outfit = source.get_node_or_null("EquippedArmor")
	if outfit != null and outfit.skin_texture != null:
		palm = outfit.anchor("palm",palm)
	return source.to_global(palm)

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
