extends Node2D

const Art = preload("res://scripts/cloud_art.gd")
const CLIFF_SHADER := preload("res://scripts/cloud_cliff.gdshader")

var lower_sky: TextureRect
var upper_sky: TextureRect
var mist: Array[Sprite2D] = []
var pavilion: Sprite2D
var floor_y := 4770.0

func _ready() -> void:
	z_index = -3
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	lower_sky = sky(layer, "background_cliffs.png")
	upper_sky = sky(layer, "background_summit.png")
	upper_sky.modulate.a = 0.0
	for i in ceili(floor_y / 645.0) + 1:
		var height := 830.0 + float(i % 3) * 33.0
		var y := 10.0 + i * 645.0
		var fog := Color(0.85 + i * 0.02, 0.81 + i * 0.02, 1.0, 0.69)
		cliff("cliff_left", Vector2(-3 + (i % 2) * 14, y + height * 0.5), Vector2(245 + (i % 3) * 21, height), fog)
		cliff("cliff_right", Vector2(1329 - (i % 2) * 23, y + height * 0.42), Vector2(268 - (i % 3) * 17, height), fog)
	prop("gate", Vector2(183, floor_y - 105.0), Vector2(262, 215), Color("eadcf1")).z_index = 1
	pavilion = prop("pavilion", Vector2(1120, -134), Vector2(281, 270), Color("ecddfa"))
	pavilion.z_index = 1
	for i in ceili(floor_y / 263.0) + 2:
		var cloud := prop("mist", Vector2.ZERO, Vector2(280 + (i % 4) * 105, 47 + (i % 4) * 12), Color(1, 0.95, 0.91, 0.16))
		mist.append(cloud)

func sky(parent: CanvasLayer, file: String) -> TextureRect:
	var image := TextureRect.new()
	image.texture = Art.texture(file)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return image

func prop(id: String, center: Vector2, dimensions: Vector2, tint: Color) -> Sprite2D:
	var image := Sprite2D.new()
	image.texture = Art.cut(id)
	image.scale = dimensions / image.texture.get_size()
	image.position = center
	image.modulate = tint
	add_child(image)
	return image

func cliff(id: String, center: Vector2, dimensions: Vector2, tint: Color) -> void:
	var image := prop(id, center, dimensions, tint)
	var haze := ShaderMaterial.new()
	haze.shader = CLIFF_SHADER
	haze.set_shader_parameter("half_height", image.texture.get_height() * 0.5)
	image.material = haze

func light_pavilion() -> void:
	create_tween().tween_property(pavilion, "modulate", Color("fff1da"), 0.32)

func update_height(feet: Vector2, elapsed: float) -> void:
	var climb := floor_y - feet.y
	upper_sky.modulate.a = smoothstep(floor_y * 0.33, floor_y - 110.0, climb)
	for i in mist.size():
		var x := fposmod(i * 411.0 + elapsed * (12.0 + (i % 5) * 3.0), 1910.0) - 295.0
		mist[i].position = Vector2(x, i * 263.0 - 39.0 + sin(elapsed * 0.7 + i) * 12.0)
