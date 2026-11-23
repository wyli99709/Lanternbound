extends Node2D

const Art = preload("res://scripts/golden_art.gd")
const Brush = preload("res://scripts/brush_trail.gd")
const Motion = preload("res://scripts/player_combat_motion.gd")

const GOLD := Color("ffbd64")
const IVORY := Color("fff3c9")
const JADE := Color("7bc4ad")

var age := 0.0
var life := 0.0
var face := 1
var heavy := false
var target_hit := false
var move: Dictionary
var fist := Vector2.ZERO
var born_on_tick := 0


static func emit(arena: Node2D, origin: Vector2, direction: int, profile: Dictionary,
		hand: Vector2, final: bool) -> void:
	var effect = load("res://scripts/golden_punch.gd").new()
	effect.face = direction
	effect.heavy = final
	effect.move = profile
	effect.fist = hand
	effect.life = 0.77 if final else 0.40
	effect.position = arena.to_local(origin)
	effect.z_index = 3
	arena.add_child(effect)


static func emit_hit(arena: Node2D, point: Vector2, direction: int, final: bool) -> void:
	var effect = load("res://scripts/golden_punch.gd").new()
	effect.face = direction
	effect.heavy = final
	effect.target_hit = true
	effect.life = 0.26 if final else 0.19
	effect.position = arena.to_local(point)
	effect.z_index = 3
	arena.add_child(effect)


# The same leading point drives both the rendered punch and the swept damage area.
static func front_at(hand: Vector2, profile: Dictionary, elapsed: float) -> Vector2:
	var finish := Motion.point(profile.tip)
	var start := hand + (finish - hand).normalized() * 34.0
	var progress := clampf(elapsed / float(profile.active_for), 0.0, 1.0)
	var advance := 1.0 - pow(1.0 - progress, 2.28)
	return start.lerp(finish, advance) + Vector2(0.0, sin(PI * advance) * float(profile.bend))


func _ready() -> void:
	born_on_tick = Engine.get_physics_frames()


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() == born_on_tick:
		return
	age += delta
	if age >= life:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	if target_hit:
		draw_hit()
	else:
		draw_pressure()


func draw_pressure() -> void:
	var tip := front_at(fist, move, age)
	var direction := (tip - fist).normalized()
	var mirror := Vector2(face, 1.0)
	var ease_in := smoothstep(0.0, 0.067 if heavy else 0.038, age)
	var tail := smoothstep(float(move.active_for), life, age)
	var strength := (0.46 + 0.54 * ease_in) * (1.0 - tail)
	var start := fist + direction * (-23.0 + tail * (99.0 if heavy else 59.0))
	var width := (72.0 if heavy else 51.0) * (0.54 + 0.58 * ease_in) * (1.0 - tail * 0.46)
	var curve := 20.0 + float(move.bend) * 0.45
	var path := PackedVector2Array()
	var spine := PackedVector2Array()
	for i in 28:
		var u := float(i) / 27.0
		var bend := sin(PI * u)
		var point := start.lerp(tip, u)
		path.append((point + Vector2(0.0, bend * curve)) * mirror)
		spine.append((point + Vector2(0.0, bend * (curve - 11.0))) * mirror)
	var gust := Art.detail(Art.Detail.WIND)
	Brush.paint(self, path, width, Brush.Ink.GOLD, age * 1.6, strength,
		Color.WHITE, Vector2(0.0, 1.0), gust)
	Brush.paint(self, spine, width * 0.57, Brush.Ink.GOLD, age * 2.7, strength * 0.74,
		IVORY, Vector2(0.0, 1.0), gust)
	Brush.stroke(self, spine, width * 0.25, GOLD, IVORY, strength * 0.92)
	if heavy:
		var spread := maxf(93.0, start.distance_to(tip) + 24.0)
		var center := tip - direction * spread * 0.5
		Art.stamp(self, Art.pressure(age / life), center * mirror, Vector2(spread, spread * 0.8),
			direction.angle() * face, 0.94 * (1.0 - smoothstep(0.42, life, age)), face < 0)
	draw_rings(start, tip, direction, width, strength)
	var glint_size := width * 0.75 * strength
	var head := (tip - direction * glint_size) * mirror
	Brush.glint(self, head, glint_size, direction.angle() * face, IVORY, strength)
	draw_fragments(fist.lerp(tip, 0.73) * mirror, 22 if heavy else 11, strength)


func draw_rings(start: Vector2, tip: Vector2, direction: Vector2, width: float, strength: float) -> void:
	for i in (4 if heavy else 3):
		var progress := clampf((age - float(i) * 0.038) / (0.33 if heavy else 0.25), 0.0, 1.0)
		var fade := sin(PI * progress) * strength
		var spread := Vector2(width * (0.32 + 0.46 * progress), width * (0.68 + progress))
		var center := start.lerp(tip - direction * spread.x, progress) * Vector2(face, 1.0)
		Brush.halo(self, center, spread, progress * 4.1 + float(i) * 1.8,
			2.22, JADE if i % 2 == 1 else GOLD, fade)
		Brush.glint(self, center + Vector2(0.0, -spread.y), 12.0 * fade,
			face * 0.29, IVORY, fade)


func draw_hit() -> void:
	var progress := age / life
	var opacity := 1.0 - smoothstep(0.14, 1.0, progress)
	var at := Vector2(face * (7.0 + progress * 31.0), -3.0 - progress * 11.0)
	var width := (105.0 if heavy else 72.0) * (0.64 + 0.74 * progress)
	Art.stamp(self, Art.detail(Art.Detail.SHARDS), at, Vector2(width, width * 0.69),
		face * (0.12 + progress * 0.35), opacity, face < 0)
	Brush.glint(self, Vector2.ZERO, (37.0 if heavy else 19.0) * opacity,
		0.12 * face, IVORY, opacity)
	draw_fragments(at, 8 if heavy else 4, opacity)


func draw_fragments(origin: Vector2, count: int, opacity: float) -> void:
	for i in count:
		var angle := float(i) * 2.39996
		var drift := Vector2.from_angle(angle) * (57.0 + fmod(i * 47.0, 87.0))
		drift += Vector2(91.0 * face, -37.0)
		var at := origin + drift * age
		var tint := JADE if i % 3 == 1 else IVORY
		draw_line(at - drift.normalized() * (9.0 + 17.0 * opacity), at,
			Color(tint, 0.64 * opacity), 1.3, true)
		Brush.glint(self, at, (3.0 + 1.8 * float(i % 5)) * opacity, angle, tint, opacity)
