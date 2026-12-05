extends RefCounted

const SWEEP_SHADOW := Color("481826")
const SWEEP_RED := Color("f13942")
const SWEEP_LIP := Color("ffa86e")
const SWEEP_CORE := Color("fff4df")
const LIGHT := Color("fff5cb")
const ORB_SHADOW := Color("6a2118")
const ORB_EMBER := Color("e64a23")
const ORB_ORANGE := Color("ff8c2d")
const ORB_GOLD := Color("ffd45e")


static func draw_puppet_sweep(canvas: CanvasItem, facing: int, center: Vector2, size: Vector2, progress: float) -> void:
	var origin := center - Vector2(36.0, 7.0)
	var radius := Vector2(size.x * 0.5 + 31.0, size.y * 0.57)
	var strength := 1.0 - 0.64 * smoothstep(0.65, 1.0, progress)
	var start := lerpf(-1.29, -0.81, smoothstep(0.62, 1.0, progress))
	var finish := lerpf(0.05, 1.14, smoothstep(0.0, 0.40, progress))
	var path := PackedVector2Array()
	var inner := PackedVector2Array()
	var fringe := PackedVector2Array()
	var core := PackedVector2Array()
	for i in 21:
		var t := float(i) / 20.0
		var normal := Vector2.from_angle(lerpf(start, finish, t))
		var point := origin + normal * radius + Vector2(6.0 * t, 0.0)
		var width := 1.0 + 20.5 * pow(sin(t * PI), 0.86)
		path.append(mirror(point + normal * width * 0.54, facing))
		inner.append(mirror(point - normal * width * 0.79, facing))
		fringe.append(mirror(point + normal * width * 0.27, facing))
		core.append(mirror(point - normal * width * 0.20, facing))
	draw_sweep_ribbon(canvas, path, inner, Color(SWEEP_RED, strength), Color(SWEEP_SHADOW, strength))
	canvas.draw_polyline(path, Color(SWEEP_SHADOW, strength), 4.0, true)
	draw_sweep_ribbon(canvas, fringe, core, Color(SWEEP_CORE, strength), Color(SWEEP_LIP, strength))
	canvas.draw_polyline(fringe, Color(SWEEP_CORE, strength), 2.4, true)
	var echo := PackedVector2Array()
	for i in 11:
		var normal := Vector2.from_angle(lerpf(-0.83, minf(finish - 0.12, 0.61), float(i) / 10.0))
		echo.append(mirror(origin + normal * (radius + Vector2(19.0, 10.0)), facing))
	canvas.draw_polyline(echo, Color(SWEEP_SHADOW, strength * 0.92), 5.0, true)
	canvas.draw_polyline(echo, Color(SWEEP_RED, strength * 0.96), 2.3, true)
	draw_puppet_chips(canvas, facing, center, progress, strength)


static func draw_sweep_ribbon(canvas: CanvasItem, outside: PackedVector2Array, inside: PackedVector2Array, outside_color: Color, inside_color: Color) -> void:
	var ribbon := outside.duplicate()
	var colors := PackedColorArray()
	for index in outside.size():
		colors.append(outside_color)
	for index in range(inside.size() - 1, -1, -1):
		ribbon.append(inside[index])
		colors.append(inside_color)
	canvas.draw_polygon(ribbon, colors)


static func draw_puppet_windup(canvas: CanvasItem, facing: int, center: Vector2, progress: float) -> void:
	var strength := smoothstep(0.0, 0.75, progress)
	var point := mirror(center + Vector2(19.0, -31.0), facing)
	var size := lerpf(15.0, 6.0, progress)
	var warning := PackedVector2Array([point + Vector2(0.0, -size), point + Vector2(size * facing, 0.0),
		point + Vector2(0.0, size), point - Vector2(size * facing, 0.0), point + Vector2(0.0, -size)])
	canvas.draw_polyline(warning, Color(SWEEP_SHADOW, strength * 0.9), 4.2, true)
	canvas.draw_polyline(warning, Color(SWEEP_RED, strength), 1.8, true)


static func draw_puppet_chips(canvas: CanvasItem, facing: int, center: Vector2, travel: float, strength: float) -> void:
	for i in 5:
		var theta := -0.83 + float(i) * 0.31
		var ray := Vector2.from_angle(theta)
		var point := center + ray * (39.0 + (11.0 + float(i % 3) * 5.0) * travel)
		var tail := point - ray * (9.0 - float(i % 3) * 2.0)
		canvas.draw_line(mirror(tail, facing), mirror(point, facing), Color(SWEEP_SHADOW, strength), 4.2, true)
		canvas.draw_line(mirror(tail, facing), mirror(point, facing), Color(SWEEP_CORE, strength), 1.8, true)


static func mirror(point: Vector2, facing: int) -> Vector2:
	return Vector2(point.x * facing, point.y)


static func draw_moth_orb(canvas: CanvasItem, direction: Vector2, radius: float, age: float) -> void:
	# The core stays on the collision center. The taper points away from travel.
	var size := radius / 10.0
	canvas.draw_set_transform(Vector2.ZERO, direction.angle(), Vector2.ONE * size)
	var flame := sin(age * 26.0)
	var other := sin(age * 26.0 + 1.7)
	var reach := 28.0 + 4.0 * sin(age * 18.0)
	var wake := PackedVector2Array([
		Vector2(1, -8), Vector2(-12, -7), Vector2(-21, -4.0 + flame * 2.0),
		Vector2(-reach, other * 2.2), Vector2(-22, 4.0 + other * 1.5), Vector2(-11, 7), Vector2.ZERO,
	])
	canvas.draw_polygon(wake, PackedColorArray([
		Color(ORB_EMBER, 0.92), Color(ORB_EMBER, 0.94), Color(ORB_EMBER, 0.8),
		Color(ORB_EMBER, 0.17), Color(ORB_SHADOW, 0.61), Color(ORB_SHADOW, 0.92), ORB_SHADOW,
	]))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-5, -3.8), Vector2(-12, -4.0), Vector2(-23.0, flame * 1.7),
		Vector2(-13, 2.0), Vector2(-5, 3.0),
	]), Color(ORB_GOLD, 0.89))
	canvas.draw_circle(Vector2.ZERO, 15.0, Color(ORB_EMBER, 0.24), true, -1.0, true)
	canvas.draw_circle(Vector2.ZERO, 11.0, ORB_SHADOW, true, -1.0, true)
	canvas.draw_circle(Vector2.ZERO, 9.7, ORB_EMBER, true, -1.0, true)
	canvas.draw_circle(Vector2(1.4, -0.8), 8.0, ORB_ORANGE, true, -1.0, true)
	canvas.draw_arc(Vector2.ZERO, 8.9, -1.22, 1.08, 10, ORB_GOLD, 1.8, true)
	canvas.draw_circle(Vector2(2.5, -1.0), 5.4, ORB_GOLD, true, -1.0, true)
	canvas.draw_circle(Vector2(3.7, -2.0), 3.3 + 0.30 * flame, LIGHT, true, -1.0, true)
	for index in 2:
		var t := fposmod(age * 3.2 + float(index) * 0.5, 1.0)
		var side := -1.0 if index == 0 else 1.0
		var spark := Vector2(lerpf(-9.0, -30.0, t), side * lerpf(5.0, 10.0, t))
		canvas.draw_line(spark, spark - Vector2(4.0 * (1.0 - t), 0.0), Color(ORB_GOLD, 0.9 * (1.0 - t)), 1.9, true)
	canvas.draw_set_transform(Vector2.ZERO)
