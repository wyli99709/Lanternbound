extends CharacterBody2D

const Art = preload("res://scripts/cloud_art.gd")
const Hit = preload("res://scripts/hit.gd")
const PixelHpBar = preload("res://scripts/pixel_hp_bar.gd")

var arena
var kind: String
var group := "ground"
var hp: int
var max_hp: int
var dead := false
var mark_time := 0.0
var bursts := 0
var facing := -1
var art_scale := 1.0
var sprite: Sprite2D
var hurtbox: Area2D
var clock := 0.0
var flash := 0.0
var display_hp: float = 0.0
var bar_hit_age := 1.0
var bar_trail_start := 0.0

func build(body_size: Vector2, hurt_size: Vector2, world_collision: bool) -> void:
	max_hp = hp
	display_hp = hp
	collision_layer = 4
	collision_mask = 1 if world_collision else 0
	platform_floor_layers = 1 if world_collision else 0
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING
	add_child(rectangle(body_size))
	hurtbox = Area2D.new()
	hurtbox.name = "HurtBox"
	hurtbox.collision_layer = 16
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	hurtbox.add_child(rectangle(hurt_size))
	add_child(hurtbox)
	sprite = Sprite2D.new()
	sprite.centered = false
	add_child(sprite)

func rectangle(size: Vector2) -> CollisionShape2D:
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collider.shape = shape
	collider.position.y = -size.y * 0.5
	return collider

func advance_feedback(delta: float) -> void:
	clock += delta
	mark_time = maxf(0, mark_time - delta)
	flash = maxf(0, flash - delta)
	if is_instance_valid(arena.combat_hud_fx):
		bar_hit_age += delta
		display_hp = lerpf(bar_trail_start, float(hp), smoothstep(0.42, 0.85, bar_hit_age))
	else:
		display_hp = move_toward(display_hp, float(hp), delta * maxf(40.0, float(max_hp) * 3.0))

func present(pose: String, authored_facing: int) -> void:
	Art.pose(sprite, kind, pose)
	sprite.scale = Vector2(art_scale * facing * authored_facing, art_scale)
	sprite.modulate = Color(1.9, 1.55, 1.2) if flash > 0.0 else Color.WHITE
	if flash > 0.0 and not dead: sprite.scale *= Vector2(1.035,0.97)
	queue_redraw()

func take_damage(amount: int, direction: int = 1, knock: float = 0.0, burst: bool = false) -> bool:
	if dead:
		return false
	var damage := damage_received(amount)
	if damage <= 0:
		return false
	var previous_hp := hp
	hp = maxi(0, hp - damage)
	if hp < previous_hp and is_instance_valid(arena.combat_hud_fx):
		bar_trail_start = maxf(display_hp, float(previous_hp))
		display_hp = bar_trail_start
		bar_hit_age = 0.0
	flash = 0.12
	var text_height := -261.0 if group == "boss" else -136.0
	if not is_instance_valid(arena.combat_hud_fx):
		arena.popup(position + Vector2(-18, text_height), str(damage), Color("fff1a7"))
	if hp == 0:
		dead = true
		hurtbox.set_deferred("collision_layer", 0)
		arena.enemy_defeated(self)
		var fade := create_tween().set_parallel(true)
		fade.tween_property(self, "modulate:a", 0.0, 0.42)
		fade.tween_property(sprite, "position:y", -13.0, 0.42)
		fade.chain().tween_callback(queue_free)
	else:
		react_to_hit(direction, knock, burst)
	queue_redraw()
	return true

func draw_segmented_bar(bar_size: Vector2, height: float, opacity: float = 1.0) -> void:
	PixelHpBar.draw(self, bar_size, height, float(hp), display_hp, float(max_hp), bar_hit_age, opacity)

func damage_received(amount: int) -> int:
	return amount

func react_to_hit(_direction: int, _knock: float, _burst: bool) -> void:
	pass
