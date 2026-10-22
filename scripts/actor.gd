extends CharacterBody2D

var arena
var visual: Node2D
var sprite: Sprite2D
var hurtbox: Area2D
var group = "hero"
var facing = 1
var hp = 1
var dead = false
var flash = 0.0
var clock = 0.0
var art_scale = 0.5
var current_pose = ""

func build_actor(size: Vector2, center: Vector2, body_layer: int, hurt_layer: int) -> void:
	collision_layer = body_layer
	collision_mask = 1
	var body_shape = CollisionShape2D.new()
	var rectangle = RectangleShape2D.new()
	rectangle.size = size
	body_shape.shape = rectangle
	body_shape.position = center
	add_child(body_shape)
	hurtbox = Area2D.new()
	hurtbox.name = "HurtBox"
	hurtbox.collision_layer = hurt_layer
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	var hurt_shape = CollisionShape2D.new()
	hurt_shape.shape = rectangle.duplicate()
	hurt_shape.position = center
	hurtbox.add_child(hurt_shape)
	add_child(hurtbox)
	visual = Node2D.new()
	visual.name = "Visual"
	add_child(visual)
	sprite = Sprite2D.new()
	sprite.centered = false
	var anchor = DB.art.actors[group].anchor_px
	sprite.position = -Vector2(anchor[0], anchor[1])
	visual.add_child(sprite)
	art_scale = DB.art.actors[group].world_scale
	pose("idle" if group != "moth" else "fly_up")

func pose(frame: String) -> void:
	if current_pose != frame:
		current_pose = frame
		sprite.texture = DB.pose(group, frame)
	visual.scale = Vector2(art_scale * facing, art_scale)

func animate(delta: float) -> void:
	clock += delta
	flash = maxf(0, flash - delta)
	sprite.modulate = Color(2.8, 2.5, 1.6) if flash > 0 else Color.WHITE
	visual.position.y = sin(clock * 5) * 1.2
	queue_redraw()

func die_visual() -> void:
	dead = true
	hurtbox.set_deferred("collision_layer", 0)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(visual, "modulate:a", 0.0, 0.45)
	tween.tween_property(visual, "position:y", 18.0, 0.45)
	tween.chain().tween_callback(queue_free)
