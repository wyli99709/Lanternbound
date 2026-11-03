extends Node2D
const Art = preload("res://scripts/vfx_art.gd")
var hero
var slash: Sprite2D
var heavy: Sprite2D
var spin_front: Sprite2D
var spin_back: Sprite2D
var trail: Sprite2D
var charge: Sprite2D
var ghosts: Array = []
var ghost_timer = 0.0
var sparks: Array = []
var previous_state = "idle"
var previous_combo = -1
var last_time = 0.0
var particle_rng = RandomNumberGenerator.new()

func _ready() -> void:
	particle_rng.randomize()
	name = "UniversalCombatVFX"
	slash = Art.sprite("slash",Vector2(145,158))
	heavy = Art.sprite("heavy",Vector2(190,200))
	spin_back = Art.sprite("spin",Vector2(402,190),-1)
	spin_front = Art.sprite("spin",Vector2(402,190),1)
	trail = Art.sprite("trail",Vector2(185,68))
	charge = Art.sprite("sigil",Vector2(48,48))
	for s in [slash,heavy,spin_back,spin_front,trail,charge]:
		add_child(s)
		s.visible = false
	spin_back.z_index = -2
	spin_front.z_index = 2
	slash.z_index = 2
	heavy.z_index = 2
	trail.z_index = -2

func reset() -> void:
	for g in ghosts:
		if is_instance_valid(g.node): g.node.queue_free()
	ghosts.clear()
	sparks.clear()
	for s in [slash,heavy,spin_back,spin_front,trail,charge]: s.visible = false
	previous_state = "idle"
	queue_redraw()

func _physics_process(delta: float) -> void:
	if hero.dead:
		reset()
		return
	update_view(delta)

func update_view(delta: float) -> void:
	for s in [slash,heavy,spin_back,spin_front,trail,charge]: s.visible = false
	var state: String = hero.state
	var t: float = hero.action_time
	if previous_state!=state or previous_combo!=hero.combo or t<last_time:
		ghost_timer = 0
	previous_state = state
	previous_combo = hero.combo
	last_time = t
	var face: int = hero.facing
	if state!="idle" and hero.action.has("active"):
		var start: float = hero.action.active[0]
		var end: float = hero.action.active[1]
		var p = clampf((t-start)/(end-start),0,1)
		var fade = clampf((t-start+0.035)/0.035,0,1)*clampf((end+0.095-t)/0.095,0,1)
		if t<start:
			charge.visible = true
			charge.position = Vector2(48*face,-78)
			charge.modulate.a = t/maxf(start,0.001)*0.65
			charge.rotation = -t*3
		if state=="tidal_spin":
			for s in [spin_back,spin_front]:
				s.visible = fade>0
				s.position = Vector2(0,-70)
				s.modulate.a = fade
				s.rotation = sin(p*PI*2)*0.045
				s.material.set_shader_parameter("phase",t)
				s.material.set_shader_parameter("dissolve",maxf(0,(t-end)/0.095)*0.9)
			if t>=start and t<=end: add_sparks(Vector2(cos(t*25)*170,sin(t*25)*65-70),face,delta)
		else:
			var s = heavy if state=="attack" and hero.combo==2 else slash
			s.visible = fade>0
			s.position = Vector2((70 if s==heavy else 55)*face,-77)
			s.flip_h = face<0
			s.flip_v = state=="attack" and hero.combo==1
			s.rotation = lerpf(-0.65,0.65,p)*face*(-1 if s.flip_v else 1)
			s.modulate.a = fade
			s.material.set_shader_parameter("phase",t)
			s.material.set_shader_parameter("dissolve",maxf(0,(t-end)/0.095)*0.95)
			if t>=start and t<=end: add_sparks(Vector2(95*face,-80),face,delta)
		if state=="dash" and t>=start and t<hero.action.move_duration:
			trail.visible = absf(hero.velocity.x)>80
			trail.position = Vector2(-65*face,-65)
			trail.flip_h = face<0
			trail.modulate.a = 0.8
			trail.material.set_shader_parameter("phase",t)
			ghost_timer-=delta
			if ghost_timer<=0 and absf(hero.velocity.x)>80:
				ghost_timer = 0.045
				add_ghost()
	for i in range(ghosts.size()-1,-1,-1):
		var g = ghosts[i]
		g.age+=delta
		if g.age>=0.18 or state!="dash":
			g.node.queue_free()
			ghosts.remove_at(i)
		else: g.node.modulate = Color(0.5,0.9,1,0.25*(1-g.age/0.18))
	for i in range(sparks.size()-1,-1,-1):
		var s = sparks[i]
		s.age+=delta
		s.pos+=s.vel*delta
		if s.age>s.life: sparks.remove_at(i)
	queue_redraw()

func add_ghost() -> void:
	if ghosts.size()>=4: return
	var g = Sprite2D.new()
	g.texture = hero.sprite.texture
	g.centered = false
	g.global_transform = hero.sprite.global_transform
	g.z_index = -1
	hero.arena.add_child(g)
	g.global_transform = hero.sprite.global_transform
	ghosts.append({"node":g,"age":0.0})

func add_sparks(pos: Vector2, face: int, delta: float) -> void:
	if delta<=0 or sparks.size()>40: return
	for i in 2:
		sparks.append({"pos":pos,"vel":Vector2(particle_rng.randf_range(-65,80)*face,particle_rng.randf_range(-65,65)),"age":0.0,"life":particle_rng.randf_range(0.12,0.24)})

func _draw() -> void:
	for s in sparks:
		var color = Color(1,0.8,0.3,1.0-s.age/s.life)
		draw_line(s.pos,s.pos-s.vel.normalized()*7,color,1.8,true)
