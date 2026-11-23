extends RefCounted

const Hit = preload("res://scripts/hit.gd")
const Motion = preload("res://scripts/player_combat_motion.gd")
const Effect = preload("res://scripts/sunfall_effect.gd")

var launched := false
var landed_at := -1.0
var cut_index := 0
var attack
var damage_scale := 1.0


func begin(hero) -> void:
	launched = false
	landed_at = -1.0
	cut_index = 0
	attack = Hit.new(Motion.point(hero.action.launch_size), 16)
	damage_scale = Session.skill_damage_multiplier("sunfall")
	GameAudio.play_sfx(&"sunfall_charge")


func update(hero) -> void:
	var config: Dictionary = hero.action
	var time: float = hero.action_time
	if landed_at >= 0.0:
		var recovery_time := time - landed_at
		Motion.apply(hero, "sunfall_land", clampf(recovery_time / config.recovery, 0.0, 1.0))
		if recovery_time >= config.recovery:
			hero.clear_action()
		return
	if time >= float(config.dive_at) + 0.65:
		hero.clear_action()
		return
	Motion.apply(hero, "sunfall", minf(time / (float(config.dive_at) + 0.12), 1.0))
	if cut_index < config.cuts.size() and time >= config.cuts[cut_index][0]:
		Effect.emit(hero.arena, hero.global_position, Effect.Kind.CUT, hero.facing, cut_index)
		GameAudio.play_sfx(&"sunfall_cut", 1.0 + cut_index * 0.065)
		var multiplier: float = config.cuts[cut_index][1]
		cut_index += 1
		pulse(hero, config.air_size, config.air_offset, multiplier, 12.0)


func before_move(hero) -> void:
	var config: Dictionary = hero.action
	var time: float = hero.action_time
	hero.velocity.x = 0.0
	if landed_at >= 0.0:
		return
	if not launched and time >= config.launch_at:
		launched = true
		hero.visual.hide()
		hero.velocity.y = -float(config.launch_speed)
		hero.jump_spring = 0.13
		Effect.emit(hero.arena, hero.global_position, Effect.Kind.LAUNCH, hero.facing)
		GameAudio.play_sfx(&"jump")
		pulse(hero, config.launch_size, config.launch_offset, config.launch_damage, 8.0)
	elif time >= config.dive_at:
		hero.velocity.y = config.dive_speed
	elif time >= config.hover_at:
		hero.velocity.y = sin((time - float(config.hover_at)) * 16.0) * 20.0


func after_move(hero) -> bool:
	if landed_at >= 0.0 or hero.action_time < hero.action.dive_at or not hero.is_on_floor():
		return false
	landed_at = hero.action_time
	hero.jump_buffer = 0.0
	Motion.apply(hero, "sunfall_land", 0.0)
	hero.visual.show()
	var config: Dictionary = hero.action
	Effect.emit(hero.arena, hero.global_position, Effect.Kind.IMPACT, hero.facing)
	GameAudio.play_sfx(&"sunfall_impact")
	pulse(hero, config.impact_size, config.impact_offset, config.impact_damage, 186.0, true)
	hero.arena.shake = maxf(hero.arena.shake, 5.5)
	return true


func pulse(hero, size: Array, offset: Array, multiplier: float, knock: float, radial := false) -> void:
	attack.shape.size = Motion.point(size)
	attack.next_pass()
	var center := Motion.point(offset)
	center.x *= hero.facing
	for target in attack.targets(hero, hero.global_position + center):
		var direction: int = hero.facing
		if radial and target.global_position.x < hero.global_position.x:
			direction = -1
		elif radial and target.global_position.x > hero.global_position.x:
			direction = 1
		if hero.deal_hit(target, multiplier * damage_scale, true, false, attack, knock, direction):
			var point: Vector2 = target.global_position
			point.y -= 18.0 if target.group == "moth" else 61.0
			Effect.emit(hero.arena, point, Effect.Kind.HIT, direction, int(radial))
