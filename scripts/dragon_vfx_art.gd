extends RefCounted
const WATER = preload("res://scripts/dragon_water_material.gdshader")
const LIGHT = preload("res://scripts/dragon_light.gdshader")
const ROOT = "res://assets/sea/dragon/vfx_v2/"
static var white: GradientTexture2D
static var sheets: Dictionary = {}

static func ensure_white() -> void:
	if white == null:
		white = GradientTexture2D.new()
		white.width = 2
		white.height = 2
		var gradient = Gradient.new()
		gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE])
		white.gradient = gradient

static func warm_up() -> void:
	ensure_white()
	for kind in ["pearl", "jet", "wave", "column", "pool", "splash", "burst"]:
		if not sheets.has(kind):
			sheets[kind] = load(ROOT + kind + ".png")

static func quad(parent: Node, pos: Vector2, size: Vector2) -> Sprite2D:
	ensure_white()
	var sprite = Sprite2D.new()
	sprite.texture = white
	sprite.position = pos
	sprite.scale = size/2
	parent.add_child(sprite)
	return sprite

static func water(parent: Node, pos: Vector2, size: Vector2, kind: String) -> Sprite2D:
	if not sheets.has(kind): sheets[kind] = load(ROOT+kind+".png")
	var sprite = quad(parent,pos,size)
	var material_ = ShaderMaterial.new()
	material_.shader = WATER
	material_.set_shader_parameter("sprite_sheet",sheets[kind])
	if kind=="jet":
		material_.set_shader_parameter("crop",Vector4(16.0/443.5,85.0/443.5,410.0/443.5,270.0/443.5))
		material_.set_shader_parameter("fps",19.0)
		sprite.offset.y = (0.5-150.0/270.0)*2.0
	elif kind in ["column","wave","splash","pool"]:
		var anchor: float = {"column":0.90,"wave":0.84,"splash":0.925,"pool":0.62}[kind]
		sprite.offset.y = (0.5-anchor)*2.0
	if kind in ["splash","burst"]: material_.set_shader_parameter("one_shot",true)
	sprite.material = material_
	return sprite

static func halo(parent: Node, pos: Vector2, size: Vector2, golden: bool=false, shock: bool=false) -> Sprite2D:
	var sprite = quad(parent,pos,size)
	var material_ = ShaderMaterial.new()
	material_.shader = LIGHT
	material_.set_shader_parameter("shock",shock)
	material_.set_shader_parameter("tint",Color(1,0.62,0.17,0.65) if golden else Color(0.08,0.5,1,0.40))
	sprite.material = material_
	return sprite
