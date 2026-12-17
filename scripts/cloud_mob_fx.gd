extends Node2D
## Visual cues follow the attack timer and locked trajectory of the combatant.
const Art = preload("res://scripts/cloud_art.gd")
const SHEET := "mobs/effects.png"
const CUTS := {
	"crest": Rect2(56, 96, 316, 253),
	"cyclone": Rect2(480, 77, 289, 289),
	"dust": Rect2(883, 115, 317, 207),
	"seal": Rect2(54, 456, 313, 302),
	"orb": Rect2(456, 503, 334, 204),
	"star": Rect2(885, 466, 305, 286),
	"feather": Rect2(60, 882, 312, 228),
	"claws": Rect2(462, 845, 310, 298),
	"ribbon": Rect2(875, 875, 329, 230),
}

var actor

static func texture(key: String) -> AtlasTexture:
	return Art.atlas_texture("mob/" + key, SHEET, CUTS[key])

static func stamp(canvas: CanvasItem, key: String, center: Vector2, size: Vector2, opacity: float, angle := 0.0, mirror := false) -> void:
	if opacity <= 0.0: return
	canvas.draw_set_transform(center, angle, Vector2(-1 if mirror else 1, 1))
	canvas.draw_texture_rect(texture(key), Rect2(-size * 0.5, size), false, Color(1, 1, 1, opacity))
	canvas.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if actor.dead or actor.arena.player.dead or actor.arena.cutscene_active:
		return
	var phase: float = actor.motion.progress
	var age: float = actor.motion.age
	match actor.kind:
		"beast": draw_beast(phase, age)
		"banner": draw_banner(phase, age)
		"crow": draw_crow(phase, age)

func draw_beast(phase: float, age: float) -> void:
	var side: int = actor.facing
	var center := Vector2(0, -44)
	match actor.state:
		"windup":
			var power := smoothstep(0.0, 0.86, phase)
			stamp(self, "cyclone", Vector2(0, -9), Vector2(156, 34) * (1.2 - 0.32 * power), power, 0, side < 0)
			for i in 3:
				var spin := phase * 4.8 + i * TAU / 3.0
				var offset := Vector2(cos(spin), 0.52 * sin(spin)) * (92.0 - phase * 53.0)
				stamp(self, "dust", center + offset, Vector2(42, 22), power * 0.82, sin(spin) * 0.6)
			stamp(self, "star", Vector2(side * 48, -34), Vector2.ONE * 37 * power, power, phase)
		"strike":
			var spin := side * 12.0 * age
			stamp(self, "dust", Vector2(-side * 68, -16), Vector2(97, 38), 0.78, 0, side > 0)
			stamp(self, "cyclone", center, Vector2(128, 112), 0.94, spin, side < 0)
			stamp(self, "crest", Vector2(side * 61, -43), Vector2(82, 77), 0.88, -side * 0.28, side > 0)
		"recover":
			var fade := 1.0 - smoothstep(0.0, 0.29, age)
			for side_ in [-1, 1]:
				stamp(self, "dust", Vector2(side_ * (36 + age * 158), -12 - age * 31), Vector2(67, 33), fade, 0, side_ < 0)
		"seek":
			if actor.motion.landing > 0.0:
				stamp(self, "dust", Vector2(-side * 29, -8), Vector2(74, 24), actor.motion.landing * 5.0, 0, side > 0)

func draw_banner(phase: float, age: float) -> void:
	var muzzle: Vector2 = actor.muzzle() - actor.position
	if actor.state == "windup":
		var power := smoothstep(0.0, 0.74, phase)
		var bell: Vector2 = actor.motion.bell
		var center := bell.lerp(muzzle, smoothstep(0.54, 0.96, phase))
		stamp(self, "seal", center, Vector2.ONE * (31 + power * 47), power, -phase * PI)
		stamp(self, "star", bell, Vector2.ONE * (19 + power * 17), power, phase)
		for i in 5:
			var angle := phase * TAU + TAU * i / 5
			var at := center + Vector2.from_angle(angle) * (53.0 - 44.0 * phase)
			stamp(self, "star", at, Vector2.ONE * (7 + i * 2), power, angle)
		stamp(self, "star", center, Vector2.ONE * (12 + 55 * phase * phase), power, 0.15)
	elif actor.state == "strike":
		var fade := 1.0 - smoothstep(0.01, 0.26, age)
		stamp(self, "seal", muzzle, Vector2.ONE * (72 + phase * 39), fade, -PI - phase * 1.2)
		stamp(self, "star", muzzle, Vector2(102, 61) * (1.0 - phase * 0.5), fade, actor.aim.angle())

func draw_crow(phase: float, age: float) -> void:
	var center := Vector2(0, -25)
	if actor.state == "windup":
		var target: Vector2 = actor.locked - actor.position + Vector2(actor.facing * 18, -25)
		var path := target - center
		var power := smoothstep(0.0, 0.65, phase)
		# Converging feathers mark the locked flight path without filling the lane.
		for i in 3:
			var t := fmod(phase + i / 3.0, 1.0)
			var at := center + path * t
			stamp(self, "feather", at, Vector2(29, 15), power * sin(t * PI), path.angle() + 0.48)
		stamp(self, "star", target, Vector2.ONE * (16 + 21 * phase), power * 0.87, phase)
	elif actor.state == "strike":
		var direction: Vector2 = actor.aim
		var angle := direction.angle()
		var reach := minf(82.0, age * 455.0)
		for side in [-1, 1]:
			var at: Vector2 = center - direction * reach * 0.48 + direction.orthogonal() * side * 20
			stamp(self, "ribbon", at, Vector2(68 + reach, 26), 0.94, angle + 0.15 * side)
		stamp(self, "claws", center + Vector2(actor.facing * 20, 0), Vector2(76, 61), 0.91, angle + 0.74)
	elif actor.state == "recover" and age < 0.38:
		var t := age / 0.38
		for i in 4:
			var offset := Vector2((i - 1.5) * (19 + 36 * t), sin(i * 2.4) * 23 - 20 * sin(t * PI) + t * 29)
			stamp(self, "feather", center + offset, Vector2(29, 17), 1.0 - t, i * 1.7 + t * 2)
