extends RefCounted
## Immutable, shared painterly textures for the thunder invocation.
static var config: Dictionary = {}
static var textures: Dictionary = {}

static func settings() -> Dictionary:
	if config.is_empty():
		config = DB.read_json("cloud_stag_thunder")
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
	var data: Dictionary = settings().motion
	var columns := int(data.columns)
	return region("motion%d"%index,data.texture,[index%columns*data.cell[0],floori(index/float(columns))*data.cell[1],data.cell[0],data.cell[1]])

static func effect(key: String) -> AtlasTexture:
	var data: Dictionary = settings().vfx
	return region(key,data.atlas,data.regions[key])

static func bolt(index: int) -> AtlasTexture:
	return region("bolt%d"%index,settings().vfx.bolts,[index%3*512,20,512,990])

static func vortex() -> Texture2D:
	return DB.texture(settings().vfx.vortex)
