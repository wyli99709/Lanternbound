extends RefCounted

static var cache: Dictionary = {}
static var regions: Dictionary = {}

static func texture(kind: String, frame: int = 0) -> AtlasTexture:
	var key = kind+str(frame)
	if cache.has(key): return cache[key]
	if regions.is_empty():
		regions = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sea/regions.json"))
	var rect: Array
	var file = kind
	if kind=="dragon": rect = regions.dragon[frame]
	elif regions.terrain.has(kind):
		rect = regions.terrain[kind]
		file = "terrain"
		# The original arch region also included a loose corner of the adjacent
		# ship artwork. Exclude that strip when displaying the enlarged ruin.
		if kind=="arch": rect = [944,295,576,430]
	else: rect = regions[kind]
	var atlas = AtlasTexture.new()
	atlas.atlas = DB.texture("assets/sea/"+file+".png")
	atlas.region = Rect2(rect[0],rect[1],rect[2],rect[3])
	atlas.filter_clip = true
	cache[key] = atlas
	return atlas
