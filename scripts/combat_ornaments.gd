extends RefCounted

enum Part { SEAL, WIND, WATER_PETAL, FIRE_PETAL, HUB, RIM, CORONET, GOLD_LEAF }

const SPIN_ART = preload("res://assets/vfx/spin_ornaments.png")
const WHEEL_ART = preload("res://assets/vfx/wheel_ornaments.png")
const SEGMENTS := 64
const REGIONS := [
	Rect2(123,11,595,583), Rect2(805,28,563,526),
	Rect2(110,655,628,263), Rect2(867,551,482,462),
	Rect2(190,32,440,433), Rect2(854,3,528,502),
	Rect2(182,504,465,494), Rect2(993,523,248,458),
]
static var pieces: Dictionary = {}

static func texture(part: int) -> AtlasTexture:
	if pieces.has(part):
		return pieces[part]
	var piece := AtlasTexture.new()
	piece.atlas = SPIN_ART if part < 4 else WHEEL_ART
	piece.region = REGIONS[part]
	piece.filter_clip = true
	pieces[part] = piece
	return piece

static func draw_piece(item: CanvasItem, part: int, center: Vector2, size: Vector2,
		rotation: float, tint: Color) -> void:
	if tint.a < 0.018:
		return
	item.draw_set_transform(center,rotation)
	item.draw_texture_rect(texture(part),Rect2(-size * 0.5,size),false,tint)
	item.draw_set_transform(Vector2.ZERO)

# Project a painted ring onto a moving ellipse. The same angular coordinates
# drive the artwork, its reveal, and the division around the actor.
static func draw_ring(item: CanvasItem, part: int, center: Vector2, radii: Vector2,
		tilt: float, rotation: float, reveal: float, breakup: float, tint: Color, side := 0) -> void:
	if tint.a < 0.018 or radii.x < 2.0:
		return
	var art := texture(part)
	var atlas_size := art.atlas.get_size()
	var uv_center := art.region.get_center() / atlas_size
	var uv_radius := (art.region.size * 0.5 - Vector2.ONE) / atlas_size
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in SEGMENTS:
		var angle := float(i) * TAU / SEGMENTS
		var mid := angle + PI / SEGMENTS
		var depth := sin(mid)
		if side != 0 and depth * side < 0.0:
			continue
		var sweep := fposmod(mid - rotation * 0.58,PI) / PI
		var shown := smoothstep(sweep - 0.14,sweep + 0.025,reveal)
		var scattered := 0.0
		if breakup > 0.0:
			var group := floorf(float(i) / 8.0)
			scattered = breakup * (0.38 + 0.62 * (0.5 + 0.5 * sin(group * 2.13 + tilt * 4.0)))
			shown *= 1.0 - scattered * (0.89 if i % 8 in [0,7] else 0.28)
		if shown < 0.016:
			continue
		var first := points.size()
		for end in 2:
			var turn := angle + float(end) * TAU / SEGMENTS
			var edge := Vector2.from_angle(turn) * radii
			edge *= 1.0 + 0.033 * sin(turn * 3.0 - rotation) + scattered * 0.24
			edge = edge.rotated(tilt)
			var sample := Vector2.from_angle(turn - rotation) * uv_radius
			points.append_array([center + edge * 0.37,center + edge])
			uvs.append_array([uv_center + sample * 0.37,uv_center + sample])
			var gleam := 0.89 + 0.11 * cos(turn * 2.0 + rotation * 1.2)
			var color := Color(tint,tint.a * shown * gleam)
			colors.append_array([color,color])
		indices.append_array([first,first + 1,first + 2,first + 1,first + 3,first + 2])
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(),indices,points,colors,uvs,
			PackedInt32Array(),PackedFloat32Array(),art.atlas.get_rid())
