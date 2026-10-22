extends Node2D
## 阿烁跑动：不切图，用网格蒙皮对整张 run_a 做腿部形变。
## 双手、灯坠、短棍、披风始终是一整张完整图像，不会再出现
## “手少一截”或“后腿只剩一只鞋”的接缝问题。

signal footstep(side: int)

const TEX_ANCHOR := Vector2(256.0, 456.0)
const GRID := 32

var mesh_instance: MeshInstance2D
var shader_material: ShaderMaterial
var phase := 0.0
var speed_mix := 1.0

func _ready() -> void:
	position = -TEX_ANCHOR
	mesh_instance = MeshInstance2D.new()
	mesh_instance.texture = DB.pose("hero", "run_a")
	mesh_instance.mesh = build_mesh()
	mesh_instance.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shader_material = ShaderMaterial.new()
	shader_material.shader = load("res://scripts/run_warp.gdshader")
	mesh_instance.material = shader_material
	add_child(mesh_instance)
	reset()

func build_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var size := 512.0
	for y in range(GRID + 1):
		for x in range(GRID + 1):
			var px := size * x / GRID
			var py := size * y / GRID
			vertices.append(Vector3(px, py, 0.0))
			uvs.append(Vector2(px / size, py / size))
	for y in range(GRID):
		for x in range(GRID):
			var i := y * (GRID + 1) + x
			var i_right := i + 1
			var i_below := i + (GRID + 1)
			var i_below_right := i_below + 1
			indices.append(i)
			indices.append(i_below)
			indices.append(i_right)
			indices.append(i_right)
			indices.append(i_below)
			indices.append(i_below_right)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func reset() -> void:
	phase = 0.0
	update_material()

## distance 为世界像素。130 世界像素一个完整步态周期，
## 与 260 的移动速度配合约 2 个周期/秒。
func advance(distance: float, speed_ratio: float) -> void:
	var previous := phase
	phase = fposmod(phase + distance / 130.0 * TAU, TAU)
	speed_mix = clampf(speed_ratio, 0.0, 1.0)
	# 两次落脚：phase 过 0 和过 PI 各一次，用来在脚下生成尘点。
	if previous > phase and distance > 0.0:
		footstep.emit(0)
	if previous < PI and phase >= PI:
		footstep.emit(1)
	update_material()

func update_material() -> void:
	if shader_material == null:
		return
	shader_material.set_shader_parameter("phase", phase)
	shader_material.set_shader_parameter("leg_amp", 15.0 * speed_mix)
	shader_material.set_shader_parameter("leg_lift", 10.0 * speed_mix)
	shader_material.set_shader_parameter("lean", 0.038 + 0.008 * sin(phase * 2.0))
	shader_material.set_shader_parameter("bob", 3.2 * (0.5 - 0.5 * cos(phase * 2.0 * TAU)))
	shader_material.set_shader_parameter("cape_amp", 2.2 * speed_mix)
