extends Node2D
## The standing silhouette opens into curved peach petals, carried by one gust.
const BODY_SHADER = preload("res://scripts/finish_petals.gdshader")
const START = 0.55
const BODY_END = 2.50
const END = 2.53
const MOTE_COUNT = 680
const FIELD_SIZE = 144
static var petal_faces: Array[Texture2D] = []

var age = 0.0
var erosion = 0.0
var wind_direction = 1.0
var material_body: ShaderMaterial
var field: Image
var motes: Array[Dictionary] = []
var body_bounds = Rect2()
var active_motes = 0
var active_petals = 0
var active_dust = 0
var mean_wind_travel = 0.0
var build_ms = 0.0
var rng = RandomNumberGenerator.new()

func setup(body: Sprite2D, wind: float) -> void:
	var began = Time.get_ticks_usec()
	prepare_petal_faces()
	wind_direction = wind
	rng.seed = 204107+hash(body.texture.resource_path)
	var source = body.texture.get_image()
	if source.is_compressed():
		source.decompress()
	# AtlasTexture sends atlas-wide UVs to a shader. Isolate the displayed frame
	# so the erosion texture and the petal origins use identical local UVs.
	if body.texture is AtlasTexture:
		body.texture = ImageTexture.create_from_image(source)
	var used = source.get_used_rect()
	var texture_size = Vector2(source.get_size())
	var used_uv = Rect2(Vector2(used.position)/texture_size,Vector2(used.size)/texture_size)
	body_bounds = Rect2(home(body,used_uv.position),Vector2.ZERO)
	for uv in [used_uv.end,Vector2(used_uv.position.x,used_uv.end.y),Vector2(used_uv.end.x,used_uv.position.y)]:
		body_bounds = body_bounds.expand(home(body,uv))
	build_field(body,source)
	material_body = ShaderMaterial.new()
	material_body.shader = BODY_SHADER
	material_body.set_shader_parameter("dissolve_field",ImageTexture.create_from_image(field))
	body.material = material_body
	# Jittered source samples have no rows or rectangular cells. Transparent padding
	# never emits; a petal detaches when its own patch of body opens.
	var tries = 0
	while motes.size() < MOTE_COUNT and tries < MOTE_COUNT*20:
		tries += 1
		var uv = used_uv.position+used_uv.size*Vector2(rng.randf(),rng.randf())
		var pixel = Vector2i(uv*texture_size).clamp(Vector2i.ZERO,source.get_size()-Vector2i.ONE)
		if source.get_pixelv(pixel).a < 0.65:
			continue
		var threshold = sample_field(uv)
		var birth = lerpf(START,BODY_END,threshold)
		var kind = rng.randf()
		motes.append({
			"home":home(body,uv), "birth":birth,
			"life":rng.randf_range(0.78,1.28), "phase":rng.randf()*TAU,
			"speed":rng.randf_range(78,145), "lift":rng.randf_range(15,50),
			"radius":rng.randf_range(3.1,6.1) if kind<0.76 else rng.randf_range(0.6,1.3),
			"spin":rng.randf_range(-2.8,2.8), "roll":rng.randf_range(3.4,6.3),
			"shade":rng.randf_range(0.88,1.0), "kind":kind,
		})
	build_ms = float(Time.get_ticks_usec()-began)/1000.0
	advance(0)

static func prepare_petal_faces() -> void:
	if not petal_faces.is_empty():
		return
	# A tiny code-painted petal, cached once. Soft outline, rounded shoulders,
	# narrow base, a shallow tip notch and a curved fold retain their shape as
	# the particle rolls; the reverse is paler than the front.
	for reverse in [false,true]:
		var image = Image.create_empty(64,80,false,Image.FORMAT_RGBA8)
		for y in 80:
			for x in 64:
				var p = (Vector2(x,y)+Vector2(0.5,0.5))/Vector2(64,80)*2-Vector2.ONE
				var py = p.y-0.10*exp(-p.x*p.x/0.032)
				var bend = 0.045*sin((py+1)*PI*0.7)
				var side = (p.x-bend)/(0.76*(1.0-0.26*py))
				var contour = side*side+py*py
				var alpha = 1.0-smoothstep(0.94,1.04,contour)
				if alpha <= 0:
					continue
				var t = clampf((py+1)*0.5,0,1)
				var tip = Color(1.0,0.88,0.91) if reverse else Color(1.0,0.79,0.86)
				var base = Color(0.94,0.66,0.74) if reverse else Color(0.90,0.40,0.58)
				var color = tip.lerp(base,pow(t,1.8)*0.78)
				var fold = exp(-pow((p.x-bend+0.08)/0.20,2))*0.14*(0.45+0.55*t)
				color = color.lerp(Color(1.0,0.93,0.93),fold)
				var rim = smoothstep(0.70,1.0,contour)*0.10
				color = color.lerp(Color(0.83,0.39,0.53),rim)
				color.a = alpha
				image.set_pixel(x,y,color)
		petal_faces.append(ImageTexture.create_from_image(image))

func home(body: Sprite2D, uv: Vector2) -> Vector2:
	var point = uv*Vector2(body.texture.get_size())
	if body.flip_h:
		point.x = body.texture.get_width()-point.x
	if body.flip_v:
		point.y = body.texture.get_height()-point.y
	return body.transform*(point+body.get_rect().position)

func build_field(body: Sprite2D, source: Image) -> void:
	var broad = FastNoiseLite.new()
	broad.seed = 8197
	broad.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	broad.frequency = 0.028
	broad.fractal_type = FastNoiseLite.FRACTAL_FBM
	broad.fractal_octaves = 3
	broad.fractal_gain = 0.52
	var fine = FastNoiseLite.new()
	fine.seed = 17041
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fine.frequency = 0.19
	field = Image.create_empty(FIELD_SIZE,FIELD_SIZE, false,Image.FORMAT_RF)
	var histogram = PackedInt32Array()
	histogram.resize(256)
	histogram.fill(0)
	var opaque = 0
	for y in FIELD_SIZE:
		for x in FIELD_SIZE:
			var uv = (Vector2(x,y)+Vector2(0.5,0.5))/float(FIELD_SIZE)
			var p = home(body,uv)
			var relative = (p-body_bounds.position)/body_bounds.size.max(Vector2.ONE)
			var across = relative.x if wind_direction > 0 else 1.0-relative.x
			var turbulence = broad.get_noise_2dv(p)*0.5+0.5
			var detail = fine.get_noise_2dv(p)*0.5+0.5
			var value = relative.y*0.21+across*0.12+turbulence*0.60+detail*0.07
			field.set_pixel(x,y,Color(value,0,0,1))
			var pixel = Vector2i(uv*Vector2(source.get_size())).clamp(Vector2i.ZERO,source.get_size()-Vector2i.ONE)
			if source.get_pixelv(pixel).a > 0.5:
				histogram[clampi(int(value*256),0,255)] += 1
				opaque += 1
	# Equalise by opaque body area, so the three very different silhouettes erode
	# at the same measured pace and retain their last fragments into the fade.
	var cumulative = PackedFloat32Array()
	cumulative.resize(257)
	cumulative[0] = 0.0
	for i in 256:
		cumulative[i+1] = cumulative[i]+float(histogram[i])/maxi(1,opaque)
	for y in FIELD_SIZE:
		for x in FIELD_SIZE:
			var key = clampf(field.get_pixel(x,y).r*256,0,255.999)
			var bin_index = int(key)
			var rank = lerpf(cumulative[bin_index],cumulative[bin_index+1],key-bin_index)
			var value = 0.025+0.95*rank
			field.set_pixel(x,y,Color(value,0,0,1))

func sample_field(uv: Vector2) -> float:
	# Same bilinear lookup as the shader, including the texel-centre offset.
	var p = (uv*float(FIELD_SIZE)-Vector2(0.5,0.5)).clamp(Vector2.ZERO,Vector2.ONE*(FIELD_SIZE-1))
	var x = int(p.x)
	var y = int(p.y)
	var nx = mini(x+1,FIELD_SIZE-1)
	var ny = mini(y+1,FIELD_SIZE-1)
	return lerpf(lerpf(field.get_pixel(x,y).r,field.get_pixel(nx,y).r,p.x-x),lerpf(field.get_pixel(x,ny).r,field.get_pixel(nx,ny).r,p.x-x),p.y-y)

func advance(time: float) -> void:
	age = time
	erosion = clampf((age-START)/(BODY_END-START),0,1)
	material_body.set_shader_parameter("erosion",erosion)
	queue_redraw()

func mote_position(mote: Dictionary, t: float) -> Vector2:
	var phase = float(mote.phase)
	var eddy = Vector2(sin(phase+t*4.1)-sin(phase),cos(phase+t*4.8)-cos(phase))
	var drift = Vector2(wind_direction*(float(mote.speed)*t+18*t*t),-float(mote.lift)*t-6*t*t)
	return mote.home+drift+eddy*Vector2(9,17)*smoothstep(0.0,0.24,t)

func _draw() -> void:
	active_motes = 0
	active_petals = 0
	active_dust = 0
	mean_wind_travel = 0.0
	var ending = 1.0-smoothstep(2.30,END,age)
	if age < START or ending <= 0:
		return
	for mote in motes:
		var t = age-float(mote.birth)
		var life = float(mote.life)
		if t <= 0 or t >= life:
			continue
		active_motes += 1
		var p = mote_position(mote,t)
		mean_wind_travel += (p.x-float(mote.home.x))*wind_direction
		var u = t/life
		var alpha = smoothstep(0.0,0.055,t)*(1.0-smoothstep(0.48,1.0,u))*ending
		var radius = float(mote.radius)*lerpf(1.0,0.62,u)
		var kind = float(mote.kind)
		if kind >= 0.76:
			active_dust += 1
			draw_circle(p,radius,Color(1.0,0.78,0.85,alpha*0.40),true,-1,true)
			continue
		active_petals += 1
		var phase = float(mote.phase)
		var roll = sin(phase+t*float(mote.roll))
		var spin = phase+float(mote.spin)*t+sin(phase+t*3.7)*0.18
		var petal_size = Vector2(radius*1.65*(0.16+0.84*absf(roll)),radius*2.25)
		var shade = float(mote.shade)*(0.87+0.13*absf(roll))
		var tint = Color(shade,shade,shade,alpha*0.94)
		draw_set_transform(p,spin,Vector2.ONE)
		draw_texture_rect(petal_faces[0 if roll>=0 else 1],Rect2(-petal_size*0.5,petal_size),false,tint)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if active_motes > 0:
		mean_wind_travel /= active_motes
