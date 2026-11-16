extends Node2D

const Art = preload("res://scripts/cloud_art.gd")
const Hit = preload("res://scripts/hit.gd")
const STRIKE_TIME := 0.24
const INK := Color("51356d")
const GOLD := Color("ffd783")

var arena
var owner_actor: Node2D
var kind := "thunder"
var width: float
var height: float
var delay: float
var damage: int
var age := 0.0
var hit: Hit

func _ready() -> void:
	z_index = 2
	hit = Hit.new(Vector2(width, height), 8)

func _physics_process(delta: float) -> void:
	age += delta
	if arena.player.dead or arena.cutscene_active or not is_instance_valid(owner_actor) or owner_actor.dead:
		queue_free()
		return
	if age >= delay + STRIKE_TIME:
		queue_free()
		return
	if age >= delay:
		for target in hit.targets(self, global_position + Vector2(0, -height * 0.5)):
			target.take_damage(damage, 1 if target.position.x >= position.x else -1)
	queue_redraw()

func _draw() -> void:
	var p := clampf(age / delay, 0.0, 1.0)
	var left := -width * 0.5
	var right := width * 0.5
	var floor_mark := Rect2(left, -8, width, 11)
	if age >= delay:
		var fade := 1.0 - (age - delay) / STRIKE_TIME
		draw_rect(Rect2(left, -height, width, height), Color(INK, 0.37 * fade))
		draw_rect(floor_mark, Color(GOLD, fade))
		var count := maxi(1, ceili(width / 116.0))
		var span := width / count
		for i in count:
			var x := left + (i + 0.5) * span
			draw_texture_rect(Art.cut("bolt"), Rect2(x - span * 0.58, -height, span * 1.16, height), false, Color(1, 1, 1, fade))
		return
	draw_rect(floor_mark, Color(INK, 0.78))
	draw_rect(Rect2(left, -9, width * p, 4), GOLD)
	if kind == "hoof":
		draw_set_transform(Vector2(0, -5), 0.0, Vector2(1, 0.28))
		draw_circle(Vector2.ZERO, right, Color(INK, 0.26 + p * 0.28), true, -1, true)
		draw_arc(Vector2.ZERO, right, 0, TAU, 32, GOLD, 3.0, true)
		for side in [-1, 1]:
			var toe := Vector2(side * 13, -3)
			draw_arc(toe, 12, 0, TAU, 18, Color(GOLD, 0.6 + p * 0.4), 4.0, true)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_rect(Rect2(left, -height, width, height), Color(INK, 0.14 + p * 0.12))
		for x in [left, right]:
			draw_dashed_line(Vector2(x, 0), Vector2(x, -height), Color(INK, 0.88), 2.0, 13.0)
		var x_step := 36.0
		for i in ceili(width / x_step):
			var x := left + i * x_step + fposmod(age * 52.0, x_step)
			if x < right:
				draw_line(Vector2(x, -26), Vector2(maxf(left, x - 12.0), -10), Color(GOLD, 0.43), 2.0, true)
