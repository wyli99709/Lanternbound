extends RefCounted
## Shared healing textures; combat values remain in cloud_stag_skills.json.
static var config: Dictionary = {}
static var textures: Dictionary = {}

static func settings() -> Dictionary:
	if config.is_empty():
		config = DB.read_json("cloud_stag_mend")
	return config

static func region(key: String,path: String,bounds: Array) -> AtlasTexture:
	if not textures.has(key):
		var texture := AtlasTexture.new()
		texture.atlas = DB.texture(path)
		texture.region = Rect2(bounds[0],bounds[1],bounds[2],bounds[3])
		texture.filter_clip = true
		textures[key] = texture
	return textures[key]

static func motion(index: int) -> AtlasTexture:
	return region("motion%d" % index,settings().motion.texture,[index%3*512,floori(index/3.0)*512,512,512])

static func effect(key: String) -> AtlasTexture:
	var config_: Dictionary = settings().vfx
	return region(key,config_.atlas,config_.regions[key])
