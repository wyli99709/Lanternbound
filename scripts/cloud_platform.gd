extends AnimatableBody2D

const Art = preload("res://scripts/cloud_art.gd")
const HOLD_TIME := 1.0
const THIN_TIME := 0.30
const RETURN_TIME := 2.0

var arena
var style: String
var width: float
var state := "solid"
var weight_time := 0.0
var collider: CollisionShape2D
var motion_min_x := 0.0
var motion_max_x := 0.0
var motion_period := 14.0
var motion_time := 0.0
var clock := 0.0

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 16)
	collider = CollisionShape2D.new()
	collider.shape = shape
	collider.position.y = shape.size.y * 0.5
	collider.one_way_collision = true
	collider.one_way_collision_margin = 5.0
	add_child(collider)
	z_index = -1
	process_physics_priority = -10
	set_physics_process(style in ["dispersing", "moving"])

func left() -> float:
	return position.x - width * 0.5

func right() -> float:
	return position.x + width * 0.5

func _physics_process(delta: float) -> void:
	clock += delta
	if style == "moving":
		motion_time = fposmod(motion_time + delta, motion_period)
		# Smooth turns keep footing stable. Motion is independent of occupancy.
		var travel := (1.0 - cos(motion_time / motion_period * TAU)) * 0.5
		position.x = lerpf(motion_min_x, motion_max_x, travel)
		queue_redraw()
		return
	match state:
		"solid":
			if weight_time > 0.0 or arena.floor_platform(arena.player) == self:
				weight_time += delta
				if weight_time >= HOLD_TIME:
					state = "thinning"
					weight_time = 0.0
		"thinning":
			weight_time += delta
			if weight_time >= THIN_TIME:
				state = "dispersed"
				weight_time = 0.0
				collider.set_deferred("disabled", true)
		"dispersed":
			weight_time += delta
			if weight_time >= RETURN_TIME:
				state = "solid"
				weight_time = 0.0
				collider.set_deferred("disabled", false)
	queue_redraw()

func visual_height() -> float:
	# Keep headroom after reducing tier heights, with the painted top on the collider.
	if style == "summit":
		return 45.0
	if style == "short" or (style == "dispersing" and width < 230.0):
		return 35.0
	return clampf(width * 0.10, 40.0, 42.0)

func _draw() -> void:
	var art := "deck"
	var height := visual_height()
	var tint := Color.WHITE
	match style:
		"summit":
			art = "summit"
		"left":
			tint = Color("f3e8ed")
		"right":
			tint = Color("fff2da")
		"short", "dispersing":
			if width < 230.0:
				art = "short"
		"moving":
			tint = Color("e1faf4")
	if state == "thinning":
		var fraction := weight_time / THIN_TIME
		height *= lerpf(1.0, 0.55, fraction)
		tint.a = lerpf(1.0, 0.29, fraction)
	if state != "dispersed":
		if style == "right":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		draw_texture_rect(Art.cut(art), Rect2(-width * 0.5, -2, width, height), false, tint)
		draw_set_transform(Vector2.ZERO)
	if style == "dispersing":
		# Only the condensed deck has a continuous solid rim. The drifting wisps sit below it.
		var alpha := 0.21 if state == "solid" else 0.45
		var drift := 44.0 * weight_time if state != "solid" else 0.0
		draw_texture_rect(Art.cut("mist"), Rect2(-width * 0.56 + drift, 15, width * 0.92, 28), false, Color(1, 1, 1, alpha))
		if state == "dispersed":
			draw_texture_rect(Art.cut("mist"), Rect2(-width * 0.45 - drift, 27, width * 0.74, 21), false, Color(1, 1, 1, 0.24))
		draw_dispersing_mark()
	elif style == "moving":
		draw_moving_mark(height)

func draw_dispersing_mark() -> void:
	var active := weight_time > 0.0 or state != "solid"
	var progress := clampf(weight_time / (HOLD_TIME + THIN_TIME), 0.0, 1.0)
	if state == "thinning":
		progress = (HOLD_TIME + weight_time) / (HOLD_TIME + THIN_TIME)
	var ink := Color("7be4ed")
	if active:
		ink = Color("ffc078") if state == "solid" else Color("ff8267")
	var alpha := 0.85 + sin(clock * (25.0 if state == "thinning" else 4.0)) * 0.15
	if state == "dispersed":
		ink = Color("a6e8ec")
		alpha = 0.32
	ink.a = alpha
	# Keep the painted rim clean; only the cloud seal and beads signal dispersal.
	var badge := PackedVector2Array([Vector2(0, 9), Vector2(14, 21), Vector2(0, 33), Vector2(-14, 21)])
	draw_colored_polygon(badge, Color(0.07, 0.19, 0.27, alpha * 0.9))
	for offset in [-5.0, 2.0]:
		draw_polyline(PackedVector2Array([Vector2(-7, 18 + offset), Vector2(-2, 21 + offset), Vector2(2, 18 + offset), Vector2(7, 21 + offset)]), ink, 2.0, true)
	# Six beads drain immediately on contact, including the one-second solid hold.
	for i in 6:
		var x := (i - 2.5) * 12.0
		var filled := state != "dispersed" and float(i + 1) / 6.0 > progress
		draw_circle(Vector2(x, visual_height() - 7.0), 2.5, ink if filled else Color(0.13, 0.23, 0.31, alpha * 0.65), true, -1, true)

func draw_moving_mark(height: float) -> void:
	var ink := Color("8cddd9")
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - 39.0)
		var y := height * 0.43
		draw_polyline(PackedVector2Array([Vector2(x - side * 8, y - 6), Vector2(x, y), Vector2(x - side * 8, y + 6)]), Color("315967"), 5.0, true)
		draw_polyline(PackedVector2Array([Vector2(x - side * 8, y - 6), Vector2(x, y), Vector2(x - side * 8, y + 6)]), ink, 2.0, true)
	var drift := sin(motion_time / motion_period * TAU) * 24.0
	draw_texture_rect(Art.cut("mist"), Rect2(-width * 0.42 - drift, height - 5, width * 0.84, 23), false, Color(0.73, 0.95, 0.97, 0.32))
