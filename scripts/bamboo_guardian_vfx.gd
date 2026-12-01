extends Node2D

const INK := Color("173431")
const JADE := Color("49c7a1")
const JADE_LIGHT := Color("d4ffe9")
const BRASS := Color("efb963")
const LIGHT := Color("fff3ce")
const DUST_DARK := Color("79613d")
const DUST_LIGHT := Color("ddc892")
const TRACK_SPACING := 32.0

enum Dust { LAUNCH, TRACK, BRAKE, SWEEP }

var skill := ""
var stage := ""
var progress := 0.0
var age := 0.0
var bearing := 1
var attack_offset := Vector2.ZERO
var attack_size := Vector2.ZERO
var previous_x := 0.0
var track_distance := 0.0
var dust: Array[Dictionary] = []
var foreground: Node2D


func _ready() -> void:
	show_behind_parent = true
	previous_x = global_position.x
	foreground = Node2D.new()
	foreground.z_index = 3
	foreground.draw.connect(draw_foreground)
	add_child(foreground)


func _physics_process(delta: float) -> void:
	var guardian = get_parent()
	var hero = guardian.arena.player
	if guardian.dead or not is_instance_valid(hero) or hero.dead:
		if not skill.is_empty() or not dust.is_empty():
			skill = ""
			stage = ""
			dust.clear()
			redraw_layers()
		return
	var had_art := not skill.is_empty() or not dust.is_empty()
	for i in range(dust.size() - 1, -1, -1):
		dust[i].age += delta
		if dust[i].age >= dust[i].length:
			dust.remove_at(i)
	var x := global_position.x
	var distance := absf(x - previous_x)
	previous_x = x
	var next_stage: String = guardian.phase
	var next_skill: String = guardian.move_name
	if next_skill not in ["sweep", "charge"] or next_stage not in ["windup", "active", "recover"]:
		skill = ""
		stage = ""
		if had_art:
			redraw_layers()
		return
	var entered := next_skill != skill or next_stage != stage
	var was_charging := skill == "charge" and stage == "active"
	skill = next_skill
	stage = next_stage
	bearing = int(guardian.facing)
	var tuning: Dictionary = guardian.config[skill]
	var phase_key := "recovery" if stage == "recover" else stage
	var duration := float(tuning[phase_key])
	age = clampf(duration - float(guardian.phase_time), 0.0, duration)
	progress = age / duration
	attack_offset = Vector2(tuning.hitbox_offset[0], tuning.hitbox_offset[1])
	attack_size = Vector2(tuning.hitbox_size[0], tuning.hitbox_size[1])
	if skill == "charge":
		if stage == "active":
			if entered:
				track_distance = 0.0
				emit_dust(-37.0, Dust.LAUNCH, 0.42)
			track_distance += distance
			if track_distance >= TRACK_SPACING:
				track_distance = fposmod(track_distance, TRACK_SPACING)
				emit_dust(-39.0, Dust.TRACK, 0.30)
		elif stage == "recover" and was_charging:
			emit_dust(32.0, Dust.BRAKE, 0.46)
	elif stage == "active" and entered:
		emit_dust(attack_offset.x * 1.13, Dust.SWEEP, 0.31)
	redraw_layers()


func redraw_layers() -> void:
	queue_redraw()
	foreground.queue_redraw()


func emit_dust(offset: float, kind: int, length: float) -> void:
	var foot := global_position + Vector2(offset * bearing, -2.0)
	dust.append({"world": foot, "face": bearing, "kind": kind, "age": 0.0, "length": length})


func _draw() -> void:
	for burst in dust:
		draw_dust(burst)
	if skill != "charge":
		return
	if stage == "windup":
		draw_compression(smoothstep(0.33, 0.93, progress))
	elif stage == "active":
		draw_charge_wake()


func draw_foreground() -> void:
	if skill == "sweep":
		match stage:
			"windup":
				draw_sweep_windup(smoothstep(0.37, 0.96, progress))
			"active":
				draw_sweep()
			"recover":
				if age < 0.17:
					draw_sweep_chips(1.0 + age * 4.0, 0.75 * (1.0 - age / 0.17))
	elif skill == "charge" and stage == "active":
		draw_charge_front()


func draw_sweep_windup(strength: float) -> void:
	if strength <= 0.0:
		return
	var tip := Vector2(-143.0, -192.0)
	var side := 1.0 - strength
	var edge := PackedVector2Array([tip + Vector2(-33.0 - 18.0 * side, 22.0), tip + Vector2(-8.0, 16.0),
		tip + Vector2(12.0, -2.0), tip + Vector2(1.0, -14.0)])
	stroke(foreground, edge, JADE_LIGHT, 2.4, strength * 0.83)
	for i in 3:
		var p := tip + Vector2(-34.0 - i * 11.0, 17.0 + i * 7.0) * side
		draw_chip(foreground, p, -0.6 - float(i) * 0.35, 6.0 - i * 1.1, BRASS, strength * 0.88)


func draw_sweep() -> void:
	var strength := 1.0 - 0.78 * smoothstep(0.55, 1.0, progress)
	var origin := attack_offset - Vector2(61.0, 9.0)
	var radius := Vector2(attack_size.x * 0.59, attack_size.y * 0.52)
	var first := lerpf(-1.31, -0.97, smoothstep(0.62, 1.0, progress))
	var last := lerpf(0.20, 1.19, smoothstep(0.0, 0.44, progress))
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var vein := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		var normal := Vector2.from_angle(lerpf(first, last, t))
		var p := origin + normal * radius + Vector2(20.0 * t, 8.0 * t)
		var width := 1.2 + pow(sin(PI * t), 0.76) * 36.0
		outer.append(p + normal * width * 0.60)
		inner.append(p - normal * width * 0.76)
		upper.append(p + normal * width * 0.33)
		lower.append(p - normal * width * 0.20)
		if i >= 6 and i <= 20:
			vein.append(p - normal * (width * 0.53 + 2.0))
	ribbon(foreground, outer, inner, Color(JADE, strength), Color(INK, strength))
	stroke(foreground, outer, INK, 6.0, strength)
	ribbon(foreground, upper, lower, Color(JADE_LIGHT, strength), Color(JADE, strength))
	stroke(foreground, upper, LIGHT, 2.6, strength)
	stroke(foreground, vein, BRASS, 2.4, strength * 0.94)
	var echo := PackedVector2Array()
	for i in 10:
		var theta := lerpf(-0.96, minf(last - 0.12, 0.71), float(i) / 9.0)
		echo.append(origin + Vector2.from_angle(theta) * (radius + Vector2(34.0, 19.0)))
	stroke(foreground, echo, INK, 5.3, strength * 0.88)
	stroke(foreground, echo, JADE_LIGHT, 2.35, strength * 0.9)
	draw_sweep_chips(progress, strength)


func draw_sweep_chips(t: float, strength: float) -> void:
	for i in 7:
		var angle := -1.01 + float(i) * 0.225
		var ray := Vector2.from_angle(angle)
		var p := attack_offset + Vector2(26.0, -8.0) + ray * (58.0 + (18.0 + (i % 3) * 9.0) * t)
		draw_chip(foreground, p, angle + 0.42 * t, 10.2 - float(i % 3) * 1.8, JADE_LIGHT if i % 2 == 0 else BRASS, strength)


func draw_compression(strength: float) -> void:
	if strength <= 0.0:
		return
	for i in 4:
		var depth := float(i)
		var p := Vector2(-27.0 - 8.0 * depth, -7.0 - depth * 7.0)
		var squeeze := lerpf(1.0, 0.45, progress)
		var line := PackedVector2Array([p - Vector2((94.0 - 13.0 * depth) * squeeze, -10.0),
			p - Vector2(32.0 * squeeze, 5.0), p + Vector2(23.0 - 3.0 * depth, 0.0)])
		stroke(self, line, DUST_DARK, 7.0 - depth, strength * 0.83)
		stroke(self, line, DUST_LIGHT, 3.3 - depth * 0.48, strength * 0.81)


func draw_charge_wake() -> void:
	for i in 5:
		var lane := float(i)
		var flicker := 0.83 + 0.17 * sin(age * 29.0 + lane * 1.9)
		var p := Vector2(-34.0 - 6.0 * lane, -18.0 - lane * 16.0)
		var reach := (122.0 - 14.0 * lane) * flicker
		var streak := PackedVector2Array([p - Vector2(reach, -9.0), p - Vector2(reach * 0.52, 2.0), p])
		stroke(self, streak, INK, 10.0 - lane, 0.81)
		stroke(self, streak, BRASS if i == 0 else JADE_LIGHT, 5.5 - lane * 0.61, 0.82)


func draw_charge_front() -> void:
	var strength := lerpf(0.96, 0.75, smoothstep(0.63, 1.0, progress))
	var extension := attack_size.x * 0.5
	var root := Vector2(extension + 4.0, attack_offset.y - 11.0)
	var nose := 32.0 + 3.0 * sin(age * 27.0)
	var top := PackedVector2Array([root + Vector2(-21.0, -78.0), root + Vector2(16.0, -56.0), root + Vector2(nose, -22.0)])
	var top_inside := PackedVector2Array([top[0], root + Vector2(8.0, -39.0), root + Vector2(nose - 8.0, -13.0)])
	var boot := PackedVector2Array([root + Vector2(nose + 2.0, 14.0), root + Vector2(17.0, 48.0), root + Vector2(-36.0, 65.0)])
	var boot_inside := PackedVector2Array([root + Vector2(nose - 12.0, 9.0), root + Vector2(4.0, 37.0), boot[2]])
	for edge in [top, boot]:
		stroke(foreground, edge, INK, 8.0, strength)
	ribbon(foreground, top, top_inside, Color(LIGHT, strength), Color(JADE, strength * 0.98))
	ribbon(foreground, boot, boot_inside, Color(LIGHT, strength), Color(JADE, strength * 0.98))
	stroke(foreground, top, BRASS, 2.8, strength)
	stroke(foreground, boot, BRASS, 2.8, strength)
	for i in 4:
		var t := fposmod(age * 5.8 + float(i) * 0.24, 1.0)
		var p := Vector2(-25.0 - t * (85.0 + i * 11.0), -8.0 - float(i) * 10.0 - t * 11.0)
		draw_chip(foreground, p, 0.13 + float(i) * 0.21, lerpf(9.0, 3.0, t), BRASS, 0.89 * (1.0 - t))


func draw_dust(burst: Dictionary) -> void:
	var p := to_local(Vector2(burst.world))
	var t := float(burst.age) / float(burst.length)
	var fade := 1.0 - smoothstep(0.25, 1.0, t)
	var direction := float(burst.face)
	var heavy: bool = burst.kind in [Dust.LAUNCH, Dust.BRAKE]
	var travel_sign := direction if burst.kind in [Dust.BRAKE, Dust.SWEEP] else -direction
	var count := 5 if heavy else 3
	if heavy and t < 0.52:
		var rim_strength := 1.0 - smoothstep(0.12, 0.52, t)
		var reach := lerpf(21.0, 64.0, t * 1.9)
		var ridge := PackedVector2Array([p + Vector2(-28.0 * travel_sign, -1.0), p + Vector2(-16.0 * travel_sign, -7.0),
			p + Vector2(9.0 * travel_sign, -11), p + Vector2(reach * travel_sign, -6)])
		draw_polyline(ridge, Color(DUST_DARK, rim_strength * 0.90), 6.0, true)
		draw_polyline(ridge, Color(DUST_LIGHT, rim_strength * 0.95), 2.6, true)
	for i in count:
		var seed := float(i)
		var x := lerpf(-16.0, 40.0, seed / float(count - 1)) + t * (20.0 + seed * 6.0)
		var y := -4.0 - t * (13.0 + 4.0 * fposmod(seed, 3.0))
		var center := p + Vector2(x * travel_sign, y)
		var width := lerpf(15.0, 29.0, t) * (1.24 if heavy else 0.91) - seed * 1.3
		var height := lerpf(8.0, 14.0, t) - seed * 0.64
		var edges := PackedVector2Array()
		for j in 9:
			var theta := TAU * float(j) / 9.0
			var radius := 0.88 + 0.16 * sin(float(j) * 2.3 + seed)
			edges.append(center + Vector2.from_angle(theta) * Vector2(width, height) * radius)
		draw_colored_polygon(edges, Color(DUST_DARK, fade * (0.67 if heavy else 0.51)))
		draw_line(center - Vector2(width * 0.85, height * 0.13), center + Vector2(width * 0.64, -height * 0.72), Color(DUST_LIGHT, fade * 0.76), 2.4, true)


func draw_chip(canvas: CanvasItem, p: Vector2, tilt: float, size: float, color: Color, strength: float) -> void:
	var axis := Vector2.from_angle(tilt) * size
	var normal := axis.orthogonal().normalized()
	var shard := PackedVector2Array([p + axis, p + normal * 2.5, p - axis * 0.68, p - normal * 1.7])
	canvas.draw_colored_polygon(mirror(shard), Color(INK, strength))
	var edge := PackedVector2Array([p + axis * 0.81, p + normal * 1.3, p - axis * 0.47, p - normal * 0.76])
	canvas.draw_colored_polygon(mirror(edge), Color(color, strength))


func ribbon(canvas: CanvasItem, outer: PackedVector2Array, inner: PackedVector2Array, lit: Color, shadow: Color) -> void:
	var polygon := outer.duplicate()
	var colors := PackedColorArray()
	for i in outer.size():
		colors.append(lit)
	for i in range(inner.size() - 1, -1, -1):
		if inner[i] == outer[i]:
			continue
		polygon.append(inner[i])
		colors.append(shadow)
	canvas.draw_polygon(mirror(polygon), colors)


func stroke(canvas: CanvasItem, path: PackedVector2Array, color: Color, width: float, strength: float) -> void:
	canvas.draw_polyline(mirror(path), Color(color, strength), width, true)


func mirror(path: PackedVector2Array) -> PackedVector2Array:
	if bearing > 0:
		return path
	var result := PackedVector2Array()
	for point in path:
		result.append(Vector2(-point.x, point.y))
	return result
