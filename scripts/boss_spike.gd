extends Node2D

## Erupting bamboo spike wave segment spawned by Bamboo Guardian's overhead slam.

const Hit = preload("res://scripts/hit.gd")

const SPIKE_TEX := "assets/vfx/boss/bamboo_spike_wave_sheet.png"
const FRAME_TIMES := [0.14, 0.25, 0.44, 0.62]
const HIT_START := 0.14
const HIT_END := 0.42
const SPRITE_SCALE := 0.34
const HITBOX_SIZE := Vector2(58, 66)

var arena
var owner_actor
var target_pos := Vector2.ZERO
var facing := 1
var damage := 16
var delay := 0.0

var active_started := false
var age := 0.0
var hit: Hit
var sprite: Sprite2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 5
	global_position = target_pos
	hit = Hit.new(HITBOX_SIZE, 8)
	sprite = Sprite2D.new()
	sprite.texture = DB.texture(SPIKE_TEX)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.hframes = 4
	sprite.vframes = 1
	sprite.centered = false
	sprite.offset = Vector2(-160.0, -428.0)
	sprite.scale = Vector2(float(facing) * SPRITE_SCALE, SPRITE_SCALE)
	sprite.visible = false
	add_child(sprite)
	if delay <= 0.0:
		begin_eruption()

func begin_eruption() -> void:
	active_started = true
	age = 0.0
	sprite.visible = true
	sprite.frame = 0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(arena) or (is_instance_valid(arena.player) and arena.player.dead):
		queue_free()
		return
	if not active_started:
		delay -= delta
		if delay <= 0.0:
			begin_eruption()
		return
	age += delta
	if age >= FRAME_TIMES[3]:
		queue_free()
		return
	var f := 0
	if age >= FRAME_TIMES[2]:
		f = 3
	elif age >= FRAME_TIMES[1]:
		f = 2
	elif age >= FRAME_TIMES[0]:
		f = 1
	sprite.frame = f
	if age >= HIT_START and age <= HIT_END and is_instance_valid(owner_actor):
		var hit_center := global_position + Vector2(0.0, -HITBOX_SIZE.y * 0.5)
		for target in hit.targets(owner_actor, hit_center):
			if target.take_damage(damage, facing):
				GameAudio.play_sfx(&"boss_hit")
