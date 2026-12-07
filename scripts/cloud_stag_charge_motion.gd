extends RefCounted
## A complete charge pose sequence. The gallop phase follows travelled distance.

const Idle = preload("res://scripts/cloud_stag_idle.gd")
static var config: Dictionary = {}
static var textures: Dictionary = {}

static func tuning() -> Dictionary:
	if config.is_empty():
		config = DB.read_json("cloud_stag_charge").motion
	return config

static func texture(sheet: String, index: int) -> AtlasTexture:
	var key := sheet + str(index)
	if not textures.has(key):
		var frame := AtlasTexture.new()
		frame.atlas = DB.texture("assets/cloud/stag_charge/" + sheet + ".png")
		frame.region = Rect2(index % 3 * 512, floori(index / 3.0) * 512, 512, 512)
		frame.filter_clip = true
		textures[key] = frame
	return textures[key]

static func active(actor) -> bool:
	return actor.move_name == "ram" and actor.state in ["windup", "strike", "recover"]

static func apply(actor) -> void:
	var settings := tuning()
	var sprite: Sprite2D = actor.sprite
	var stage: String = actor.state
	var age: float = actor.state_time
	var sheet := "preparation"
	var index := 0
	var show_idle := false
	var cycle := fposmod(absf(actor.position.x - actor.ram_start) / float(settings.stride_length), 1.0)
	if stage == "windup":
		var progress: float = age / float(actor.WINDUP.ram)
		show_idle = progress < 0.08
		index = 0 if progress < 0.30 else (1 if progress < 0.62 else 2)
	elif stage == "strike":
		sheet = "gallop"
		index = int(floor(cycle * 6.0)) % 6
	else:
		index = 3 if age < 0.18 else (4 if age < 0.40 else 5)
		show_idle = age >= 0.65
	if show_idle:
		Idle.apply(sprite, actor.clock)
		sprite.set_meta("charge_lamp", Idle.EMBER - Idle.ANCHOR)
		sprite.set_meta("charge_head", Vector2(610, 160) - Idle.ANCHOR)
		sprite.set_meta("charge_frame", -1)
		sprite.set_meta("pose", "stag/charge")
		return
	var anchor := Vector2(268, float(settings.gallop_anchor_y[index])) if sheet == "gallop" else Vector2(settings.preparation_anchors[index][0], settings.preparation_anchors[index][1])
	var lamps: Array = settings.gallop_lamps if sheet == "gallop" else settings.preparation_lamps
	var heads: Array = settings.gallop_heads if sheet == "gallop" else settings.preparation_heads
	sprite.texture = texture(sheet, index)
	sprite.offset = -anchor
	sprite.scale *= float(settings.scale) / float(actor.art_scale)
	if stage == "windup":
		var p: float = clampf(age / float(actor.WINDUP.ram), 0.0, 1.0)
		sprite.scale.y *= 1.0 - 0.008 * sin(p * PI)
	elif stage == "strike":
		sprite.position.y = -1.1 * sin(cycle * TAU)
	elif stage == "recover":
		sprite.position.x = actor.facing * 4.0 * (1.0 - smoothstep(0.0, 0.18, age))
	sprite.set_meta("charge_lamp", Vector2(lamps[index][0], lamps[index][1]) - anchor)
	sprite.set_meta("charge_head", Vector2(heads[index][0], heads[index][1]) - anchor)
	sprite.set_meta("charge_frame", index)
	sprite.set_meta("pose", "stag/charge")

static func marker(actor, name_: String) -> Vector2:
	var point: Vector2 = actor.sprite.get_meta("charge_" + name_, Vector2.ZERO)
	return actor.sprite.to_global(point)
