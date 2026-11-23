extends RefCounted

enum Detail { ICON, PLUME, FISSURE, FEATHER }
enum Element { SEAL, INK, OBSIDIAN, ASH }

const DETAILS = preload("res://assets/vfx/sunfall_details.png")
const BURST = preload("res://assets/vfx/sunfall_burst.png")
const ELEMENTS = preload("res://assets/vfx/sunfall_elements.png")
const DETAIL_REGIONS := [
	Rect2(149, 4, 520, 500),
	Rect2(859, 4, 625, 491),
	Rect2(18, 630, 906, 276),
	Rect2(972, 513, 414, 471),
]
const BURST_FOOT := [
	Vector2(230, 403), Vector2(223, 405), Vector2(220, 407), Vector2(224, 405),
	Vector2(224, 397), Vector2(222, 397), Vector2(221, 398), Vector2(222, 398),
]
const ELEMENT_REGIONS := [
	Rect2(95, 0, 520, 551),
	Rect2(665, 134, 871, 280),
	Rect2(91, 569, 513, 443),
	Rect2(632, 649, 895, 234),
]

static var details: Array[AtlasTexture] = []
static var burst_frames: Array[AtlasTexture] = []
static var elements: Array[AtlasTexture] = []


static func detail(index: Detail) -> AtlasTexture:
	if details.is_empty():
		for region in DETAIL_REGIONS:
			details.append(frame(DETAILS, region))
	return details[index]


static func element(index: Element) -> AtlasTexture:
	if elements.is_empty():
		for region in ELEMENT_REGIONS:
			elements.append(frame(ELEMENTS, region))
	return elements[index]


static func burst(index: int) -> AtlasTexture:
	if burst_frames.is_empty():
		var sheet_size: Vector2 = BURST.get_size()
		for i in 8:
			var cell := Vector2(i % 4, i >> 2)
			var start := (cell * sheet_size / Vector2(4, 2)).floor()
			var end := ((cell + Vector2.ONE) * sheet_size / Vector2(4, 2)).floor()
			burst_frames.append(frame(BURST, Rect2(start, end - start)))
	return burst_frames[index]


static func frame(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = region
	texture.filter_clip = true
	return texture
