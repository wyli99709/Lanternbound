extends Node2D

const VFX = preload("res://scripts/vfx_art.gd")
const HIT_MASK := 1 | 16

var arena: Node2D
var owner_actor: CharacterBody2D
var direction := Vector2.RIGHT
var damage: int
var speed: float
var max_range: float
var ground_aim_depth := 0.0
var remaining_distance: float
var remaining_lifetime: float

func _ready() -> void:
	rotation = direction.angle()
	z_index = 3
	remaining_distance = max_range
	remaining_lifetime = max_range / speed
	if can_fly():
		# The rendered bow extends beyond the collision body. Check the path to
		# its tip as well so nearby hurtboxes and walls still stop this shot.
		var centerline := Vector2(owner_actor.global_position.x, global_position.y)
		check_segment(centerline, global_position)
	else:
		queue_free()

func _physics_process(delta: float) -> void:
	if not can_fly():
		queue_free()
		return
	var distance := minf(remaining_distance, speed * minf(delta, remaining_lifetime))
	var destination := global_position + direction * distance
	if distance > 0.0 and check_segment(global_position, destination):
		return
	global_position = destination
	remaining_lifetime -= delta
	remaining_distance -= distance
	if remaining_lifetime <= 0.0 or remaining_distance <= 0.0:
		queue_free()

func can_fly() -> bool:
	return not is_queued_for_deletion() and is_instance_valid(arena) and not arena.is_queued_for_deletion() \
		and is_instance_valid(owner_actor) and not owner_actor.dead and not arena.cutscene_active and not arena.victory_finished

func check_segment(start: Vector2, finish: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var result := {}
	var nearest := INF
	# At the standing bow's height the tip can graze over the short ground
	# enemies. Sweep below the centerline while preserving the drawn muzzle.
	var lanes := 3 if ground_aim_depth > 0.0 else 0
	for lane in range(lanes + 1):
		var offset := Vector2.DOWN * ground_aim_depth * lane / maxf(1, lanes)
		var ray := PhysicsRayQueryParameters2D.create(start + offset, finish + offset, HIT_MASK)
		ray.collide_with_areas = true
		ray.hit_from_inside = true
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			continue
		var travel := absf(hit.position.x - start.x)
		if travel < nearest or (is_equal_approx(travel, nearest) and hit.collider is PhysicsBody2D):
			nearest = travel
			result = hit
	if result.is_empty():
		return false
	queue_free()
	var collider = result.collider
	if collider is Area2D:
		var target = collider.get_parent()
		if is_instance_valid(target) and target.has_method("take_damage") and not target.dead:
			var previous_hp: int = target.hp
			var facing := int(signf(direction.x))
			target.take_damage(damage, facing)
			if target.hp < previous_hp:
				Session.note_hit()
				GameAudio.play_sfx(&"hit_1")
				VFX.emit(arena, arena.to_local(result.position), "impact", facing, 0.7)
	return true

func _draw() -> void:
	draw_line(Vector2(-53, 0), Vector2(-10, 0), Color(0.59, 0.83, 0.92, 0.5), 4.0, true)
	draw_line(Vector2(-34, 0), Vector2(-3, 0), Color("325667"), 4.0, true)
	draw_line(Vector2(-33, 0), Vector2(-3, 0), Color("e4cf9e"), 2.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(-10, -4), Vector2(-8, 0), Vector2(-10, 4)]), Color("e9faff"))
	draw_colored_polygon(PackedVector2Array([Vector2(-24, 0), Vector2(-35, -4), Vector2(-32, 0), Vector2(-35, 4)]), Color("9fc9d8"))
