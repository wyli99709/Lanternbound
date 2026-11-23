extends RefCounted

const FRAME_SCALE := 0.84
const WHEEL_RELEASE := 0.12

# 每个关键帧为 [进度, 姿势, 棍尖方向/旋舞转角, 全身倾斜角]。
const CLIPS := {
	"staff_1": [[0.0,"staff_draw",-143.0,-3.0],[0.16,"staff_draw",-142.0,-5.0],
		[0.27,"staff_draw",-102.0,-1.0],[0.37,"staff_thrust",-50.0,2.0],
		[0.49,"staff_thrust",-10.0,4.5],[0.68,"staff_thrust",19.0,3.0],
		[0.85,"staff_ready",17.0,1.0],[1.0,"staff_ready",-13.0,0.0]],
	"staff_2": [[0.0,"staff_low",36.0,2.0],[0.19,"staff_low",65.0,-1.0],
		[0.33,"staff_low",38.0,-2.0],[0.43,"staff_rise",-5.0,-4.0],
		[0.59,"staff_rise",-46.0,-3.0],[0.75,"staff_rise",-52.0,-1.0],
		[0.86,"staff_ready",-38.0,0.0],[1.0,"staff_ready",-13.0,0.0]],
	"staff_3": [[0.0,"staff_draw",-137.0,-1.0],[0.14,"staff_overhead",-172.0,-3.0],
		[0.29,"staff_overhead",-152.0,-4.0],[0.37,"staff_overhead",-103.0,0.0],
		[0.44,"staff_down",-53.0,4.0],[0.58,"staff_down",8.0,5.0],
		[0.76,"staff_down",21.0,2.0],[0.85,"staff_ready",14.0,0.0],
		[1.0,"staff_ready",-13.0,0.0]],
	"air": [[0.0,"dash_drive",-133.0,-4.0],[0.23,"dash_drive",-111.0,-2.0],
		[0.34,"staff_air",-24.0,5.0],[0.54,"staff_air",43.0,9.0],
		[0.76,"staff_air",51.0,6.0],[0.87,"staff_air",22.0,4.0],
		[1.0,"staff_air",-5.0,0.0]],
	"dash": [[0.0,"dash_coil",-158.0,1.0],[0.14,"dash_coil",-142.0,4.0],
		[0.18,"dash_drive",-13.0,6.0],[0.47,"dash_drive",1.0,8.0],
		[0.56,"dash_brake",15.0,-4.0],[0.72,"dash_brake",22.0,-3.0],
		[0.79,"dash_ready",12.0,-1.5],[1.0,"dash_ready",-13.0,0.0]],
	"lantern_wheel": [[0.0,"wheel_gather",165.0,-1.5],[0.18,"wheel_draw",171.0,-3.0],
		[0.375,"wheel_throw",166.0,3.5],[0.61,"wheel_throw",158.0,3.0],
		[0.74,"wheel_ready",152.0,-1.0],[1.0,"wheel_ready",149.0,0.0]],
	"tidal_spin": [[0.0,"spin_coil",-15.0,0.0],[0.17,"spin_coil",-58.0,-5.0],
		[0.245,"spin_front",8.0,-1.5],[0.32,"spin_front",70.0,4.0],
		[0.35,"spin_left",104.0,4.0],[0.405,"spin_left",155.0,0.0],
		[0.44,"spin_side",186.0,-4.0],[0.492,"spin_back_left",226.0,3.0],
		[0.55,"spin_back_right",279.0,3.0],[0.603,"spin_finish",325.0,5.0],
		[0.66,"spin_finish",369.0,4.0],[0.78,"spin_finish",386.0,-2.0],
		[0.86,"spin_ready",372.0,-1.0],[1.0,"spin_ready",347.0,0.0]],
	"sunfall": [[0.0,"sun_coil",-158.0,-1.0],[0.10,"sun_coil",-145.0,-6.0],
		[0.133,"sun_rise",-119.0,-7.0],[0.211,"sun_rise",-153.0,-6.0],
		[0.252,"sun_sweep",-38.0,6.0],[0.327,"sun_sweep",34.0,7.0],
		[0.375,"sun_reverse",156.0,-8.0],[0.451,"sun_reverse",227.0,-6.0],
		[0.500,"sun_cross",338.0,7.0],[0.585,"sun_cross",398.0,9.0],
		[0.633,"sun_sweep",332.0,3.0],[0.721,"sun_sweep",287.0,-4.0],
		[0.763,"sun_cross",394.0,10.0],[0.826,"sun_cross",432.0,12.0],
		[0.848,"sun_brace",533.0,-6.0],[0.908,"sun_brace",548.0,-7.0],
		[0.916,"sun_dive",431.0,12.0],[1.0,"sun_dive",438.0,15.0]],
	"avatar_call": [[0.0,"wheel_gather",158.0,-3.0],[0.31,"wheel_draw",152.0,-5.0],
		[0.62,"wheel_throw",164.0,3.0],[1.0,"wheel_ready",149.0,0.0]],
	"sunfall_land": [[0.0,"sun_land",29.0,8.0],[0.24,"sun_land",24.0,4.0],
		[0.49,"sun_land",16.0,1.0],[0.62,"sun_coil",-12.0,-2.0],
		[0.77,"staff_ready",-22.0,0.0],[1.0,"staff_ready",-13.0,0.0]],
	"wheel_catch": [[0.0,"wheel_gather",158.0,-2.0],[0.34,"wheel_gather",164.0,-3.0],
		[0.48,"wheel_ready",162.0,0.0],[1.0,"wheel_ready",149.0,0.0]]
}

static var frames: Dictionary = {}

static func load_frames() -> void:
	if not frames.is_empty():
		return
	var sheets := DB.read_json("player_combat_frames")
	for name in sheets:
		var atlas := DB.texture("assets/characters/hero/combat/%s.png" % name)
		var size := atlas.get_size()
		for index in sheets[name].size():
			var frame: Dictionary = sheets[name][index]
			var cell := Vector2(index % 4, int(index / 4.0))
			var start := (cell * size / Vector2(4, 2)).floor()
			var end := ((cell + Vector2.ONE) * size / Vector2(4, 2)).floor()
			var texture := AtlasTexture.new()
			texture.atlas = atlas
			texture.region = Rect2(start, end - start)
			texture.filter_clip = true
			frame.texture = texture
			frames[frame.id] = frame

static func apply(hero, clip: String, progress: float) -> void:
	var keys: Array = CLIPS[clip]
	var index := 0
	while index < keys.size() - 2 and progress >= keys[index + 1][0]:
		index += 1
	var key: Array = keys[index]
	var next: Array = keys[index + 1]
	var weight := smoothstep(float(key[0]), float(next[0]), progress)
	var angle := deg_to_rad(lerpf(key[2], next[2], weight))
	var lean := deg_to_rad(lerpf(key[3], next[3], weight))
	var axis := Vector2.from_angle(angle)
	var behind := false
	if clip == "tidal_spin":
		# 明确表现一圈的透视变化，棍轴经过身体前后时会缩短。
		axis.y *= 0.38
		behind = key[1] in ["spin_back_left", "spin_back_right"]
	var frame: Dictionary = frames[key[1]]
	var texture: AtlasTexture = frame.texture
	var foot := point(frame.foot) - texture.region.position
	var scale_factor := FRAME_SCALE * (1.0 + 0.022 * sin(progress * TAU))
	hero.sprite.scale = Vector2.ONE * scale_factor
	hero.sprite.position = -foot * scale_factor
	hero.visual.rotation = lean * hero.facing
	hero.current_pose = frame.id
	hero.combat_angle = angle
	hero.held_weapon.set_combat_frame(frame, axis, behind)

static func point(value: Array) -> Vector2:
	return Vector2(value[0], value[1])
