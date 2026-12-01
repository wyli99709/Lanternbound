extends Node2D
## Two local, escapable hazards. Damage goes through the ordinary hurt path.
const Art = preload("res://scripts/sea_effect_art.gd")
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
	var previous_state = state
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
	if state=="impact" and previous_state!="impact":
		Art.burst(arena.shots,position+Vector2(0,-8),"details",4,4,Vector2(146,96),Vector2(-73,-63))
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
	# Painted metal and linked chain share the visual language of the sluice.
	draw_set_transform(Vector2(0,-2),0,Vector2(1,0.18))
	draw_circle(Vector2.ZERO,58,Color(0.03,0.12,0.14,0.18 if state!="impact" else 0.40))
	draw_set_transform(Vector2.ZERO)
	if state in ["windup","fall","impact"]:
		var opacity = 0.55 if state=="windup" else 0.9
		draw_texture_rect(Art.frame("details",int(clock*12)%4),Rect2(-58,-31,116,35),false,Color(1,1,1,opacity))
	var chain_end = anchor_y-66.0
	var y = -334.0
	var sway = sin(clock*35)*1.5 if state=="windup" else 0.0
	while y<chain_end:
		var height = minf(54,chain_end-y)
		var chain = Art.frame("gate",4)
		var source = Rect2(0,0,chain.get_width(),height/54.0*chain.get_height())
		draw_texture_rect_region(chain,Rect2(-6+sway,y,12,height),source)
		y += 52.0
	draw_texture_rect(Art.frame("gate",5),Rect2(-34,-376,68,62),false)
	draw_texture_rect(Art.frame("anchor"),Rect2(-56,anchor_y-78,112,124),false)
	if state=="windup":
		var glow = 0.25+0.25*sin(clock*24)
		draw_arc(Vector2(0,anchor_y+20),11,0,TAU,24,Color(1,0.77,0.36,glow),2,true)
