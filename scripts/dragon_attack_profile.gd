extends RefCounted
## Shared by damage tests, warning footprints and the visible water body.
const PEARL_RADIUS = 42.0
const PEARL_BLAST_RADIUS = 112.0
const JET_NEAR_HALF_HEIGHT = 16.0
const JET_FAR_HALF_HEIGHT = 76.0
const COLUMN_WIDTH = 140.0
const COLUMN_HEIGHT = 350.0
const WAVE_OUTLINE = [Vector2(-95,20),Vector2(-90,-40),Vector2(10,-135),Vector2(60,-140),Vector2(95,-80),Vector2(95,20)]

static func polygon_hits_rect(points: PackedVector2Array, rect: Rect2) -> bool:
	var hurt = PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)])
	return not Geometry2D.intersect_polygons(points,hurt).is_empty()

static func circle_hits_rect(center: Vector2, radius: float, rect: Rect2) -> bool:
	var nearest = Vector2(clampf(center.x,rect.position.x,rect.end.x),clampf(center.y,rect.position.y,rect.end.y))
	return center.distance_squared_to(nearest)<=radius*radius
