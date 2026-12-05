extends Node2D
## Rear-up energy, contact-only ground damage decals, and temporary eruption debris.
const Art = preload("res://scripts/cloud_stag_stomp_art.gd")
const Motion = preload("res://scripts/cloud_stag_stomp_motion.gd")
const GOLD = preload("res://scripts/cloud_stag_gold.gdshader")
const CRACK = preload("res://scripts/cloud_stag_crack.gdshader")
var actor
var settings: Dictionary
var particles: Array[Dictionary] = []
var scars: Array[Dictionary] = []
var foreground: Node2D
var gold_sprite: Sprite2D
var gold_material: ShaderMaterial
var stage := ""
var spark_time := 0.0
var serial := 0
var impact_count := 0
var eruption_count := 0
var hit_count := 0

func _ready() -> void:
	z_index = -1
	settings = Art.settings().vfx
	foreground = Node2D.new()
	foreground.z_index = 3
	foreground.draw.connect(draw_front)
	add_child(foreground)
	gold_sprite = Sprite2D.new()
	gold_sprite.centered = false
	gold_material = ShaderMaterial.new()
	gold_material.shader = GOLD
	gold_sprite.material = gold_material
	gold_sprite.hide()
	foreground.add_child(gold_sprite)

func blocked() -> bool:
	return not is_instance_valid(actor) or actor.dead or not is_instance_valid(actor.arena.player) or actor.arena.player.dead or actor.arena.cutscene_active

func _physics_process(_delta: float) -> void:
	if blocked():
		clear_effects()

func clear_effects() -> void:
	stage = ""
	particles.clear()
	for scar in scars:
		if is_instance_valid(scar.sprite):
			scar.sprite.queue_free()
	scars.clear()
	if is_instance_valid(gold_sprite):
		gold_sprite.hide()
	queue_redraw()
	if is_instance_valid(foreground):
		foreground.queue_redraw()

func sync(delta: float) -> void:
	if blocked():
		clear_effects()
		return
	advance(delta)
	var next: String = actor.state if Motion.active(actor) else ""
	if next != stage:
		stage = next
		if stage == "strike":
			impact_count += 1
			var point := (Motion.marker(actor,"hoof_a") + Motion.marker(actor,"hoof_b")) * 0.5
			point.y = actor.global_position.y
			emit_crack(point+Vector2(0,12),Vector2(370,48),float(settings.crack_lifetime))
			emit_particle("cloud",point + Vector2(0,-20),Vector2.ZERO,Vector2(390,130),0.55)
			emit_particle("flare",point + Vector2(0,-17),Vector2.ZERO,Vector2(180,148),0.25)
			for i in 14:
				emit_particle("shard",point,Vector2((i-6.5)*24.0,-115.0-i%4*26),Vector2.ONE*(18+i%4*3),0.40+i%3*0.065)
			actor.arena.shake = maxf(actor.arena.shake,float(settings.impact_shake) + (1.0 if actor.phase == 2 else 0.0))
	if stage == "windup":
		spark_time += delta
		if spark_time >= 0.045:
			spark_time = fposmod(spark_time,0.045)
			var key := "hoof_a" if serial % 2 == 0 else "hoof_b"
			var point := Motion.marker(actor,key)
			emit_particle("spark",point,Vector2(sin(serial*2.3)*21.0,-23.0-serial%4*8.0),Vector2.ONE*1.6,0.26)
	update_gold()
	queue_redraw()
	foreground.queue_redraw()

func update_gold() -> void:
	if stage.is_empty():
		gold_sprite.hide()
		return
	var strength := 0.0
	if stage == "windup":
		var p: float = actor.state_time / float(actor.stomp_profile.get("windup",1.1))
		strength = smoothstep(0.08,0.86,p) * 0.88
	elif stage == "strike":
		strength = (1.0 - smoothstep(0.0,0.32,actor.state_time)) * 0.95
	if actor.phase == 2:
		strength *= 1.24
	gold_sprite.texture = actor.sprite.texture
	gold_sprite.offset = actor.sprite.offset
	gold_sprite.transform = actor.sprite.transform
	gold_material.set_shader_parameter("strength",strength)
	gold_material.set_shader_parameter("flow",actor.clock)
	gold_sprite.visible = strength > 0.01

func emit_crack(at: Vector2,size_: Vector2,life: float) -> void:
	var texture := Art.ground("crack")
	var node := Sprite2D.new()
	node.z_index = 2
	node.texture = texture
	node.position = to_local(at)
	node.scale = size_ / texture.get_size() * Vector2(0.12,0.85)
	var material_ := ShaderMaterial.new()
	material_.shader = CRACK
	var bounds: Rect2 = texture.region
	var atlas_size := texture.atlas.get_size()
	material_.set_shader_parameter("atlas_rect",Vector4(bounds.position.x/atlas_size.x,bounds.position.y/atlas_size.y,bounds.size.x/atlas_size.x,bounds.size.y/atlas_size.y))
	node.material = material_
	add_child(node)
	scars.append({"sprite":node,"position":at,"size":size_,"age":0.0,"life":life})
	clip_crack(scars[-1])
	if scars.size() > 9:
		scars[0].sprite.queue_free()
		scars.pop_front()

func spike_erupted(spike) -> void:
	if blocked() or not Motion.active(actor) or actor.state != "strike":
		return
	eruption_count += 1
	var at: Vector2 = spike.global_position
	emit_crack(at+Vector2(0,7),Vector2(spike.width*1.45,26),float(settings.scar_lifetime))
	emit_particle("cloud",at+Vector2(0,-13),Vector2(0,-8),Vector2(spike.width*2.1,55+spike.height*0.15),0.44)
	emit_particle("flare",at+Vector2(0,-14),Vector2(0,-18),Vector2(95,75),0.21)
	var count := 8 if actor.phase == 2 else 6
	for i in count:
		emit_particle("shard",at+Vector2((i-count/2.0)*8,-6),Vector2((i-count/2.0)*22,-90.0-spike.height*0.24-i%3*23),Vector2.ONE*(15+i%4*3),0.36+i%3*0.07)
	queue_redraw()
	foreground.queue_redraw()

func confirmed_hit(at: Vector2) -> void:
	if blocked():
		return
	hit_count += 1
	emit_particle("flare",at,Vector2.ZERO,Vector2(110,125),0.23)
	for i in 6:
		emit_particle("spark",at,Vector2(cos(i*TAU/6)*110,sin(i*TAU/6)*100),Vector2.ONE*1.8,0.24)
	foreground.queue_redraw()

func emit_particle(kind: String,at: Vector2,velocity: Vector2,size_: Vector2,life: float) -> void:
	serial += 1
	particles.append({"kind":kind,"position":at,"velocity":velocity,"size":size_,"life":life,"age":0.0,"rotation":serial*1.9,"index":serial%6})
	if particles.size() > int(settings.particle_budget):
		particles.pop_front()

func advance(delta: float) -> void:
	for i in range(particles.size()-1,-1,-1):
		var item: Dictionary = particles[i]
		item.age += delta
		item.position += item.velocity * delta
		if item.kind == "shard":
			item.velocity.y += 390.0 * delta
			item.rotation += delta * (3.0 + item.index)
		if item.age >= item.life:
			particles.remove_at(i)
	for i in range(scars.size()-1,-1,-1):
		var scar: Dictionary = scars[i]
		scar.age += delta
		if scar.age >= scar.life:
			scar.sprite.queue_free()
			scars.remove_at(i)
			continue
		var p: float = scar.age / scar.life
		var material_: ShaderMaterial = scar.sprite.material
		material_.set_shader_parameter("seal",smoothstep(0.47,1.0,p))
		material_.set_shader_parameter("light",(1.0-p)*(0.75+0.25*sin(actor.clock*15.0)))
		scar.sprite.position = to_local(scar.position)
		var reveal := smoothstep(0.0,0.075,scar.age)
		scar.sprite.scale = scar.size / Art.ground("crack").get_size() * Vector2(0.12 + 0.88 * reveal,0.85+reveal*0.15)
		clip_crack(scar)

func clip_crack(scar: Dictionary) -> void:
	var current_width: float = absf(scar.sprite.scale.x) * Art.ground("crack").get_width()
	var left: float = scar.position.x-current_width*0.5
	var limits := Vector2(clampf((actor.arena.boss_left-left)/current_width,0,1),clampf((actor.arena.boss_right-left)/current_width,0,1))
	var material_: ShaderMaterial = scar.sprite.material
	material_.set_shader_parameter("clip_x",limits)

func stamp(canvas: Node2D,texture: Texture2D,at: Vector2,size_: Vector2,alpha: float,rotation_: float = 0.0) -> void:
	canvas.draw_set_transform(at,rotation_,Vector2.ONE)
	canvas.draw_texture_rect(texture,Rect2(-size_*0.5,size_),false,Color(1,1,1,alpha))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw() -> void:
	for item in particles:
		if item.kind != "cloud":
			continue
		var p: float = item.age / item.life
		stamp(self,Art.ground("eruption"),to_local(item.position),item.size*(0.70+p*0.65),pow(1.0-p,1.3)*0.92)

func energy_line(from: Vector2,to: Vector2,seed_: float,strength: float) -> void:
	var points := PackedVector2Array()
	var normal := (to-from).orthogonal().normalized()
	for i in 9:
		var p := i/8.0
		points.append(from.lerp(to,p) + normal*sin(p*PI)*sin(i*2.8+floorf(actor.clock*23)*1.8+seed_)*4.4)
	foreground.draw_polyline(points,Color(1.0,0.62,0.20,strength*0.15),5.5,true)
	foreground.draw_polyline(points,Color(1.0,0.87,0.52,strength*0.82),1.2,true)

func draw_front() -> void:
	for item in particles:
		var p: float = item.age / item.life
		var at: Vector2 = to_local(item.position)
		if item.kind == "flare":
			stamp(foreground,Art.ground("flare"),at,item.size*(0.65+p*0.70),pow(1.0-p,1.4))
		elif item.kind == "shard":
			stamp(foreground,Art.shard(item.index),at,item.size,pow(1.0-p,0.8),item.rotation)
		elif item.kind == "spark":
			foreground.draw_line(at-item.velocity.normalized()*6,at,Color(1.0,0.79,0.38,1.0-p),1.2,true)
			foreground.draw_circle(at,1.1,Color(1.0,0.97,0.78,1.0-p))
	if stage != "windup":
		return
	var p: float = clampf(actor.state_time/float(actor.stomp_profile.get("windup",1.1)),0,1)
	var strength := smoothstep(0.14,0.78,p)
	var lamp := to_local(Motion.marker(actor,"lamp"))
	var horns := to_local(Motion.marker(actor,"horns"))
	energy_line(lamp,horns,0.7,strength*0.75)
	for key in ["hoof_a","hoof_b"]:
		var point := to_local(Motion.marker(actor,key))
		if p > 0.28:
			energy_line(horns,point,2.5,strength*0.56)
			stamp(foreground,Art.ground("flare"),point,Vector2.ONE*(24.0+sin(actor.clock*19.0)*3.0),strength*0.68)
