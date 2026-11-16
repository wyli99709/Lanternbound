extends SceneTree
## Replays the real boss, projectiles and physics in the real second-level court.
const MOVES = ["pearl","jet","wave","columns","dive","reflection"]
const TITLES = ["潮珠 · 聚流 / 吐珠 / 命中","水流喷射 · 蓄压 / 喷吐 / 收束","贴地潮浪 · 踏浪 / 卷潮 / 泡沫","双水柱 · 召潮 / 喷发 / 回落","潜水换位 · 入水 / 潜行 / 出水","潮珠反弹 · 潮旋 / 回响 / 反制"]
const OUTPUT = "res://validation/dragon_skills_v2/"
var game
var level
var boss
var title: Label
var status: Label
var index = 0
var clip_clock = 0.0
var elapsed_frames = 0
var capture_index = 0
var pending_capture = false
var recording = false
var armed = false
var playback_paused = false
var flipped = false
var capture_mode = false
var single_clip = false
var output = OUTPUT
var font: SystemFont

func _initialize() -> void:
	call_deferred("build")

func label_at(parent: Node, text: String, pos: Vector2, size: int) -> Label:
	var label = Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color("fff0ce"))
	parent.add_child(label)
	return label

func build() -> void:
	root.title = "沉灯螭龙 · 龙王水系 V2"
	root.window_input.connect(on_input)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	level = game.level
	game.ui.hide()
	for enemy in level.living: enemy.queue_free()
	level.living.clear()
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	level.active = {"id":"sea_boss"}
	level.lock_bounds(Vector2(level.boss_left,level.boss_right))
	level.camera.position = Vector2(level.boss_camera_x,360)
	level.player.invulnerable = 0
	level.player.hp = 999
	level.player.cooldowns.tidal_spin = 0
	boss = level.spawn_sea_enemy("dragon",Vector2(15140,620))
	level.boss = boss
	boss.set_physics_process(false)
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","sans-serif"])
	var hud = CanvasLayer.new()
	hud.layer = 40
	root.add_child(hud)
	var panel = ColorRect.new()
	panel.color = Color(0.02,0.10,0.15,0.88)
	panel.size = Vector2(1280,110)
	hud.add_child(panel)
	title = label_at(hud,"",Vector2(34,17),28)
	status = label_at(hud,"",Vector2(34,60),18)
	label_at(hud,"1–6 切换招式    空格 暂停    F 翻转    R 重播",Vector2(34,680),18)
	var args = OS.get_cmdline_user_args()
	capture_mode = "--capture" in args
	flipped = "--flip" in args
	for arg in args:
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=").trim_suffix("/")+"/"
		if arg.begins_with("--only="):
			var requested = MOVES.find(arg.trim_prefix("--only="))
			if requested>=0: index = requested; single_clip = true
	if flipped: output += "flipped/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	start_clip()

func start_clip() -> void:
	level.clear_shots()
	clip_clock = 0
	elapsed_frames = 0
	capture_index = 0
	armed = false
	boss.position = Vector2(14680 if flipped else 15140,620)
	boss.velocity = Vector2.ZERO
	boss.hp = boss.max_hp
	boss.state = "idle"
	boss.timer = 99
	boss.counter_stagger = false
	boss.action_clock = 0
	boss.phase = 2 if index==3 else 1
	boss.facing = 1 if flipped else -1
	level.player.position = Vector2(15200 if flipped else 14620,620)
	level.player.velocity = Vector2.ZERO
	level.player.facing = -boss.facing
	level.player.invulnerable = 0
	level.player.hp = 999
	level.player.cooldowns.tidal_spin = 0
	level.player.state = "idle"
	boss.update_visual(0)
	title.text = TITLES[index]
	if capture_mode: print("DRAGON SKILLS rendering ",MOVES[index])

func _physics_process(delta: float) -> bool:
	if boss==null or playback_paused: return false
	clip_clock += delta
	elapsed_frames += 1
	if not armed and clip_clock>=0.4:
		armed = true
		boss.begin_move("pearl" if index==5 else MOVES[index],0.7 if boss.phase==2 else 0.85)
	if boss.state=="idle": boss.timer = 99
	boss._physics_process(delta)
	if index==5:
		for shot in level.shots.get_children():
			if "kind" in shot and shot.kind=="pearl" and not shot.reflected and shot.position.distance_to(level.player.position+Vector2(0,-70))<235:
				if level.player.state=="idle": level.player.try_skill("tidal_spin")
	status.text = "龙王水系 V2 · 彩色水体 / 范围攻击 / 冲击水幕    ·    %.2f s"%clip_clock
	if capture_mode and elapsed_frames%2==0: pending_capture = true
	if clip_clock>=4.2:
		if capture_mode and (single_clip or index==MOVES.size()-1):
			print("DRAGON SKILLS captured ",MOVES[index])
			root.get_node("GameAudio").quit_game()
		else:
			index = (index+1)%MOVES.size()
			start_clip()
	return false

func _process(_delta: float) -> bool:
	if pending_capture and not recording:
		pending_capture = false
		recording = true
		capture_frame()
	return false

func capture_frame() -> void:
	var name_ = MOVES[index]
	var frame_ = capture_index
	capture_index += 1
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.resize(960,540,Image.INTERPOLATE_LANCZOS)
	image.save_png(output+"%s_%03d.png"%[name_,frame_])
	recording = false

func on_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode>=KEY_1 and event.keycode<=KEY_6:
		index = event.keycode-KEY_1
		start_clip()
	elif event.keycode==KEY_SPACE:
		playback_paused = not playback_paused
		paused = playback_paused
	elif event.keycode==KEY_F:
		flipped = not flipped
		start_clip()
	elif event.keycode==KEY_R: start_clip()
