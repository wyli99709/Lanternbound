extends SceneTree
## Standalone art review: no level loading or player-save writes.
## Space: pause; arrows: step; F: flip; R: restart. --capture saves eight views.

const Idle = preload("res://scripts/dragon_idle.gd")
const OUTPUT = "res://validation/dragon_idle/"
var old_pose: Sprite2D
var animated: Sprite2D
var counter: Label
var elapsed = 0.0
var playback_paused = false
var flipped = false
var capturing = false
var font: SystemFont

func _initialize() -> void:
	call_deferred("build")

func label_at(text: String, pos: Vector2, size: int=20, color: Color=Color("d8e6e9")) -> Label:
	var label = Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	root.add_child(label)
	return label

func build() -> void:
	root.window_input.connect(_input)
	root.title = "沉灯螭龙 · 待机逐帧预览"
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","sans-serif"])
	var background = ColorRect.new()
	background.color = Color("102c38")
	background.size = Vector2(1280,720)
	root.add_child(background)
	label_at("沉灯螭龙 / 待机动作",Vector2(50,25),30,Color("f2d28c"))
	label_at("8 张独立序列帧 · 2.4 秒循环 · 四爪着地 · 呼吸与须尾跟随",Vector2(50,75),18)
	label_at("原版 / 单张贴图浮动",Vector2(140,140),22)
	label_at("新版 / 逐帧待机",Vector2(760,140),22)
	var ground = Line2D.new()
	ground.points = PackedVector2Array([Vector2(60,445),Vector2(1220,445)])
	ground.default_color = Color("53757b")
	ground.width = 1
	root.add_child(ground)
	old_pose = Sprite2D.new()
	var original = AtlasTexture.new()
	original.atlas = load("res://assets/sea/dragon.png")
	original.region = Rect2(0,100,650,540)
	original.filter_clip = true
	old_pose.texture = original
	old_pose.offset.y = -old_pose.texture.get_height()*0.5
	old_pose.scale = Vector2.ONE*235/old_pose.texture.get_height()*1.15
	root.add_child(old_pose)
	animated = Sprite2D.new()
	root.add_child(animated)
	counter = label_at("",Vector2(760,465),18,Color("f2d28c"))
	label_at("空格 暂停/播放    ← → 逐帧    F 翻转    R 重播",Vector2(50,675),18)
	for i in Idle.FRAME_COUNT:
		var pose = Sprite2D.new()
		Idle.apply(pose,(i+0.01)*Idle.CYCLE_SECONDS/Idle.FRAME_COUNT)
		pose.scale *= 0.50
		pose.position += Vector2(95+i*155,640)
		root.add_child(pose)
		label_at("%02d"%(i+1),Vector2(80+i*155,645),15,Color("9db8bf"))
	draw_poses()
	if "--capture" in OS.get_cmdline_user_args():
		capturing = true
		capture()

func draw_poses() -> void:
	if animated == null: return
	Idle.apply(animated,elapsed)
	animated.scale *= 1.15
	animated.position += Vector2(920,445)
	animated.flip_h = flipped
	old_pose.position = Vector2(330,445+sin(elapsed*3)*2)
	old_pose.flip_h = flipped
	counter.text = "第 %02d / 08 帧    %s"%[Idle.frame_at(elapsed)+1,"已暂停" if playback_paused else "循环播放"]

func _process(delta: float) -> bool:
	if not playback_paused and not capturing: elapsed += delta
	draw_poses()
	return false

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_SPACE: playback_paused = not playback_paused
		KEY_F: flipped = not flipped
		KEY_R: elapsed = 0
		KEY_LEFT, KEY_RIGHT:
			playback_paused = true
			var next = posmod(Idle.frame_at(elapsed)+(-1 if event.keycode==KEY_LEFT else 1),Idle.FRAME_COUNT)
			elapsed = (next+0.01)*Idle.CYCLE_SECONDS/Idle.FRAME_COUNT
	draw_poses()

func capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for i in Idle.FRAME_COUNT:
		elapsed = (i+0.01)*Idle.CYCLE_SECONDS/Idle.FRAME_COUNT
		draw_poses()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUTPUT+"frame_%02d.png"%i)
	print("DRAGON IDLE captured eight frames at ",OUTPUT)
	quit()
