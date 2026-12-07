extends Control

const FrontArt = preload("res://scripts/front_art.gd")
const VEIL := preload("res://scripts/boss_dialogue_backdrop.gdshader")
const SIZE := Vector2(1280, 720)
const PAPER := Rect2(50, 367, 1180, 328)
const HERO_BADGE := Vector2(232, 525)
const BOSS_BADGE := Vector2(333, 525)
const PORTRAIT_SHEET := "art/boss_dialogue/portrait_cast.png"
const BRUSH_PATH := "art/boss_dialogue/button_brush.png"
const BRUSH_CROP := Rect2(63, 200, 2034, 335)
const HERO_CROPS := {
	"ashuo": [84, 42, 487, 545],
	"xuanyan": [650, 65, 542, 523],
}
const THEMES := {
	"level_01": {
		"paper": "art/boss_dialogue/paper_bamboo.png",
		"boss_crop": [52, 648, 545, 549],
		"veil": Color("17231c"), "ink": Color("2c3426"), "brush": Color("4d6244"),
		"wash": Color("becba7"), "stamp": Color("8d462e"),
		"halo": Color("b09255"), "badge": Color("f9ecc7"),
	},
	"level_02": {
		"paper": "art/boss_dialogue/paper_sea.png",
		"boss_crop": [633, 644, 585, 546],
		"veil": Color("0d242c"), "ink": Color("1e3940"), "brush": Color("355d69"),
		"wash": Color("b2ccd0"), "stamp": Color("355c69"),
		"halo": Color("568895"), "badge": Color("ebf0d6"),
	},
	"level_03": {
		"paper": "art/boss_dialogue/paper_cloud.png",
		"boss_crop": [123, 7, 1106, 1235],
		"veil": Color("302238"), "ink": Color("402d39"), "brush": Color("6c4d60"),
		"wash": Color("d8bfc1"), "stamp": Color("8b503a"),
		"halo": Color("ad765a"), "badge": Color("ffeaca"),
	},
}

var level_id: String
var palette: Dictionary
var hero_speaking := false
var page_number := 1
var page_total := 1
var hero: TextureRect
var guardian: TextureRect
var ink_details: Control
var hero_light := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	palette = THEMES[level_id]
	_add_veil()

	var paper := DB.texture(palette.paper)
	var shadow := FrontArt.image(self, paper, PAPER.grow(2.0))
	shadow.position.y += 5.0
	shadow.modulate = Color(palette.veil, 0.53)
	FrontArt.image(self, paper, PAPER)

	ink_details = Control.new()
	ink_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink_details.draw.connect(_draw_ink_details)
	add_child(ink_details)

	var portraits := DB.texture(PORTRAIT_SHEET)
	var hero_crop: Array = HERO_CROPS.get(Session.character_id(), [])
	var hero_texture := DB.texture("assets/ui/lantern.png") if hero_crop.is_empty() else FrontArt.region(portraits, hero_crop)
	hero = _portrait(hero_texture, HERO_BADGE, 82.0)
	var boss_source := DB.texture("art/boss_dialogue/portrait_stag.png") if level_id == "level_03" else portraits
	var boss_texture := FrontArt.region(boss_source, palette.boss_crop)
	guardian = _portrait(boss_texture, BOSS_BADGE, 88.0)
	guardian.flip_h = level_id == "level_01"
	_update_badges()
	set_process(false)


func _add_veil() -> void:
	var veil := ColorRect.new()
	veil.size = SIZE
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = VEIL
	material.set_shader_parameter("ink", palette.veil)
	veil.material = material
	add_child(veil)


func _portrait(texture: Texture2D, at: Vector2, side: float) -> TextureRect:
	var box := Vector2.ONE * side
	var portrait := FrontArt.image(self, texture, Rect2(at - box * 0.5, box))
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return portrait


func show_speaker(is_hero: bool, index: int, total: int) -> void:
	hero_speaking = is_hero
	page_number = index
	page_total = total
	ink_details.queue_redraw()
	set_process(true)


func _process(delta: float) -> void:
	var target := float(hero_speaking)
	hero_light = lerpf(hero_light, target, 1.0 - exp(-delta * 13.0))
	if absf(hero_light - target) < 0.005:
		hero_light = target
		set_process(false)
	_update_badges()


func _update_badges() -> void:
	var quiet := Color(0.75, 0.70, 0.65, 0.82)
	hero.modulate = quiet.lerp(Color.WHITE, hero_light)
	guardian.modulate = quiet.lerp(Color.WHITE, 1.0 - hero_light)
	hero.position.y = HERO_BADGE.y - hero.size.y * 0.5 - hero_light * 2.5
	guardian.position.y = BOSS_BADGE.y - guardian.size.y * 0.5 - (1.0 - hero_light) * 2.5
	ink_details.queue_redraw()


func _draw_ink_details() -> void:
	_draw_badge(HERO_BADGE, hero_light, 1.1)
	_draw_badge(BOSS_BADGE, 1.0 - hero_light, 3.3)
	var stamp: Color = palette.stamp
	for index in page_total:
		var point := Vector2((HERO_BADGE.x + BOSS_BADGE.x) * 0.5 + (index - (page_total - 1) * 0.5) * 10.5, 604)
		var current := index == page_number - 1
		var color := Color(stamp, 0.47 if index < page_number - 1 else 0.23)
		if current:
			color = stamp
		ink_details.draw_colored_polygon(_brush_circle(point, 3.2 if current else 1.8, float(index)), color)


func _draw_badge(at: Vector2, light: float, phase: float) -> void:
	var stamp: Color = palette.stamp
	var halo: Color = palette.halo
	var warm: Color = palette.badge
	var quiet: Color = palette.wash
	var paper := quiet.lerp(warm, 0.38 + light * 0.62)
	if light > 0.0:
		ink_details.draw_colored_polygon(_brush_circle(at, 50.0, phase), Color(halo, 0.23 * light))
		ink_details.draw_colored_polygon(_brush_circle(at, 47.8, phase), Color(warm, 0.7 * light))
	var outline := _brush_circle(at, 44.0, phase)
	ink_details.draw_colored_polygon(outline, paper)
	outline.append(outline[0])
	ink_details.draw_polyline(outline, Color(stamp, 0.35 + light * 0.56), 1.0 + light * 1.8, true)


func _brush_circle(at: Vector2, radius: float, phase: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 56:
		var angle := TAU * i / 56.0
		var unevenness := sin(angle * 3.0 + phase) * 0.025 + sin(angle * 9.0 - phase) * 0.013
		points.append(at + Vector2.from_angle(angle) * radius * (1.0 + unevenness))
	return points
