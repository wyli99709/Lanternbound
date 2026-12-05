extends RefCounted
## Shared, immutable textures and solid-core outlines for the stomp presentation.
static var config: Dictionary = {}
static var textures: Dictionary = {}

static func settings() -> Dictionary:
	if config.is_empty():
		config = DB.read_json("cloud_stag_stomp")
	return config

static func region(key: String, path: String, bounds: Array) -> AtlasTexture:
	if not textures.has(key):
		var texture := AtlasTexture.new()
		texture.atlas = DB.texture(path)
		texture.region = Rect2(bounds[0], bounds[1], bounds[2], bounds[3])
		texture.filter_clip = true
		textures[key] = texture
	return textures[key]

static func motion(index: int) -> AtlasTexture:
	return region("motion%d" % index, "assets/cloud/stag_stomp/motion.png", [index % 4 * 384, floori(index / 4.0) * 512, 384, 512])

static func crystal(index: int) -> AtlasTexture:
	var config_ := settings()
	return region("crystal%d" % index, config_.spikes.texture, config_.spikes.variants[index].region)

static func ground(key: String) -> AtlasTexture:
	var config_ := settings()
	return region(key, config_.vfx.atlas, config_.vfx.regions[key])

static func shard(index: int) -> AtlasTexture:
	var config_ := settings()
	return region("shard%d" % index, config_.vfx.atlas, config_.vfx.shards[index % 6])
