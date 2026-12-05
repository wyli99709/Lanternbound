extends Node2D

const Art = preload("res://scripts/cloud_art.gd")
const Hit = preload("res://scripts/hit.gd")
const BladeVFX = preload("res://scripts/cloud_wind_blade_vfx.gd")

var arena
var owner_actor: Node2D
var direction := Vector2.RIGHT
var kind := "orb"
var damage := 20
var speed := 365.0
var lifetime := 1.75
var hit: Hit
var blade_vfx
var blade_cast_serial := -1
var cancelled := false

func _ready() -> void:
	z_index = 2
	rotation = direction.angle()
	hit = Hit.new(Vector2(140, 34) if kind == "blade" else Vector2(32, 28), 8)
	if kind == "blade":
		blade_vfx = BladeVFX.new()
		blade_vfx.shot = self
		add_child(blade_vfx)

func cancel() -> void:
	if cancelled:
		return
	cancelled = true
	hide()
	queue_free()

func _physics_process(delta: float) -> void:
	lifetime -= delta
	if arena.player.dead or arena.cutscene_active or not is_instance_valid(owner_actor) or owner_actor.dead:
		cancel()
		return
	if lifetime <= 0.0:
		if kind == "blade":
			blade_vfx.finish(false,global_position)
		cancel()
		return
	if kind == "blade" and is_instance_valid(blade_vfx.controller) and blade_vfx.controller.cast_serial != blade_cast_serial:
		cancel()
		return
	var next := global_position + direction * speed * delta
	if kind == "orb":
		var ray := PhysicsRayQueryParameters2D.create(global_position, next, 1)
		if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			cancel()
			return
	global_position = next
	if kind == "blade":
		blade_vfx.sync(delta)
	var impact := global_position + direction * (32.0 if kind == "blade" else 10.0)
	for target in hit.targets(self, impact):
		var damaged: bool = target.take_damage(damage, 1 if direction.x >= 0.0 else -1)
		if kind == "blade":
			var contact := Vector2(target.global_position.x-direction.x*13.0,global_position.y)
			blade_vfx.finish(damaged,contact)
			if damaged:
				GameAudio.play_sfx(&"boss_hit")
		if damaged and kind == "orb":
			GameAudio.play_sfx(&"mob_hit")
		cancel()

func _draw() -> void:
	if kind == "blade":
		return
	var rect := Rect2(-102, -21, 209, 42) if kind == "blade" else Rect2(-47, -19, 78, 38)
	draw_texture_rect(Art.cut(kind), rect, false)
