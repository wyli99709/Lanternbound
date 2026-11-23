extends Node

var game
var checks = 0
var failures = 0
var graphical = false
var out_dir = "res://validation/weapons/"
var poses = ["idle","run_1","run_2","run_3","run_4","run_5","run_6","jump","cast","hurt"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
	print("PASS " if value else "FAIL ",label)

func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func run() -> void:
	graphical = DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	Session.new_game()
	Session.begin_run()
	game.load_level()
	await settle()
	var level = game.level
	level.set_physics_process(false)
	var player = level.player
	player.set_physics_process(false)
	player.position = Vector2(420,620)
	player.velocity = Vector2.ZERO
	level.camera.position = Vector2(640,360)
	var body = player.held_weapon
	var runner = player.run_rig.held_weapon
	check(not body.visible and player.sprite.material==null,"initial staff preserves original actor artwork")
	check(body.definitions.poses.size()==DB.art.actors.hero.frames.size(),"all base poses calibrated")
	Session.profile.owned_equipment.append_array(["bamboo_staff","mist_staff","returning_light_staff"])
	Session.commit()
	var face_reference: Image
	var preview_tiles: Array[Image] = []
	for id in ["repair_staff","bamboo_staff","mist_staff","returning_light_staff"]:
		check(Session.equip(id),"equip "+id)
		check(body.item_id==id and runner.item_id==id,"equipment signal updates body and run rig "+id)
		var tiles: Array[Image] = []
		var poses_synced = true
		for frame in poses:
			show_pose(player,frame)
			var active = runner if frame.begins_with("run_") else body
			var expected = id != "repair_staff"
			poses_synced = poses_synced and active.pose_id==frame and active.visible==expected
			await settle()
			if graphical:
				await RenderingServer.frame_post_draw
				var shot = get_viewport().get_texture().get_image().get_region(Rect2i(260,390,360,240))
				tiles.append(shot)
				if frame=="idle":
					var face = shot.get_region(Rect2i(145,118,35,28))
					if id=="repair_staff":
						face_reference = face
					else:
						# 不同 GPU 绘制批次允许单通道 1/255 的舍入差异。
						check(same_pixels(face,face_reference),"weapon replacement preserves original face colors "+id)
						preview_tiles.append(shot)
				if frame=="idle" or frame=="cast":
					shot.save_png(out_dir+id+"_"+frame+".png")
		check(poses_synced,"all base poses follow equipped weapon "+id)
		if graphical:
			var strip = Image.create(1440,960,false,Image.FORMAT_RGBA8)
			strip.fill(Color("142c29"))
			for index in tiles.size():
				strip.blit_rect(tiles[index],Rect2i(0,0,360,240),Vector2i((index%4)*360,(index/4)*240))
			strip.save_png(out_dir+id+"_poses.png")
	if graphical:
		var preview = Image.create(1080,240,false,Image.FORMAT_RGBA8)
		for index in preview_tiles.size():
			preview.blit_rect(preview_tiles[index],Rect2i(0,0,360,240),Vector2i(index*360,0))
		preview.save_png(out_dir+"equipped_comparison.png")
	# 镜像继承同一个 Visual 变换，无额外缩放或错误翻转。
	show_pose(player,"cast")
	player.facing = -1
	player.pose("cast")
	var left_direction = (body.weapon.global_transform.x*body.weapon.scale.x).normalized()
	player.facing = 1
	player.pose("cast")
	var right_direction = (body.weapon.global_transform.x*body.weapon.scale.x).normalized()
	check(left_direction.x*right_direction.x<0,"left-facing weapon mirrors with actor")
	player.facing = -1
	player.pose("cast")
	await settle()
	if graphical:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir+"spirit_left.png")
	# 保存失败时不发出换装事件，也不能留下未提交的武器外观。
	var original_path = Session.save_path
	Session.save_path = "user://missing_weapon_folder/blocked.json"
	check(not Session.equip("bamboo_staff") and body.item_id=="returning_light_staff" and Session.profile.equipped.weapon=="returning_light_staff","failed save retains committed weapon model")
	Session.save_path = original_path
	check(Session.load_game() and Session.profile.equipped.weapon=="returning_light_staff","equipped weapon survives save reload")
	# 真实碰撞目标与现有攻击代码：外观更换后仍按当前装备攻击力结算。
	player.facing = 1
	var target = level.spawn_enemy("wood_puppet",player.position+Vector2(65,0),1000)
	target.set_physics_process(false)
	await get_tree().physics_frame
	for id in ["bamboo_staff","mist_staff","returning_light_staff"]:
		Session.equip(id)
		var hp_before = target.hp
		player.start_combo(0)
		player.action_time = player.action.active[0]+0.01
		player.update_action()
		check(target.hp==hp_before-Session.stats().attack and player.held_weapon.pose_id=="staff_thrust"
			and player.held_weapon.weapon.texture == DB.texture(DB.items[id].icon),
			"equipped weapon follows the new strike pose and uses existing combat damage "+id)
		player.clear_action()
	game.discard_level()
	game.load_level()
	await settle()
	player = game.level.player
	player.set_physics_process(false)
	check(player.held_weapon.item_id=="returning_light_staff" and player.held_weapon.visible,"new run restores saved weapon model")
	check(Session.equip("repair_staff") and not player.held_weapon.visible and player.sprite.material==null and not player.run_rig.held_weapon.visible,"switching back restores both original sprite paths")
	game.discard_level()
	var report = FileAccess.open(out_dir+"report.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures,"pose_order":poses},"  "))
	report.close()
	print("WEAPONS: ",checks," checks, ",failures," failures")
	GameAudio.quit_game(0 if failures==0 else 1)

func show_pose(player, frame: String) -> void:
	player.facing = 1
	player.visual.rotation = 0
	player.visual.position = Vector2.ZERO
	player.visual.scale = Vector2(0.5,0.5)
	var running = frame.begins_with("run_")
	player.sprite.modulate = Color(1,1,1,0 if running else 1)
	player.run_rig.visible = running
	player.run_rig.modulate = Color.WHITE
	if running:
		player.run_rig.reset()
		player.run_rig.advance(float(int(frame.trim_prefix("run_"))-1)*19.0,1.0)
	else:
		player.pose(frame)

func same_pixels(first: Image, second: Image) -> bool:
	var a = first.get_data()
	var b = second.get_data()
	for index in a.size():
		if absi(int(a[index])-int(b[index]))>1:
			return false
	return true
