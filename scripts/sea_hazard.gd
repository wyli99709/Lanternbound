extends Node2D
## Two local, escapable hazards. Damage goes through the ordinary hurt path.
var arena
var config: Dictionary
var kind = "vortex"
var clock = 0.0
var cycle_hit = false
var cycle_number = -1
var state = "rest"
var anchor_y = -210.0
var rest_drawn := false

func _ready() -> void:
	position = Vector2(config.position[0],config.position[1])
	kind = config.kind
	z_index = -1

func vortex_active() -> bool:
	return fposmod(clock,6.8)>=1.15 and fposmod(clock,6.8)<2.85

func current_for(hero) -> Vector2:
	if kind!="vortex" or not vortex_active() or hero.dead: return Vector2.ZERO
	var p: Vector2 = hero.global_position-global_position
	if absf(p.x)>110 or absf(p.y)>75: return Vector2.ZERO
	return Vector2(clampf(-p.x*2.6,-115,115),0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(arena.player) or arena.player.dead or arena.cutscene_active: return
	var hero = arena.player
	if kind=="vortex":
		clock+=delta
		var cycle = int(clock/6.8)
		if cycle!=cycle_number:
			cycle_number = cycle
			cycle_hit = false
		state = "active" if vortex_active() else "rest"
		var p: Vector2 = hero.global_position-global_position
		if vortex_active() and not cycle_hit and absf(p.x)<52 and absf(p.y)<48:
			var previous_speed: float = hero.velocity.x
			if hero.take_damage(int(config.damage),1 if p.x>=0 else -1):
				cycle_hit = true
				# A brief suction must not swallow a jump pressed on the damage frame.
				if not hero.dead:
					hero.hurt_lock = 0
					hero.velocity.x = previous_speed
	else:
		if state=="rest":
			if absf(hero.position.x-position.x)<150 and absf(hero.position.y-position.y)<100:
				state = "windup"
				clock = 0.0
				cycle_hit = false
		else:
			clock+=delta
			if clock<0.75:
				state = "windup"
				anchor_y = -210+sin(clock*45)*5
			elif clock<1.05:
				state = "fall"
				anchor_y = lerpf(-210,-42,pow((clock-0.75)/0.3,2))
			elif clock<1.5:
				state = "impact"
				anchor_y = -42
			elif clock<2.5:
				state = "rise"
				anchor_y = lerpf(-42,-210,(clock-1.5))
			elif clock>4.2:
				state = "rest"
				anchor_y = -210
			if state in ["fall","impact"] and not cycle_hit:
				var body = Rect2(hero.position+Vector2(-19,-128),Vector2(38,128))
				var hitbox = Rect2(position+Vector2(-47,anchor_y-35),Vector2(94,85))
				if hitbox.intersects(body) and hero.take_damage(int(config.damage),1 if hero.position.x>=position.x else -1): cycle_hit = true
	if is_instance_valid(arena.camera) and absf(position.x - arena.camera.position.x) > 950.0:
		return
	if kind == "anchor" and state == "rest":
		if not rest_drawn:
			rest_drawn = true
			queue_redraw()
		return
	rest_drawn = false
	queue_redraw()

func _draw() -> void:
	if kind=="vortex":
		var active = vortex_active()
		var opacity = 0.55 if active else 0.14
		draw_set_transform(Vector2(0,-8),0,Vector2(1,0.32))
		draw_circle(Vector2.ZERO,106,Color(0.06,0.24,0.32,0.24 if active else 0.06))
		draw_circle(Vector2.ZERO,68,Color(0.12,0.63,0.72,0.14 if active else 0.03))
		draw_circle(Vector2.ZERO,19,Color(0.02,0.07,0.15,0.38 if active else 0.07))
		for ring in 4:
			var points = PackedVector2Array()
			for i in 36:
				var t = i/35.0
				var angle = t*TAU*1.8-clock*(3 if active else 0.5)+ring*0.6
				var radius = lerpf(10,104,t)
				points.append(Vector2.from_angle(angle)*radius)
			draw_polyline(points,Color(0.4,0.87,0.94,opacity*(0.5+ring*0.12)),2.5 if active else 1.5,false)
		draw_set_transform(Vector2.ZERO)
		if active:
			for i in 8:
				var t = fposmod(clock*0.8+i*0.13,1.0)
				var angle = clock*3+i*1.9
				draw_circle(Vector2(cos(angle)*90*(1-t),-8-t*56),2+i%2,Color(0.7,0.97,1,0.5*(1-t)))
		return
	# Carved sea anchor and its chain, with a physical shadow rather than a target box.
	draw_set_transform(Vector2(0,-2),0,Vector2(1,0.18))
	draw_circle(Vector2.ZERO,58,Color(0.03,0.12,0.14,0.18 if state!="impact" else 0.4))
	draw_set_transform(Vector2.ZERO)
	for y in range(-340,int(anchor_y)-24,18): draw_arc(Vector2(sin(clock*35)*2 if state=="windup" else 0,y),7,0,TAU,12,Color("7a9593"),3,true)
	draw_set_transform(Vector2(0,anchor_y))
	var silhouette = PackedVector2Array([Vector2(-8,-31),Vector2(8,-31),Vector2(10,20),Vector2(33,6),Vector2(30,-8),Vector2(53,7),Vector2(35,33),Vector2(0,47),Vector2(-35,33),Vector2(-53,7),Vector2(-30,-8),Vector2(-33,6),Vector2(-10,20)])
	draw_colored_polygon(silhouette,Color("204853"))
	var outline = silhouette.duplicate()
	outline.append(silhouette[0])
	draw_polyline(outline,Color("7eafa8"),3,true)
	draw_line(Vector2(-3,-26),Vector2(-3,30),Color("b7ccaa"),4,true)
	draw_arc(Vector2(0,-41),11,0,TAU,20,Color("b99755"),5,true)
	draw_circle(Vector2(0,5),10,Color("476c75"))
	draw_arc(Vector2(0,5),11,0,TAU,16,Color("c8b66e"),2,true)
	draw_set_transform(Vector2.ZERO)
