extends RefCounted
const Art = preload("res://scripts/cloud_stag_thunder_art.gd")
const Idle = preload("res://scripts/cloud_stag_idle.gd")

static func active(actor) -> bool:
	return actor.move_name == "curtain" and actor.state in ["windup","strike","recover"]

static func apply(actor) -> void:
	var config: Dictionary = Art.settings().motion
	var sprite: Sprite2D = actor.sprite
	var index := 0
	var idle := false
	var wave_age: float = actor.thunder_vfx.wave_age
	if wave_age >= 0 and wave_age < 0.24:
		# The actual live strike event wins over any one-tick timer rounding difference.
		index = 5
	elif actor.state == "windup":
		var p: float = clampf(actor.state_time/float(actor.WINDUP.curtain),0,1)
		idle = p < 0.05
		index = 0 if p < 0.16 else (1 if p < 0.30 else (2 if p < 0.46 else (3 if p < 0.74 else 4)))
	elif actor.state == "strike":
		if actor.phase == 2 and actor.state_time > 0.31:
			var p: float = (actor.state_time-0.31)/float(actor.STORM_SWITCH_TIME)
			index = 6 if p < 0.20 else (2 if p < 0.43 else (3 if p < 0.72 else 4))
		else:
			index = 6
	else:
		index = 6 if actor.state_time < 0.20 else 7
		idle = actor.state_time >= 0.52
	if idle:
		Idle.apply(sprite,actor.clock)
		sprite.set_meta("thunder_lamp",Idle.EMBER-Idle.ANCHOR)
		sprite.set_meta("thunder_horns",Vector2(600,113)-Idle.ANCHOR)
		sprite.set_meta("thunder_mouth",Vector2(640,179)-Idle.ANCHOR)
		sprite.set_meta("thunder_frame",-1)
	else:
		var anchor := Vector2(config.anchors[index][0],config.anchors[index][1])
		sprite.texture = Art.motion(index)
		sprite.offset = -anchor
		sprite.scale *= float(config.scale)/float(actor.art_scale)
		for key in ["lamp","horns","mouth"]:
			var points: Array = config.lamps if key == "lamp" else (config.horns if key == "horns" else config.mouths)
			sprite.set_meta("thunder_"+key,Vector2(points[index][0],points[index][1])-anchor)
		sprite.set_meta("thunder_frame",index)
	sprite.set_meta("pose","stag/thunder")

static func marker(actor,key: String) -> Vector2:
	return actor.sprite.to_global(actor.sprite.get_meta("thunder_"+key,Vector2.ZERO))
