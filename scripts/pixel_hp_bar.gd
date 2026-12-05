extends RefCounted
## Shared PixelFX-styled segmented overhead HP bar renderer for enemies and bosses.

const FRAME_COLOR := Color("544161")
const BACK_COLOR := Color("151221")
const FLASH_COLOR := Color("fff4ed")
const TRAIL_COLOR := Color("ffc8ab")
const FILL_COLOR := Color("e04351")
const HIGHLIGHT_COLOR := Color("ffadb4")
const SHADE_COLOR := Color("b52a38")
const DIVIDER_COLOR := Color("170d19")

static func draw(canvas: CanvasItem, bar_size: Vector2, height: float, value: float, trail_value: float, max_hp: float, bar_hit_age: float = 1.0, opacity: float = 1.0) -> void:
	if opacity <= 0.0 or max_hp <= 0.0:
		return
	var rect := Rect2(Vector2(-bar_size.x * 0.5, height), bar_size)
	var inner := rect.grow(-1.0)
	var filled := roundf(inner.size.x * clampf(value / max_hp, 0.0, 1.0))
	var trailing := roundf(inner.size.x * clampf(trail_value / max_hp, 0.0, 1.0))
	canvas.draw_rect(rect, Color(FRAME_COLOR, opacity))
	canvas.draw_rect(inner, Color(BACK_COLOR, opacity))
	if trailing > filled:
		var lost_color := FLASH_COLOR if bar_hit_age < 0.07 else TRAIL_COLOR
		canvas.draw_rect(Rect2(inner.position + Vector2(filled, 0.0), Vector2(trailing - filled, inner.size.y)), Color(lost_color, opacity))
	if filled > 0.0:
		canvas.draw_rect(Rect2(inner.position, Vector2(filled, inner.size.y)), Color(FILL_COLOR, opacity))
		canvas.draw_rect(Rect2(inner.position, Vector2(filled, 1.0)), Color(HIGHLIGHT_COLOR, opacity))
		canvas.draw_rect(Rect2(inner.position + Vector2(0.0, inner.size.y - 1.0), Vector2(filled, 1.0)), Color(SHADE_COLOR, opacity))
	for cell in range(1, 10):
		var divider := roundf(inner.size.x * cell / 10.0)
		canvas.draw_rect(Rect2(inner.position + Vector2(divider, 0.0), Vector2(1.0, inner.size.y)), Color(DIVIDER_COLOR, opacity))
