extends RefCounted
static var regions: Dictionary = {}
static var textures: Dictionary = {}
const FX_SHADER = preload("res://scripts/combat_vfx.gdshader")
const CombatEffect = preload("res://scripts/combat_effect.gd")

static func texture(id: String) -> AtlasTexture:
	if textures.has(id): return textures[id]
	if regions.is_empty(): regions = DB.read_json("vfx")
	var a = regions.regions[id]
	var t = AtlasTexture.new()
	t.atlas = DB.texture(regions.texture)
	t.region = Rect2(a[0],a[1],a[2],a[3])
	t.filter_clip = true
	textures[id] = t
	return t

static func sprite(id: String, size: Vector2, half_layer: int=0) -> Sprite2D:
	var s = Sprite2D.new()
	var t = texture(id)
	s.texture = t
	s.scale = size/t.region.size
	var mat = ShaderMaterial.new()
	mat.shader = FX_SHADER
	mat.set_shader_parameter("atlas_rect",Vector4(t.region.position.x/t.atlas.get_width(),t.region.position.y/t.atlas.get_height(),t.region.size.x/t.atlas.get_width(),t.region.size.y/t.atlas.get_height()))
	mat.set_shader_parameter("half_layer",half_layer)
	s.material = mat
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return s

static func emit(parent: Node, pos: Vector2, kind: String, direction: int=1, strength: float=1.0):
	var fx = CombatEffect.new()
	fx.kind = kind
	fx.direction = direction
	fx.strength = strength
	fx.position = pos
	parent.add_child(fx)
	return fx
