extends Node2D
## PixelFX originals baked by tools/bake_pixel_hit_fx.mjs.
## Source: pixfang.online/fx/src/fx/impacts/{hit-spark,crit-hit}.js
## The upstream effects adapt Sprite Fusion impact by Hugo Duprez (MIT).

const LIGHT_SHEET = preload("res://assets/vfx/pixelfx_light.png")
const HEAVY_SHEET = preload("res://assets/vfx/pixelfx_heavy.png")
const MAX_HITS := 12
const FPS := 60
const COLUMNS := 8

class Impact:
	var age := 0.0
	var lifetime := 0.0
	var center: Vector2
	var facing: int
	var heavy: bool
	var zoom: float
	var target: WeakRef
	var local_center: Vector2

var impacts: Array[Impact] = []

func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)

func emit(target: Node2D, direction: int, heavy: bool) -> void:
	if impacts.size() >= MAX_HITS:
		impacts.pop_front()
	var effect := Impact.new()
	effect.heavy = heavy
	effect.lifetime = 0.9 if heavy else 0.5
	effect.facing = -1 if direction < 0 else 1
	effect.target = weakref(target)
	var body_size := Vector2(40, 84)
	var hurtbox := target.get_node_or_null("HurtBox")
	if hurtbox != null and hurtbox.get_child_count() > 0:
		var collider := hurtbox.get_child(0) as CollisionShape2D
		if collider != null and collider.shape is RectangleShape2D:
			effect.local_center = target.to_local(collider.global_position)
			body_size = collider.shape.size
	else:
		effect.local_center = Vector2(0, -42)
	effect.center = to_local(target.to_global(effect.local_center))
	if heavy:
		effect.zoom = clampf(body_size.y / 48.0, 1.55, 2.25)
	else:
		effect.zoom = 4.0
		effect.center.x += (body_size.x * 0.5 + 18.0) * effect.facing
	impacts.append(effect)
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	for index in range(impacts.size() - 1, -1, -1):
		var effect := impacts[index]
		effect.age += delta
		if effect.age >= effect.lifetime:
			impacts.remove_at(index)
		elif effect.heavy:
			var target := effect.target.get_ref() as Node2D
			if is_instance_valid(target):
				effect.center = to_local(target.to_global(effect.local_center))
	queue_redraw()
	set_process(not impacts.is_empty())

func _draw() -> void:
	for effect in impacts:
		var size := Vector2(216, 136) if effect.heavy else Vector2(136, 80)
		var origin := Vector2(84, 80) if effect.heavy else Vector2(44, 44)
		var frame := mini(int(effect.age * FPS), 53 if effect.heavy else 29)
		@warning_ignore("integer_division")
		var row := frame / COLUMNS
		var region := Rect2(Vector2(frame % COLUMNS, row) * size, size)
		draw_set_transform(effect.center, 0.0, Vector2(effect.facing, 1) * effect.zoom)
		draw_texture_rect_region(HEAVY_SHEET if effect.heavy else LIGHT_SHEET, Rect2(-origin, size), region)
