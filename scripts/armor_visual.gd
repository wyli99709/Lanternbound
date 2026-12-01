extends Node2D
## Whole-body outfit frames replace the painted clothing, while the original
## sprite still owns the animation clock, transforms, facing and collision anchors.

static var definitions: Dictionary = {}
static var combat_frames: Dictionary = {}

var source: Sprite2D
var item_id := ""
var pose_id := ""
var armor_texture: Texture2D
var skin_texture: Texture2D
var pose_data: Dictionary = {}


func setup(body: Sprite2D) -> void:
	source = body
	name = "EquippedArmor"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if definitions.is_empty():
		definitions = DB.read_json("armor_skins")
		combat_frames = DB.read_json("player_combat_frames")
	source.texture_changed.connect(refresh_pose)
	Session.changed.connect(refresh_equipment)
	refresh_equipment()


func refresh_equipment() -> void:
	item_id = Session.profile.equipped.get("armor", "travel_clothes")
	armor_texture = null
	if item_id != "travel_clothes" and DB.items.has(item_id):
		armor_texture = DB.texture(DB.items[item_id].icon)
	refresh_pose()


func refresh_pose() -> void:
	skin_texture = null
	pose_data = {}
	if source.texture != null:
		var texture := source.texture
		pose_id = texture.resource_path.get_file().get_basename()
		if texture is AtlasTexture:
			var sheet: Texture2D = texture.atlas
			var sheet_name := sheet.resource_path.get_file().get_basename()
			var cell: Vector2 = (texture.region.position / (sheet.get_size() / Vector2(4.0, 2.0))).round()
			var index := int(cell.x) + int(cell.y) * 4
			pose_id = combat_frames[sheet_name][index].id
		var outfit: Dictionary = definitions.items.get(item_id, {})
		pose_data = outfit.get("frames", {}).get(pose_id, {})
		if not pose_data.is_empty():
			skin_texture = DB.texture(pose_data.path)
	visible = skin_texture != null
	# self_modulate affects only the old body, so outfit, weapon and hand children
	# still inherit its regular modulation, hurt flash, transforms and visibility.
	source.self_modulate.a = 0.0 if visible else 1.0
	queue_redraw()


func anchor(kind: String, fallback: Vector2) -> Vector2:
	var anchors: Dictionary = pose_data.get("anchors", {})
	if anchors.has(kind):
		return Vector2(anchors[kind][0], anchors[kind][1])
	return fallback


func _draw() -> void:
	if skin_texture != null:
		draw_texture_rect(skin_texture, Rect2(Vector2.ZERO, source.texture.get_size()), false)
