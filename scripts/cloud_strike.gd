extends Node2D

const Art = preload("res://scripts/cloud_stag_thunder_art.gd")
const Hit = preload("res://scripts/hit.gd")
const BOLT = preload("res://scripts/cloud_stag_thunder_bolt.gdshader")
const STRIKE_TIME := 0.24

var arena
var owner_actor: Node2D
var kind := "thunder"
var width: float
var height: float
var delay: float
var damage: int
var age := 0.0
var hit: Hit
var controller
var released := false
var cancelled := false
var wave_index := 0
var cast_serial := 0
var bolt_count := 0
var bolts: Array[Sprite2D] = []
var materials: Array[ShaderMaterial] = []

func _ready() -> void:
	z_index = 2
	hit = Hit.new(Vector2(width, height), 8)
	controller = owner_actor.get("thunder_vfx")
	if is_instance_valid(controller):
		controller.register_strike(self)
	bolt_count = maxi(1,ceili(width/float(Art.settings().vfx.bolt_spacing)))
	var span := width/bolt_count
	for i in bolt_count:
		var index := (i+wave_index*2+absi(floori(position.x/112.0)))%3
		var bolt := Sprite2D.new()
		bolt.centered = false
		bolt.texture = Art.bolt(index)
		bolt.position = Vector2(-width*0.5+i*span,-height)
		bolt.scale = Vector2(span/512.0,height/990.0)
		bolt.flip_h = i%2 == 1
		var material_ := ShaderMaterial.new()
		material_.shader = BOLT
		material_.set_shader_parameter("atlas_rect",Vector4(index/3.0,20.0/1024.0,1.0/3.0,990.0/1024.0))
		material_.set_shader_parameter("seed",i+position.x*0.01)
		material_.set_shader_parameter("duration",STRIKE_TIME)
		bolt.material = material_
		bolt.hide()
		add_child(bolt)
		bolts.append(bolt)
		materials.append(material_)

func cancel() -> void:
	if cancelled:
		return
	cancelled = true
	hide()
	queue_free()

func _physics_process(delta: float) -> void:
	age += delta
	if arena.player.dead or arena.cutscene_active or not is_instance_valid(owner_actor) or owner_actor.dead:
		cancel()
		return
	if is_instance_valid(controller) and controller.cast_serial != cast_serial:
		cancel()
		return
	if age >= delay + STRIKE_TIME:
		cancel()
		return
	if age >= delay:
		if not released:
			released = true
			for bolt in bolts:
				bolt.show()
			if is_instance_valid(controller):
				controller.strike_started(self)
		for material_ in materials:
			material_.set_shader_parameter("age",age-delay)
		for target in hit.targets(self, global_position + Vector2(0, -height * 0.5)):
			if target.take_damage(damage, 1 if target.position.x >= position.x else -1):
				if is_instance_valid(controller):
					controller.confirmed_hit(target.global_position+Vector2(0,-64))
				GameAudio.play_sfx(&"boss_hit")
	queue_redraw()

func clipped_effect(key: String,at: Vector2,size_: Vector2,alpha: float) -> void:
	var texture := Art.effect(key)
	var bounds := Rect2(at-size_*0.5,size_)
	var left := maxf(-width*0.5,bounds.position.x)
	var right := minf(width*0.5,bounds.end.x)
	if right <= left:
		return
	var source := Rect2((left-bounds.position.x)/size_.x*texture.get_width(),0,(right-left)/size_.x*texture.get_width(),texture.get_height())
	draw_texture_rect_region(texture,Rect2(left,bounds.position.y,right-left,size_.y),source,Color(1,1,1,alpha))

func _draw() -> void:
	if not released or cancelled or age < delay or age >= delay+STRIKE_TIME:
		return
	var left := -width * 0.5
	var p := clampf((age-delay)/STRIKE_TIME,0,1)
	var fade := 1.0-smoothstep(0.42,1.0,p)
	var span := width / bolt_count
	# Live cross-filaments join the columns into a thunder curtain. Nothing is drawn in the delay.
	for row in 5:
		var points := PackedVector2Array()
		var segments := maxi(3,bolt_count*3)
		for i in segments+1:
			var t := i/float(segments)
			points.append(Vector2(lerpf(left+3,left+width-3,t),-height*(row+1)/6.0+sin(i*4.1+row*2.3+floorf(p*5))*13))
		draw_polyline(points,Color(0.28,0.70,1.0,fade*0.23),2.8,true)
		draw_polyline(points,Color(1.0,0.91,0.65,fade*0.41),0.9,true)
	for i in bolt_count:
		var x := left + (i + 0.5) * span
		clipped_effect("impact",Vector2(x,-3),Vector2(span*1.48,93)*(0.78+sqrt(p)*0.40),fade*0.95)
		clipped_effect("flash",Vector2(x,-height+4),Vector2(span*1.1,75),fade*0.8)
