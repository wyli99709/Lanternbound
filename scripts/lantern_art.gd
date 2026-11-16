extends Node2D
var index := 0
var lit := true
var side := 220.0
var ambient := true
var world_fixture := false
var age := 0.0
var glow_strength := 1.0
var sprite: Sprite2D
const COLORS = [Color("e8c46a"),Color("93d9dc"),Color("f6c96b")]
const PATHS = ["lamp_01_bamboo","lamp_02_mist","lamp_03_cloud"]

func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = DB.texture("assets/sea/lamp_02_sea.png" if index==1 else "art/ending_v2/"+PATHS[index]+".png")
	sprite.scale = Vector2.ONE*side/float(sprite.texture.get_width())
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://scripts/lantern_art.gdshader")
	sprite.material = mat
	add_child(sprite)
	mat.set_shader_parameter("unlit_alpha", 0.95 if world_fixture else 0.42)
	set_lit(lit)

func _process(delta: float) -> void:
	age += delta
	if ambient:
		sprite.rotation = sin(age*0.8+index)*0.018
		sprite.position.y = sin(age*1.25+index)*3.0
	queue_redraw()

func set_lit(value: bool) -> void:
	lit = value
	if is_instance_valid(sprite):
		sprite.material.set_shader_parameter("light_amount", 1.0 if lit else (0.33 if world_fixture else 0.0))

func _draw() -> void:
	if lit:
		var c: Color = COLORS[index]
		var breath = 0.94+0.06*sin(age*1.8)
		for i in range(12,0,-1):
			draw_circle(Vector2(0,5),side*0.035*float(i),Color(c.r,c.g,c.b,0.013*breath*glow_strength))
