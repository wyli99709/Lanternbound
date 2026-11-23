extends RefCounted

enum Pose { GATHER, READY, COIL, THRUST, REVERSE_COIL, REVERSE_THRUST, FINISH_COIL, FINISH_THRUST }
enum Detail { ICON, WIND, HALO, SHARDS }

const FIGURE = preload("res://assets/characters/hero/combat/golden_avatar.png")
const ORNAMENTS = preload("res://assets/vfx/golden_ornaments.png")
const PRESSURE = preload("res://assets/vfx/golden_pressure.png")
const BODY_ORIGIN := Vector2(-14.0, -53.0)
const BODY_SCALE := 0.78
const HIP_ANCHORS := [
	Vector2(226, 394), Vector2(209, 391), Vector2(211, 390), Vector2(167, 389),
	Vector2(203, 365), Vector2(165, 372), Vector2(226, 365), Vector2(145, 358),
]
const FIST_ANCHORS := {
	Pose.THRUST: Vector2(413, 257), Pose.REVERSE_THRUST: Vector2(401, 333),
	Pose.FINISH_THRUST: Vector2(398, 316),
}
const COILS := [Pose.COIL, Pose.REVERSE_COIL, Pose.REVERSE_COIL, Pose.FINISH_COIL, Pose.FINISH_COIL]
const THRUSTS := [Pose.THRUST, Pose.REVERSE_THRUST, Pose.REVERSE_THRUST, Pose.THRUST, Pose.FINISH_THRUST]
# The original frames use the waist as the pivot. Each motion supplies a lean and a lunge.
const ANTICIPATION := [
	Vector3(-11.0, 9.0, -0.08), Vector3(-18.0, -2.0, 0.14),
	Vector3(-9.0, 26.0, 0.18), Vector3(-11.0, -16.0, -0.16), Vector3(-17.0, 14.0, -0.09),
]
const FOLLOW_THROUGH := [
	Vector3(17.0, 5.0, 0.03), Vector3(22.0, 4.0, -0.095),
	Vector3(10.0, -15.0, -0.20), Vector3(22.0, 13.0, 0.215), Vector3(26.0, 5.0, 0.042),
]
const DETAILS := [
	Rect2(86, 0, 526, 481), Rect2(644, 128, 850, 258),
	Rect2(93, 483, 515, 534), Rect2(715, 505, 704, 415),
]

static var figures: Array[AtlasTexture] = []
static var ornaments: Array[AtlasTexture] = []
static var pressures: Array[AtlasTexture] = []


static func pose(index: Pose) -> AtlasTexture:
	if figures.is_empty():
		figures = grid(FIGURE)
	return figures[index]


static func pressure(progress: float) -> AtlasTexture:
	if pressures.is_empty():
		pressures = grid(PRESSURE)
	return pressures[clampi(int(progress * pressures.size()), 0, pressures.size() - 1)]


static func detail(index: Detail) -> AtlasTexture:
	if ornaments.is_empty():
		for region in DETAILS:
			ornaments.append(region_texture(ORNAMENTS, region))
	return ornaments[index]


static func grid(sheet: Texture2D) -> Array[AtlasTexture]:
	var frames: Array[AtlasTexture] = []
	var size := sheet.get_size()
	for index in 8:
		var cell := Vector2(index % 4, index >> 2)
		var top_left := (cell * size / Vector2(4.0, 2.0)).floor()
		var bottom_right := ((cell + Vector2.ONE) * size / Vector2(4.0, 2.0)).floor()
		frames.append(region_texture(sheet, Rect2(top_left, bottom_right - top_left)))
	return frames


static func region_texture(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = region
	texture.filter_clip = true
	return texture


static func strike_pose(index: int) -> Pose:
	return THRUSTS[index]


static func coil_pose(index: int) -> Pose:
	return COILS[index]


static func punch_motion(index: int, extended: bool, effort: float) -> Vector3:
	var full: Vector3 = FOLLOW_THROUGH[index] if extended else ANTICIPATION[index]
	return full * effort


static func body_transform(face: int, time: float, opacity: float, effort: float, motion: Vector3) -> Transform2D:
	var lift := 1.0 - opacity
	var rise := -sin(time * 5.4) * 3.0 + lift * 26.0
	var at := BODY_ORIGIN + Vector2(motion.x, motion.y + rise)
	at.x *= face
	var scale := Vector2(face * (1.0 + 0.048 * effort), 1.0 + sin(time * 6.0) * 0.012 - lift * 0.15) * BODY_SCALE
	return Transform2D(face * (motion.z + 0.012 * sin(time * 3.2)), scale, 0.0, at)


static func fist(index: int, time: float) -> Vector2:
	var frame := strike_pose(index)
	var anchor: Vector2 = FIST_ANCHORS[frame] - HIP_ANCHORS[frame]
	return body_transform(1, time, 1.0, 1.0, punch_motion(index, true, 1.0)) * anchor


static func stamp(layer: CanvasItem, texture: Texture2D, at: Vector2, size: Vector2, angle: float,
		opacity: float, flip := false, tint := Color.WHITE) -> void:
	if opacity < 0.016:
		return
	layer.draw_set_transform(at, angle, Vector2(-1.0 if flip else 1.0, 1.0))
	layer.draw_texture_rect(texture, Rect2(-size * 0.5, size), false, Color(tint, opacity))
	layer.draw_set_transform(Vector2.ZERO)
