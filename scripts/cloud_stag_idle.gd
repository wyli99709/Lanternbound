extends RefCounted
## Approved standing breath: 72 baked PNG frames, 24 FPS, three-second loop.

const FRAME_COUNT := 72
const FPS := 24.0
const CYCLE_SECONDS := FRAME_COUNT / FPS
const ANCHOR := Vector2(424, 533)
const EMBER := Vector2(430, 181)
const ROOT := "res://assets/cloud/stag_idle/"
static var frames: SpriteFrames

static func animation() -> SpriteFrames:
	if frames == null:
		frames = SpriteFrames.new()
		frames.rename_animation("default", "idle")
		frames.set_animation_loop("idle", true)
		frames.set_animation_speed("idle", FPS)
		for i in FRAME_COUNT:
			frames.add_frame("idle", load(ROOT + "idle_%03d.png" % (i + 1)))
	return frames

static func frame_at(seconds: float) -> int:
	return int(floor(maxf(0.0, seconds) * FPS)) % FRAME_COUNT

static func apply(sprite: Sprite2D, seconds: float) -> void:
	var texture := animation().get_frame_texture("idle", frame_at(seconds))
	if sprite.texture != texture:
		sprite.texture = texture
	sprite.offset = -ANCHOR
