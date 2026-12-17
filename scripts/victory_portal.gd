extends Node2D
## A ground-bound flame portal. The world owns it; main.gd handles the transition.
const FLAME = preload("res://scripts/victory_portal.gdshader")
var player
var enter_caption := "按 W 进入结算"
var age = 0.0
var entering = false
var beam: Sprite2D
var prompt: Label
var w_label: Label
var material_fx: ShaderMaterial

func _ready() -> void:
	name = "VictoryPortal"
	z_index = 30
	var additive = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	var white = Image.create(2,2,false,Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	beam = Sprite2D.new()
	beam.texture = ImageTexture.create_from_image(white)
	beam.centered = false
	beam.position = Vector2(-104,-186)
	beam.scale = Vector2(104,93)
	material_fx = ShaderMaterial.new()
	material_fx.shader = FLAME
	beam.material = material_fx
	add_child(beam)
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Arial","sans-serif"])
	font.font_weight = 800
	w_label = Label.new()
	w_label.text = "W"
	w_label.position = Vector2(-32,-214)
	w_label.size = Vector2(64,48)
	w_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_label.add_theme_font_override("font",font)
	w_label.add_theme_font_size_override("font_size",36)
	w_label.add_theme_color_override("font_color",Color("f45b32"))
	w_label.add_theme_color_override("font_outline_color",Color("fff8c5"))
	w_label.add_theme_constant_override("outline_size",4)
	w_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(w_label)
	prompt = Label.new()
	prompt.position = Vector2(-140,24)
	prompt.size = Vector2(280,30)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_override("font",font)
	prompt.add_theme_font_size_override("font_size",16)
	prompt.add_theme_color_override("font_color",Color("fff4bf"))
	prompt.add_theme_color_override("font_outline_color",Color("38200c"))
	prompt.add_theme_constant_override("outline_size",3)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt)

func can_enter() -> bool:
	return not entering and age >= 0.55 and is_instance_valid(player) and not player.dead and absf(player.global_position.x-global_position.x) <= 96 and absf(player.global_position.y-global_position.y) <= 128

func activate() -> bool:
	if not can_enter():
		return false
	entering = true
	GameAudio.play_sfx(&"avatar_summon",1.2)
	return true

func _process(delta: float) -> void:
	age += delta
	material_fx.set_shader_parameter("age",age)
	material_fx.set_shader_parameter("reveal",smoothstep(0,0.58,age))
	material_fx.set_shader_parameter("flare",1.4 if entering else 0.0)
	w_label.position.y = -214+sin(age*3.5)*4
	w_label.modulate.a = smoothstep(0.20,0.60,age)
	prompt.text = enter_caption if can_enter() else "靠近传送阵"
	prompt.visible = not entering
	queue_redraw()

func ellipse(radius: Vector2, rotation_: float, color: Color, width: float) -> void:
	var points = PackedVector2Array()
	for i in 97:
		var angle = float(i)*TAU/96.0+rotation_
		points.append(Vector2(cos(angle)*radius.x,sin(angle)*radius.y))
	draw_polyline(points,color,width,true)

func _draw() -> void:
	var birth = smoothstep(0,0.55,age)
	var pulse = 0.88+sin(age*3.2)*0.12
	for i in range(6,0,-1):
		ellipse(Vector2(64+i*2.5,16+i)*birth,age*0.18,Color(1,0.64,0.08,0.04*pulse*birth),float(i)*3)
	ellipse(Vector2(76,20)*birth,age*0.5,Color(1,0.86,0.24,0.9*birth),2)
	ellipse(Vector2(59,13)*birth,-age*0.8,Color(1,0.98,0.76,0.95*birth),2)
	# Rays flare out from the white-hot floor core, like the reference's fan of light.
	for i in 17:
		var phase = 0.5+0.5*sin(age*(2.3+float(i%4)*0.31)+float(i)*1.71)
		var length_ = (58+float(i%6)*14)*lerpf(0.72,1.0,phase)
		var tip = Vector2(float(i-8)*length_*0.065,-length_)*birth
		var intensity = (0.15+pow(phase,3)*0.48)*birth
		draw_line(Vector2(0,-2),tip,Color(1,0.76,0.12,intensity*0.14),7,true)
		draw_line(Vector2(0,-2),tip,Color(1,0.94,0.47,intensity),1.2,true)
	for i in 14:
		var angle = float(i)*TAU/14.0+age*0.42
		var p = Vector2(cos(angle)*68,sin(angle)*17)*birth
		var tangent = Vector2(-sin(angle)*5,cos(angle)*2)
		draw_line(p-tangent,p+tangent,Color(1,0.91,0.40,0.8*birth),2,true)
		if i%2 == 0:
			draw_line(p,p+Vector2(cos(angle)*8,sin(angle)*3),Color(1,0.73,0.12,0.75*birth),1.5,true)
	for i in 46:
		var seed = float(i)*1.793
		var life = fposmod(age*(0.40+float(i%5)*0.035)+seed,1.0)
		var height_ = life*(82+i%9*12)
		var point = Vector2(sin(seed*7.2)*46+sin(age*1.5+seed)*12,-height_)
		var alpha = sin(life*PI)*birth*(0.5+0.5*pulse)
		var r = (1.0+float(i%3)*0.6)*alpha
		if r < 0.15:
			continue
		draw_circle(point,r*2.8,Color(1,0.72,0.08,alpha*0.09))
		draw_colored_polygon(PackedVector2Array([point+Vector2(0,-r*2),point+Vector2(r,0),point+Vector2(0,r*2),point+Vector2(-r,0)]),Color(1,0.96,0.61,alpha))
