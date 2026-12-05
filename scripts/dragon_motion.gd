extends RefCounted
const Idle = preload("res://scripts/dragon_idle.gd")
const SUBMERGE = preload("res://scripts/dragon_submerge.gdshader")
const BASELINES = {
	"breath":[379,379,379,379,378,378,379,378],
	"tide":[379,378,379,379,378,378,378,378],
	"dive":[378,376,376,372,371,377,378,377],
}
# Hand-authored mouth anchors in source pixels, relative to each cell.
const MOUTHS = [Vector2(80,220),Vector2(80,252),Vector2(93,185),Vector2(94,185),Vector2(68,218),Vector2(62,220),Vector2(84,217),Vector2(80,232)]
static var textures: Dictionary = {}
static var sheets: Dictionary = {}

static func warm_up() -> void:
	Idle.animation()
	for sheet in ["breath", "tide", "dive"]:
		if not sheets.has(sheet):
			sheets[sheet] = load("res://assets/sea/dragon/" + sheet + "_v1.png")
		for i in 8:
			frame_texture(sheet, i)

static func frame_texture(sheet: String, frame: int) -> AtlasTexture:
	var key = sheet+str(frame)
	if not textures.has(key):
		if not sheets.has(sheet):
			sheets[sheet] = load("res://assets/sea/dragon/" + sheet + "_v1.png")
		var atlas: Texture2D = sheets[sheet]
		var row = floorf(frame/4.0)
		var x = roundf((frame%4)*atlas.get_width()/4.0)
		var y = roundf(row*atlas.get_height()/2.0)
		var right = roundf((frame%4+1)*atlas.get_width()/4.0)
		var bottom = roundf((row+1)*atlas.get_height()/2.0)
		var texture = AtlasTexture.new()
		texture.atlas = atlas
		texture.region = Rect2(x,y,right-x,bottom-y)
		texture.filter_clip = true
		textures[key] = texture
	return textures[key]

static func pose(sprite: Sprite2D, sheet: String, frame: int, facing: int) -> void:
	var texture = frame_texture(sheet,frame)
	sprite.texture = texture
	sprite.offset = texture.region.size*0.5-Vector2(220,BASELINES[sheet][frame])
	sprite.scale = Vector2.ONE*Idle.DISPLAY_SCALE
	sprite.position = Vector2.ZERO
	sprite.rotation = 0
	sprite.flip_h = facing>0
	sprite.set_meta("mouth",mouth_for(sheet,frame,facing))

static func mouth_for(sheet: String, frame: int, facing: int) -> Vector2:
	var source = MOUTHS[frame] if sheet=="breath" else Vector2(80,220)
	var point = (source-Vector2(220,BASELINES[sheet][frame]))*Idle.DISPLAY_SCALE
	point.x *= -facing
	return point

static func apply(sprite: Sprite2D, move: String, state: String, progress: float, age: float, idle_time: float, facing: int, stagger: bool=false) -> void:
	var sheet = "breath" if move in ["pearl","jet"] else ("dive" if move=="dive" else "tide")
	var frame = 0
	var show_idle = state=="idle"
	var visible_height = 1.0
	if state=="windup":
		frame = 0 if progress<0.09 else (1 if progress<0.35 else (2 if progress<0.70 else 3))
	elif state=="dive":
		frame = 3 if age<0.12 else 4
		visible_height = 1.0-smoothstep(0.0,0.22,age)
	elif stagger and state=="recover":
		sheet = "dive"
		frame = 2 if age<0.30 else (1 if age<0.55 else 0)
		show_idle = age>=0.7
	elif state=="recover" and move=="dive":
		frame = 5 if age<0.12 else (6 if age<0.27 else 7)
		visible_height = smoothstep(0.0,0.30,age)
		show_idle = age>=0.42
	elif state=="recover":
		var hold = 0.48 if move=="jet" else 0.08
		if age<hold:
			frame = 4 if move!="jet" or int(age*18)%2==0 else 5
		elif age<hold+0.09: frame = 5
		elif age<hold+0.21: frame = 6
		elif age<hold+0.34: frame = 7
		else: show_idle = true
	else: show_idle = true
	if show_idle:
		Idle.apply(sprite,idle_time)
		sprite.flip_h = facing>0
		sprite.set_meta("mouth",Vector2(facing*92,-112))
	else: pose(sprite,sheet,frame,facing)
	if visible_height<1.0:
		if not sprite.has_meta("waterline"):
			var material_ = ShaderMaterial.new()
			material_.shader = SUBMERGE
			sprite.set_meta("waterline",material_)
		var material_: ShaderMaterial = sprite.get_meta("waterline")
		var atlas: AtlasTexture = sprite.texture
		material_.set_shader_parameter("atlas_rect",Vector4(atlas.region.position.x/atlas.atlas.get_width(),atlas.region.position.y/atlas.atlas.get_height(),atlas.region.size.x/atlas.atlas.get_width(),atlas.region.size.y/atlas.atlas.get_height()))
		material_.set_shader_parameter("visible_height",visible_height)
		material_.set_shader_parameter("age",age)
		sprite.material = material_
	else: sprite.material = null
