extends Node2D

const Art = preload("res://scripts/cloud_art.gd")
const Hit = preload("res://scripts/hit.gd")
const STRIKE_TIME := 0.24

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
	if age < delay:
		return
	var left := -width * 0.5
	var fade := 1.0 - (age - delay) / STRIKE_TIME
	var count := maxi(1, ceili(width / 116.0))
	var span := width / count
	for i in count:
		var x := left + (i + 0.5) * span
		draw_texture_rect(Art.cut("bolt"), Rect2(x - span * 0.58, -height, span * 1.16, height), false, Color(1, 1, 1, fade))
