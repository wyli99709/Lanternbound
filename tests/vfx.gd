extends Node
var game
var checks = 0
var failures = 0
const FX = preload("res://scripts/vfx_art.gd")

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
	for id in ["slash","heavy","spin","wheel","impact","burst","trail","sigil"]:
		check(FX.texture(id).region.size.x>100,"atlas "+id)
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
			check(hero.combat_vfx.slash.visible if index<2 else hero.combat_vfx.heavy.visible,"combo visual "+chapter+str(index))
			await shot(chapter+"_combo_"+str(index+1))
			await frames(25)
		check(is_instance_valid(enemy.get_node_or_null("LampMarkVFX")),chapter+" painted mark follows enemy")
		var hp_before = enemy.hp
		hero.cooldowns.tidal_spin = 0
		hero.try_skill("tidal_spin")
		await frames(13)
		check(hero.combat_vfx.spin_front.visible and hero.combat_vfx.spin_back.visible,chapter+" front and back spin")
		check(hero.combat_vfx.spin_front.z_index>0 and hero.combat_vfx.spin_back.z_index<0,chapter+" spin depth")
		check(enemy.hp<hp_before and enemy.bursts>0,chapter+" real damage and mark detonation")
		await shot(chapter+"_spin")
		await frames(30)
		enemy.mark_time = 0
		hero.cooldowns.tidal_spin = 0
		hero.try_skill("tidal_spin")
		await frames(13)
		await shot(chapter+"_spin_clean")
		await frames(30)
		hero.cooldowns.lantern_wheel = 0
		hero.try_skill("lantern_wheel")
		await frames(15)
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
		hero.take_damage(1)
		await frames(2)
		check(not hero.combat_vfx.heavy.visible and not hero.combat_vfx.spin_front.visible and hero.combat_vfx.ghosts.is_empty(),chapter+" interruption clears trails")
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
		check(not hero.combat_vfx.spin_front.visible,chapter+" ending hides live arc")
		hero.facing = -1
		hero.start_combo(0)
		await frames(9)
		check(hero.combat_vfx.slash.flip_h,chapter+" left-facing slash mirrors")
		await frames(25)
		hero.start_action("air",DB.combat.air_attack)
		await frames(9)
		check(hero.combat_vfx.slash.visible,chapter+" air attack has shared slash")
		await frames(25)
		hero.position.x = 30
		hero.cooldowns.dash = 0
		hero.try_skill("dash")
		await frames(8)
		check(absf(hero.velocity.x)<1 and not hero.combat_vfx.trail.visible,chapter+" wall stops dash flame trail")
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
			check(hero.combat_vfx.heavy.texture==FX.texture("heavy"),chapter+" common effect "+id)
			await frames(30)
		game.discard_level()
		await frames(3)
		check(get_tree().get_nodes_in_group("combat_effects").is_empty(),chapter+" teardown cleans effects")
	game.show_menu()
	print("VFX RESULT: ",checks," checks, ",failures," failures")
	GameAudio.quit_game(0 if failures==0 else 1)
