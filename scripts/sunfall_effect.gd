extends Node2D

const Brush = preload("res://scripts/brush_trail.gd")
const Art = preload("res://scripts/sunfall_art.gd")

enum Kind { LAUNCH, CUT, IMPACT, HIT }

const CRIMSON := Color("e84022")
const AMBER := Color("ff9a42")
const GOLD := Color("ffc568")
const WHITE_FIRE := Color("fff2c7")
const ASH_LIGHT := Color("e1ddd1")
const SEAL_PIVOT := Vector2(354.0, 288.0)
const SEAL_RADIUS := 287.0
const SEAL_SECTORS := 6
const CUTS := [
	Vector3(75.0, -155.0, -36.0),
	Vector3(-125.0, 198.0, 29.0),
	Vector3(160.0, -188.0, -8.0),
	Vector3(110.0, -193.0, -37.0),
	Vector3(-135.0, 224.0, 22.0),
]
const CUT_HEIGHT := [1.08, 0.82, 0.54, 0.94, 0.92]
const IMPACT_FRAMES := [0.036, 0.084, 0.154, 0.226, 0.318, 0.430, 0.565, 0.76]

var kind: Kind
var facing: int
var cut: int
var age := 0.0
var lifetime: float


static func emit(arena: Node2D, world_at: Vector2, effect: Kind, direction: int, index := 0) -> void:
	var fx = load("res://scripts/sunfall_effect.gd").new()
	fx.kind = effect
	fx.facing = direction
	fx.cut = index
	fx.position = arena.to_local(world_at)
	fx.lifetime = [0.39, 0.36, 0.98, 0.22][effect]
	fx.z_index = 3 if effect in [Kind.CUT, Kind.HIT] else 1
	arena.add_child(fx)


func _physics_process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	match kind:
		Kind.LAUNCH: draw_launch()
		Kind.CUT: draw_cut()
		Kind.IMPACT: draw_impact()
		Kind.HIT: draw_hit()


func draw_launch() -> void:
	var t := age / lifetime
	var lift := 1.0 - pow(1.0 - t, 3.0)
	var alpha := pow(1.0 - t, 1.25)
	var release := 1.0 - pow(1.0 - t, 2.4)
	var seal_alpha := 1.0 - smoothstep(0.07, lifetime, age)
	draw_seal(self, Vector2(-5.0, -23.0), Vector2(254.0, 75.0 + 51.0 * release),
		-0.38 + age * 3.0, 84.0 * release, seal_alpha)
	for side in [-1.0, 1.0]:
		var wing := PackedVector2Array()
		for step in 19:
			var u := float(step) / 18.0
			wing.append(Vector2(side * (12.0 + u * (44.0 + lift * 58.0)), -5.0 - lift * 190.0 * u * u))
		Brush.paint(self, wing, 23.0 * (1.0 - 0.62 * t), Brush.Ink.SCARLET, age, alpha)
		sprite(self, Art.detail(Art.Detail.PLUME), Vector2(side * (31.0 + t * 69.0), -30.0 - lift * 82.0),
			128.0 * (0.53 + t), side * (-0.55 - t * 0.9), alpha * 0.8, side < 0.0)
	sparks(Vector2(0.0, -19.0), 22, Vector2(0.0, -181.0), 169.0, 5.7)


func draw_cut() -> void:
	var t := age / lifetime
	var form: Vector3 = CUTS[cut]
	var center := Vector2((43.0 + cut * 5.0) * facing, -63.0)
	var strength := (0.77 + 0.23 * smoothstep(0.0, 0.12, t)) * (1.0 - smoothstep(0.18, 1.0, t))
	var span := lerpf(0.53, 1.0, smoothstep(0.0, 0.58, t))
	var phase := lerpf(0.40, 1.21, 1.0 - pow(1.0 - t, 2.4))
	var radius := Vector2(158.0 + cut * 9.0, (96.0 + cut * 6.0) * CUT_HEIGHT[cut]) * (0.92 + 0.22 * t)

	var wash := curve(center, radius * Vector2(1.10, 1.02), form, span, phase - 0.11)
	var blade := curve(center, radius, form, span, phase)
	var counter := curve(center + Vector2(-17.0 * facing, 18.0), radius * 0.78,
		Vector3(-form.x - 33.0, -form.y * 0.90, -form.z + 16.0), span * 0.85, phase - 0.05)
	var tip := blade[-1]
	var axis := (tip - blade[7]).normalized()
	var length := (155.0 + float(cut) * 13.0) * (0.90 + 0.34 * t)
	var wake := tip - axis * (0.48 * length) + (tip - center).normalized() * (14.0 + 30.0 * t)
	sprite(self, Art.element(Art.Element.INK), wake, length * 1.63,
		axis.angle() + facing * 0.10, 0.86 * (1.0 - smoothstep(0.31, 1.0, t)))
	Brush.paint(self, wash, (47.0 + cut * 3.0) * (1.0 - t * 0.54), Brush.Ink.SCARLET,
		age * 1.8, strength, Color("ffbd99"))
	var counter_ink := Brush.Ink.SOLAR if cut == CUTS.size() - 1 else Brush.Ink.SCARLET
	Brush.paint(self, counter, (26.0 + cut * 3.0) * (1.0 - t * 0.65), counter_ink,
		age * 2.4, strength * 0.92)
	Brush.paint(self, blade, (39.0 + cut * 4.0) * (1.0 - t * 0.55), Brush.Ink.SOLAR,
		age * 1.4, strength, Color(1.17, 1.09, 1.0))
	var cutting_edge := slash_path(tip, axis, length, 14.0 * facing)
	Brush.stroke(self, cutting_edge, (12.0 + float(cut) * 1.6) * (1.0 - 0.63 * t),
		CRIMSON, WHITE_FIRE, strength)
	Brush.glint(self, tip, 28.0 * strength, axis.angle(), WHITE_FIRE, strength)
	for i in 4:
		var at := blade[int((0.32 + float(i) * 0.19) * (blade.size() - 1))]
		var outward := (at - center).normalized()
		sprite(self, Art.detail(Art.Detail.FEATHER), at + outward * (9.0 + t * 53.0),
			(21.0 + i * 6.0) * (0.9 + t * 0.8), outward.angle() + 2.1 + t,
			strength * 0.85)
	sparks(center + Vector2(42.0 * facing, -6.0), 24, Vector2(102.0 * facing, -30.0), 235.0, 5.0)


func draw_hit() -> void:
	var alpha := 1.0 - smoothstep(0.0, lifetime, age)
	var spread := 1.0 + age * 3.0
	Brush.glint(self, Vector2.ZERO, (25.0 if cut == 1 else 13.0) * spread * alpha,
		-0.42 * facing, WHITE_FIRE, alpha)
	sparks(Vector2.ZERO, 8 if cut == 1 else 5, Vector2(76.0 * facing, -44.0), 105.0, 4.0)


func curve(center: Vector2, radius: Vector2, form: Vector3, span: float, phase: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in 31:
		var u := float(i) / 30.0
		var angle := deg_to_rad(form.x + form.y * (phase - span * (1.0 - u)))
		var curl := 0.88 + 0.12 * u + 0.035 * sin(u * TAU)
		var point := (Vector2.from_angle(angle) * radius * curl).rotated(deg_to_rad(form.z))
		path.append(center + point * Vector2(facing, 1.0))
	return path


func draw_impact() -> void:
	var split := smoothstep(0.0, 0.22, age)
	var ground_fade := 1.0 - smoothstep(0.31, lifetime, age)
	var at := Vector2(0.0, -3.0)
	var cracks := Art.detail(Art.Detail.FISSURE)
	var crack_size := Vector2(lerpf(156.0, 568.0, split), 86.0)
	draw_texture_rect(cracks, Rect2(at - crack_size * 0.5, crack_size), false, Color(WHITE_FIRE, ground_fade))

	if age < IMPACT_FRAMES[-1]:
		var index := 0
		while age >= IMPACT_FRAMES[index]:
			index += 1
		var fire := Art.burst(index)
		var stretch := Vector2(1.10 + split * 0.22, 0.91 + 0.09 * split)
		var fire_size := fire.get_size() * stretch
		var offset: Vector2 = Art.BURST_FOOT[index] * stretch
		var opacity := 1.0 - smoothstep(0.36, 0.76, age)
		draw_texture_rect(fire, Rect2(at - offset, fire_size), false, Color(Color.WHITE, opacity))

	for side in [-1.0, 1.0]:
		draw_fire_wave(side, split)
		draw_ash_wave(side)
	var flash := pow(1.0 - smoothstep(0.0, 0.16, age), 1.5)
	Brush.glint(self, at + Vector2.UP * 8.0, 140.0 * flash, 0.0, WHITE_FIRE, flash)
	Brush.glint(self, at + Vector2.UP * 12.0, 72.0 * flash, PI * 0.5, WHITE_FIRE, flash)
	Brush.halo(self, at, Vector2(24.0 + split * 271.0, 5.0 + split * 32.0),
		age * 6.0, 2.76, ASH_LIGHT, ground_fade * 0.70)
	draw_slag()
	sparks(at, 48, Vector2(0.0, -162.0), 348.0, 7.0)


func draw_fire_wave(side: float, split: float) -> void:
	var energy := 1.0 - smoothstep(0.23, 0.63, age)
	var front := 51.0 + 252.0 * smoothstep(0.0, 0.37, age)
	var trail := maxf(0.0, front - 158.0 - split * 38.0)
	var path := PackedVector2Array()
	var crest := PackedVector2Array()
	for i in 23:
		var u := float(i) / 22.0
		var x := side * lerpf(trail, front, u)
		var y := -15.0 - sin(u * PI) * (15.0 + split * 14.0)
		path.append(Vector2(x, y + sin(u * 15.0 - age * 20.0) * 4.0))
		crest.append(Vector2(x * 1.02, y - 19.0 + cos(u * TAU) * 8.0))
	Brush.paint(self, path, 35.0 * (0.80 + 0.20 * split), Brush.Ink.CINDER, age * 1.8, energy)
	Brush.paint(self, crest, 14.0 * (1.0 + 0.12 * sin(age * 31.0)), Brush.Ink.SOLAR,
		age, energy * 0.79, GOLD)


func draw_ash_wave(side: float) -> void:
	var roll := 1.0 - pow(1.0 - clampf(age / 0.52, 0.0, 1.0), 2.25)
	var opacity := smoothstep(0.0, 0.067, age) * (1.0 - smoothstep(0.31, 0.88, age))
	var at := Vector2(side * (23.0 + 226.0 * roll), -28.0 - 13.0 * roll)
	var ash := Art.element(Art.Element.ASH)
	sprite(self, ash, at, 79.0 + 156.0 * roll, -side * 0.05, opacity * 0.88, side > 0.0)
	sprite(self, ash, at * Vector2(0.76, 0.53) + Vector2(0.0, -15.0),
		63.0 + 125.0 * roll, side * 0.07, opacity * 0.36, side > 0.0)


func draw_slag() -> void:
	var obsidian := Art.element(Art.Element.OBSIDIAN)
	for i in 11:
		var lane := float(i) / 10.0
		var t := age - fmod(float(i) * 0.027, 0.087)
		if t < 0.0:
			continue
		var velocity := Vector2(lerpf(-398.0, 398.0, lane), -225.0 - fmod(i * 85.0, 176.0))
		var at := velocity * t + Vector2(lerpf(-43.0, 43.0, lane), -10.0 + 401.0 * t * t)
		var life := (1.0 - smoothstep(0.33, 0.78, t)) * smoothstep(0.0, 19.0, -at.y)
		var width := (19.0 + fmod(i * 5.6, 23.0)) * (0.85 + 0.15 * life)
		var turn := float(i) * 1.7 + t * lerpf(-15.0, 15.0, lane)
		sprite(self, obsidian, at, width, turn, life, i % 2 == 0)


func sparks(at: Vector2, count: int, drift: Vector2, speed: float, size: float) -> void:
	for i in count:
		var theta := float(i) * 2.39996 + cut * 0.63
		var velocity := Vector2.from_angle(theta) * speed * (0.31 + fmod(i * 0.373, 0.69)) + drift
		var span := lifetime * (0.53 + fmod(i * 0.114, 0.47))
		var alpha := 1.0 - smoothstep(0.02, span, age)
		var point := at + velocity * age + Vector2(0.0, 136.0 * age * age)
		var trail := velocity.normalized() * (8.0 + alpha * 18.0)
		draw_line(point - trail, point, Color(CRIMSON, alpha * 0.72), 1.3, true)
		Brush.glint(self, point, size * alpha * (0.47 + fmod(i * 0.39, 0.53)), theta,
			WHITE_FIRE if i % 3 == 0 else AMBER, alpha)


static func sprite(layer: Node2D, texture: Texture2D, at: Vector2, width: float,
		angle: float, opacity: float, flip := false) -> void:
	if opacity < 0.02:
		return
	var size := texture.get_size() * (width / texture.get_width())
	layer.draw_set_transform(at, angle, Vector2(-1.0 if flip else 1.0, 1.0))
	layer.draw_texture_rect(texture, Rect2(-size * 0.5, size), false, Color(Color.WHITE, opacity))
	layer.draw_set_transform(Vector2.ZERO)


static func draw_seal(layer: Node2D, at: Vector2, size: Vector2, spin: float,
		scatter: float, opacity: float) -> void:
	if opacity < 0.024:
		return
	var seal := Art.element(Art.Element.SEAL)
	var sheet_size := seal.atlas.get_size()
	var scale := size / seal.region.size
	var sweep := TAU / SEAL_SECTORS
	# The painted radial seams let each piece spin around its own center.
	for sector in SEAL_SECTORS:
		var start := float(sector) * sweep
		var middle := start + sweep * 0.5
		var pivot := Vector2.from_angle(middle) * (SEAL_RADIUS * 0.69)
		var drift := Vector2.from_angle(middle + spin) * Vector2(1.0, 0.56) * scatter
		drift.y -= scatter * (0.12 + float(sector % 3) * 0.12)
		var twist := scatter * (0.009 if sector % 2 == 0 else -0.011)
		var center := at + drift + pivot.rotated(spin) * scale
		var vertices := PackedVector2Array([center + (-pivot).rotated(spin + twist) * scale])
		var uv := PackedVector2Array([SEAL_PIVOT / sheet_size])
		for step in 9:
			var point := Vector2.from_angle(start + sweep * float(step) / 8.0) * SEAL_RADIUS
			vertices.append(center + (point - pivot).rotated(spin + twist) * scale)
			uv.append((SEAL_PIVOT + point) / sheet_size)
		layer.draw_polygon(vertices, PackedColorArray([Color(Color.WHITE, opacity)]), uv, seal.atlas)


static func slash_path(tip: Vector2, axis: Vector2, length: float, bend: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 17:
		var u := float(i) / 16.0
		line.append(tip - axis * (length * (1.0 - u)) + axis.orthogonal() * (sin(PI * u) * bend))
	return line


static func draw_blade_streak(layer: Node2D, near: bool, tip: Vector2, axis: Vector2,
		length: float, width: float, time: float, opacity: float) -> void:
	if not near:
		sprite(layer, Art.element(Art.Element.INK), tip - axis * length * 0.54,
			length * 1.31, axis.angle(), opacity * 0.85)
		return
	var path := slash_path(tip, axis, length, 10.0)
	Brush.paint(layer, path, width, Brush.Ink.SCARLET, time * 1.9, opacity)
	Brush.paint(layer, path, width * 0.63, Brush.Ink.SOLAR, time, opacity)
	Brush.stroke(layer, path, width * 0.29, CRIMSON, WHITE_FIRE, opacity)
	Brush.glint(layer, tip - axis * 6.0, width * 0.70, axis.angle(), WHITE_FIRE, opacity)


static func draw_attached(layer: Node2D, hero, near: bool) -> void:
	var time: float = hero.action_time
	var face: float = hero.facing
	if not hero.sunfall.launched:
		var charge := smoothstep(0.0, float(hero.action.launch_at), time)
		if near:
			var tip := layer.to_local(hero.held_weapon.staff_tip())
			Brush.halo(layer, tip, Vector2(28.0, 24.0) * (1.47 - charge * 0.71),
				time * 19.0, 1.88, CRIMSON, charge)
			Brush.glint(layer, tip, charge * 23.0, -time * 3.0, WHITE_FIRE, charge)
		else:
			draw_seal(layer, Vector2(-5.0, -23.0), Vector2(254.0, 75.0) * (0.58 + 0.42 * charge),
				-0.96 + 0.58 * charge, 0.0, charge)
	elif hero.sunfall.landed_at < 0.0:
		var dive_at: float = hero.action.dive_at
		var first_cut: float = hero.action.cuts[0][0]
		if time < first_cut:
			var rise := smoothstep(float(hero.action.launch_at), first_cut, time)
			var axis := Vector2(face * (0.61 - rise * 0.29), -1.0).normalized()
			var tip := Vector2(face * (20.0 + rise * 24.0), -97.0 - 43.0 * rise)
			draw_blade_streak(layer, near, tip, axis, 89.0 + rise * 87.0,
				23.0 + rise * 14.0, time, 0.98)
		elif time >= dive_at - 0.092:
			var focus := smoothstep(dive_at - 0.092, dive_at + 0.057, time)
			var axis := Vector2(0.15 * face * (1.0 - focus), 1.0).normalized()
			var tip := Vector2(-10.0 * face * (1.0 - focus), -42.0 + 35.0 * focus)
			draw_blade_streak(layer, near, tip, axis, 125.0 + focus * 151.0,
				23.0 + focus * 31.0, time, 0.61 + 0.39 * focus)
