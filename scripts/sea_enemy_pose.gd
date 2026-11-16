extends Node2D

const Attack = preload("res://scripts/sea_attack.gd")
const WALK_STEP = {"crab": 14.0, "shrimp": 16.0, "caster": 15.0}
const RELEASE = {"crab": Attack.CLAW_CONTACT, "shrimp": Attack.SPEAR_CONTACT, "caster": Attack.MOB_COLUMN_CONTACT}

static var manifest: Dictionary = {}
static var cached: Dictionary = {}
var subject
var sprite: Sprite2D
var clips: Dictionary
var clip_name = ""
var frame_index = -1
var stride_pixels = 0.0
var cast_glow = 0.0

func _ready() -> void:
	clips = load_clips(subject.kind)
	sprite = Sprite2D.new()
	sprite.centered = false
	add_child(sprite)
	show_frame("attack",0)

static func load_clips(kind: String) -> Dictionary:
	if cached.has(kind): return cached[kind]
	if manifest.is_empty(): manifest = DB.read_json("sea_mob_frames")
	var clips_: Dictionary = {}
	for name_ in ["walk","attack"]:
		var entry: Dictionary = manifest[kind][name_]
		var sheet = DB.texture(entry.path)
		var frames: Array[Dictionary] = []
		for cell in entry.cells:
			var region = Rect2(cell[0],cell[1],cell[2],cell[3])
			var pivot = Vector2(cell[4],cell[5])
			var unit: float = entry.scale
			var texture = AtlasTexture.new()
			texture.atlas = sheet
			texture.region = region
			texture.filter_clip = true
			var socket = Vector2(cell[6],cell[7])-pivot if cell.size()>6 else Vector2.ZERO
			frames.append({"texture":texture,"offset":region.position-pivot,"scale":unit,"socket":socket*unit})
		clips_[name_] = frames
	cached[kind] = clips_
	return clips_

func show_frame(animation: String, index: int) -> void:
	if clip_name==animation and frame_index==index: return
	clip_name = animation
	frame_index = index
	var frame: Dictionary = clips[animation][index]
	sprite.texture = frame.texture
	sprite.scale = Vector2.ONE*float(frame.scale)
	sprite.offset = frame.offset

func update_view(_delta: float, travelled: float) -> void:
	scale.x = -subject.facing
	sprite.modulate = Color.WHITE.lerp(Color(1.0,0.68,0.57),subject.flash/0.12)
	cast_glow = 0
	var age: float = subject.action_clock
	match subject.state:
		"windup":
			var progress = clampf(age/subject.windup_duration,0,1)
			var key = 0 if progress<0.10 else (1 if progress<0.34 else (2 if progress<0.62 else 3))
			show_frame("attack",key)
			cast_glow = smoothstep(0.16,0.92,progress)
		"strike":
			var impact: float = RELEASE[subject.kind]
			show_frame("attack",3 if age<impact else (4 if age<impact+0.09 else 5))
		"recover":
			show_frame("attack",5 if age<0.09 else (6 if age<0.34 else 7))
		"prepare_jump", "stagger":
			show_frame("walk",6)
		"traverse":
			show_frame("walk",7)
		"land":
			show_frame("walk",6 if age<0.075 else 3)
		"sidestep":
			if age<0.055: show_frame("walk",6)
			else: advance_walk(travelled,0.74)
		_:
			if absf(travelled)>0.09: advance_walk(travelled,1.0)
			else: show_frame("attack",0)
	queue_redraw()

func advance_walk(travelled: float, stride_scale: float) -> void:
	var step: float = WALK_STEP[subject.kind]*stride_scale
	stride_pixels = fposmod(stride_pixels+absf(travelled),step*6)
	var index = mini(5,int(stride_pixels/step))
	if travelled*subject.facing<0: index = 5-index
	show_frame("walk",index)

func spear_tip() -> Vector2:
	var local: Vector2 = clips.attack[4].socket
	return Vector2(-subject.facing*local.x,local.y)

func _draw() -> void:
	if cast_glow<=0 or subject.kind=="crab": return
	var point: Vector2 = clips.attack[frame_index].socket
	var staff: bool = subject.kind=="caster"
	var tint = Color("91f6ee") if staff else Color("ffdb91")
	var radius = (14.0 if staff else 9.0)*cast_glow
	draw_circle(point,radius*1.45,Color(tint,0.14*cast_glow),true,-1,true)
	draw_arc(point,radius,subject.clock*4,subject.clock*4+4.7,24,Color(tint,0.9*cast_glow),2,true)
	for i in 3:
		var offset = Vector2.from_angle(subject.clock*(4+i*0.25)+i*TAU/3)*radius*(1.3+i*0.16)
		draw_circle(point+offset,1.5+i*0.25,Color(tint,0.74*cast_glow),true,-1,true)
