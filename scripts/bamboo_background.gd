extends TextureRect

var wind_time = 0.0
var leaf_layer: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var settings: Dictionary = DB.level.get("background_motion",{})
	if not settings.get("enabled",true):
		return
	var wind = ShaderMaterial.new()
	wind.shader = preload("res://scripts/bamboo_wind.gdshader")
	wind.set_shader_parameter("lantern_strength",float(settings.get("lantern_strength",0.16)))
	material = wind
	leaf_layer = preload("res://scripts/bamboo_leaves.gd").new()
	leaf_layer.name = "FallingLeaves"
	leaf_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(leaf_layer)

func _process(delta: float) -> void:
	if material == null:
		return
	wind_time += delta
	material.set_shader_parameter("wind_time",wind_time)
