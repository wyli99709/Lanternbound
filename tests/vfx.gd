extends Node
var game
var checks = 0
var failures = 0
const FX = preload("res://scripts/vfx_art.gd")
const REVIEW := "res://validation/vfx/combat_v4/"

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("VFX ","PASS " if ok else "FAIL ",message)

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func shot(name_: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://validation/vfx/"+name_+".png")

func capture_move(chapter: String, label: String, hero, count: int, taps: Array = []) -> Dictionary:
	var poses := {}
	var graphical := DisplayServer.get_name() != "headless"
	var folder := REVIEW + chapter + "_" + label + "/"
	var foot: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
	var trailing_space := 160 if label == "I" else 260
	var box := Rect2i(roundi(foot.x) - trailing_space,roundi(foot.y) - 241,712,257)
	var view_size := Vector2i(get_viewport().get_visible_rect().size)
	box.position.x = clampi(box.position.x,0,maxi(0,view_size.x - box.size.x))
	box.position.y = clampi(box.position.y,0,maxi(0,view_size.y - box.size.y))
	box.size = box.size.min(view_size)
	if graphical:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for i in count:
		if taps.has(i):
			Input.action_press("attack")
		elif taps.has(i - 1):
			Input.action_release("attack")
		await frames(1)
		if graphical:
			await RenderingServer.frame_post_draw
			var shot_image := get_viewport().get_texture().get_image().get_region(box)
			shot_image.save_png(folder + "%03d.png" % i)
		poses[hero.current_pose] = true
	return poses

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func run() -> void:
	Session.new_game()
	Session.profile.level = 7
	Session.profile.cleared_levels = ["level_01"]
	Session.profile.learned_skills = ["dash","lantern_wheel","tidal_spin","lamp_mark"]
	Session.commit()
	check(Session.save_path.begins_with("res://validation/vfx/"),"isolated save")
	for chapter in ["level_01","level_02"]:
		game.start_run(chapter)
		await frames(4)
		var arena = game.level
		arena.set_physics_process(false)
		var hero = arena.player
		# Combat-only fixture uses a flat floor, independent of the traversal layout.
		var offset = float(DB.level.boss.bounds[0])-220 if chapter=="level_02" else 0
		hero.position = Vector2(520+offset,620)
		if chapter=="level_02":
			arena.camera.position = Vector2(hero.position.x,360)
			arena.update_scenery_visibility()
		var enemy = arena.spawn_enemy("bamboo_guardian",Vector2(605,620)) if chapter=="level_01" else arena.spawn_sea_enemy("crab",Vector2(605+offset,620))
		enemy.set_physics_process(false)
		enemy.hp = 10000
		if chapter=="level_02": enemy.state = "recover"
		await frames(4)
		check(is_instance_valid(hero.combat_vfx),chapter+" shared controller")
		for index in 3:
			hero.start_combo(index)
			await frames(9 if index<2 else 13)
			var expected := ["staff_thrust","staff_rise","staff_down"]
			check(hero.current_pose == expected[index],"authored strike pose "+chapter+str(index))
			await shot(chapter+"_combo_"+str(index+1))
			await frames(25)
		check(is_instance_valid(enemy.get_node_or_null("LampMarkVFX")),chapter+" painted mark follows enemy")
		var hp_before = enemy.hp
		hero.cooldowns.tidal_spin = 0
		hero.try_skill("tidal_spin")
		await frames(13)
		check(hero.current_pose.begins_with("spin_"),chapter+" spin uses rotating body poses")
		check(hero.combat_vfx.front.z_index>0 and hero.combat_vfx.back.z_index<0,chapter+" spin depth")
		check(enemy.hp<hp_before and enemy.bursts>0,chapter+" real damage and mark detonation")
		await shot(chapter+"_spin")
		await frames(30)
		enemy.mark_time = 0
		hero.cooldowns.tidal_spin = 0
		hero.try_skill("tidal_spin")
		var spin_poses := await capture_move(chapter,"O",hero,42)
		check(spin_poses.has_all(["spin_coil","spin_front","spin_left","spin_side","spin_back_left",
			"spin_back_right","spin_finish","spin_ready","idle"]),chapter+" spin shows load, turn and recovery")
		hero.cooldowns.lantern_wheel = 0
		hero.try_skill("lantern_wheel")
		await frames(10)
		var cast
		for effect in get_tree().get_nodes_in_group("combat_effects"):
			if effect.kind == "cast":
				cast = effect
				break
		var launch_frame: Texture2D = cast.image.texture if is_instance_valid(cast) else null
		await frames(5)
		check(is_instance_valid(cast) and cast.image.texture != launch_frame,
			chapter+" wheel release advances the painted frames")
		check(arena.shots.get_child_count()>0,chapter+" wheel projectile")
		await shot(chapter+"_wheel")
		await frames(145)
		check(arena.shots.get_child_count()==0,chapter+" wheel returns and cleans up")
		hero.position.x = 250+offset
		hero.cooldowns.dash = 0
		hero.try_skill("dash")
		await frames(10)
		check(hero.combat_vfx.ghosts.size()>0,chapter+" dash afterimages")
		await shot(chapter+"_dash")
		var hp_before_hit: int = hero.hp
		hero.take_damage(1)
		await frames(2)
		check(hero.hp == hp_before_hit - 1 and hero.state == "dash" and hero.hurt_lock == 0.0,
			chapter+" a hit costs HP without cancelling the dash or its effects")
		await frames(22)
		check(hero.held_weapon.combat_frame.is_empty() and hero.combat_vfx.ghosts.is_empty()
			and hero.combat_vfx.sparks.is_empty(),chapter+" normal dash completion clears trails and releases the weapon pose")
		hero.clear_action()
		hero.cooldowns.tidal_spin = 0
		hero.hurt_lock = 0
		hero.try_skill("tidal_spin")
		await frames(13)
		var t = hero.action_time
		get_tree().paused = true
		await get_tree().create_timer(0.1,true).timeout
		check(hero.action_time==t,chapter+" pause freezes skill")
		get_tree().paused = false
		await frames(40)
		check(hero.state == "idle" and hero.held_weapon.combat_frame.is_empty(),chapter+" ending restores normal pose")
		hero.facing = -1
		hero.start_combo(0)
		await frames(9)
		check(hero.current_pose == "staff_thrust" and hero.visual.scale.x < 0.0
			and hero.held_weapon.staff_tip().x < hero.global_position.x,chapter+" left-facing staff and pose mirror")
		await frames(25)
		hero.start_action("air",DB.combat.air_attack)
		await frames(9)
		check(hero.current_pose == "staff_air",chapter+" air attack has its own pose")
		await frames(25)
		hero.cooldowns.tidal_spin = 0
		Input.action_press("jump")
		await frames(3)
		Input.action_release("jump")
		hero.try_skill("tidal_spin")
		await frames(13)
		check(not hero.is_on_floor() and hero.current_pose.begins_with("spin_"),chapter+" airborne spin plays its turn")
		await frames(65)
		hero.position.x = 30
		hero.cooldowns.dash = 0
		hero.try_skill("dash")
		await frames(8)
		check(absf(hero.velocity.x)<1 and not hero.combat_vfx.dash_moving,chapter+" wall stops dash flame trail")
		await frames(30)
		hero.position.x = 520+offset
		hero.facing = 1
		FX.emit(arena,enemy.position+Vector2(0,-85),"burst")
		await frames(9)
		await shot(chapter+"_burst")
		await frames(60)
		check(get_tree().get_nodes_in_group("combat_effects").all(func(e): return e.kind=="sigil"),chapter+" temporary effects expire")
		for id in ["repair_staff","bamboo_staff","mist_staff","returning_light_staff"]:
			if not id in Session.profile.owned_equipment: Session.profile.owned_equipment.append(id)
			Session.equip(id)
			hero.start_combo(2)
			await frames(13)
			var weapon: Texture2D = hero.held_weapon.weapon.texture
			var matching := weapon is AtlasTexture if id == "repair_staff" else weapon == DB.texture(DB.items[id].icon)
			check(hero.current_pose == "staff_down" and matching,
				chapter+" equipped staff follows animated pose "+id)
			await frames(30)
		if DisplayServer.get_name() != "headless" and chapter == "level_01":
			Session.equip("repair_staff")
			enemy.queue_free()
			hero.position = Vector2(520,620)
			hero.facing = 1
			await frames(4)
			var chain := await capture_move(chapter,"J",hero,75,[0,10,29])
			check(chain.has_all(["staff_thrust","staff_rise","staff_down"]) and hero.state == "idle",
				"three J presses chain each authored strike and return to idle")
			hero.cooldowns.dash = 0
			hero.try_skill("dash")
			await capture_move(chapter,"U",hero,38)
			hero.cooldowns.lantern_wheel = 0
			hero.try_skill("lantern_wheel")
			await capture_move(chapter,"I",hero,110)
		game.discard_level()
		await frames(3)
		check(get_tree().get_nodes_in_group("combat_effects").is_empty(),chapter+" teardown cleans effects")
	game.show_menu()
	print("VFX RESULT: ",checks," checks, ",failures," failures")
	GameAudio.quit_game(0 if failures==0 else 1)
