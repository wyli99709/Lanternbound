extends Node2D
## 原人物 PNG 保持不变；布衣使用原手掌，整套防具从穿戴帧读取手掌。
## 挂在 Sprite2D 下，自动继承跑动帧、朝向、缩放、受伤闪烁和死亡淡出。

const MASK_SHADER = preload("res://scripts/held_weapon.gdshader")
const REPAIR_STAFF_RECT := Rect2(289, 320, 1596, 85)
const REPAIR_STAFF := {"tip": [1584, 42], "butt": [12, 43], "grip": [655, 43], "length": 230, "width_ratio": 1.55}
const CANTIE_DAO := {"tip": [227, 20], "butt": [44, 211], "grip": [72, 182], "length": 215, "width_ratio": 0.90}
const SKILL_I_TINTS := {
	"songyan_dao": Color(0.67, 0.79, 0.47),
	"liuying_dao": Color(0.84, 0.72, 0.99),
	"yaodeng_dao": Color(1.00, 0.94, 0.64),
}
static var masks: Dictionary = {}
static var definitions: Dictionary = {}
static var xuanyan_aliases: Dictionary = {}
static var skill_i_masks: Dictionary = {}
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
var weapon_erase_active := false
var skill_tint_active := false
var skill_tint_mask: Texture2D
var skill_tint_color := Color.WHITE


func setup(actor_sprite: Sprite2D) -> void:
	source = actor_sprite
	name = "HeldWeapon"
	if definitions.is_empty():
		definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_visuals.json"))
		if FileAccess.file_exists("res://data/xuanyan_weapon_visuals.json"):
			var xy_def: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xuanyan_weapon_visuals.json"))
			for k in xy_def.get("poses", {}):
				definitions.poses[k] = xy_def.poses[k]
			xuanyan_aliases = xy_def.get("aliases", {})
		if FileAccess.file_exists("res://data/xuanyan_skill_i_masks.json"):
			var si_def: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xuanyan_skill_i_masks.json"))
			skill_i_masks = si_def.get("masks", {})
	body_material = ShaderMaterial.new()
	body_material.shader = MASK_SHADER
	hand_material = ShaderMaterial.new()
	hand_material.shader = MASK_SHADER
	hand_material.set_shader_parameter("hands_only", true)
	combat_hand_material = ShaderMaterial.new()
	combat_hand_material.shader = MASK_SHADER
	combat_hand_material.set_shader_parameter("combat_grip", true)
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
	var default_weapon: String = DB.initial_equipped_for(Session.character_id()).get("weapon", "repair_staff")
	item_id = Session.profile.get("equipped", {}).get("weapon", default_weapon)
	refresh_pose()


func refresh_pose() -> void:
	if source.texture == null:
		return
	if not combat_frame.is_empty():
		refresh_combat_weapon()
		return
	pose_id = source.texture.resource_path.get_file().get_basename()
	var canonical_id: String = xuanyan_aliases.get(pose_id, pose_id)
	var outfit = source.get_node_or_null("EquippedArmor")
	var full_outfit: bool = outfit != null and outfit.skin_texture != null
	var outfit_unarmed: bool = full_outfit and bool(outfit.pose_data.get("unarmed", true))
	var starter_replacement: bool = outfit_unarmed and item_id in ["repair_staff", "cantie_dao"]
	var active: bool = definitions.poses.has(canonical_id) and (definitions.items.has(item_id) or starter_replacement)
	visible = active
	weapon_erase_active = active and (not full_outfit or not outfit_unarmed)
	sync_body_material()
	if not active:
		return
	var pose_data: Dictionary = definitions.poses[canonical_id]
	var fallback_item: Dictionary = CANTIE_DAO if item_id == "cantie_dao" else REPAIR_STAFF
	var item: Dictionary = definitions.items.get(item_id, fallback_item)
	grip_position = point(pose_data.grip)
	var mask_size := Vector2i(source.texture.get_size())
	if full_outfit:
		grip_position = outfit.anchor("grip", grip_position)
		var hand_size: Array = outfit.pose_data.get("hand_radius", [])
		if outfit_unarmed and (not hand_size.is_empty() or pose_data.get("hands", []).is_empty()):
			use_outfit_hands(outfit, point(hand_size) if not hand_size.is_empty() else Vector2(18, 18))
		else:
			var mask = get_pose_mask(canonical_id, pose_data, mask_size)
			if not outfit_unarmed:
				body_material.set_shader_parameter("pose_mask", mask)
			hand_material.set_shader_parameter("pose_mask", mask)
			hands.material = hand_material
			hands.texture = outfit.skin_texture
	else:
		var mask = get_pose_mask(canonical_id, pose_data, mask_size)
		body_material.set_shader_parameter("pose_mask", mask)
		hand_material.set_shader_parameter("pose_mask", mask)
		hands.material = hand_material
		hands.texture = source.texture
	var behind: bool = bool(pose_data.get("behind", false))
	var dir_arr: Array = pose_data.direction
	var flip_val: bool = bool(pose_data.get("flip", false))
	var foreshorten: float = float(pose_data.get("foreshorten", 1.0))
	if full_outfit:
		var anchors: Dictionary = outfit.pose_data.get("anchors", {})
		if anchors.has("direction"):
			dir_arr = anchors["direction"]
		if anchors.has("flip"):
			flip_val = bool(anchors["flip"])
		if anchors.has("foreshorten"):
			foreshorten = float(anchors["foreshorten"])
	hands.visible = not behind
	weapon.z_index = -1 if behind else 0
	set_weapon_texture()
	place_weapon(item, point(dir_arr).normalized(), flip_val, foreshorten)


func sync_body_material() -> void:
	if source == null or body_material == null:
		return
	var outfit = source.get_node_or_null("EquippedArmor")
	if not combat_frame.is_empty():
		body_material.set_shader_parameter("skill_tint_active", false)
		source.material = null
		if outfit != null:
			outfit.material = null
		return
	var full_outfit: bool = outfit != null and outfit.skin_texture != null
	var outfit_unarmed: bool = full_outfit and bool(outfit.pose_data.get("unarmed", true))

	skill_tint_active = false
	skill_tint_mask = null
	if not weapon_erase_active and Session.character_id() == "xuanyan" and SKILL_I_TINTS.has(item_id):
		var outfit_key: String = String(outfit.item_id) if full_outfit else "travel_clothes"
		var mask_path: String = skill_i_masks.get(outfit_key, {}).get(pose_id, "")
		if not mask_path.is_empty():
			skill_tint_mask = DB.texture(mask_path)
			if skill_tint_mask != null:
				skill_tint_active = true
				skill_tint_color = SKILL_I_TINTS[item_id]

	if full_outfit:
		source.material = null
		if skill_tint_active:
			body_material.set_shader_parameter("skill_tint_active", true)
			body_material.set_shader_parameter("skill_tint_color", Vector3(skill_tint_color.r, skill_tint_color.g, skill_tint_color.b))
			body_material.set_shader_parameter("pose_mask", skill_tint_mask)
			body_material.set_shader_parameter("erase_active", false)
			body_material.set_shader_parameter("armor_tier", 0)
			outfit.material = body_material
		elif weapon_erase_active and not outfit_unarmed:
			body_material.set_shader_parameter("skill_tint_active", false)
			body_material.set_shader_parameter("erase_active", true)
			body_material.set_shader_parameter("armor_tier", 0)
			outfit.material = body_material
		else:
			body_material.set_shader_parameter("skill_tint_active", false)
			outfit.material = null
		return
	if outfit != null:
		outfit.material = null
	var tier: int = int(outfit.shader_tier) if outfit != null else 0
	if skill_tint_active or weapon_erase_active or tier > 0:
		body_material.set_shader_parameter("skill_tint_active", skill_tint_active)
		if skill_tint_active:
			body_material.set_shader_parameter("skill_tint_color", Vector3(skill_tint_color.r, skill_tint_color.g, skill_tint_color.b))
			body_material.set_shader_parameter("pose_mask", skill_tint_mask)
		body_material.set_shader_parameter("erase_active", weapon_erase_active)
		body_material.set_shader_parameter("armor_tier", tier)
		source.material = body_material
	else:
		body_material.set_shader_parameter("skill_tint_active", false)
		source.material = null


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
		grip_position = outfit.anchor("grip", grip_position)
	visible = true
	weapon_erase_active = false
	source.material = null
	if full_outfit:
		use_outfit_hands(outfit, point(combat_frame.hand))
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
	var item: Dictionary = definitions.items.get(item_id, REPAIR_STAFF)
	var shorten := combat_axis.length()
	place_weapon(item, combat_axis.normalized(), combat_axis.x > 0.0, shorten, 1.0 / source.scale.x)


func use_outfit_hands(outfit, radius: Vector2) -> void:
	hands.material = combat_hand_material
	hands.texture = outfit.skin_texture
	var size: Vector2 = outfit.skin_texture.get_size()
	combat_hand_material.set_shader_parameter("hand_uv", grip_position / size)
	combat_hand_material.set_shader_parameter("hand_radius", radius / size)
	combat_hand_material.set_shader_parameter("other_hand_uv", outfit.anchor("other_grip", Vector2(-100, -100)) / size)


func set_weapon_texture() -> void:
	weapon.texture = weapon_image(item_id)

static func weapon_image(id: String) -> Texture2D:
	if id == "repair_staff":
		if repair_sprite == null:
			repair_sprite = AtlasTexture.new()
			repair_sprite.atlas = DB.texture("assets/characters/hero/combat/repair_staff.png")
			repair_sprite.region = REPAIR_STAFF_RECT
			repair_sprite.filter_clip = true
		return repair_sprite
	return DB.texture(DB.items[id].icon)


func place_weapon(item: Dictionary, direction: Vector2, flip: bool, foreshorten := 1.0, pose_scale := 1.0) -> void:
	weapon.transform = weapon_transform(item, grip_position, direction, flip, foreshorten, pose_scale)

static func weapon_transform(item: Dictionary, grip_position: Vector2, direction: Vector2, flip: bool, foreshorten: float, pose_scale: float) -> Transform2D:
	var tip = point(item.tip)
	var butt = point(item.butt)
	var grip = point(item.grip)
	# 翻转装饰所在侧，让流苏和丝带避开脸部；棍轴与握持点保持不变。
	var axis = (tip - butt).normalized()
	var across = Vector2(-axis.y, axis.x)
	var target_across = Vector2(-direction.y, direction.x)
	if flip != bool(item.get("reverse_across", false)):
		target_across *= -1
	var base_scale = pose_scale * float(item.length) / (tip - butt).length()
	var length_scale = base_scale * foreshorten
	var width_scale = base_scale * float(item.get("width_ratio", 1.0)) * lerpf(0.72, 1.0, foreshorten)
	# 图片里的棍轴是斜向的：在棍轴的垂直方向收细，保持棍长与手中锚点。
	var placement = Transform2D(
		direction * axis.x * length_scale + target_across * across.x * width_scale,
		direction * axis.y * length_scale + target_across * across.y * width_scale,
		Vector2.ZERO)
	placement.origin = grip_position - placement * grip
	return placement


func staff_tip() -> Vector2:
	var item: Dictionary = definitions.items.get(item_id, REPAIR_STAFF)
	return weapon.to_global(point(item.tip))


func casting_palm() -> Vector2:
	var palm: Vector2 = point(combat_frame.palm) - combat_frame.texture.region.position
	var outfit = source.get_node_or_null("EquippedArmor")
	if outfit != null and outfit.skin_texture != null:
		palm = outfit.anchor("palm", palm)
	return source.to_global(palm)


static func point(value: Array) -> Vector2:
	return Vector2(value[0], value[1])


static func get_pose_mask(id: String, data: Dictionary, mask_size := Vector2i(512, 512)) -> Texture2D:
	var cache_key := "%s_%dx%d" % [id, mask_size.x, mask_size.y]
	if masks.has(cache_key):
		return masks[cache_key]
	var image = Image.create(mask_size.x, mask_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 1))
	for polygon in data.erase:
		paint_polygon(image, polygon, Color(1, 0, 0, 1))
	# 手掌保护最后绘制：从主体保留，并在武器上方再绘制同一片原图。
	for polygon in data.hands:
		paint_polygon(image, polygon, Color(0, 1, 0, 1))
	var texture = ImageTexture.create_from_image(image)
	masks[cache_key] = texture
	return texture


static func paint_polygon(image: Image, points: Array, color: Color) -> void:
	if points.size() < 3:
		return
	var polygon = PackedVector2Array()
	for value in points:
		polygon.append(point(value))
	var bounds = Rect2(polygon[0], Vector2.ZERO)
	for value in polygon:
		bounds = bounds.expand(value)
	var max_w := image.get_width()
	var max_h := image.get_height()
	for y in range(maxi(0, int(floor(bounds.position.y))), mini(max_h, int(ceil(bounds.end.y)) + 1)):
		for x in range(maxi(0, int(floor(bounds.position.x))), mini(max_w, int(ceil(bounds.end.x)) + 1)):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), polygon):
				image.set_pixel(x, y, color)
