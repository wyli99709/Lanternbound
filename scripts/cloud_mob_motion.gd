extends RefCounted
## Foot pivots for walkers and breast pivots for the crow, in sheet pixels.
const Art = preload("res://scripts/cloud_art.gd")
const PIVOTS := {
	"beast": [
		Vector2(166,261), Vector2(476,261), Vector2(789,261), Vector2(1095,257),
		Vector2(161,572), Vector2(473,563), Vector2(782,551), Vector2(1090,538),
		Vector2(164,887), Vector2(476,886), Vector2(783,887), Vector2(1094,887),
		Vector2(160,1188), Vector2(472,1198), Vector2(783,1187), Vector2(1096,1184),
	],
	"banner": [
		Vector2(164,287), Vector2(477,286), Vector2(789,285), Vector2(1099,286),
		Vector2(154,594), Vector2(467,594), Vector2(781,593), Vector2(1092,594),
		Vector2(162,906), Vector2(478,908), Vector2(790,909), Vector2(1103,908),
		Vector2(186,1215), Vector2(499,1216), Vector2(794,1216), Vector2(1098,1220),
	],
	"crow": [
		Vector2(144,203), Vector2(437,195), Vector2(736,181), Vector2(1039,190),
		Vector2(124,466), Vector2(427,466), Vector2(738,465), Vector2(1038,463),
		Vector2(122,772), Vector2(437,805), Vector2(732,793), Vector2(1046,801),
		Vector2(109,1142), Vector2(417,1145), Vector2(733,1145), Vector2(1040,1154),
	],
}
const SCALE := {"beast": 0.47, "banner": 0.47, "crow": 0.44}
const FLIGHT := [0, 1, 3, 2, 4, 5, 6, 7, 8, 9]
const PAW_LIFT := [0, 0, 0, 0, 0, 2, 5, 6]
const BELLS := [Vector2(94,683), Vector2(397,686), Vector2(693,692), Vector2(990,703)]

var frames: Array[AtlasTexture] = []
var pivots: Array = []
var stride := 0.0
var wing := 0.0
var dive_angle := 0.0
var landing := 0.0
var airborne := false
var frame := -1
var progress := 0.0
var age := 0.0
var bell := Vector2.ZERO

func setup(actor) -> void:
	var kind: String = actor.kind
	pivots = PIVOTS[kind]
	var path := "mobs/" + kind + ".png"
	var size := Art.texture(path).get_size()
	for index in 16:
		var col := index % 4
		var row := index >> 2
		var left := floorf(col * size.x / 4.0)
		var right := floorf((col + 1) * size.x / 4.0)
		# The outstretched wing crosses the nominal last column boundary.
		if kind == "crow" and row == 0:
			if col == 2: right = 918
			if col == 3: left = 918
		var region := Rect2(left, floorf(row * size.y / 4.0), right - left, floorf(size.y / 4.0))
		frames.append(Art.atlas_texture("mob/%s/%d" % [kind, index], path, region))
	wing = fmod(actor.slot * 0.27, 1.0)

func animate(actor, delta: float, travelled: float) -> void:
	var sprite: Sprite2D = actor.sprite
	var duration := float(actor.config.get(actor.state, 0.0))
	age = maxf(0.0, duration - actor.timer)
	progress = clampf(age / duration, 0, 1) if duration > 0 else 0.0
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	if actor.state == "hurt":
		actor.present("hurt", -1)
		var recoil := clampf(actor.timer / (0.35 if actor.kind == "crow" else 0.2), 0, 1)
		sprite.rotation = -actor.facing * sin(recoil * PI) * 0.12
		sprite.position.y = -sin(recoil * PI) * 5.0
		frame = -1
		return
	var index: int
	if actor.kind == "crow":
		index = fly(actor, delta)
	else:
		index = ground(actor, delta, travelled)
	if index != frame:
		frame = index
		sprite.set_meta("pose", "mob")
		sprite.texture = frames[index]
		sprite.offset = frames[index].region.position - pivots[index]
	sprite.scale = Vector2(-actor.facing, 1) * float(SCALE[actor.kind])
	sprite.modulate = Color.WHITE.lerp(Color(1.9, 1.55, 1.2), actor.flash / 0.12)
	if actor.kind == "banner" and actor.state == "windup":
		bell = sprite.transform * (BELLS[index - 8] - pivots[index])
	actor.queue_redraw()

func ground(actor, delta: float, travelled: float) -> int:
	var beast: bool = actor.kind == "beast"
	var sprite: Sprite2D = actor.sprite
	var side: int = actor.facing
	var in_air: bool = not actor.is_on_floor() and absf(actor.velocity.y) > 12.0
	if airborne and not in_air:
		landing = 0.13
	airborne = in_air
	landing = maxf(0, landing - delta)
	match actor.state:
		"windup":
			var lean := smoothstep(0, 0.85, progress)
			sprite.position.x = side * (-6.0 * lean + 9.0 * smoothstep(0.86, 1.0, progress))
			sprite.rotation = side * lean * (0.06 if beast else -0.04)
			return 8 + mini(3, int(progress * 4.4))
		"strike":
			if beast:
				sprite.position.y = -sin(progress * PI) * 6.0
				if progress < 0.18: return 12
				if progress < 0.83:
					sprite.position.y += 6.0
					sprite.rotation = side * (progress - 0.5) * 0.36
					return 13
				return 14
			sprite.position.x = side * (5.0 + 5.0 * sin(progress * PI))
			return 12 if progress < 0.46 else 13
		"recover":
			if beast:
				if age < 0.07: return 14
				if age < 0.19: return 15
				if age < 0.29: return 10
				if age < 0.38: return 9
			else:
				if age < 0.07: return 13
				if age < 0.22: return 14
				if age < 0.36: return 9
				if age < 0.5: return 15
		"seek":
			if in_air:
				var drop := smoothstep(-480.0, 420.0, actor.velocity.y)
				sprite.rotation = side * lerpf(-0.14, 0.12, drop)
				if beast: return 7 if drop < 0.68 else 14
				return 3 if drop < 0.58 else 6
			if landing > 0:
				return 15 if beast else 4
			if absf(travelled) > 0.05 and absf(travelled) < 12.0:
				stride = fmod(stride + absf(travelled) / (65.0 if beast else 49.0), 1.0)
				var step := int(stride * 8)
				sprite.position.y = -float(PAW_LIFT[step]) if beast else -absf(sin(stride * TAU)) * 2.5
				return step
	var breathing := sin(actor.clock * 3.2 + actor.slot)
	sprite.rotation = side * breathing * 0.012
	if not beast and breathing > 0.45:
		return 0
	return 8

func fly(actor, delta: float) -> int:
	var sprite: Sprite2D = actor.sprite
	sprite.position.y = -26.0
	match actor.state:
		"windup":
			sprite.position.y -= sin(progress * PI) * 7.0
			sprite.position.x = -actor.facing * 7.0 * sin(progress * PI)
			var to_target: Vector2 = actor.locked - actor.position
			sprite.rotation = pitch(to_target, actor.facing) * smoothstep(0.58, 1.0, progress)
			return 8 + mini(3, int(progress * 4.0))
		"strike":
			dive_angle = pitch(actor.aim, actor.facing)
			sprite.rotation = dive_angle
			if actor.position.distance_to(actor.locked) < 44.0: return 14
			return 12 if age < 0.08 else 13
		"recover":
			sprite.rotation = dive_angle * (1.0 - smoothstep(0, 0.13, age))
			sprite.position.y -= 10.0 * sin(smoothstep(0, 0.33, age) * PI)
			if age < 0.055: return 14
			if age < 0.17:
				wing = 0.0
				return 15
	wing = fmod(wing + delta * 2.45, 1.0)
	sprite.position.y -= 3.0 * sin(wing * TAU - 1.2)
	return FLIGHT[int(wing * FLIGHT.size())]

func pitch(direction: Vector2, facing: int) -> float:
	# The beak already points 24 degrees down in the painted dive pose.
	var angle := atan2(direction.y, absf(direction.x)) - 0.42
	return facing * clampf(angle, -0.85, 0.95)
