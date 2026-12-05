extends RefCounted
const Art = preload("res://scripts/cloud_stag_stomp_art.gd")
const Idle = preload("res://scripts/cloud_stag_idle.gd")

static func active(actor) -> bool:
	return actor.move_name == "stomp" and actor.state in ["windup", "strike", "recover"]

static func apply(actor) -> void:
	var config: Dictionary = Art.settings().motion
	var sprite: Sprite2D = actor.sprite
	var index := 0
	var show_idle := false
	if actor.state == "windup":
		var p: float = clampf(actor.state_time / float(actor.stomp_profile.get("windup",1.1)),0,1)
		show_idle = p < 0.06
		index = 0 if p < 0.18 else (1 if p < 0.34 else (2 if p < 0.51 else (3 if p < 0.69 else (4 if p < 0.87 else 5))))
	elif actor.state == "strike":
		index = 6 if actor.state_time < 0.16 else 7
	else:
		index = 7
		show_idle = actor.state_time >= 0.16
	if show_idle:
		Idle.apply(sprite,actor.clock)
		sprite.set_meta("stomp_lamp",Idle.EMBER - Idle.ANCHOR)
		sprite.set_meta("stomp_horns",Vector2(600,113) - Idle.ANCHOR)
		sprite.set_meta("stomp_hoof_a",Vector2(500,532) - Idle.ANCHOR)
		sprite.set_meta("stomp_hoof_b",Vector2(565,530) - Idle.ANCHOR)
		sprite.set_meta("stomp_frame",-1)
		sprite.set_meta("pose","stag/stomp")
		return
	var anchor := Vector2(config.anchors[index][0],config.anchors[index][1])
	sprite.texture = Art.motion(index)
	sprite.offset = -anchor
	sprite.scale *= float(config.scale) / float(actor.art_scale)
	if actor.state == "strike" and actor.state_time < 0.16:
		sprite.scale.y *= 1.0 - 0.015 * sin(clampf(actor.state_time / 0.16,0,1) * PI)
	sprite.set_meta("stomp_lamp",Vector2(config.lamps[index][0],config.lamps[index][1]) - anchor)
	sprite.set_meta("stomp_horns",Vector2(config.horns[index][0],config.horns[index][1]) - anchor)
	sprite.set_meta("stomp_hoof_a",Vector2(config.hooves[index][0][0],config.hooves[index][0][1]) - anchor)
	sprite.set_meta("stomp_hoof_b",Vector2(config.hooves[index][1][0],config.hooves[index][1][1]) - anchor)
	sprite.set_meta("stomp_frame",index)
	sprite.set_meta("pose","stag/stomp")

static func marker(actor, key: String) -> Vector2:
	var point: Vector2 = actor.sprite.get_meta("stomp_" + key,Vector2.ZERO)
	return actor.sprite.to_global(point)
