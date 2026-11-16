extends Node
## 独立动画预览：不依赖 Windows 录屏，直接截取游戏视口内的
## 阿烁跑动/静止循环与竹木傀行走/攻击关键帧，输出到
## validation/animation_preview/。仅在 --anim-preview 参数下启用。

var game
var out_dir = "res://validation/animation_preview/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	Session.new_game()
	game.start_run()
	await get_tree().process_frame
	await get_tree().process_frame
	var level = game.level
	level.set_physics_process(false)
	var player = level.player
	player.set_physics_process(false)
	player.position = Vector2(300,620)
	player.velocity = Vector2.ZERO
	level.camera.position = Vector2(640,360)

	# 跑动 8 帧
	player.state = "idle"
	player.run_weight = 1.0
	player.sprite.modulate = Color(1,1,1,0)
	player.run_rig.visible = true
	player.run_rig.modulate = Color(1,1,1,1)
	player.visual.scale = Vector2(0.5,0.5)
	player.visual.position = Vector2.ZERO
	player.visual.rotation = 0.0
	var run_frames: Array[Image] = []
	for i in 8:
		player.run_rig.advance(16.0,1.0)
		await get_tree().process_frame
		run_frames.append(await shot(300))
	await save_strip(run_frames,"run_cycle",4,2)
	for i in run_frames.size():
		run_frames[i].save_png(out_dir+"hero_run_%02d.png"%i)

	# 静止 8 帧（呼吸 + 重心）
	player.run_weight = 0.0
	player.run_rig.visible = false
	player.sprite.modulate = Color.WHITE
	var idle_frames: Array[Image] = []
	for i in 8:
		player.clock = i*0.25
		player.update_locomotion(0.0,0.0)
		await get_tree().process_frame
		idle_frames.append(await shot(300))
	await save_strip(idle_frames,"idle_cycle",4,2)
	for i in idle_frames.size():
		idle_frames[i].save_png(out_dir+"hero_idle_%02d.png"%i)

	# 竹木傀行走 4 帧
	var puppet = level.spawn_enemy("wood_puppet",Vector2(520,620))
	puppet.set_physics_process(false)
	puppet.position = Vector2(520,620)
	puppet.velocity = Vector2(80,0)
	puppet.facing = 1
	puppet.phase = "wait"
	var walk_frames: Array[Image] = []
	for i in 4:
		puppet.clock = i*0.15
		puppet.pose("walk_a" if i%2==0 else "walk_b")
		puppet.animate_melee(0.0)
		await get_tree().process_frame
		walk_frames.append(await shot(520))
	await save_strip(walk_frames,"puppet_walk",2,2)

	# 竹木傀攻击 4 帧：蓄力开始、蓄力末、出招、恢复
	puppet.velocity = Vector2.ZERO
	var attack_frames: Array[Image] = []
	var keys := [
		{"phase":"windup","time":0.45,"pose":"idle"},
		{"phase":"windup","time":0.18,"pose":"idle"},
		{"phase":"active","time":0.12,"pose":"attack"},
		{"phase":"recover","time":0.45,"pose":"idle"}
	]
	for key in keys:
		puppet.phase = key["phase"]
		puppet.phase_time = key["time"]
		puppet.pose(key["pose"])
		puppet.animate_melee(0.0)
		puppet.queue_redraw()
		await get_tree().process_frame
		attack_frames.append(await shot(520))
	await save_strip(attack_frames,"puppet_attack",2,2)

	# 竹木傀死亡 5 帧：血条先扣到 0，再和倒地身体一起淡出。
	# 0.5 秒后节点会 queue_free，因此只截到 0.35 秒左右并做存活检查。
	puppet.start_death(30,1,50)
	var death_frames: Array[Image] = []
	for i in 5:
		if is_instance_valid(puppet):
			puppet.update_death(0.07)
		await get_tree().create_timer(0.07).timeout
		death_frames.append(await shot(520))
	await save_strip(death_frames,"puppet_death",5,1)

	# 地面灵砂拾取物：留在死亡位置，玩家未靠近时不会计入数量。
	level.spawn_sand_pickup(Vector2(620,620),3)
	await get_tree().create_timer(0.25).timeout
	var sand_shot: Image = await shot(620)
	sand_shot.save_png(out_dir+"sand_pickup.png")

	print("ANIM PREVIEW done")
	game.discard_level()
	GameAudio.quit_game(0)

func shot(screen_x: int) -> Image:
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	return image.get_region(Rect2i(screen_x-120,405,240,225))

func save_strip(frames: Array[Image], name: String, cols: int, rows: int) -> void:
	if frames.is_empty():
		return
	var w: int = frames[0].get_width()
	var h: int = frames[0].get_height()
	var strip = Image.create(w*cols,h*rows,false,Image.FORMAT_RGBA8)
	for i in frames.size():
		strip.blit_rect(frames[i],Rect2i(0,0,w,h),Vector2i((i%cols)*w,(i/cols)*h))
	strip.save_png(out_dir+name+".png")
