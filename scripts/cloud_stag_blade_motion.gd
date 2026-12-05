extends RefCounted
const Art = preload("res://scripts/cloud_stag_blade_art.gd")
const Idle = preload("res://scripts/cloud_stag_idle.gd")

static func active(actor) -> bool:
	return actor.move_name == "crosswind" and actor.state in ["windup","strike","recover"]

static func apply(actor) -> void:
	var data: Dictionary = Art.settings().motion
	var sprite: Sprite2D = actor.sprite
	var index := 0
	var idle := false
	var release_age: float = actor.blade_vfx.release_age
	if release_age >= 0 and release_age < 0.18:
		index = 3 if actor.blade_vfx.last_variant == 0 else 6
	elif actor.state == "windup":
		var p: float = clampf(actor.state_time/float(actor.WINDUP.crosswind),0,1)
		idle = p < 0.045
		index = 0 if p < 0.20 else (1 if p < 0.51 else 2)
	elif actor.state == "strike":
		if actor.state_time < float(actor.BLADE_GAP_TIME):
			index = 4 if actor.state_time < 0.37 else 5
		else:
			index = 7
			idle = actor.state_time >= 1.34
	else:
		idle = true
	if idle:
		Idle.apply(sprite,actor.clock)
		sprite.set_meta("blade_lamp",Idle.EMBER-Idle.ANCHOR)
		sprite.set_meta("blade_horns",Vector2(600,113)-Idle.ANCHOR)
		sprite.set_meta("blade_frame",-1)
	else:
		var anchor := Vector2(data.anchors[index][0],data.anchors[index][1])
		sprite.texture = Art.motion(index)
		sprite.offset = -anchor
		sprite.scale *= float(data.scale)/float(actor.art_scale)
		sprite.set_meta("blade_lamp",Vector2(data.lamps[index][0],data.lamps[index][1])-anchor)
		sprite.set_meta("blade_horns",Vector2(data.horns[index][0],data.horns[index][1])-anchor)
		sprite.set_meta("blade_frame",index)
	sprite.set_meta("pose","stag/blade")

static func marker(actor,key: String) -> Vector2:
	return actor.sprite.to_global(actor.sprite.get_meta("blade_"+key,Vector2.ZERO))
