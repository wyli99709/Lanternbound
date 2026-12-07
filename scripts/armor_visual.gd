extends Node2D
## Whole-body outfit frames replace the painted clothing, while the original
## sprite still owns the animation clock, transforms, facing and collision anchors.
## When a character does not yet have a dedicated full-body frame for the current
## pose, falls back cleanly to shader-based metallic armor tinting where configured.

static var definitions: Dictionary = {}
static var xuanyan_skins: Dictionary = {}
static var combat_frames: Dictionary = {}
static var weapon_aliases: Dictionary = {}

const ARMOR_TIERS := {
	"travel_clothes": 0,
	"copper_armor": 1,
	"silver_armor": 2,
	"gold_armor": 3,
}

var source: Sprite2D
var item_id := ""
var pose_id := ""
var armor_texture: Texture2D
var skin_texture: Texture2D
var pose_data: Dictionary = {}
var shader_tier := 0


func setup(body: Sprite2D) -> void:
	source = body
	name = "EquippedArmor"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if definitions.is_empty():
		definitions = DB.read_json("armor_skins")
		combat_frames = DB.read_json("player_combat_frames")
		if FileAccess.file_exists("res://data/xuanyan_armor_skins.json"):
			xuanyan_skins = DB.read_json("xuanyan_armor_skins")
		if FileAccess.file_exists("res://data/xuanyan_weapon_visuals.json"):
			weapon_aliases = DB.read_json("xuanyan_weapon_visuals").get("aliases", {})
	source.texture_changed.connect(refresh_pose)
	Session.changed.connect(refresh_equipment)
	refresh_equipment()


func refresh_equipment() -> void:
	item_id = Session.profile.get("equipped", {}).get("armor", "travel_clothes")
	armor_texture = null
	if item_id != "travel_clothes" and DB.items.has(item_id):
		armor_texture = DB.texture(DB.items[item_id].icon)
	refresh_pose()


func refresh_pose() -> void:
	skin_texture = null
	pose_data = {}
	shader_tier = 0
	if source.texture != null:
		var texture := source.texture
		pose_id = texture.resource_path.get_file().get_basename()
		if texture is AtlasTexture:
			var sheet: Texture2D = texture.atlas
			var sheet_name := sheet.resource_path.get_file().get_basename()
			var cell: Vector2 = (texture.region.position / (sheet.get_size() / Vector2(4.0, 2.0))).round()
			var index := int(cell.x) + int(cell.y) * 4
			pose_id = combat_frames[sheet_name][index].id
		var char_id: String = Session.character_id()
		if char_id == "xuanyan" and not xuanyan_skins.is_empty():
			var xy_outfit: Dictionary = xuanyan_skins.get("items", {}).get(item_id, {})
			var xy_frames: Dictionary = xy_outfit.get("frames", {})
			var xy_aliases: Dictionary = xuanyan_skins.get("aliases", weapon_aliases)
			var canonical_id: String = xy_aliases.get(pose_id, pose_id)
			pose_data = xy_frames.get(pose_id, xy_frames.get(canonical_id, {}))
		if pose_data.is_empty():
			var outfit: Dictionary = definitions.get("items", {}).get(item_id, {})
			pose_data = outfit.get("frames", {}).get(pose_id, {})
		if not pose_data.is_empty():
			skin_texture = DB.texture(pose_data.path)
		if skin_texture == null and char_id == "xuanyan":
			shader_tier = int(ARMOR_TIERS.get(item_id, 0))
	visible = skin_texture != null
	# self_modulate affects only the old body, so outfit, weapon and hand children
	# still inherit its regular modulation, hurt flash, transforms and visibility.
	source.self_modulate.a = 0.0 if visible else 1.0
	var hw := source.get_node_or_null("HeldWeapon")
	if hw != null and hw.has_method("sync_body_material"):
		hw.sync_body_material()
	queue_redraw()


func anchor(kind: String, fallback: Vector2) -> Vector2:
	var anchors: Dictionary = pose_data.get("anchors", {})
	if anchors.has(kind):
		return Vector2(anchors[kind][0], anchors[kind][1])
	return fallback


func _draw() -> void:
	if skin_texture != null:
		draw_texture_rect(skin_texture, Rect2(Vector2.ZERO, source.texture.get_size()), false)
