extends RefCounted
## Eight drawn poses, sampled over one seamless breathing cycle.

const FRAME_COUNT = 8
const CYCLE_SECONDS = 2.4
const DISPLAY_SCALE = 235.0 / 360.0
const REGIONS = [
	Rect2(0,0,444,444), Rect2(444,0,443,444),
	Rect2(887,0,443,444), Rect2(1330,0,444,444),
	Rect2(0,444,444,443), Rect2(444,444,443,443),
	Rect2(887,444,443,443), Rect2(1330,444,444,443),
]
static var frames: SpriteFrames

static func animation() -> SpriteFrames:
	if frames == null:
		frames = SpriteFrames.new()
		frames.rename_animation("default","idle")
		frames.set_animation_speed("idle",FRAME_COUNT/CYCLE_SECONDS)
		frames.set_animation_loop("idle",true)
		var sheet = load("res://assets/sea/dragon/idle_v1.png")
		for region in REGIONS:
			var texture = AtlasTexture.new()
			texture.atlas = sheet
			texture.region = region
			texture.filter_clip = true
			frames.add_frame("idle",texture)
	return frames

static func frame_at(seconds: float) -> int:
	return int(floor(maxf(0,seconds)*FRAME_COUNT/CYCLE_SECONDS))%FRAME_COUNT

static func apply(sprite: Sprite2D, seconds: float) -> void:
	var frame = frame_at(seconds)
	sprite.texture = animation().get_frame_texture("idle",frame)
	# The generated sheet has fractional grid dimensions. Explicit integer
	# regions and paw baselines keep both rows on the same ground anchor.
	var baseline = 379.0 if frame<4 else 378.0
	sprite.offset = REGIONS[frame].size*0.5-Vector2(220,baseline)
	sprite.scale = Vector2.ONE*DISPLAY_SCALE
	sprite.position = Vector2(0,-7)
	sprite.rotation = 0
