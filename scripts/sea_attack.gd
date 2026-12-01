extends Node2D
const Profile = preload("res://scripts/dragon_attack_profile.gd")
const DragonFx = preload("res://scripts/dragon_vfx.gd")
const WaterArt = preload("res://scripts/dragon_vfx_art.gd")
const CLAW_CONTACT = 0.09
const CLAW_NEAR = 8.0
const CLAW_REACH = 123.0
const CLAW_HEIGHT = 86.0
const SPEAR_CONTACT = 0.07
const MOB_COLUMN_WIDTH = 84.0
const MOB_COLUMN_HEIGHT = 224.0
const MOB_COLUMN_CONTACT = 0.09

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
var column_sprite: Sprite2D
var column_floor: AnimatableBody2D
var column_floor_offset = Vector2.ZERO
var activated = false
var cast_serial = 0
var detonated = false

func _ready() -> void:
	if boss_attack:
		if kind=="pearl": radius = Profile.PEARL_RADIUS
		visual_fx = preload("res://scripts/dragon_projectile_fx.gd").new()
		visual_fx.subject = self
		add_child(visual_fx)
	elif kind=="column":
		column_sprite = WaterArt.water(self, Vector2.ZERO, Vector2(MOB_COLUMN_WIDTH,MOB_COLUMN_HEIGHT), "column")
		column_sprite.offset.y = -1
		column_sprite.show_behind_parent = true
		column_sprite.hide()
		column_sprite.material.set_shader_parameter("crop", Vector4(48,48,350,356)/444.0)

func _physics_process(delta: float) -> void:
	clock+=delta
	if not is_instance_valid(owner_actor) or owner_actor.dead or arena.player.dead:
		queue_free()
		return
	# An interrupted windup cancels its warning; a released attack keeps its own timing.
	if not activated and warning>0 and cast_serial!=owner_actor.cast_serial:
		queue_free()
		return
	if kind=="claw": position = owner_actor.position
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
		if not boss_attack:
			queue_redraw()
		return
	if not activated:
		activated = true
		if boss_attack and kind in ["column", "jet", "pearl", "wave"]:
			GameAudio.play_sfx(StringName("dragon_" + kind + "_cast"))
		if boss_attack and kind=="jet":
			position = owner_actor.position+owner_actor.mouth_offset()
			length = 650-absf(owner_actor.mouth_offset().x)
	if column_sprite!=null:
		var progress = clampf((clock-warning)/duration,0,1)
		column_sprite.show()
		column_sprite.scale.y = mob_column_height()*0.5
		column_sprite.material.set_shader_parameter("age", clock-warning)
		column_sprite.material.set_shader_parameter("opacity", lerpf(0.85,0.48,progress))
		column_sprite.material.set_shader_parameter("dissolve", progress*0.20)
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
				else: queue_free()
				return
		position = next
		if kind=="pearl" and not reflected and hero.state=="tidal_spin" and hero.action_time>=0.14 and hero.action_time<=0.36 and position.distance_to(hero.position+Vector2(0,-70))<200:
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
	if not boss_attack:
		queue_redraw()

func damage_rect() -> Rect2:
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
	for i in points.size(): points[i] += position
	return points

func intersects_hurt(hurt: Rect2) -> bool:
	if boss_attack:
		if kind in ["jet","wave"]: return Profile.polygon_hits_rect(damage_polygon(),hurt)
		if kind=="pearl": return Profile.circle_hits_rect(position,radius,hurt)
	var reach = damage_rect()
	if not hurt.intersects(reach): return false
	if kind=="claw":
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

func _draw() -> void:
	if boss_attack: return
	var ready = clock>=warning
	var color = Color("8ce9eb") if kind=="pearl" else Color("7ad5dd")
	if kind=="claw":
		draw_claw(ready)
	elif kind=="column":
		draw_mob_column(ready)
	elif kind=="jet":
		var end = direction*length
		if ready:
			draw_line(Vector2.ZERO,end,Color(0.4,0.85,1,0.6),48,true)
			draw_line(Vector2.ZERO,end,Color(0.8,1,1,0.9),9,true)
	elif kind=="wave":
		draw_arc(Vector2(0,14),34,PI,TAU,20,Color(0.4,0.9,1,0.8),13,true)
	elif kind=="pearl":
		draw_circle(Vector2.ZERO,27,Color(0.4,0.85,1,0.2))
		draw_circle(Vector2.ZERO,15,color if not reflected else Color("ffe6a5"))
		draw_arc(Vector2.ZERO,23,clock*5,clock*5+4.2,20,Color.WHITE,2,true)
	else:
		draw_set_transform(Vector2.ZERO,direction.angle())
		draw_colored_polygon(PackedVector2Array([Vector2(-64,0),Vector2(-9,-7),Vector2(9,0),Vector2(-9,7)]),Color(0.28,0.81,0.9,0.45))
		draw_line(Vector2(-39,0),Vector2(1,0),Color("b0f3f2"),3,true)
		draw_colored_polygon(PackedVector2Array([Vector2(16,0),Vector2(-7,-11),Vector2(-2,0),Vector2(-7,11)]),Color("f9cc83"))
		draw_line(Vector2(-2,0),Vector2(14,0),Color("fff5d6"),2,true)
		draw_set_transform(Vector2.ZERO)

func draw_claw(ready: bool) -> void:
	var side = direction.x
	if not ready:
		var glow = smoothstep(0,warning,clock)
		var near = Vector2(side*(CLAW_NEAR+9),-4)
		var far = Vector2(side*CLAW_REACH,-4)
		draw_line(near,far,Color(1,0.58,0.29,0.11+glow*0.28),7,true)
		draw_line(near.lerp(far,0.34),far,Color(1,0.8,0.48,0.25+glow*0.58),2,true)
		draw_line(far+Vector2(-side*11,-7),far,Color(1,0.8,0.48,0.25+glow*0.58),2,true)
		return
	var progress = clampf((clock-warning)/duration,0,1)
	var opacity = lerpf(0.96,0.38,progress)
	var edge = PackedVector2Array()
	var crescent = PackedVector2Array()
	for i in 17:
		var t = float(i)/16
		var reach = lerpf(28,49,t)+sin(t*PI)*(CLAW_REACH-41)
		edge.append(Vector2(side*reach,lerpf(-CLAW_HEIGHT,-7,t)))
		crescent.append(edge[-1])
	for i in range(15,0,-1):
		var inset = sin(float(i)*PI/16)*23
		crescent.append(edge[i]-Vector2(side*inset,0))
	draw_colored_polygon(crescent,Color(1,0.57,0.25,opacity*0.68))
	draw_polyline(edge,Color(1,0.9,0.62,opacity),3,true)
	for i in 5:
		var fleck = edge[3+i*2]+Vector2(side*(i+2)*progress,-8*progress)
		draw_circle(fleck,1.5+(i%2),Color(1,0.81,0.56,opacity),true,-1,true)

func draw_mob_column(ready: bool) -> void:
	var half = MOB_COLUMN_WIDTH*0.5
	var glow = smoothstep(0,warning,clock)
	draw_set_transform(Vector2(0,-4),0,Vector2(1,0.24))
	draw_circle(Vector2.ZERO,half,Color(0.13,0.56,0.62,0.16+glow*0.23),true,-1,true)
	draw_arc(Vector2.ZERO,half,0,TAU,36,Color(1,0.78,0.44,0.48+glow*0.43),2,true)
	draw_arc(Vector2.ZERO,half*lerpf(0.45,0.83,glow),clock*7,clock*7+4.8,28,Color(0.63,1,0.95,0.7),1.8,true)
	draw_set_transform(Vector2.ZERO)
	if ready: return
	for i in 5:
		var point = Vector2(sin(clock*8+i*2)*half*0.76,-fposmod(clock*48+i*8,42)*glow)
		draw_circle(point,2+i%2,Color(0.68,0.98,0.97,0.25+glow*0.52),true,-1,true)
