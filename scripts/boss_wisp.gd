extends Node2D

## Hand-painted floating soul wisp summoned by Bamboo Guardian.

const WISP_SHEET := "assets/vfx/boss/boss_wisp_sheet.png"
const POP_SHEET := "assets/vfx/boss/boss_wisp_pop_sheet.png"
const LOOP_DURATION := 3.2
const POP_DURATION := 0.28
const GLOW := Color("4fe0c8")
const PALE := Color("a8fff0")

var boss
var arena
var origin := Vector2.ZERO
var anchor_pos := Vector2.ZERO
var flee_vel := Vector2.ZERO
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
var sprite: Sprite2D
var pop_sprite: Sprite2D

func _ready() -> void:
	z_index = 7
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	hurtbox = Area2D.new()
	hurtbox.name = "HurtBox"
	hurtbox.collision_layer = 16
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(38, 40)
	collider.shape = shape
	hurtbox.add_child(collider)
	add_child(hurtbox)

	sprite = Sprite2D.new()
	sprite.texture = DB.texture(WISP_SHEET)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.hframes = 4
	sprite.vframes = 1
	sprite.offset = Vector2(0.0, -24.0)
	sprite.scale = Vector2.ONE * 0.29
	add_child(sprite)

	pop_sprite = Sprite2D.new()
	pop_sprite.texture = DB.texture(POP_SHEET)
	pop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pop_sprite.hframes = 4
	pop_sprite.vframes = 1
	pop_sprite.scale = Vector2.ONE * 0.34
	pop_sprite.visible = false
	add_child(pop_sprite)

	position = origin
	anchor_pos = origin
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	if dead and not draining:
		death_age += delta
		var frame_idx := mini(3, floori(death_age / (POP_DURATION / 4.0)))
		pop_sprite.frame = frame_idx
		pop_sprite.modulate.a = 1.0 - smoothstep(0.18, POP_DURATION, death_age)
		if death_age >= POP_DURATION:
			queue_free()
			return
		queue_redraw()
		return
	var t := fposmod(age + seed, LOOP_DURATION)
	var angle := t / LOOP_DURATION * TAU
	var drift := Vector2(18.0 * sin(angle), -9.0 * sin(angle * 2.0))
	if not draining:
		update_flee_motion(delta)
		position = anchor_pos + drift
		sprite.frame = int(floor((age + seed) * 8.0)) % 4
		var speed_x := flee_vel.x + (18.0 * TAU / LOOP_DURATION) * cos(angle)
		sprite.rotation = clampf(-speed_x / 380.0, -0.22, 0.22)
		if absf(flee_vel.x) > 15.0:
			sprite.flip_h = flee_vel.x > 0.0
	else:
		drain_age += delta
		position = position.lerp(origin, minf(1.0, drain_age / 0.24))
		sprite.frame = int(floor((age + seed) * 10.0)) % 4
		sprite.modulate.a = 1.0 - smoothstep(0.0, 0.34, drain_age)
		sprite.scale = Vector2.ONE * 0.29 * (1.0 - 0.35 * clampf(drain_age / 0.34, 0.0, 1.0))
		if drain_age >= 0.34:
			queue_free()
			return
	queue_redraw()

func update_flee_motion(delta: float) -> void:
	var min_x := origin.x - 420.0
	var max_x := origin.x + 420.0
	if is_instance_valid(arena):
		min_x = float(arena.bounds.x) + 64.0
		max_x = float(arena.bounds.y) - 64.0
		if max_x <= min_x + 40.0:
			min_x = origin.x - 360.0
			max_x = origin.x + 360.0
	var floor_y := float(DB.level.get("floor_y", 620.0))
	var min_y := floor_y - 165.0
	var max_y := floor_y - 52.0
	var desired := Vector2.ZERO
	if is_instance_valid(arena) and is_instance_valid(arena.player):
		var player_node: Node2D = arena.player
		var target: Vector2 = player_node.global_position + Vector2(0.0, -64.0)
		var away: Vector2 = anchor_pos - target
		var dist: float = away.length()
		var flee_x: float = 1.0 if (away.x > 8.0 or (absf(away.x) <= 8.0 and seed >= 1.0)) else -1.0
		var cornered_left: bool = anchor_pos.x <= min_x + 42.0 and flee_x < 0.0
		var cornered_right: bool = anchor_pos.x >= max_x - 42.0 and flee_x > 0.0
		var speed: float = 145.0 if dist < 160.0 else (96.0 if dist < 340.0 else 42.0)
		if (cornered_left or cornered_right) and dist < 210.0:
			flee_x = 1.0 if anchor_pos.x < (min_x + max_x) * 0.5 else -1.0
			desired.y = (min_y - anchor_pos.y) * 2.4
		else:
			var target_y: float = clampf(target.y - (70.0 if dist < 200.0 else 45.0), min_y, max_y)
			desired.y = (target_y - anchor_pos.y) * 1.4
		desired.x = flee_x * speed
	flee_vel = flee_vel.lerp(desired, minf(1.0, delta * 5.0))
	anchor_pos.x = clampf(anchor_pos.x + flee_vel.x * delta, min_x, max_x)
	anchor_pos.y = clampf(anchor_pos.y + flee_vel.y * delta, min_y, max_y)

func take_damage(amount: int, _direction: int = 1, _knock: float = 0.0, _burst: bool = false) -> bool:
	if dead or draining or amount <= 0:
		return false
	dead = true
	hp = 0
	death_age = 0.0
	hurtbox.set_deferred("collision_layer", 0)
	sprite.visible = false
	pop_sprite.visible = true
	pop_sprite.frame = 0
	if is_instance_valid(boss) and boss.has_method("on_boss_wisp_killed"):
		boss.on_boss_wisp_killed(self)
	queue_redraw()
	return true

func begin_drain() -> void:
	if dead or draining:
		return
	draining = true
	origin = position
	hurtbox.set_deferred("collision_layer", 0)
	drain_age = 0.0
	queue_redraw()

func _draw() -> void:
	var alpha := 1.0 if not draining else 1.0 - smoothstep(0.0, 0.34, drain_age)
	if dead and not draining:
		alpha = 1.0 - smoothstep(0.0, POP_DURATION, death_age)
	if alpha <= 0.0:
		return
	var pulse := 0.85 + 0.15 * sin((age + seed) * 5.0)
	draw_circle(Vector2.ZERO, 26.0 * pulse, Color(GLOW, alpha * 0.14))
	draw_circle(Vector2.ZERO, 15.0 * pulse, Color(PALE, alpha * 0.16))
