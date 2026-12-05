extends Node2D

const Art = preload("res://scripts/cloud_art.gd")
const CLIFF_SHADER := preload("res://scripts/cloud_cliff.gdshader")
const SKY_SHADER := preload("res://scripts/cloud_sky.gdshader")
const MIST_STEP := 308.0
# Each bank is laid out by screen-relative starting x, height, width and wind speed.
const DISTANT_BANKS := [
	Vector4(0.39, 0.41, 0.39, 10.0),
	Vector4(0.78, 0.49, 0.54, 12.0),
	Vector4(0.56, 0.64, 0.62, 15.0),
	Vector4(0.19, 0.72, 0.48, 11.0),
	Vector4(0.84, 0.82, 0.71, 17.0),
]

var floor_y := 4770.0
var world_width := 1320.0
var pavilion: Sprite2D
var view_camera: Camera2D
var sky_surface: ColorRect
var sky_material: ShaderMaterial
var sky_aspect: float
var distant_mist: Array[Sprite2D] = []
var cliff_mist: Array[Sprite2D] = []
var motion_time := 0.0
var ascent := 0.0
var summit_mix := 0.0
var restored_light := 0.0

func _ready() -> void:
	z_index = -3
	build_sky()
	for i in ceili(floor_y / 645.0) + 1:
		var height := 830.0 + float(i % 3) * 33.0
		var y := 10.0 + i * 645.0
		var fog := Color(0.85 + i * 0.02, 0.81 + i * 0.02, 1.0, 0.69)
		cliff("cliff_left", Vector2(-3 + (i % 2) * 14, y + height * 0.5), Vector2(245 + (i % 3) * 21, height), fog)
		cliff("cliff_right", Vector2(world_width + 9.0 - (i % 2) * 23.0, y + height * 0.42), Vector2(268 - (i % 3) * 17, height), fog)
	prop("gate", Vector2(183, floor_y - 105.0), Vector2(262, 215), Color("eadcf1")).z_index = 1
	pavilion = prop("pavilion", Vector2(1120, -134), Vector2(281, 270), Color("ecddfa"))
	pavilion.z_index = 1
	for i in ceili(floor_y / MIST_STEP) + 3:
		cliff_mist.append(make_mist(self, i))

func build_sky() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CloudSky"
	layer.layer = -10
	add_child(layer)

	var cliffs := Art.texture("background_cliffs.png")
	sky_aspect = float(cliffs.get_width()) / float(cliffs.get_height())
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("cliff_painting", cliffs)
	sky_material.set_shader_parameter("summit_painting", Art.texture("background_summit.png"))
	sky_surface = ColorRect.new()
	sky_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_surface.material = sky_material
	layer.add_child(sky_surface)
	sky_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky_surface.resized.connect(update_sky_cover)
	update_sky_cover()
	for i in DISTANT_BANKS.size():
		distant_mist.append(make_mist(layer, i + 1))

func update_sky_cover() -> void:
	var aspect := sky_surface.size.x / maxf(1.0, sky_surface.size.y)
	var cover := Vector2(minf(1.0, aspect / sky_aspect), minf(1.0, sky_aspect / maxf(0.01, aspect)))
	sky_material.set_shader_parameter("painted_window", cover * 0.93)

func make_mist(parent: Node, index: int) -> Sprite2D:
	var cloud := Sprite2D.new()
	cloud.texture = Art.cut("mist")
	cloud.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cloud.flip_h = index % 3 == 2
	parent.add_child(cloud)
	return cloud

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
	var light := create_tween().set_parallel()
	light.tween_property(pavilion, "modulate", Color("fff1da"), 0.32)
	light.tween_property(self, "restored_light", 1.0, 1.2).set_trans(Tween.TRANS_SINE)

func follow_camera(camera: Camera2D) -> void:
	view_camera = camera
	ascent = camera_ascent()
	update_atmosphere()

func camera_ascent() -> float:
	# Camera position already has its gameplay easing. Its shake offset is separate.
	return clampf(1.0 - view_camera.position.y / floor_y, 0.0, 1.0)

func _process(delta: float) -> void:
	if not is_instance_valid(view_camera):
		return
	motion_time += delta
	ascent = lerpf(ascent, camera_ascent(), 1.0 - exp(-delta * 2.4))
	update_atmosphere()

func update_atmosphere() -> void:
	summit_mix = smoothstep(0.33, 1.0, ascent)
	sky_material.set_shader_parameter("wind_time", motion_time)
	sky_material.set_shader_parameter("ascent", ascent)
	sky_material.set_shader_parameter("summit_mix", summit_mix)
	sky_material.set_shader_parameter("restored_light", restored_light)
	update_distant_mist()
	update_cliff_mist()

func update_distant_mist() -> void:
	var viewport := sky_surface.size
	var tint := Color("c2b8dc").lerp(Color("fff1d5"), summit_mix)
	for i in distant_mist.size():
		var bank: Vector4 = DISTANT_BANKS[i]
		var phase := i * 2.17
		var swell := sin(motion_time * 0.32 + phase)
		var width := viewport.x * bank.z
		var drift := motion_time * bank.w + sin(motion_time * 0.26 + phase) * 9.0
		var cloud := distant_mist[i]
		var x := drift_x(bank.x, drift * viewport.x / 1280.0, viewport.x, width * 0.64)
		var y := viewport.y * (bank.y + ascent * (0.05 + 0.012 * i) + swell * 0.009)
		var height := viewport.y * (0.075 + i * 0.014)
		cloud.position = Vector2(x, y)
		cloud.scale = Vector2(width * (1.0 + 0.06 * swell), height * (1.0 - 0.13 * swell)) / cloud.texture.get_size()
		cloud.modulate = Color(tint, (0.30 + i * 0.025) * (0.92 + 0.08 * swell))

func update_cliff_mist() -> void:
	var visible_width := sky_surface.size.x / view_camera.zoom.x
	var overhang := maxf(0.0, (visible_width - world_width) * 0.5)
	var tint := Color("d6c8f1").lerp(Color("fff1da"), summit_mix)
	for i in cliff_mist.size():
		var phase := i * 2.39
		var swell := sin(motion_time * 0.46 + phase)
		var width := 438.0 + (i * 173) % 329
		var dimensions := Vector2(width * (1.0 + 0.07 * swell), 82.0 + (i * 23) % 43 - 10.0 * swell)
		var drift := motion_time * (30.0 + (i * 11) % 23) + sin(motion_time * 0.34 + phase) * 18.0
		var cloud := cliff_mist[i]
		var x := drift_x(fposmod(0.26 + i * 0.618, 1.0), drift, world_width, width * 0.63 + overhang + 32.0)
		var y := i * MIST_STEP - 195.0 + (i * 71) % 108 + swell * 13.0
		cloud.position = Vector2(x, y)
		cloud.scale = dimensions / cloud.texture.get_size()
		cloud.modulate = Color(tint, lerpf(0.27, 0.18, summit_mix) + 0.03 * swell)

func drift_x(start: float, drift: float, width: float, padding: float) -> float:
	# Both ends are outside the view even at maximum cloud width.
	var span := width + 2.0 * padding
	return fposmod(start * span + drift, span) - padding
