extends Node2D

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
var activated = false
var cast_serial = 0

func _ready() -> void:
	if boss_attack:
		visual_fx = preload("res://scripts/dragon_projectile_fx.gd").new()
		visual_fx.subject = self
		add_child(visual_fx)

func _physics_process(delta: float) -> void:
	clock+=delta
	if not is_instance_valid(owner_actor) or owner_actor.dead or arena.player.dead:
		queue_free()
		return
	# Countering interrupts queued attacks, but never erases released shots.
	if boss_attack and not activated and warning>0 and cast_serial!=owner_actor.cast_serial:
		queue_free()
		return
	if clock>warning+duration:
		if is_instance_valid(visual_fx): visual_fx.dissipate()
		queue_free()
		return
	if clock<warning:
		queue_redraw()
		return
	if not activated:
		activated = true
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
		if kind=="spear":
			var ray = PhysicsRayQueryParameters2D.create(position,next,1)
			if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
				queue_free()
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
	if not hit and not reflected and hurt.intersects(attack):
		if hero.take_damage(damage,int(sign(direction.x))):
			hit = true
			if is_instance_valid(visual_fx): visual_fx.impact(hurt.intersection(attack).get_center())
			if kind in ["pearl","spear"]: queue_free()
	queue_redraw()

func damage_rect() -> Rect2:
	if kind=="column": return Rect2(position+Vector2(-42,-350),Vector2(84,350))
	if kind=="jet": return Rect2(position+Vector2(-length if direction.x<0 else 0,-26),Vector2(length,52))
	return Rect2(position-Vector2.ONE*radius,Vector2.ONE*radius*2)

func _draw() -> void:
	if boss_attack: return
	var ready = clock>=warning
	var color = Color("8ce9eb") if kind=="pearl" else Color("7ad5dd")
	if kind=="column":
		if not ready:
			draw_set_transform(Vector2(0,-4),0,Vector2(1,0.28))
			draw_arc(Vector2.ZERO,18+clock*10,0,TAU,24,Color(0.65,0.93,0.96,0.35),2,true)
			draw_set_transform(Vector2.ZERO)
			for i in 3: draw_circle(Vector2(sin(clock*5+i)*14,-fposmod(clock*30+i*11,38)),2.5,Color(0.7,0.95,1,0.4))
		else:
			draw_rect(Rect2(-42,-350,84,350),Color(0.35,0.8,0.9,0.35))
			for i in 5:
				draw_line(Vector2(-34+i*16,-345),Vector2(-34+i*16+sin(clock*30+i)*9,0),Color(0.7,1,1,0.65),4,true)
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
		draw_line(-direction*28,direction*20,Color("b0f3f2"),4,true)
		draw_colored_polygon(PackedVector2Array([direction*27,direction*7+Vector2(0,-8),direction*7+Vector2(0,8)]),color)
