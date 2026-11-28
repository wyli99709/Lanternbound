extends Node2D

## Ground lotus-and-bamboo sigil rendered beneath Bamboo Guardian during wisp cast.

const SIGIL_TEX := "assets/vfx/boss/boss_sigil_ground.png"
const BASE_SCALE := Vector2(0.88, 0.62)

var age := 0.0
var closing := false
var close_age := 0.0
var sprite: Sprite2D

func _ready() -> void:
	add_to_group("boss_sigil_vfx")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = -1
	sprite = Sprite2D.new()
	sprite.texture = DB.texture(SIGIL_TEX)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = BASE_SCALE * 0.18
	sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	add_child(sprite)

func _process(delta: float) -> void:
	age += delta
	if closing:
		close_age += delta
		var t := clampf(close_age / 0.25, 0.0, 1.0)
		sprite.modulate.a = 1.0 - t
		sprite.scale = BASE_SCALE * (1.0 + 0.10 * t)
		if t >= 1.0:
			queue_free()
		return
	var open := ease(clampf(age / 0.36, 0.0, 1.0), 0.35)
	var pulse := 1.0 + sin(age * 4.5) * 0.03
	sprite.scale = BASE_SCALE * lerpf(0.18, 1.0, open) * pulse
	var glow := 1.0 + 0.14 * (0.5 + 0.5 * sin(age * 6.0))
	sprite.modulate = Color(glow * 0.96, glow * 1.04, glow, open * 0.94)

func dismiss() -> void:
	if not closing:
		closing = true
		close_age = 0.0
