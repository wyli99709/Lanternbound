extends RefCounted
## Planted-foot bow, raised antlers, receive rain, then return to the approved breath.
const Art = preload("res://scripts/cloud_stag_mend_art.gd")
const Idle = preload("res://scripts/cloud_stag_idle.gd")

static func active(actor) -> bool:
	return actor.move_name == "mend" and actor.state in ["windup","strike","recover"]

static func apply(actor) -> void:
	var config: Dictionary = Art.settings().motion
	var sprite: Sprite2D = actor.sprite
	var index := 0
	var idle := false
	if actor.state == "windup":
		var p: float = clampf(actor.state_time/float(actor.skills.mend.windup),0,1)
		idle = p < 0.06
		index = 0 if p < 0.18 else (1 if p < 0.38 else (2 if p < 0.58 else 3))
	elif actor.state == "strike":
		index = 4
	else:
		index = 4 if actor.state_time < 0.10 else (5 if actor.state_time < 0.27 else 0)
		idle = actor.state_time >= 0.43
	if idle:
		Idle.apply(sprite,actor.clock)
		sprite.set_meta("mend_lamp",Idle.EMBER-Idle.ANCHOR)
		sprite.set_meta("mend_horns",Vector2(600,113)-Idle.ANCHOR)
		sprite.set_meta("mend_heart",Vector2(551,324)-Idle.ANCHOR)
		sprite.set_meta("mend_frame",-1)
	else:
		var anchor := Vector2(config.anchors[index][0],config.anchors[index][1])
		sprite.texture = Art.motion(index)
		sprite.offset = -anchor
		sprite.scale *= float(config.scale)/float(actor.art_scale)
		for key in ["lamp","horns","heart"]:
			var positions: Array = config.lamps if key == "lamp" else (config.horns if key == "horns" else config.hearts)
			sprite.set_meta("mend_"+key,Vector2(positions[index][0],positions[index][1])-anchor)
		sprite.set_meta("mend_frame",index)
	# A unique cache key lets the shared art system restore every following skill normally.
	sprite.set_meta("pose","stag/mend")

static func marker(actor,key: String) -> Vector2:
	return actor.sprite.to_global(actor.sprite.get_meta("mend_"+key,Vector2.ZERO))
