extends Node2D
## A rolling cloud-sea vortex forms above the arena; live strikes drive every discharge.
const Art = preload("res://scripts/cloud_stag_thunder_art.gd")
const Motion = preload("res://scripts/cloud_stag_thunder_motion.gd")
const VORTEX = preload("res://scripts/cloud_stag_thunder_vortex.gdshader")
const GLOW = preload("res://scripts/cloud_stag_thunder_glow.gdshader")
var actor
var settings: Dictionary
var stage := ""
var wave_age := -1.0
var cast_serial := 0
var cast_count := 0
var wave_count := 0
var last_cast_wave_count := 0
var band_count := 0
var hit_count := 0
var howl_count := 0
var released_waves: Dictionary = {}
var strikes: Array[Node] = []
var particles: Array[Dictionary] = []
var sky_links: Array[Dictionary] = []
var vortex_sprite: Sprite2D
var vortex_material: ShaderMaterial
var foreground: Node2D
var glow_sprite: Sprite2D
var glow_material: ShaderMaterial
var gather_time := 0.0
var serial := 0
var howled := false
var second_howl := false

func _ready() -> void:
	z_index = -1
	settings = Art.settings().vfx
	vortex_sprite = Sprite2D.new()
	vortex_sprite.texture = Art.vortex()
	vortex_material = ShaderMaterial.new()
	vortex_material.shader = VORTEX
	vortex_sprite.material = vortex_material
	vortex_sprite.hide()
	add_child(vortex_sprite)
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
	for strike in strikes:
		if is_instance_valid(strike):
			strike.cancel()
	strikes.clear()
	particles.clear()
	sky_links.clear()
	released_waves.clear()
	wave_age = -1.0
	stage = ""
	howled = false
	second_howl = false
	gather_time = 0.0
	if is_instance_valid(vortex_sprite):
		vortex_sprite.hide()
		glow_sprite.hide()
	redraw()

func begin_cast() -> void:
	clear_effects()
	cast_serial += 1
	cast_count += 1
	last_cast_wave_count = 0
	stage = "windup"

func register_strike(strike: Node) -> void:
	strike.wave_index = actor.curtain_wave
	strike.cast_serial = cast_serial
	strikes.append(strike)

func vortex_point(source: Vector2) -> Vector2:
	return vortex_sprite.to_global((source-Vector2.ONE*0.5)*vortex_sprite.texture.get_size())

func strike_started(strike: Node2D) -> void:
	if blocked() or strike.cast_serial != cast_serial:
		return
	band_count += 1
	var wave: int = strike.wave_index
	if not released_waves.has(wave):
		released_waves[wave] = true
		wave_count += 1
		last_cast_wave_count += 1
		wave_age = 0.0
		# Refresh the release frame on this event, including the possible timer-rounding tick.
		actor.show_pose(0.0)
		emit("flash",Motion.marker(actor,"horns"),Vector2.ZERO,Vector2.ONE*112,0.25,true)
		emit("ribbon",Motion.marker(actor,"horns")+Vector2(0,25),Vector2(0,-12),Vector2(225,165),0.34,false)
		actor.arena.shake = maxf(actor.arena.shake,5.3 if actor.phase == 2 else 4.3)
		GameAudio.play_sfx(&"boss_mortar_impact",0.78 if wave == 0 else 0.88)
	var count: int = strike.bolt_count
	var span: float = strike.width/count
	var left: float = strike.global_position.x-strike.width*0.5
	for i in count:
		var x := left+(i+0.5)*span
		var floor_point := Vector2(x,strike.global_position.y-3)
		for j in 3:
			emit("shard",floor_point,Vector2((j-1)*62+sin(i*2.3)*20,-140-j*32),Vector2(10+j*3,20+j*4),0.34+j*0.045,true)
		var anchor: Array = settings.vortex_sources[0 if x < actor.arena.boss_left+(actor.arena.boss_right-actor.arena.boss_left)*0.5 else 1]
		var start := vortex_point(Vector2(anchor[0],anchor[1]))
		var finish := Vector2(x,strike.global_position.y-strike.height-5)
		var points := PackedVector2Array()
		for n in 13:
			var t := n/12.0
			var point := start.lerp(finish,t)
			point.y = minf(point.y,finish.y)-sin(t*PI)*31+sin(n*3.1+i*2.7)*5
			points.append(point)
		sky_links.append({"points":points,"age":0.0,"life":0.23,"gold":(i+wave)%2==0})
	redraw()

func confirmed_hit(at: Vector2) -> void:
	if blocked():
		return
	hit_count += 1
	emit("flash",at,Vector2.ZERO,Vector2(104,128),0.19,true)
	for i in 6:
		var angle := i/6.0*TAU
		emit("spark",at,Vector2(cos(angle)*145,sin(angle)*113),Vector2.ONE*(18+i%3*5),0.23,true)
	redraw()

func invoke(second: bool = false) -> void:
	howl_count += 1
	GameAudio.play_sfx(&"boss_cast",0.82 if second else 0.70)
	var mouth := Motion.marker(actor,"mouth")
	emit("ribbon",mouth+Vector2(actor.facing*8,0),Vector2(0,-26),Vector2(155,130),0.42,false)
	for i in 12:
		var angle := i/12.0*TAU
		emit("spark",mouth,Vector2(cos(angle)*81,sin(angle)*55-32),Vector2.ONE*(12+i%3*5),0.38+i%3*0.04,i%2==0)

func sync(delta: float) -> void:
	if blocked():
		clear_effects()
		return
	var next: String = actor.state if Motion.active(actor) else ""
	if next.is_empty():
		if not stage.is_empty() or not particles.is_empty() or not strikes.is_empty():
			clear_effects()
		return
	if stage.is_empty() and next == "windup":
		begin_cast()
	stage = next
	advance(delta)
	if wave_age >= 0.0:
		wave_age += delta
	if stage == "windup":
		var p: float = actor.state_time/float(actor.WINDUP.curtain)
		if not howled and p >= 0.32:
			howled = true
			invoke()
		gather_time += delta
		while gather_time >= 0.027:
			gather_time -= 0.027
			var angle := serial*2.39996
			var horns := Motion.marker(actor,"horns")
			var point := horns+Vector2(cos(angle)*85,sin(angle)*31)
			emit("gather",point,Vector2(sin(angle)*12,-45-serial%3*16),Vector2.ONE*(7+serial%3*2),0.32,false)
	elif stage == "strike" and actor.phase == 2 and actor.state_time >= 0.67 and not second_howl:
		second_howl = true
		invoke(true)
	update_sprites()
	redraw()

func power() -> float:
	if stage == "windup":
		return smoothstep(0.12,0.92,actor.state_time/float(actor.WINDUP.curtain))
	if stage == "recover":
		return 1.0-smoothstep(0.04,float(settings.recover_fade),actor.state_time)
	return 1.0 if stage == "strike" else 0.0

func flash_power() -> float:
	return 0.0 if wave_age < 0 else 1.0-smoothstep(0.015,0.26,wave_age)

func update_sprites() -> void:
	var power_ := power()
	var pulse := flash_power()
	var center := Vector2((actor.arena.boss_left+actor.arena.boss_right)*0.5,actor.global_position.y+float(settings.vortex_height))
	var gathering := smoothstep(0.06,0.93,actor.state_time/float(actor.WINDUP.curtain)) if stage == "windup" else 1.0
	var spreading := smoothstep(0.0,float(settings.recover_fade),actor.state_time) if stage == "recover" else 0.0
	vortex_sprite.position = to_local(center+Vector2(0,-spreading*10))
	vortex_sprite.scale = Vector2(settings.vortex_size[0],settings.vortex_size[1])*Vector2(lerpf(0.68,1.0,gathering)+spreading*0.13,lerpf(0.74,1.0,gathering)-spreading*0.10)/vortex_sprite.texture.get_size()
	vortex_material.set_shader_parameter("power",power_*float(settings.vortex_opacity))
	vortex_material.set_shader_parameter("flow",actor.clock)
	vortex_material.set_shader_parameter("flash",pulse)
	vortex_material.set_shader_parameter("gather",gathering*(1.0-spreading))
	vortex_sprite.visible = power_ > 0.005
	glow_sprite.texture = actor.sprite.texture
	glow_sprite.offset = actor.sprite.offset
	glow_sprite.transform = actor.sprite.transform
	glow_material.set_shader_parameter("strength",power_*(0.70+pulse*0.25))
	glow_material.set_shader_parameter("flow",actor.clock)
	glow_sprite.visible = power_ > 0.01

func emit(kind: String,at: Vector2,velocity: Vector2,size_: Vector2,life: float,front: bool) -> void:
	serial += 1
	particles.append({"kind":kind,"position":at,"velocity":velocity,"size":size_,"age":0.0,"life":life,"rotation":serial*1.71,"index":serial,"front":front})
	if particles.size() > int(settings.particle_budget):
		particles.pop_front()

func advance(delta: float) -> void:
	for i in range(particles.size()-1,-1,-1):
		var item: Dictionary = particles[i]
		item.age += delta
		item.position += item.velocity*delta
		if item.kind == "shard":
			item.velocity.y += 420.0*delta
			item.rotation += delta*(3.0+item.index%3)
		if item.age >= item.life:
			particles.remove_at(i)
	for i in range(sky_links.size()-1,-1,-1):
		sky_links[i].age += delta
		if sky_links[i].age >= sky_links[i].life:
			sky_links.remove_at(i)
	for i in range(strikes.size()-1,-1,-1):
		if not is_instance_valid(strikes[i]):
			strikes.remove_at(i)

func redraw() -> void:
	queue_redraw()
	if is_instance_valid(foreground):
		foreground.queue_redraw()

func paint(canvas: CanvasItem,key: String,at: Vector2,size_: Vector2,alpha: float,rotation_: float = 0.0,color: Color = Color.WHITE) -> void:
	color.a *= clampf(alpha,0,1)
	canvas.draw_set_transform(to_local(at),rotation_)
	canvas.draw_texture_rect(Art.effect(key),Rect2(-size_*0.5,size_),false,color)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_particles(canvas: CanvasItem,front: bool) -> void:
	for item in particles:
		if item.front != front:
			continue
		var p: float = clampf(item.age/item.life,0,1)
		var alpha := 1.0-smoothstep(0.40,1.0,p)
		var size_: Vector2 = item.size
		var key: String = item.kind
		var rotation_ := 0.0
		if key == "gather":
			key = "spark"
			alpha *= sin(p*PI)*0.78
		elif key == "flash":
			size_ *= 0.75+p*0.65
		elif key == "ribbon":
			rotation_ = sin(item.age*7)*0.18*actor.facing
			size_ *= 0.72+p*0.54
			alpha *= sin(p*PI)*0.65
		else:
			rotation_ = item.rotation
			alpha *= sin(p*PI)
		paint(canvas,key,item.position,size_,alpha,rotation_)

func _draw() -> void:
	if stage.is_empty() or blocked():
		return
	var power_ := power()
	var width_: float = actor.arena.boss_right-actor.arena.boss_left
	for i in 4:
		var at := Vector2(actor.arena.boss_left+(i+0.5)*width_/4.0,actor.global_position.y+float(settings.cloud_height)+sin(actor.clock*1.7+i*2.1)*6)
		paint(self,"cloud",at,Vector2(width_*0.36,132+sin(i*2.0)*8),power_*0.77,0.025*sin(actor.clock+i))
	if stage == "windup" or (stage == "strike" and actor.phase == 2):
		var horns := Motion.marker(actor,"horns")
		paint(self,"ribbon",horns+Vector2(-actor.facing*8,15),Vector2(203,166),power_*0.38,actor.facing*(0.22+sin(actor.clock*4)*0.09))
	for link in sky_links:
		var alpha: float = 1.0-link.age/link.life
		var points := PackedVector2Array()
		for point: Vector2 in link.points:
			points.append(to_local(point))
		draw_polyline(points,Color(0.25,0.69,1.0,alpha*0.43),4.5,true)
		draw_polyline(points,Color(1.0,0.87,0.49,alpha*0.88) if link.gold else Color(0.83,0.97,1.0,alpha*0.9),1.2,true)
	draw_particles(self,false)

func draw_front() -> void:
	if stage.is_empty() or blocked():
		return
	draw_particles(foreground,true)
