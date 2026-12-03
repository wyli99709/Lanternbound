extends Node2D

const Hit = preload("res://scripts/hit.gd")
const Brush = preload("res://scripts/brush_trail.gd")
const Ornament = preload("res://scripts/combat_ornaments.gd")
const WHEEL_GOLD := Color("ffaf48")
const WHEEL_JADE := Color("58cbbb")
const WHEEL_CORE := Color("fff3cd")
var arena
var owner_actor
var direction = Vector2.ZERO
var lifetime = 0.0
var wheel = false
var blade_wave = false
var wave_speed := 560.0
var wave_range := 420.0
var wave_damage := 1.25
var wave_color := Color("ffb84d")
var wave_core := Color("fff4d6")
var wave_scale := 1.0
var returning = false
var distance_travelled = 0.0
var hit
const VFX = preload("res://scripts/vfx_art.gd")
var trail_points := PackedVector2Array()
var wheel_clock := 0.0
var turn_flash := 0.0

func _ready() -> void:
	if wheel:
		lifetime = DB.combat.skills.lantern_wheel.lifetime
		hit = Hit.new(Vector2.ONE*DB.combat.skills.lantern_wheel.hitbox_radius*2,16)
		trail_points.append(global_position)
		z_index = 2
	elif blade_wave:
		lifetime = maxf(0.18, wave_range / maxf(100.0, wave_speed))
		hit = Hit.new(Vector2(66.0, 118.0) * wave_scale, 16)
		trail_points.append(global_position)
		z_index = 3
	else:
		lifetime = owner_actor.config.projectile_lifetime
		hit = Hit.new(Vector2.ONE*owner_actor.config.projectile_radius*2,8)

func _physics_process(delta: float) -> void:
	lifetime-=delta
	if lifetime<=0 or not is_instance_valid(owner_actor) or arena.player.dead:
		queue_free()
		return
	var next: Vector2
	if wheel:
		wheel_clock += delta
		turn_flash = maxf(0.0,turn_flash - delta)
		if returning:
			direction = (owner_actor.global_position+Vector2(0,-85)-global_position).normalized()
			if global_position.distance_to(owner_actor.global_position+Vector2(0,-85))<30:
				GameAudio.play_sfx(&"wheel_catch")
				owner_actor.receive_wheel()
				VFX.emit(arena,arena.to_local(global_position),"catch",owner_actor.facing)
				queue_free()
				return
		next = global_position+direction*DB.combat.skills.lantern_wheel.speed*delta
		distance_travelled += next.distance_to(global_position)
	elif blade_wave:
		wheel_clock += delta
		next = global_position + direction * wave_speed * delta
		distance_travelled += next.distance_to(global_position)
	else:
		next = global_position+direction*owner_actor.config.projectile_speed*delta
	var ray = PhysicsRayQueryParameters2D.create(global_position,next,1)
	var wall = get_world_2d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		if wheel and not returning:
			turn_back()
			return
		queue_free()
		return
	global_position = next
	if wheel or blade_wave:
		trail_points.append(global_position)
		if trail_points.size() > (12 if blade_wave else 17):
			trail_points.remove_at(0)
	for target in hit.targets(self,global_position):
		if wheel:
			var wheel_damage = float(DB.combat.skills.lantern_wheel.damage_multiplier_per_pass)*Session.skill_damage_multiplier("lantern_wheel")
			owner_actor.deal_hit(target,wheel_damage,true,false,hit)
		elif blade_wave:
			owner_actor.deal_hit(target, wave_damage, true, false, hit, 55.0, 1 if direction.x >= 0.0 else -1)
		else:
			if target.take_damage(int(owner_actor.config.projectile_damage),1 if direction.x>0 else -1):
				GameAudio.play_sfx(&"mob_hit")
			queue_free()
	if wheel and not returning and distance_travelled>=DB.combat.skills.lantern_wheel.max_range:
		turn_back()
	elif blade_wave and distance_travelled >= wave_range:
		queue_free()
		return
	queue_redraw()

func turn_back() -> void:
	returning = true
	turn_flash = 0.16
	hit.next_pass()
	VFX.emit(arena,arena.to_local(global_position),"wheel_turn",owner_actor.facing)
	queue_redraw()

func _draw() -> void:
	if wheel:
		draw_wheel()
	elif blade_wave:
		draw_blade_wave()
	else:
		draw_circle(Vector2.ZERO,16,Color(0.96,0.68,0.27,0.15))
		draw_circle(Vector2.ZERO,9,Color("f6a04d"))
		draw_circle(Vector2(-2,-2),4,Color("f5e9c7"))

func draw_blade_wave() -> void:
	var face := 1.0 if direction.x >= 0.0 else -1.0
	var fade := clampf(1.0 - distance_travelled / maxf(1.0, wave_range), 0.15, 1.0)
	var crescent := PackedVector2Array()
	for i in 15:
		var u := (float(i) / 14.0) * 2.0 - 1.0
		var ang := u * 1.15
		crescent.append(Vector2(cos(ang) * 34.0 * face * wave_scale, sin(ang) * 58.0 * wave_scale))
	if trail_points.size() >= 2:
		var wake := PackedVector2Array()
		for p in trail_points:
			wake.append(to_local(p))
		Brush.stroke(self, wake, 18.0 * wave_scale * fade, wave_color.darkened(0.35), wave_color, 0.36 * fade)
	Brush.stroke(self, crescent, 22.0 * wave_scale * fade, wave_color.darkened(0.25), wave_color, 0.72 * fade)
	Brush.stroke(self, crescent, 8.0 * wave_scale * fade, wave_color, wave_core, 0.94 * fade)
	Brush.glint(self, Vector2(34.0 * face * wave_scale, 0.0), 18.0 * wave_scale * fade, 0.0, wave_core, fade)

func draw_wheel() -> void:
	var wake := PackedVector2Array()
	var filaments := PackedVector2Array()
	var cold_fringe := PackedVector2Array()
	for i in trail_points.size():
		var p := to_local(trail_points[i])
		wake.append(p)
		var wave := sin(wheel_clock * 24.0 - i * 0.51) * 13.0
		filaments.append(p + Vector2(0.0,wave))
		cold_fringe.append(p + Vector2(0.0,-wave * 0.82 + 4.0))
	var warm := WHEEL_JADE if returning else WHEEL_GOLD
	var cool := WHEEL_GOLD if returning else WHEEL_JADE
	var lead_ink := Brush.Ink.TIDE if returning else Brush.Ink.GOLD
	var accent_ink := Brush.Ink.GOLD if returning else Brush.Ink.TIDE
	Brush.stroke(self,wake,23.0,warm,WHEEL_CORE,0.44)
	Brush.paint(self,wake,23.0,lead_ink,wheel_clock,0.92)
	Brush.paint(self,filaments,9.0,Brush.Ink.FILIGREE,wheel_clock,0.80)
	Brush.paint(self,cold_fringe,12.0,accent_ink,wheel_clock + 0.08,0.59)
	var spin := wheel_clock * 10.5
	var pulse := minf(1.0,0.68 + wheel_clock * 8.0) * (1.0 + 0.19 * turn_flash / 0.16)
	pulse *= 1.0 + sin(wheel_clock * 18.0) * 0.042
	var tilt := sin(wheel_clock * 7.6) * 0.13
	var plane := Vector2(1.0,0.90 + sin(wheel_clock * 9.8) * 0.085)
	var rim_tint := Color(0.81,1.21,1.28) if returning else Color(1.16,1.07,0.95)
	var leaf_tint := Color(0.83,1.20,1.27) if returning else Color(1.12,1.04,0.94)
	var rim_in := lerpf(0.63,1.03,smoothstep(0.0,0.085,wheel_clock))
	Brush.halo(self,Vector2.ZERO,Vector2(60.0,54.0) * plane * pulse,-spin * 0.71,2.16,cool,0.80)
	Ornament.draw_piece(self,Ornament.Part.CORONET,Vector2.ZERO,Vector2(91.0,91.0) * plane * pulse,
		spin * 1.17,Color(leaf_tint,0.93))
	Ornament.draw_piece(self,Ornament.Part.HUB,Vector2.ZERO,Vector2(55.0,55.0) * plane * pulse,
		sin(spin * 0.76) * 0.22,Color(rim_tint,1.0))
	Ornament.draw_ring(self,Ornament.Part.RIM,Vector2.ZERO,Vector2(49.0,49.0) * plane * pulse,
		tilt,-spin * 0.64,rim_in,0.18 * turn_flash / 0.16,rim_tint)
	for leaf in 6:
		var orbit := spin * 0.82 + leaf * TAU / 6.0
		var reach := (54.0 + sin(spin * 2.1 + leaf * 1.4) * 5.0) * pulse
		var point := (Vector2.from_angle(orbit) * plane).rotated(tilt) * reach
		var dim := lerpf(0.51,1.0,0.5 + 0.5 * sin(orbit + spin * 0.3))
		var size := Vector2(13.5,23.0) * pulse * lerpf(0.75,1.0,dim)
		Ornament.draw_piece(self,Ornament.Part.GOLD_LEAF,point,size,orbit + 0.92,Color(leaf_tint,dim))
		Brush.glint(self,point,4.0 * pulse,orbit,WHEEL_CORE,dim * 0.85)
	Brush.glint(self,Vector2.ZERO,7.0 * pulse,spin * 0.31,WHEEL_CORE,0.76)
	if turn_flash > 0.0:
		var fade := turn_flash / 0.16
		for i in 7:
			var angle := i * TAU / 7.0 + spin * 0.13
			var point := Vector2.from_angle(angle) * lerpf(65.0,27.0,fade)
			Brush.glint(self,point,7.0 * fade,angle,WHEEL_CORE,fade * 0.87)
