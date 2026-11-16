extends Node2D

const Hit = preload("res://scripts/hit.gd")
var arena
var owner_actor
var direction = Vector2.ZERO
var lifetime = 0.0
var wheel = false
var returning = false
var distance_travelled = 0.0
var hit
var sprite: Sprite2D
const VFX = preload("res://scripts/vfx_art.gd")
var trail_points: Array = []

func _ready() -> void:
	if wheel:
		lifetime = DB.combat.skills.lantern_wheel.lifetime
		hit = Hit.new(Vector2.ONE*DB.combat.skills.lantern_wheel.hitbox_radius*2,16)
		sprite = VFX.sprite("wheel",Vector2.ONE*86)
		add_child(sprite)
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
		if returning:
			direction = (owner_actor.global_position+Vector2(0,-85)-global_position).normalized()
			if global_position.distance_to(owner_actor.global_position+Vector2(0,-85))<30:
				GameAudio.play_sfx(&"wheel_catch")
				VFX.emit(arena,global_position,"catch",owner_actor.facing)
				queue_free()
				return
		next = global_position+direction*DB.combat.skills.lantern_wheel.speed*delta
		distance_travelled += next.distance_to(global_position)
		sprite.rotation += delta*11
		sprite.material.set_shader_parameter("phase",distance_travelled/480)
		trail_points.push_front(global_position)
		if trail_points.size()>9: trail_points.pop_back()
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
	for target in hit.targets(self,global_position):
		if wheel:
			var wheel_damage = float(DB.combat.skills.lantern_wheel.damage_multiplier_per_pass)*Session.skill_damage_multiplier("lantern_wheel")
			owner_actor.deal_hit(target,wheel_damage,true,false,hit)
		else:
			if target.take_damage(int(owner_actor.config.projectile_damage),1 if direction.x>0 else -1):
				GameAudio.play_sfx(&"mob_hit")
			queue_free()
	if wheel and not returning and distance_travelled>=DB.combat.skills.lantern_wheel.max_range:
		turn_back()
	queue_redraw()

func turn_back() -> void:
	returning = true
	hit.next_pass()

func _draw() -> void:
	if wheel:
		for i in range(trail_points.size()-1,0,-1):
			var a = 1.0-float(i)/9
			draw_set_transform(trail_points[i]-global_position,direction.angle())
			draw_texture_rect(VFX.texture("trail"),Rect2(-36,-14,55,28),false,Color(1,1,1,a*0.36))
		draw_set_transform(Vector2.ZERO)
	if not wheel:
		draw_circle(Vector2.ZERO,16,Color(0.96,0.68,0.27,0.15))
		draw_circle(Vector2.ZERO,9,Color("f6a04d"))
		draw_circle(Vector2(-2,-2),4,Color("f5e9c7"))
