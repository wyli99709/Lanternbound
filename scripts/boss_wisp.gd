extends Node2D

## A small, hittable spirit adapted from PixelFX's wisp motion language.

const LOOP_DURATION := 3.2
const GLOW := Color("4fe0c8")
const PALE := Color("a8fff0")
const WHITE := Color("ffffff")
const DEEP := Color("0f3d52")

var boss
var arena
var origin := Vector2.ZERO
var seed := 0.0
var age := 0.0
var dead := false
var draining := false
var drain_age := 0.0
var death_age := 0.0
var group := "boss_wisp"
var hp := 1
var max_hp := 1
var mark_time := 0.0
var bursts := 0
var hurtbox: Area2D

func _ready() -> void:
	z_index = 7
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hurtbox = Area2D.new()
	hurtbox.name = "HurtBox"
	hurtbox.collision_layer = 16
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(24, 24)
	collider.shape = shape
	hurtbox.add_child(collider)
	add_child(hurtbox)
	position = origin
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	if dead and not draining:
		death_age += delta
		if death_age >= 0.22:
			queue_free()
			return
	var t := fposmod(age + seed, LOOP_DURATION)
	var angle := t / LOOP_DURATION * TAU
	var drift := Vector2(34.0 * sin(angle), -10.0 * sin(angle * 2.0))
	if not draining:
		position = origin + drift
	else:
		drain_age += delta
		position = position.lerp(origin, minf(1.0, drain_age / 0.24))
		if drain_age >= 0.34:
			queue_free()
	queue_redraw()

func take_damage(amount: int, _direction: int = 1, _knock: float = 0.0, _burst: bool = false) -> bool:
	if dead or draining or amount <= 0:
		return false
	dead = true
	hp = 0
	hurtbox.set_deferred("collision_layer", 0)
	if is_instance_valid(boss) and boss.has_method("on_boss_wisp_killed"):
		boss.on_boss_wisp_killed(self)
	queue_redraw()
	return true

func begin_drain() -> void:
	if dead or draining:
		return
	draining = true
	hurtbox.set_deferred("collision_layer", 0)
	drain_age = 0.0
	queue_redraw()

func _draw() -> void:
	var t := fposmod(age + seed, LOOP_DURATION)
	var angle := t / LOOP_DURATION * TAU
	var speed_x := (34.0 * TAU / LOOP_DURATION) * cos(angle)
	var speed_y := (-20.0 * TAU / LOOP_DURATION) * cos(angle * 2.0)
	var lean := clampf(-speed_x / 80.0, -0.9, 0.9)
	var stretch := clampf(speed_y / 120.0, -0.3, 0.4)
	var alpha := 1.0 if not draining else 1.0 - smoothstep(0.0, 0.34, drain_age)
	if dead and not draining:
		alpha = 1.0 - smoothstep(0.0, 0.22, death_age)
	if alpha <= 0.0:
		return
	draw_circle(Vector2(lean * 3.0, -6.0), 28.0, Color(GLOW, alpha * 0.10))
	draw_circle(Vector2.ZERO, 15.0, Color(GLOW, alpha * 0.16))
	for i in 7:
		var spark_angle := age * (2.0 + i * 0.07) + i * 0.91
		var spark_radius := 15.0 + fposmod(i * 11.0 + age * 17.0, 18.0)
		var spark := Vector2(cos(spark_angle) * spark_radius, sin(spark_angle) * spark_radius - 12.0)
		draw_line(spark - Vector2(0, 2), spark + Vector2(0, 2), Color(PALE, alpha * 0.65), 1.0, true)
	for tongue_index in 3:
		var height := (18.0 + tongue_index * 4.0) * (1.0 + stretch)
		var bend := lean * height * 0.9 + sin(age * 7.0 + tongue_index * 1.7) * 2.0
		var tail := PackedVector2Array()
		for step in 6:
			var u := float(step) / 5.0
			tail.append(Vector2((tongue_index - 1) * 3.5 + bend * u, -4.0 - height * u))
		draw_polyline(tail, Color(PALE if tongue_index == 1 else GLOW, alpha * 0.84), 2.0, true)
	draw_circle(Vector2.ZERO, 9.0, Color(DEEP, alpha))
	draw_circle(Vector2.ZERO, 7.5, Color(GLOW, alpha))
	draw_circle(Vector2(0, -1), 3.2, Color(WHITE, alpha * 0.95))
	draw_rect(Rect2(-4, -2, 2, 4), Color(DEEP, alpha))
	draw_rect(Rect2(2, -2, 2, 4), Color(DEEP, alpha))
	draw_rect(Rect2(-1, 3, 2, 2), Color(DEEP, alpha * 0.9))
	draw_circle(Vector2(0, -1), 13.0, Color(PALE, alpha * 0.10))
