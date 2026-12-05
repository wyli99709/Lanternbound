extends Node2D
## Antler wind-gathering and two distinct release gestures, driven by actual projectile births.
const Art = preload("res://scripts/cloud_stag_blade_art.gd")
const Motion = preload("res://scripts/cloud_stag_blade_motion.gd")
const Burst = preload("res://scripts/cloud_wind_burst.gd")
const GLOW = preload("res://scripts/cloud_stag_thunder_glow.gdshader")
var actor
var stage := ""
var release_age := -1.0
var last_variant := 0
var cast_serial := 0
var launch_count := 0
var last_cast_launches := 0
var hit_count := 0
var launch_clocks: Array[float] = []
var projectiles: Array[Node] = []
var particles: Array[Dictionary] = []
var foreground: Node2D
var glow_sprite: Sprite2D
var glow_material: ShaderMaterial
var gather_time := 0.0
var serial := 0

func _ready() -> void:
	z_index = -1
	foreground = Node2D.new()
	foreground.z_index = 3
	foreground.draw.connect(draw_front)
	add_child(foreground)
	glow_sprite = Sprite2D.new()
	glow_sprite.centered = false
	glow_material = ShaderMaterial.new()
	glow_material.shader = GLOW
	glow_sprite.material = glow_material
	glow_sprite.hide()
	foreground.add_child(glow_sprite)

func blocked() -> bool:
	return not is_instance_valid(actor) or actor.dead or not is_instance_valid(actor.arena.player) or actor.arena.player.dead or actor.arena.cutscene_active

func _physics_process(_delta: float) -> void:
	if blocked():
		clear_effects()

func clear_effects() -> void:
	for shot in projectiles:
		if is_instance_valid(shot):
			shot.cancel()
	projectiles.clear()
	particles.clear()
	stage = ""
	release_age = -1.0
	gather_time = 0.0
	if is_instance_valid(glow_sprite):
		glow_sprite.hide()
	redraw()

func begin_cast() -> void:
	clear_effects()
	cast_serial += 1
	last_cast_launches = 0
	last_variant = 0
	launch_clocks.clear()
	stage = "windup"

func blade_released(shot: Node2D) -> void:
	if blocked():
		return
	shot.blade_cast_serial = cast_serial
	projectiles.append(shot)
	launch_count += 1
	last_cast_launches += 1
	launch_clocks.append(actor.clock)
	last_variant = shot.blade_vfx.variant
	release_age = 0.0
	actor.show_pose(0.0)
	var horns := Motion.marker(actor,"horns")
	emit("gather",horns+Vector2(actor.facing*19,17 if last_variant == 0 else -12),Vector2(actor.facing*38,12 if last_variant == 0 else -22),Vector2(205,147),0.31,true)
	for i in 10:
		var angle := i/10.0*TAU
		emit("shard",horns,Vector2(cos(angle)*75*actor.facing,sin(angle)*58),Vector2(8+i%3*2,22+i%2*7),0.28+i%3*0.04,i%2==0)
	var parent: Node2D = shot.get_parent()
	var burst := Burst.new()
	burst.arena = actor.arena
	burst.owner_actor = actor
	burst.mode = "launch"
	burst.variant = last_variant
	burst.travel = shot.direction
	var edge: float = actor.arena.boss_left if shot.direction.x > 0 else actor.arena.boss_right
	burst.position = parent.to_local(Vector2(edge+shot.direction.x*4,shot.global_position.y))
	# Projectile birth runs inside its parent's add_child; finish this sibling after setup.
	parent.add_child.call_deferred(burst)
	GameAudio.play_sfx(&"boss_cast",1.12 if last_variant == 0 else 1.23)
	redraw()

func confirmed_hit() -> void:
	if not blocked():
		hit_count += 1

func sync(delta: float) -> void:
	if blocked():
		clear_effects()
		return
	var next: String = actor.state if Motion.active(actor) else ""
	if next.is_empty():
		if not stage.is_empty() or not particles.is_empty() or not projectiles.is_empty():
			clear_effects()
		return
	if stage.is_empty() and next == "windup":
		begin_cast()
	stage = next
	if release_age >= 0:
		release_age += delta
	advance(delta)
	if stage == "windup" or (stage == "strike" and actor.state_time < float(actor.BLADE_GAP_TIME)):
		gather_time += delta
		while gather_time >= 0.035:
			gather_time -= 0.035
			var target := Motion.marker(actor,"horns")
			var at: Vector2 = actor.global_position+Vector2(-actor.facing*(38+serial%4*20),-74-serial%3*26)
			emit("inward",at,(target-at)*2.6,Vector2(8,23),0.34,false)
	update_glow()
	redraw()

func power() -> float:
	if stage == "windup":
		return smoothstep(0.06,0.93,actor.state_time/float(actor.WINDUP.crosswind))*0.70
	if stage == "strike":
		if actor.state_time < float(actor.BLADE_GAP_TIME):
			return 0.52
		return (1.0-smoothstep(0.14,0.52,release_age))*0.77 if release_age >= 0 else 0.0
	return 0.0

func update_glow() -> void:
	var strength := power()
	glow_sprite.texture = actor.sprite.texture
	glow_sprite.offset = actor.sprite.offset
	glow_sprite.transform = actor.sprite.transform
	glow_material.set_shader_parameter("strength",strength)
	glow_material.set_shader_parameter("flow",actor.clock)
	glow_sprite.visible = strength > 0.01

func emit(kind: String,at: Vector2,velocity: Vector2,size_: Vector2,life: float,front: bool) -> void:
	serial += 1
	particles.append({"kind":kind,"position":at,"velocity":velocity,"size":size_,"life":life,"age":0.0,"rotation":serial*1.39,"index":serial,"front":front})
	if particles.size() > int(Art.settings().vfx.particle_budget):
		particles.pop_front()

func advance(delta: float) -> void:
	for i in range(particles.size()-1,-1,-1):
		particles[i].age += delta
		particles[i].position += particles[i].velocity*delta
		if particles[i].age >= particles[i].life:
			particles.remove_at(i)
	for i in range(projectiles.size()-1,-1,-1):
		if not is_instance_valid(projectiles[i]):
			projectiles.remove_at(i)

func redraw() -> void:
	queue_redraw()
	if is_instance_valid(foreground):
		foreground.queue_redraw()

func paint(canvas: CanvasItem,key: String,at: Vector2,size_: Vector2,alpha: float,rotation_: float = 0.0) -> void:
	canvas.draw_set_transform(to_local(at),rotation_)
	canvas.draw_texture_rect(Art.effect(key),Rect2(-size_*0.5,size_),false,Color(1,1,1,clampf(alpha,0,1)))
	canvas.draw_set_transform(Vector2.ZERO)

func draw_particles(canvas: CanvasItem,front: bool) -> void:
	for item in particles:
		if item.front != front:
			continue
		var p: float = clampf(item.age/item.life,0,1)
		var key: String = item.kind
		var rotation_: float = item.rotation
		var alpha := sin(p*PI)*0.70
		var size_: Vector2 = item.size
		if key == "inward":
			key = "shard"
			rotation_ = -actor.facing*0.6
		elif key == "gather":
			rotation_ = actor.facing*((0.25+p*0.66) if last_variant == 0 else (-0.23-p*0.66))
			alpha = (1-p)*0.64
			size_ *= 0.80+p*0.44
		paint(canvas,key,item.position,size_,alpha,rotation_)

func _draw() -> void:
	if stage.is_empty() or blocked():
		return
	var strength := power()
	if strength > 0.01:
		var point := Motion.marker(actor,"horns")
		var tilt: float = actor.facing*(0.25 if last_variant == 0 else -0.25)
		paint(self,"gather",point+Vector2(-actor.facing*9,9),Vector2(177,143),strength*0.48,tilt+sin(actor.clock*5)*0.06)
		paint(self,"tail",actor.global_position+Vector2(-actor.facing*23,-132),Vector2(210,70),strength*0.29,-actor.facing*0.28)
	draw_particles(self,false)

func draw_front() -> void:
	if not stage.is_empty() and not blocked():
		draw_particles(foreground,true)
