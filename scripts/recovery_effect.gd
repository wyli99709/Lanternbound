extends Node2D

const Front = preload("res://scripts/front_art.gd")
const LIGHT := preload("res://scripts/recovery_light.gdshader")
const GOLD := Color("ffcf55")
const CORE := Color("fffdd9")

var revive := false
var amount := 0
var age := 0.0
var tint: Color
var ring: Sprite2D
var lotus: Sprite2D
var foreground: Node2D
var number: Label

func _ready() -> void:
	# Keep large, bright shapes behind the character, even in the running pose.
	z_index = 1
	tint = Color("ff9240") if revive else Color("36ffba")
	var ground := Node2D.new()
	ground.scale.y = 0.23
	ground.position.y = -8
	add_child(ground)
	ring = luminous(ground, "sigil")
	lotus = luminous(self, "lotus")
	lotus.material.set_shader_parameter("petals", true)
	foreground = Node2D.new()
	foreground.z_index = 11
	foreground.draw.connect(draw_sparks)
	add_child(foreground)
	number = Front.label(foreground, ("回生  +" if revive else "+") + str(amount),
		Rect2(-120,-217,240,66), 46, Color("fff1b3") if revive else Color("9dffcf"), true, true)
	number.pivot_offset = number.size/2
	number.add_theme_color_override("font_outline_color", Color("4e1a12") if revive else Color("073d34"))
	number.add_theme_constant_override("outline_size", 9)
	_process(0.0)

func luminous(parent: Node, art: String) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = DB.texture("art/relight/"+art+".png")
	piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var glow := ShaderMaterial.new()
	glow.shader = LIGHT
	glow.set_shader_parameter("gilded", revive)
	piece.material = glow
	parent.add_child(piece)
	return piece

func _process(delta: float) -> void:
	age += delta * (0.86 if revive else 1.0)
	if age >= 1.7:
		queue_free()
		return
	var rise := 1.0-exp(-7.0*age)
	ring.scale = Vector2.ONE * (65+260*rise)/ring.texture.get_width()
	ring.rotation = rise*1.3 + age*0.68
	ring.modulate.a = smoothstep(0,0.09,age)*(1.0-smoothstep(0.95,1.6,age))
	lotus.material.set_shader_parameter("bloom", smoothstep(0.03,0.57,age))
	lotus.scale = Vector2.ONE * (215+124*rise)/lotus.texture.get_width()
	lotus.position.y = -0.29*lotus.texture.get_height()*lotus.scale.y-9*age
	lotus.modulate.a = 1.0-smoothstep(0.71,1.38,age)
	var screen := get_global_transform_with_canvas().origin
	var margin := 110.0 if revive else 55.0
	number.position.x = -120.0+clampf(screen.x,margin,get_viewport_rect().size.x-margin)-screen.x
	number.position.y = maxf(-205-48*rise-12*age, -screen.y+4.0)
	number.scale = Vector2.ONE * (0.97+0.26*sin(PI*smoothstep(0,0.44,age)))
	number.modulate.a = smoothstep(0.02,0.13,age)*(1.0-smoothstep(1.06,1.58,age))
	queue_redraw()
	foreground.queue_redraw()

func _draw() -> void:
	# A burst of light through the petals and a ripple beneath the seal.
	var flash := sin(PI*smoothstep(0,0.93,age))
	if flash > 0.001:
		for i in 17:
			var root := Vector2(sin(i*2.4)*104,-14)
			var tip := root*1.27 + Vector2(0,-(122+sin(i*3.7)*68)*flash)
			var half_width := Vector2(7+i%5,0)
			draw_polygon(PackedVector2Array([root-half_width,root+half_width,tip]),
				PackedColorArray([Color(tint,flash*0.37),Color(CORE,flash*0.45),Color(tint,0.0)]))
		draw_set_transform(Vector2(0,-7),0,Vector2(1,0.22))
		draw_arc(Vector2.ZERO,55+135*smoothstep(0,0.87,age),0,TAU,80,Color(tint,flash*0.87),5,true)
		draw_set_transform(Vector2.ZERO)
	for strand in 2:
		ribbon(self, strand, false)

func draw_sparks() -> void:
	for strand in 2:
		ribbon(foreground, strand, true)
	for i in 42:
		var t := (age-0.013*i)/(0.78+0.07*(i%6))
		if t <= 0 or t >= 1:
			continue
		var angle := i*2.4+t*(1.5 if i%2 else -1.5)
		var point := Vector2(sin(angle)*(76+i%7*10), -12-t*(131+i%8*14))
		if point.y < -73:
			point.x += signf(point.x)*38.0*smoothstep(73,108,-point.y)
		var brightness := sin(t*PI)
		var radius := (3+i%5)*brightness
		var hue := GOLD if i%3 == 0 else tint
		foreground.draw_circle(point, radius*1.7, Color(hue,0.18*brightness),true,-1,true)
		foreground.draw_set_transform(point, angle+t*4 if i%3 else 0.0)
		if i%3 == 0:
			for axis in [Vector2.RIGHT,Vector2.UP]:
				foreground.draw_line(-axis*radius*1.4,axis*radius*1.4,hue,4,true)
				foreground.draw_line(-axis*radius,axis*radius,CORE,2,true)
		else:
			var petal := PackedVector2Array([Vector2(0,-1.5),Vector2(0.53,0.08),Vector2(0,1.5),Vector2(-0.53,0.08)])
			foreground.draw_polygon(Transform2D(0,Vector2.ONE*radius,0,Vector2.ZERO)*petal,
				PackedColorArray([CORE,hue,Color(hue,0.1),CORE]))
		foreground.draw_set_transform(Vector2.ZERO)

# Split each spiral at the character's silhouette so the streaks weave around it.
func ribbon(layer: Node2D, strand: int, front: bool) -> void:
	var head := (age-0.04)/1.10
	var hue := tint if strand == 0 else GOLD
	var previous := Vector2.ZERO
	for i in 46:
		var tail := i/45.0
		var t := head-0.38*tail
		var phi := 9.2*t+strand*PI
		var radius := 83+30*sin(PI*t)-32*t
		var point := Vector2(cos(phi)*radius,-14-177*t+sin(phi)*15)
		if i>0 and t>0 and t<1.0 and (sin(phi)>0) == front:
			var strength := (1.0-tail)*smoothstep(0,0.12,t)*(1.0-smoothstep(0.77,1,t))
			if front:
				strength *= smoothstep(26,60,point.distance_to(Vector2(0,-102)))
			if strength > 0.01:
				layer.draw_line(previous,point,Color(hue,0.18*strength),17*strength,true)
				layer.draw_line(previous,point,Color(hue,0.95*strength),7*strength,true)
				layer.draw_line(previous,point,Color(CORE,strength),3*strength,true)
		previous = point
