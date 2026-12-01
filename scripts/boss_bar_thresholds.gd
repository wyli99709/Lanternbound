extends Control

## Renders soul-wisp HP threshold boundary markers across the top UI boss health bar.

var thresholds: Array[float] = []
var triggered_count := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func update_markers(ratios: Array[float], triggered: int) -> void:
	if thresholds == ratios and triggered_count == triggered:
		return
	thresholds = ratios.duplicate()
	triggered_count = triggered
	queue_redraw()

func _draw() -> void:
	if thresholds.is_empty() or size.x <= 4.0:
		return
	for i in thresholds.size():
		var ratio: float = clampf(thresholds[i], 0.0, 1.0)
		var x := roundf(size.x * ratio)
		var active := i >= triggered_count
		var next_up := i == triggered_count
		if active:
			draw_line(Vector2(x, -3.0), Vector2(x, size.y + 3.0), Color(0.04, 0.09, 0.08, 0.92), 4.0)
			var line_color := Color("7bf5da") if next_up else Color("ffe59c")
			var line_width := 2.2 if next_up else 1.5
			draw_line(Vector2(x, -2.0), Vector2(x, size.y + 2.0), line_color, line_width)
			if next_up:
				var tip := PackedVector2Array([
					Vector2(x, -7.0),
					Vector2(x + 4.0, -3.0),
					Vector2(x, 0.0),
					Vector2(x - 4.0, -3.0),
				])
				draw_colored_polygon(tip, Color("7bf5da"))
		else:
			draw_line(Vector2(x, 1.0), Vector2(x, size.y - 1.0), Color(0.05, 0.09, 0.08, 0.60), 2.5)
			draw_line(Vector2(x, 1.0), Vector2(x, size.y - 1.0), Color(0.75, 0.72, 0.58, 0.42), 1.0)
