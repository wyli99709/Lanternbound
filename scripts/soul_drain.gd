extends Node2D

## Native Godot adaptation of PixelFX's soul-drain funnel. The source effect
## faces right; the parent flips this node for left-side survivors.

signal soul_landed
signal finished(effect)

const DURATION := 3.2
const TRAVEL := 1.45
const VESSEL_Y := -58.0
const LINE_COUNT := 11
const SOUL_PALETTE := [Color("2c3f66"), Color("7d9fd0"), Color("cfe6ff"), Color("ffffff")]
const VOID := Color("171427")

var source_positions: Array[Vector2] = []
var source_offsets: Array[Vector2] = []
var side := 1
var age := 0.0
var born: Array[float] = []
var landed: Array[bool] = []
var line_seeds: Array[Dictionary] = []

func _ready() -> void:
	add_to_group("boss_wisp_drain")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func setup(target_position: Vector2, positions: Array[Vector2], drain_side: int) -> void:
	add_to_group("soul_drains")
	global_position = target_position
	side = -1 if drain_side < 0 else 1
	scale = Vector2(side, 1.0)
	source_positions = positions.duplicate()
	for point in source_positions:
		var offset := point - target_position
		source_offsets.append(Vector2(absf(offset.x), offset.y))
	for index in source_offsets.size():
		born.append(index * 0.25)
		landed.append(false)
	for index in LINE_COUNT:
		var seed_value := float(index * 37 + 11)
		line_seeds.append({"sx":92.0 + fposmod(seed_value * 17.0, 68.0),
			"sy":-88.0 + fposmod(seed_value * 23.0, 72.0),
			"bend":fposmod(seed_value * 31.0, 50.0)-25.0})
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 8
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	for index in born.size():
		if not landed[index] and age >= born[index] + TRAVEL:
			landed[index] = true
			soul_landed.emit()
	if age >= DURATION:
		finished.emit(self)
		queue_free()
		return
	queue_redraw()

func funnel_point(line: Dictionary, u: float) -> Vector2:
	var v := 1.0 - u
	var p0 := Vector2(float(line.sx), float(line.sy))
	var p1 := Vector2(float(line.sx) * 0.55, float(line.sy) + float(line.bend))
	var p2 := Vector2(22.0 + fposmod(float(line.sx) * 1.7, 14.0), VESSEL_Y + (float(line.sy) - VESSEL_Y) * 0.25)
	var p3 := Vector2(0.0, VESSEL_Y)
	return p0 * v * v * v + p1 * 3.0 * v * v * u + p2 * 3.0 * v * u * u + p3 * u * u * u

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(age * TAU / DURATION)
	var vessel := Vector2(0, VESSEL_Y)
	for index in line_seeds.size():
		var line: Dictionary = line_seeds[index]
		var previous := funnel_point(line, 0.0)
		for step in range(1, 21):
			var u := float(step) / 20.0
			var point := funnel_point(line, u)
			draw_line(previous, point, Color(SOUL_PALETTE[1 if u > 0.6 else 0], 0.40 + 0.35 * u), 0.9, true)
			previous = point
		var dash_u := fposmod(age * 1.8 + index * 0.17, 1.0)
		var dash := funnel_point(line, dash_u)
		draw_circle(dash, 1.4 + 1.2 * dash_u, Color(SOUL_PALETTE[3 if dash_u > 0.7 else 2], 0.75), true)

	for source in source_offsets:
		draw_circle(source, 18.0, Color(SOUL_PALETTE[1], 0.08))
		draw_circle(source, 7.0, Color(SOUL_PALETTE[2], 0.18))

	for index in source_offsets.size():
		var elapsed := age - born[index]
		if elapsed < 0.0 or elapsed > TRAVEL:
			continue
		var source := source_offsets[index]
		var u := pow(clampf(elapsed / TRAVEL, 0.0, 1.0), 1.8)
		var line := {"sx":source.x,"sy":source.y,"bend":(index % 2 - 0.5) * 38.0}
		var point := funnel_point(line, u)
		for tail_index in range(10, 0, -1):
			var tail_u := pow(clampf((elapsed - tail_index * 0.035) / TRAVEL, 0.0, 1.0), 1.8)
			var tail_point := funnel_point(line, tail_u) + Vector2(0, sin(age * 12.0 + tail_index) * tail_index * 0.18)
			draw_circle(tail_point, maxf(0.6, 2.4 - tail_index * 0.16), Color(SOUL_PALETTE[1], 0.65 * (1.0 - tail_index / 12.0)), true)
		draw_circle(point, 5.0, Color(SOUL_PALETTE[1], 0.75))
		draw_circle(point, 3.6, Color(SOUL_PALETTE[2], 0.95))
		draw_rect(Rect2(point + Vector2(-2, -1), Vector2(1, 2)), Color.WHITE)
		draw_rect(Rect2(point + Vector2(1, -1), Vector2(1, 2)), Color.WHITE)
		draw_circle(point, 10.0, Color(SOUL_PALETTE[1], 0.25))

	var crystal := PackedVector2Array([
		Vector2(-10, VESSEL_Y - 14), Vector2(7, VESSEL_Y - 11), Vector2(11, VESSEL_Y + 10),
		Vector2(-6, VESSEL_Y + 15), Vector2(-12, VESSEL_Y + 4)
	])
	draw_colored_polygon(crystal, Color(VOID, 0.96))
	draw_polyline(crystal, Color(SOUL_PALETTE[1], 0.92), 1.5, true)
	draw_circle(vessel, 24.0 + 8.0 * pulse, Color("7d5bd1", 0.10 + 0.08 * pulse))
	draw_circle(vessel, 8.0 + 3.0 * pulse, Color(SOUL_PALETTE[2], 0.20 + 0.18 * pulse))
	draw_circle(vessel, 3.0 + 1.0 * pulse, Color.WHITE, true)
	for ring in 3:
		var ring_age := fposmod(age - ring * 0.23, 0.9)
		var radius := 5.0 + ring_age * 21.0
		draw_arc(vessel, radius, 0.0, TAU, 18, Color(SOUL_PALETTE[2], 0.55 * (1.0 - ring_age / 0.9)), 1.2, true)
