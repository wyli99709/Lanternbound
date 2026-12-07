extends Node
## Submit the real canvas shaders to a tiny viewport before their first scene use.
## Spread first draws across frames and keep the viewport out of the player view.

const STAGE := {
	"level_01": ["bamboo_wind", "mountain_water", "guardian_bamboo_sweep", "guardian_gold"],
	"level_02": ["sea_current", "dragon_submerge", "dragon_water_material", "dragon_light"],
	"level_03": [
		"cloud_sky", "cloud_cliff", "lantern_art", "cloud_stag_thunder_vortex",
		"cloud_stag_thunder_glow", "cloud_stag_thunder_bolt", "cloud_stag_blade_core",
		"cloud_stag_gold", "cloud_stag_crack", "cloud_stag_crystal", "cloud_stag_crystal_core",
		"cloud_stag_mend",
	],
}

var warmed: Dictionary = {}
var pending: Array[String] = []
var submitted := ""
var surface: SubViewport
var material: ShaderMaterial

func _ready() -> void:
	set_process(false)

func prepare(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	pending.clear()
	for shader_name: String in STAGE[id]:
		if not warmed.has(shader_name) and submitted != shader_name:
			pending.append(shader_name)
	if not warmed.has("boss_dialogue_backdrop") and submitted != "boss_dialogue_backdrop":
		pending.append("boss_dialogue_backdrop")
	set_process(not pending.is_empty() or not submitted.is_empty())

func _process(_delta: float) -> void:
	if not submitted.is_empty():
		warmed[submitted] = true
		submitted = ""
	if pending.is_empty():
		set_process(false)
		return
	if surface == null:
		build_surface()
	submitted = pending.pop_front()
	material.shader = DB.resource("res://scripts/%s.gdshader" % submitted) as Shader
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE

func build_surface() -> void:
	surface = SubViewport.new()
	surface.size = Vector2i(8, 8)
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(surface)
	var tile := Sprite2D.new()
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	tile.texture = ImageTexture.create_from_image(image)
	tile.centered = false
	material = ShaderMaterial.new()
	tile.material = material
	surface.add_child(tile)
