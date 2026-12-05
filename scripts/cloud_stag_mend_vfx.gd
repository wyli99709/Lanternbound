extends Node2D
## Healing rain is released by the successful HP-restoration event, never by a timer guess.
const Art = preload("res://scripts/cloud_stag_mend_art.gd")
const Motion = preload("res://scripts/cloud_stag_mend_motion.gd")
const LIGHT = preload("res://scripts/cloud_stag_mend.gdshader")
var actor
var settings: Dictionary
var stage := ""
var release_age := -1.0
var particles: Array[Dictionary] = []
var foreground: Node2D
var light_sprite: Sprite2D
var light_material: ShaderMaterial
var rain_clock := 0.0
var gather_clock := 0.0
var serial := 0
var healing_events := 0
var last_amount := 0
var drops_emitted := 0
var splashes_emitted := 0

func _ready() -> void:
	z_index = -1
	settings = Art.settings().vfx
	foreground = Node2D.new()
	foreground.z_index = 3
	foreground.draw.connect(draw_front)
	add_child(foreground)
	light_sprite = Sprite2D.new()
	light_sprite.centered = false
	light_material = ShaderMaterial.new()
	light_material.shader = LIGHT
	light_sprite.material = light_material
	light_sprite.hide()
	foreground.add_child(light_sprite)

func blocked() -> bool:
	return not is_instance_valid(actor) or actor.dead or not is_instance_valid(actor.arena.player) or actor.arena.player.dead or actor.arena.cutscene_active

func _physics_process(_delta: float) -> void:
	if blocked():
		clear_effects()

func clear_effects() -> void:
	stage = ""
	release_age = -1.0
	rain_clock = 0.0
	gather_clock = 0.0
	particles.clear()
	if is_instance_valid(light_sprite):
		light_sprite.hide()
	queue_redraw()
	if is_instance_valid(foreground):
		foreground.queue_redraw()

func crown() -> Vector2:
	return actor.global_position+Vector2(settings.crown_offset[0],settings.crown_offset[1])

func healed(amount: int) -> void:
	if amount <= 0 or blocked():
		return
	healing_events += 1
	last_amount = amount
	release_age = 0.0
	rain_clock = 0.0
	# The first curtain of rain is already falling through the antlers on the exact HP event.
	for i in 22:
		var point := crown()+Vector2((float(i)/21.0-0.5)*float(settings.rain_width),38+fposmod(i*83.7,238.0))
		emit_drop(point)
	var heart: Vector2 = actor.global_position+Vector2(0,-140)
	for i in 12:
		var angle := float(i)/12.0*TAU
		emit("leaf",heart+Vector2(cos(angle)*105,sin(angle)*77),Vector2(cos(angle)*25,-43-absf(sin(angle))*20),Vector2(18,29),0.54+i%3*0.055,i%2==0)
	for i in 7:
		var at: Vector2 = actor.global_position+Vector2((i-3.0)*33,-120-i%3*38)
		emit("star",at,Vector2(0,-18),Vector2.ONE*(24+i%3*7),0.42+i%3*0.09,true)
	emit("splash",actor.global_position+Vector2(0,-1),Vector2.ZERO,Vector2(275,55),0.63,true)
	redraw()

func sync(delta: float) -> void:
	if blocked():
		clear_effects()
		return
	var next: String = actor.state if Motion.active(actor) else ""
	if next.is_empty():
		if not stage.is_empty() or not particles.is_empty():
			clear_effects()
		return
	if next != stage:
		stage = next
		if stage == "windup":
			release_age = -1.0
			rain_clock = 0.0
			gather_clock = 0.0
			particles.clear()
	advance(delta)
	if stage == "windup":
		gather_clock += delta
		while gather_clock >= 0.036:
			gather_clock -= 0.036
			var angle := serial*2.39996
			var point := Motion.marker(actor,"horns")+Vector2(cos(angle)*105,sin(angle)*44-8)
			emit("gather",point,Vector2(0,-42-serial%3*11),Vector2.ONE*(7+serial%3*3),0.34,false)
	elif release_age >= 0.0:
		release_age += delta
		if release_age < float(settings.rain_stop):
			rain_clock += delta
			while rain_clock >= float(settings.rain_interval):
				rain_clock -= float(settings.rain_interval)
				var spread := sin(serial*2.39996)*float(settings.rain_width)*0.5
				emit_drop(crown()+Vector2(spread,32+serial%3*5))
	update_light()
	redraw()

func fade() -> float:
	return 1.0 if release_age < 0 else 1.0-smoothstep(float(settings.fade_start),float(settings.fade_end),release_age)

func emit_drop(at: Vector2) -> void:
	drops_emitted += 1
	var speed: float = float(settings.rain_speed)+serial%5*22
	emit("drop",at,Vector2(sin(serial*2.3)*9,speed),Vector2(6+serial%4,24+serial%4*5),0.90,serial%3!=0)

func emit(kind: String,at: Vector2,velocity: Vector2,size_: Vector2,life: float,front: bool) -> void:
	serial += 1
	particles.append({"kind":kind,"position":at,"velocity":velocity,"size":size_,"age":0.0,"life":life,"rotation":serial*1.37,"index":serial,"front":front})
	if particles.size() > int(settings.particle_budget):
		particles.pop_front()

func advance(delta: float) -> void:
	for i in range(particles.size()-1,-1,-1):
		var item: Dictionary = particles[i]
		item.age += delta
		item.position += item.velocity*delta
		if item.kind == "drop" and item.position.y >= actor.global_position.y-2:
			var at: Vector2 = item.position
			at.y = actor.global_position.y-2
			splashes_emitted += 1
			# Sparse tiny impacts keep the ground effect liquid, without forming an arena marker.
			if item.index%3 == 0:
				emit("splash",at,Vector2.ZERO,Vector2(34+item.index%4*6,12),0.22,true)
			particles.remove_at(i)
			continue
		if item.kind == "leaf":
			item.rotation += delta*1.2
			item.position.x += sin(item.age*8+item.index)*delta*13
		if item.age >= item.life:
			particles.remove_at(i)

func update_light() -> void:
	var strength := 0.0
	if stage == "windup":
		strength = smoothstep(0.08,0.86,actor.state_time/float(actor.skills.mend.windup))*0.70
	elif release_age >= 0:
		strength = (0.82+0.18*cos(release_age*12))*fade()
	light_sprite.texture = actor.sprite.texture
	light_sprite.offset = actor.sprite.offset
	light_sprite.transform = actor.sprite.transform
	light_material.set_shader_parameter("strength",strength)
	light_material.set_shader_parameter("flow",actor.clock)
	light_material.set_shader_parameter("release",1.0 if release_age >= 0 else 0.0)
	light_sprite.visible = strength > 0.01

func redraw() -> void:
	queue_redraw()
	if is_instance_valid(foreground):
		foreground.queue_redraw()

func paint(canvas: CanvasItem,key: String,point: Vector2,size_: Vector2,alpha: float,rotation_: float = 0.0,color: Color = Color.WHITE) -> void:
	color.a *= clampf(alpha,0,1)
	canvas.draw_set_transform(to_local(point),rotation_)
	canvas.draw_texture_rect(Art.effect(key),Rect2(-size_*0.5,size_),false,color)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_particles(canvas: CanvasItem,front: bool) -> void:
	var visibility_ := fade()
	for item in particles:
		if item.front != front:
			continue
		var p: float = clampf(item.age/item.life,0,1)
		var alpha := (1.0-smoothstep(0.62,1.0,p))*visibility_
		var size_: Vector2 = item.size
		var rotation_ := 0.0
		var key: String = item.kind
		if key == "gather":
			key = "star"
			alpha *= sin(p*PI)*0.75
		elif key == "drop":
			# Each painted droplet also has one thin, downward rain trail.
			var at := to_local(item.position)
			canvas.draw_line(at-Vector2(0,size_.y*0.35),at-Vector2(0,size_.y*1.25),Color(0.42,1.0,0.79,alpha*0.6),1.0,true)
			alpha *= 0.85
		elif key == "leaf":
			rotation_ = item.rotation
			alpha *= sin(p*PI)*0.85
		elif key == "splash":
			size_ *= Vector2(0.5+p*0.8,0.4+sin(p*PI)*0.6)
			alpha *= sin(p*PI)*0.9
		else:
			rotation_ = item.rotation*0.08
			alpha *= sin(p*PI)
		paint(canvas,key,item.position,size_,alpha,rotation_)

func _draw() -> void:
	if stage.is_empty() or blocked():
		return
	var p: float = clampf(actor.state_time/float(actor.skills.mend.windup),0,1) if stage == "windup" else 1.0
	var power := smoothstep(0.12,0.92,p)*fade()
	var root_: Vector2 = actor.global_position
	var aura: Vector2 = root_+Vector2(-actor.facing*5,-148)
	paint(self,"aura",aura,Vector2(354,316)*(0.97+sin(actor.clock*6)*0.018),power*(0.23 if release_age < 0 else 0.52),sin(actor.clock*1.4)*0.035)
	# The crown remains above the highest antler, with a clear falling path down to the hooves.
	var size_ := Vector2(settings.cloud_size[0],settings.cloud_size[1])
	var growth := lerpf(0.54,1.0,smoothstep(0.18,0.90,p))
	paint(self,"cloud",crown()+Vector2(-18,4),size_*Vector2(1.11,0.92)*growth,power*0.34,-0.035,Color(0.55,0.95,0.84))
	paint(self,"cloud",crown(),size_*growth*(1.0+sin(actor.clock*5.0)*0.012),power*0.94)
	if stage == "windup":
		var horns := Motion.marker(actor,"horns")
		var lamp := Motion.marker(actor,"lamp")
		paint(self,"star",horns,Vector2.ONE*lerpf(14,43,p),power*0.78)
		paint(self,"star",lamp,Vector2.ONE*lerpf(9,23,p),power*0.70)
		# Three moving strings of small dew lights rise from the antlers into their cloud.
		for lane in 3:
			for i in 5:
				var t := fposmod(actor.clock*1.6+i*0.2+lane*0.12,1.0)
				var point := horns.lerp(crown()+Vector2((lane-1)*64,32),t)
				point.x += sin(t*PI)*sin(lane*2.4+actor.clock)*22
				paint(self,"star",point,Vector2.ONE*(4+sin(t*PI)*4),sin(t*PI)*power*0.8)
	draw_particles(self,false)

func draw_front() -> void:
	if stage.is_empty() or blocked():
		return
	draw_particles(foreground,true)
	if release_age >= 0:
		var shine := (1.0-smoothstep(0,0.36,release_age))*fade()
		paint(foreground,"star",Motion.marker(actor,"heart"),Vector2.ONE*(54+release_age*63),shine*0.85)
