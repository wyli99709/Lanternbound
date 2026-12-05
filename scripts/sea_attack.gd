extends Node2D
const Profile = preload("res://scripts/dragon_attack_profile.gd")
const DragonFx = preload("res://scripts/dragon_vfx.gd")
const CLAW_CONTACT = 0.09
const CLAW_NEAR = 8.0
const CLAW_REACH = 123.0
const CLAW_HEIGHT = 86.0
const SPEAR_CONTACT = 0.07
const MOB_COLUMN_WIDTH = 84.0
const MOB_COLUMN_HEIGHT = 224.0
const MOB_COLUMN_CONTACT = 0.09
const STAFF_WINDUP = 0.34
const STAFF_REACH = 110.0
const STAFF_DAMAGE = 12
# A short, low sweep. The same outline is used for the visible water and damage.
const STAFF_SWEEP = [Vector2(0,-46),Vector2(25,-70),Vector2(77,-65),Vector2(STAFF_REACH,-42),Vector2(86,-21),Vector2(37,-22),Vector2(0,-34)]

var arena
var owner_actor
var kind = "spear"
var direction = Vector2.LEFT
var speed = 340.0
var damage = 14
var warning = 0.55
var duration = 3.0
var clock = 0.0
var hit = false
var reflected = false
var radius = 16.0
var length = 650.0
var boss_attack = false
var visual_fx
var column_floor: AnimatableBody2D
var column_floor_offset = Vector2.ZERO
var activated = false
var cast_serial = 0
var detonated = false

func _ready() -> void:
	if boss_attack:
		if kind=="pearl": radius = Profile.PEARL_RADIUS
		visual_fx = preload("res://scripts/dragon_projectile_fx.gd").new()
	else:
		visual_fx = preload("res://scripts/sea_mob_attack_fx.gd").new()
	visual_fx.subject = self
	add_child(visual_fx)

func _physics_process(delta: float) -> void:
	clock+=delta
	if not is_instance_valid(owner_actor) or owner_actor.dead or arena.player.dead:
		queue_free()
		return
	# An interrupted windup cancels its warning; a released attack keeps its own timing.
	if not activated and warning>0 and cast_serial!=owner_actor.cast_serial:
		queue_free()
		return
	if kind in ["claw","staff"]: position = owner_actor.position
	if is_instance_valid(column_floor):
		global_position = column_floor.to_global(column_floor_offset)
		fit_column_height()
	if clock>warning+duration:
		if boss_attack and kind=="pearl" and not reflected:
			detonate()
			return
		if is_instance_valid(visual_fx): visual_fx.dissipate()
		queue_free()
		return
	if clock<warning:
		return
	if not activated:
		activated = true
		if boss_attack and kind in ["column", "jet", "pearl", "wave"]:
			GameAudio.play_sfx(StringName("dragon_" + kind + "_cast"))
		if boss_attack and kind=="jet":
			position = owner_actor.position+owner_actor.mouth_offset()
			length = 650-absf(owner_actor.mouth_offset().x)
	var hero = arena.player
	if kind in ["spear","pearl","wave"]:
		if reflected:
			direction = (owner_actor.position+Vector2(0,-100)-position).normalized()
			if position.distance_to(owner_actor.position+Vector2(0,-100))<55:
				owner_actor.countered()
				queue_free()
				return
		var next = position+direction*speed*delta
		if kind=="spear" or (boss_attack and kind=="pearl" and not reflected):
			var ray = PhysicsRayQueryParameters2D.create(position,next,1)
			var terrain_hit = get_world_2d().direct_space_state.intersect_ray(ray)
			if not terrain_hit.is_empty():
				if kind=="pearl":
					position = terrain_hit.position
					detonate()
				else:
					if is_instance_valid(visual_fx): visual_fx.impact(terrain_hit.position)
					queue_free()
				return
		position = next
		var can_reflect := false
		if hero.has_method("can_reflect_pearl"):
			can_reflect = hero.can_reflect_pearl()
		else:
			can_reflect = hero.state=="tidal_spin" and hero.action_time>=0.14 and hero.action_time<=0.36
		if kind=="pearl" and not reflected and can_reflect and position.distance_to(hero.position+Vector2(0,-70))<200:
			if is_instance_valid(visual_fx): visual_fx.reflect()
			else: preload("res://scripts/vfx_art.gd").emit(arena,position,"reflection",hero.facing)
			reflected = true
			speed = 680
			arena.message("潮珠回响")
	var hurt = Rect2(hero.position+Vector2(-19,-128),Vector2(38,128))
	var attack = damage_rect()
	if not hit and not reflected and intersects_hurt(hurt):
		if boss_attack and kind=="pearl":
			detonate()
			return
		if hero.take_damage(damage,int(sign(direction.x))):
			hit = true
			if kind=="claw": arena.shake = maxf(arena.shake,1.3)
			play_hit_sound()
			if is_instance_valid(visual_fx): visual_fx.impact(hurt.intersection(attack).get_center())
			if kind in ["pearl","spear"]: queue_free()

func damage_rect() -> Rect2:
	if kind=="staff":
		return Rect2(position+Vector2(-STAFF_REACH if direction.x<0 else 0.0,-70),Vector2(STAFF_REACH,49))
	if boss_attack:
		if kind=="column": return Rect2(position+Vector2(-Profile.COLUMN_WIDTH/2,-Profile.COLUMN_HEIGHT),Vector2(Profile.COLUMN_WIDTH,Profile.COLUMN_HEIGHT))
		if kind in ["jet","wave"]:
			var points = damage_polygon()
			var box = Rect2(points[0],Vector2.ZERO)
			for point in points: box = box.expand(point)
			return box
	if kind=="claw":
		var left = CLAW_NEAR if direction.x>0 else -CLAW_REACH
		return Rect2(position+Vector2(left,-CLAW_HEIGHT),Vector2(CLAW_REACH-CLAW_NEAR,CLAW_HEIGHT-3))
	if kind=="column":
		var height = mob_column_height()
		return Rect2(position+Vector2(-MOB_COLUMN_WIDTH*0.5,-height),Vector2(MOB_COLUMN_WIDTH,height))
	if kind=="jet": return Rect2(position+Vector2(-length if direction.x<0 else 0,-26),Vector2(length,52))
	return Rect2(position-Vector2.ONE*radius,Vector2.ONE*radius*2)

func damage_polygon() -> PackedVector2Array:
	var points = PackedVector2Array()
	var side = 1.0 if direction.x>=0 else -1.0
	if kind=="jet":
		points = PackedVector2Array([Vector2(0,-Profile.JET_NEAR_HALF_HEIGHT),Vector2(side*length,-Profile.JET_FAR_HALF_HEIGHT),Vector2(side*length,Profile.JET_FAR_HALF_HEIGHT),Vector2(0,Profile.JET_NEAR_HALF_HEIGHT)])
	elif kind=="wave":
		for point in Profile.WAVE_OUTLINE: points.append(Vector2(point.x*side,point.y))
	elif kind=="staff":
		for point in STAFF_SWEEP: points.append(Vector2(point.x*side,point.y))
	for i in points.size(): points[i] += position
	return points

func intersects_hurt(hurt: Rect2) -> bool:
	if boss_attack:
		if kind in ["jet","wave"]: return Profile.polygon_hits_rect(damage_polygon(),hurt)
		if kind=="pearl": return Profile.circle_hits_rect(position,radius,hurt)
	var reach = damage_rect()
	if not hurt.intersects(reach): return false
	if kind=="staff" and not Profile.polygon_hits_rect(damage_polygon(),hurt): return false
	if kind in ["claw","staff"]:
		var origin = global_position+Vector2(0,-42)
		var point = get_parent().to_global(hurt.intersection(reach).get_center())
		var ray = PhysicsRayQueryParameters2D.create(origin,point,1)
		return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()
	return true

func mob_column_height() -> float:
	return length*lerpf(0.18,1.0,smoothstep(0,0.10,clock-warning))

func bind_column_floor(support: AnimatableBody2D) -> void:
	column_floor = support
	if is_instance_valid(support): column_floor_offset = support.to_local(global_position)
	fit_column_height()

func fit_column_height() -> void:
	var from = global_position-Vector2(0,4)
	var ray = PhysicsRayQueryParameters2D.create(from,global_position-Vector2(0,MOB_COLUMN_HEIGHT),1)
	var ceiling = get_world_2d().direct_space_state.intersect_ray(ray)
	length = MOB_COLUMN_HEIGHT if ceiling.is_empty() else global_position.y-ceiling.position.y

func detonate() -> void:
	if detonated: return
	detonated = true
	DragonFx.burst(arena.shots,position,"pearl_burst",direction,1.0)
	arena.shake = maxf(arena.shake,2.4)
	var hero = arena.player
	var hurt = Rect2(hero.position+Vector2(-19,-128),Vector2(38,128))
	if not hit and Profile.circle_hits_rect(position,Profile.PEARL_BLAST_RADIUS,hurt):
		hit = hero.take_damage(damage,int(sign(direction.x)))
		if hit: play_hit_sound()
	queue_free()

func play_hit_sound() -> void:
	if boss_attack:
		if kind in ["column", "wave", "jet", "pearl"]:
			GameAudio.play_sfx(StringName("dragon_" + kind + "_hit"))
	else:
		GameAudio.play_sfx(&"mob_hit")
