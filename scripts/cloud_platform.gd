extends StaticBody2D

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
	set_physics_process(style == "dispersing")

func left() -> float:
	return position.x - width * 0.5

func right() -> float:
	return position.x + width * 0.5

func _physics_process(delta: float) -> void:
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

func _draw() -> void:
	var art := "deck"
	var height := clampf(width * 0.116, 38.0, 60.0)
	var tint := Color.WHITE
	match style:
		"summit":
			art = "summit"
			height = 45.0
		"left":
			tint = Color("f3e8ed")
		"right":
			tint = Color("fff2da")
		"short", "dispersing":
			art = "short"
			height = 31.0
			if style == "dispersing":
				tint = Color("e5efff")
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
