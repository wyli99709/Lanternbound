extends RefCounted
## Xuanyan's drawings are complete full-body frames (blade included) sharing one
## canvas, foot origin and scale. Never normalize individual alpha bounds.

static func duration(clip: String) -> float:
	var total := 0.0
	for seconds in DB.xuanyan_animation.clips[clip].frame_seconds:
		total += float(seconds)
	return total

static func sample(clip: String, seconds: float, loop := false) -> int:
	var elapsed := fposmod(seconds, duration(clip)) if loop else maxf(0.0, seconds)
	var lengths: Array = DB.xuanyan_animation.clips[clip].frame_seconds
	for index in lengths.size():
		elapsed -= float(lengths[index])
		if elapsed < -0.00001:
			return index
	return lengths.size() - 1

## Run-loop phase that resumes the cycle at frame `index`, so a bridge clip can
## hand control back to the run without a visual pop (see 清单 phase_links).
static func entry_phase(clip: String, index: int) -> float:
	var entry: Dictionary = DB.xuanyan_animation.clips[clip]
	var lengths: Array = entry.frame_seconds
	var upto := clampi(index, 0, lengths.size() - 1)
	var acc := 0.0
	for i in upto:
		acc += float(lengths[i])
	acc += float(lengths[upto]) * 0.5
	return acc / duration(clip)

static func display(hero, clip: String, index: int) -> void:
	var entry: Dictionary = DB.xuanyan_animation.clips[clip]
	var frame: String = entry.frames[clampi(index, 0, entry.frames.size() - 1)]
	hero.current_pose = frame
	hero.sprite.texture = DB.pose("xuanyan", frame)
	hero.sprite.position = -Vector2(entry.pivot_px[0], entry.pivot_px[1])
	hero.sprite.offset = Vector2.ZERO
	hero.sprite.scale = Vector2.ONE
	hero.art_scale = float(entry.world_scale)
	hero.visual.scale = Vector2(hero.art_scale * hero.facing, hero.art_scale)
	hero.visual.position = Vector2.ZERO
	hero.visual.rotation = 0.0
	hero.active_clip = clip
	hero.active_frame = index
