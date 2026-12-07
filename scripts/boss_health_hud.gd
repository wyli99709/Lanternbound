extends Control
## The arena HUD shares this layout. Each chapter supplies its own painted fittings.

const Art = preload("res://scripts/front_art.gd")
const Paper = preload("res://scripts/boss_dialogue_art.gd")
const Markers = preload("res://scripts/boss_bar_thresholds.gd")
const TRACK := Rect2(46, 49, 420, 17)
const BLOOD_LIGHT := Color("ef4d50")
const BLOOD_RED := Color("b81627")
const BLOOD_DARK := Color("6d0b1c")
const THEMES := {
	"level_01": {
		"crop": [12, 7, 606, 697], "ink": Color("22271c"),
		"edge": Color("d3ad68"), "crest": Color("ffe5ad"),
	},
	"level_02": {
		"crop": [773, 71, 574, 579], "ink": Color("142933"),
		"edge": Color("88c9ce"), "crest": Color("e7f5eb"),
	},
	"level_03": {
		"crop": [1469, 14, 596, 653], "ink": Color("302438"),
		"edge": Color("e0b581"), "crest": Color("fff0ca"),
	},
}

var level_id: String
var boss_name: String
var palette: Dictionary
var brush: Texture2D
var markers: Markers
var ratio := 1.0


func _ready() -> void:
	name = "BossHealth"
	size = Vector2(512, 88)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	palette = THEMES[level_id]
	brush = DB.texture(Paper.BRUSH_PATH)
	var title := Art.label(self, boss_name, Rect2(94, 0, 324, 41), 30, palette.crest, true, true)
	title.name = "BossName"
	Art.shadow(title, 1)
	var fitting := Art.region(DB.texture("art/ui/boss_health_ornaments.png"), palette.crop)
	var left := Art.image(self, fitting, Rect2(0, 29, 60, 58))
	var right := Art.image(self, fitting, Rect2(452, 29, 60, 58))
	for end in [left, right]:
		end.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right.flip_h = true

	markers = Markers.new()
	markers.position = TRACK.position
	markers.size = TRACK.size
	add_child(markers)


func update_health(current: float, maximum: float, thresholds: Array[float], consumed: int) -> void:
	var next := clampf(current / maxf(maximum, 1.0), 0.0, 1.0)
	if ratio != next:
		ratio = next
		queue_redraw()
	markers.update_markers(thresholds, consumed)


func _draw() -> void:
	var ink: Color = palette.ink
	var edge: Color = palette.edge
	draw_texture_rect_region(brush, Rect2(126, 2, 260, 40), Paper.BRUSH_CROP, ink)
	draw_texture_rect_region(brush, Rect2(32, 39, 448, 37), Paper.BRUSH_CROP, Color(edge, 0.83))
	draw_texture_rect_region(brush, Rect2(40, 43, 437, 29), Paper.BRUSH_CROP, Color("3c121a"))
	draw_colored_polygon(_stroke(TRACK), Color("2b1017"))

	if ratio > 0.0:
		var current := TRACK
		current.size.x *= ratio
		_streak(current, Rect2(0.035, -0.25, 0.44, 0.31), Color("b72a36cb"))
		_streak(current, Rect2(0.57, 0.90, 0.40, 0.35), Color("8a142bbf"))
		var colors := PackedColorArray()
		var shape := _stroke(current)
		for point in shape:
			var height := clampf((point.y - current.position.y) / current.size.y, 0.0, 1.0)
			var tint := BLOOD_LIGHT.lerp(BLOOD_RED, height * 2.0) if height < 0.5 else BLOOD_RED.lerp(BLOOD_DARK, (height - 0.5) * 2.0)
			colors.append(tint)
		draw_polygon(shape, colors)
		var grain := Paper.BRUSH_CROP
		grain.size.x *= ratio
		draw_texture_rect_region(brush, current, grain, Color("a81328a8"))
		_streak(current, Rect2(0.035, 0.11, 0.53, 0.23), Color("ff8279a3"))
		_streak(current, Rect2(0.58, 0.17, 0.28, 0.16), Color("f76f6863"))
	draw_texture_rect_region(brush, Rect2(57, 68, 400, 5), Paper.BRUSH_CROP, Color(edge, 0.84))


func _streak(track: Rect2, band: Rect2, tint: Color) -> void:
	var bounds := Rect2(track.position + band.position * track.size, band.size * track.size)
	draw_texture_rect_region(brush, bounds, Paper.BRUSH_CROP, tint)


func _stroke(rect: Rect2) -> PackedVector2Array:
	# Keep the farthest point at the measured HP while breaking the silhouette like a brush tip.
	var contour := PackedVector2Array([
		Vector2(0.00, 0.23), Vector2(0.03, 0.05), Vector2(0.19, 0.08),
		Vector2(0.32, -0.04), Vector2(0.50, 0.06), Vector2(0.69, -0.02),
		Vector2(0.90, 0.06), Vector2(0.98, 0.00), Vector2(1.00, 0.28),
		Vector2(0.985, 0.55), Vector2(0.995, 0.65), Vector2(0.97, 0.98),
		Vector2(0.87, 0.91), Vector2(0.60, 1.08), Vector2(0.49, 0.95),
		Vector2(0.24, 1.02), Vector2(0.03, 0.91), Vector2(0.008, 0.69),
	])
	for index in contour.size():
		contour[index] = rect.position + contour[index] * rect.size
	return contour
