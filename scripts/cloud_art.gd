extends RefCounted

const ROOT := "assets/cloud/"
const SHEETS := {
	"beast": "cloud_beast.png", "crow": "wind_crow.png",
	"banner": "banner_spirit.png", "stag": "stag.png",
}
# Atlas cells use one foot/torso anchor per pose so a change of silhouette keeps its footing.
const POSES := {
	"beast": {
		"idle": [0, 0, 270, 408], "run": [1, 0, 255, 400], "windup": [2, 0, 270, 411],
		"strike": [0, 1, 246, 414], "recover": [1, 1, 256, 413], "hurt": [2, 1, 270, 413],
	},
	"crow": {
		"up": [0, 0, 202, 352], "down": [1, 0, 224, 318], "glide": [2, 0, 213, 337],
		"strike": [0, 1, 188, 421], "recover": [1, 1, 242, 418], "hurt": [2, 1, 202, 364],
	},
	"banner": {
		"idle": [0, 0, 389, 494], "windup": [1, 0, 361, 494],
		"strike": [0, 1, 413, 478], "hurt": [1, 1, 354, 480],
	},
	"stag": {
		"idle": [0, 0, 390, 489], "windup": [1, 0, 337, 489],
		"strike": [0, 1, 378, 453], "recover": [1, 1, 415, 454],
	},
}
const CUTS := {
	"summit": ["platforms.png", Rect2(9, 107, 2154, 80)],
	"deck": ["platforms.png", Rect2(268, 312, 1635, 173)],
	"short": ["platforms.png", Rect2(671, 571, 830, 122)],
	"pavilion": ["props.png", Rect2(42, 3, 568, 551)],
	"gate": ["props.png", Rect2(649, 53, 655, 493)],
	"cliff_left": ["props.png", Rect2(44, 584, 483, 606)],
	"cliff_right": ["props.png", Rect2(826, 581, 443, 611)],
	"orb": ["effects.png", Rect2(1059, 217, 348, 168)],
	"ember": ["effects.png", Rect2(264, 596, 213, 254)],
	"mist": ["effects.png", Rect2(660, 621, 831, 193)],
	"blade": ["wind_blade.png", Rect2(49, 198, 2077, 317)],
	"bolt": ["lightning.png", Rect2(153, 60, 572, 1686)],
	"gallop": ["stag_gallop.png", Rect2(50, 0, 1677, 816)],
}
static var atlas_regions: Dictionary = {}

static func texture(file: String) -> Texture2D:
	return DB.texture(ROOT + file)

static func cut(id: String) -> AtlasTexture:
	var region: Array = CUTS[id]
	return atlas_texture(id, region[0], region[1])

static func pose(sprite: Sprite2D, kind: String, name_: String) -> void:
	var key := kind + "/" + name_
	if sprite.get_meta("pose", "") == key:
		return
	if name_ == "gallop":
		sprite.texture = cut("gallop")
		sprite.offset = -Vector2(842, 821)
		sprite.set_meta("pose", key)
		return
	var frame: Array = POSES[kind][name_]
	var cell := Vector2(768 if kind in ["stag", "banner"] else 512, 512)
	sprite.texture = atlas_texture(key, SHEETS[kind], Rect2(Vector2(frame[0], frame[1]) * cell, cell))
	sprite.offset = -Vector2(frame[2], frame[3])
	sprite.set_meta("pose", key)

static func atlas_texture(key: String, file: String, region: Rect2) -> AtlasTexture:
	if not atlas_regions.has(key):
		var image := AtlasTexture.new()
		image.atlas = texture(file)
		image.region = region
		image.filter_clip = true
		atlas_regions[key] = image
	return atlas_regions[key]
