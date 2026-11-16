extends Node2D

const Art = preload("res://scripts/cloud_art.gd")
const Hit = preload("res://scripts/hit.gd")

var arena
var owner_actor: Node2D
var direction := Vector2.RIGHT
var kind := "orb"
var damage := 20
var speed := 365.0
var lifetime := 1.75
var hit: Hit

func _ready() -> void:
	z_index = 2
	rotation = direction.angle()
	hit = Hit.new(Vector2(140, 34) if kind == "blade" else Vector2(32, 28), 8)

func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0 or arena.player.dead or arena.cutscene_active or not is_instance_valid(owner_actor) or owner_actor.dead:
		queue_free()
		return
	var next := global_position + direction * speed * delta
	if kind == "orb":
		var ray := PhysicsRayQueryParameters2D.create(global_position, next, 1)
		if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			queue_free()
			return
	global_position = next
	var impact := global_position + direction * (32.0 if kind == "blade" else 10.0)
	for target in hit.targets(self, impact):
		var damaged: bool = target.take_damage(damage, 1 if direction.x >= 0.0 else -1)
		if damaged and kind == "orb":
			GameAudio.play_sfx(&"mob_hit")
		queue_free()

func _draw() -> void:
	var rect := Rect2(-102, -21, 209, 42) if kind == "blade" else Rect2(-47, -19, 78, 38)
	draw_texture_rect(Art.cut(kind), rect, false)
