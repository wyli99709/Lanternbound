extends Control

const WATER_LIGHT = preload("res://scripts/sea_current.gdshader")
const NEAR_FORMATION = [
	Vector3(8, -3, 1.05),
	Vector3(-26, 8, 0.76),
	Vector3(-48, -7, 0.90),
	Vector3(-72, 14, 0.74),
	Vector3(-98, 1, 0.65),
]
const FAR_FORMATION = [
	Vector3(2, -2, 0.86),
	Vector3(-24, 5, 0.72),
	Vector3(-43, -5, 0.81),
	Vector3(-68, 0, 0.62),
]
const NEAR_BLUE := Color("102f48")
const FAR_BLUE := Color("235572")
const BACKLIGHT := Color("608c9c")

static var fish_body := PackedVector2Array([
	Vector2(-8, -1), Vector2(-5.2, -2.9), Vector2(-3.6, -3.6),
	Vector2(-5, -6.2), Vector2(-0.3, -4.6), Vector2(3.6, -4.5),
	Vector2(6.8, -3.4), Vector2(9.5, -1.6), Vector2(10.1, -0.4),
	Vector2(9.3, 0.8), Vector2(6.3, 2.5), Vector2(3.2, 3.5),
	Vector2(0.5, 3.8), Vector2(-3.3, 5.4), Vector2(-2.6, 3.3),
	Vector2(-5.8, 2.3), Vector2(-8, 1.1),
])
static var fish_tail := PackedVector2Array([
	Vector2(0.8, -1.2), Vector2(-3.4, -2.3), Vector2(-8.1, -5.8),
	Vector2(-7.2, -2.6), Vector2(-5.4, -0.2), Vector2(-7.9, 4.7),
	Vector2(-3.4, 2.3), Vector2(0.8, 1.2),
])
static var fish_back := PackedVector2Array([
	Vector2(-4.8, -2.1), Vector2(-0.5, -3.4), Vector2(4.2, -3.3),
	Vector2(7.4, -2), Vector2(3.8, -2.3), Vector2(-0.7, -2.5),
])

class School:
	var progress := 1.0
	var wait := 0.0
	var duration := 1.0
	var direction := -1.0
	var lane := 0.0
	var phase := 0.0

var at_coral_terrace := true
var boss_encounter := false
var activity := 1.0
var motion_time := 0.0

var near_school := School.new()
var far_school := School.new()
var depth := 0.0
var rng := RandomNumberGenerator.new()
var water_light := ShaderMaterial.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	water_light.shader = WATER_LIGHT
	get_parent().material = water_light
	rng.randomize()
	near_school.wait = 0.55
	far_school.wait = 5.2
	far_school.direction = 1.0

func _process(delta: float) -> void:
	motion_time += delta
	activity = move_toward(activity, 0.22 if boss_encounter else 1.0, delta * 1.3)
	depth = move_toward(depth, 0.0 if at_coral_terrace else 1.0, delta * 0.65)
	water_light.set_shader_parameter("current_time", motion_time)
	water_light.set_shader_parameter("light_strength", activity * lerpf(1.0, 0.82, depth))

	var was_swimming = near_school.progress < 1.0 or far_school.progress < 1.0
	update_school(near_school, delta, false)
	update_school(far_school, delta, true)
	if was_swimming or near_school.progress < 1.0 or far_school.progress < 1.0:
		queue_redraw()

func update_school(school: School, delta: float, distant: bool) -> void:
	if school.progress < 1.0:
		school.progress = minf(1.0, school.progress + delta / school.duration)
		return
	if boss_encounter and not distant:
		return
	school.wait -= delta
	if school.wait > 0.0:
		return

	school.progress = 0.0
	school.direction = -school.direction
	school.phase = rng.randf_range(0.0, TAU)
	if distant:
		school.lane = rng.randf_range(0.14, 0.20)
		school.duration = rng.randf_range(20.0, 24.0)
		school.wait = rng.randf_range(10.0, 15.0) + depth * 3.0
		if boss_encounter:
			school.wait += 12.0
	else:
		school.lane = rng.randf_range(0.22, 0.29)
		school.duration = rng.randf_range(13.0, 16.0) + depth * 2.0
		school.wait = rng.randf_range(6.0, 10.0) + depth * 6.0

func _draw() -> void:
	draw_school(far_school, FAR_FORMATION, 0.59, FAR_BLUE, lerpf(0.51, 0.43, depth))
	draw_school(near_school, NEAR_FORMATION, lerpf(1.10, 0.78, depth), NEAR_BLUE, lerpf(0.72, 0.53, depth))

func draw_school(school: School, formation: Array, fish_size: float, blue: Color, opacity: float) -> void:
	var progress = school.progress
	if progress >= 1.0:
		return
	var fade = smoothstep(0.02, 0.17, progress) * (1.0 - smoothstep(0.84, 0.98, progress))
	var color = Color(blue, opacity * fade * activity)
	var travel = lerpf(-0.08, 1.14, progress)
	var path_phase = progress * TAU + school.phase
	var x = travel if school.direction > 0.0 else 1.0 - travel
	var center = size * Vector2(x, school.lane + sin(path_phase) * 0.026)
	var scale_factor = size.y / 720.0 * fish_size
	for i in formation.size():
		var fish: Vector3 = formation[i]
		var beat = motion_time * (5.3 + i * 0.43) + school.phase + i * 1.7
		var offset = Vector2(fish.x * school.direction, fish.y + sin(beat * 0.5) * 2.3) * scale_factor
		var pitch = (cos(path_phase) * 0.10 + sin(beat * 0.5) * 0.065) * school.direction
		var fish_scale = Vector2(school.direction, 1.0 + cos(beat) * 0.06) * scale_factor * fish.z
		var body = Transform2D(pitch, fish_scale, 0.0, center + offset)
		var tail = Transform2D(sin(beat) * 0.39, Vector2(-7.4, 0.0))
		draw_set_transform_matrix(body * tail)
		draw_colored_polygon(fish_tail, color)
		draw_set_transform_matrix(body)
		draw_colored_polygon(fish_body, color)
		draw_colored_polygon(fish_back, Color(BACKLIGHT, color.a * 0.23))
	draw_set_transform_matrix(Transform2D.IDENTITY)
