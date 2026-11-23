extends Control

const TECHNIQUES := [
	{
		"id": "dash", "key": "U", "title": "踏灯击", "role": "突进破阵",
		"description": "向前疾冲，击破沿途敌阵。", "color": Color("e5ac67"),
	},
	{
		"id": "lantern_wheel", "key": "I", "title": "回灯轮", "role": "往返双击",
		"description": "掷出灯轮，去程与回程皆可命中。", "color": Color("96cfac"),
	},
	{
		"id": "tidal_spin", "key": "O", "title": "回潮旋舞", "role": "双侧横扫",
		"description": "旋身挥击，同时打击左右两侧。", "color": Color("9bd6df"),
	},
	{
		"id": "sunfall", "key": "P", "title": "坠日斩", "role": "终结爆发",
		"description": "从地面起招，腾空五连斩，坠地引爆火浪。", "color": Color("ffc180"),
	},
]

const AWAKENING := {
	"id": "golden_avatar", "key": "L", "title": "归灯金身", "role": "横移连拳",
	"color": Color("ffe193"),
}

var ink := Color.WHITE


static func lock(parent: Node, rect: Rect2, color: Color) -> Control:
	var glyph = load("res://scripts/field_glyph.gd").new()
	glyph.ink = color
	glyph.position = rect.position
	glyph.size = rect.size
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(glyph)
	return glyph


static func plate(fill: Color, edge: Color, radius: int = 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / 32.0)
	draw_arc(Vector2(16,13), 5, PI, TAU, 16, ink, 2.1, true)
	draw_rect(Rect2(8,13,16,13), ink, false, 2.0, true)
	draw_circle(Vector2(16,19), 1.6, ink, true, -1.0, true)
