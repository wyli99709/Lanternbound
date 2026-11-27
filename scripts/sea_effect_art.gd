extends RefCounted

static var manifest: Dictionary = {}
static var frames: Dictionary = {}

static func frame(clip: String, index: int = 0) -> AtlasTexture:
	var key = clip+str(index)
	if frames.has(key): return frames[key]
	if manifest.is_empty(): manifest = DB.read_json("sea_effect_frames")
	var entry: Dictionary = manifest[clip]
	var cell: Array = entry.cells[index]
	var texture = AtlasTexture.new()
	texture.atlas = DB.texture(entry.path)
	texture.region = Rect2(cell[0],cell[1],cell[2],cell[3])
	texture.filter_clip = true
	frames[key] = texture
	return texture

static func burst(parent: Node, at: Vector2, clip: String = "details", first: int = 4, count: int = 4, size: Vector2 = Vector2(76,64), offset: Vector2 = Vector2(-38,-32), facing: float = 1.0, warm: bool = false, lifetime: float = 0.24) -> void:
	var effect = load("res://scripts/sea_effect_burst.gd").new()
	effect.clip = clip
	effect.first = first
	effect.count = count
	effect.size = size
	effect.offset = offset
	effect.facing = facing
	effect.warm = warm
	effect.duration = lifetime
	effect.position = at
	parent.add_child(effect)
