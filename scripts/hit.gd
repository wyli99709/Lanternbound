extends RefCounted

var attack_id: int
var hit_ids: Dictionary = {}
var detonated: Dictionary = {}
var mask: int
var shape: RectangleShape2D

func _init(size: Vector2, target_mask: int) -> void:
	attack_id = get_instance_id()
	mask = target_mask
	shape = RectangleShape2D.new()
	shape.size = size

func targets(source: Node2D, center: Vector2) -> Array:
	var query = PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, center)
	query.collision_mask = mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var found: Array = []
	for result in source.get_world_2d().direct_space_state.intersect_shape(query, 32):
		var target = result.collider.get_parent()
		var id = target.get_instance_id()
		if not hit_ids.has(id) and not target.dead:
			hit_ids[id] = true
			found.append(target)
	return found

func next_pass() -> void:
	hit_ids.clear()
