extends Node

var checks = 0
var failed = 0

func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failed+=1
	print("PASS " if condition else "FAIL ",label)

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	Session.new_game()
	check(Session.stats()=={"hp":108,"attack":12},"initial stats")
	check(Session.begin_run(),"start snapshot")
	check(not Session.learn_wheel(true),"level gate prevents early wheel")
	check(not Session.enhance("weapon",true),"insufficient materials is no-op")
	var budget: Dictionary = DB.level.expected_rewards_before_boss
	for encounter in DB.level.encounters:
		for wave in encounter.waves:
			for entry in wave:
				var enemy: Dictionary = DB.enemies[entry.type]
				Session.reward(enemy.xp,enemy.sand)
	check(Session.profile.level==budget.level and Session.profile.xp==budget.current_level_xp and Session.profile.materials.spirit_sand==budget.sand,"normal reward budget from the first level waves")
	check("lamp_mark" in Session.profile.learned_skills,"automatic level 2 mark")
	var pre = Session.profile.duplicate(true)
	check(not Session.enhance("weapon",false) and Session.profile==pre,"unsafe enhancement unchanged")
	check(not Session.enhance("invalid",true),"unknown slot rejected")
	var before_removed_drop = Session.profile.duplicate(true)
	check(Session.collect_bamboo_charm().get("error",false) and Session.profile==before_removed_drop,"removed C-room charm grants neither gear nor sand")
	# Old saves may still own this item; verify their stat and equipment behavior.
	Session.profile.owned_equipment.append("bamboo_charm")

	check(Session.learn_wheel(true) and not Session.learn_wheel(true),"wheel learn exactly once")
	check(Session.enhance("weapon",true) and Session.enhance("weapon",true),"enhance successive costs")
	check(Session.profile.materials.spirit_sand==budget.sand-22 and Session.stats().attack==20,"slot +2 costs 8+14")
	check(not Session.enhance("weapon",true) and Session.profile.materials.spirit_sand==budget.sand-22,"insufficient third cost")
	check(Session.equip("bamboo_charm",true) and Session.stats().hp==148,"equipment hp recomputed")
	check(Session.skill_level("dash")==1 and Session.skill_level("lantern_wheel")==1,"learned skills start at level 1")
	check(Session.upgrade_skill("dash") and Session.profile.materials.spirit_sand==budget.sand-32 and Session.skill_level("dash")==2,"skill upgrade costs 10 sand")
	check(Session.skill_cooldown("dash")<4.0 and Session.skill_damage_multiplier("dash")>1.0,"skill upgrade changes cooldown and damage")
	check(not Session.upgrade_skill("dash") and Session.skill_level("dash")==2,"skill upgrade needs sand")
	var st = Session.stats()
	check(Session.stats()==st and Session.stats()==st,"stats do not accumulate on reads")
	var snapshot_sand = Session.profile.materials.spirit_sand
	Session.profile.materials.spirit_sand+=200
	Session.profile.learned_skills.clear()
	Session.rollback()
	check(Session.profile.materials.spirit_sand==snapshot_sand and "lantern_wheel" in Session.profile.learned_skills,"deep-copy rollback")
	var before_clear_level = Session.profile.level
	var before_clear_xp = Session.profile.xp
	check(Session.complete_level(),"clear commits once")
	check(Session.profile.level==before_clear_level and Session.profile.xp==before_clear_xp,"Boss grants no XP")
	check(Session.has_cleared("level_01") and not Session.has_lamp("level_01") and Session.shop_unlocked(),"Boss records clear and opens shop before task lamp is claimed")
	check(not Session.profile.owned_equipment.has("bamboo_staff"),"Boss no longer drops equipment")
	var clear = Session.profile.duplicate(true)
	check(Session.complete_level() and Session.profile==clear,"clear idempotent")
	check(Session.claim_quest("level_01") and Session.has_lamp("level_01"),"task claim grants lamp separately from clear")
	Session.begin_run()
	Session.reward(budget.xp,budget.sand)
	Session.collect_bamboo_charm()
	check(Session.profile.owned_equipment.count("bamboo_charm")==1 and Session.lamp_count()==1,"replay keeps one charm and one lamp")
	Session.complete_level()
	check(Session.profile.owned_equipment.count("bamboo_staff")==0 and Session.profile.first_clear_claims.size()==0,"replay adds no equipment or first-clear claim")
	Session.reward(10000,100)
	check(Session.profile.level==int(DB.growth.max_level),"xp overflow respects configured cap")
	Session.profile.materials.spirit_sand=100
	while Session.profile.enhancement_levels.weapon<int(DB.growth.enhancement.max_level):
		Session.profile.materials.spirit_sand=100
		Session.enhance("weapon",true)
	var sand = Session.profile.materials.spirit_sand
	check(not Session.enhance("weapon",true) and Session.profile.materials.spirit_sand==sand,"max enhancement no charge")
	check(Session.profile.enhancement_levels.weapon==int(DB.growth.enhancement.max_level) and not Session.profile.owned_equipment.has("bamboo_staff"),"enhancement slot remains independent of shop equipment")
	for entry in DB.registry.levels:
		check(not entry.enabled or ResourceLoader.exists(entry.scene_path),"registry "+entry.id)
	# Actual Area2D hurtbox query and real damage path, isolated from the playthrough.
	Session.new_game()
	Session.begin_run()
	Session.reward(130,0)
	var arena = load("res://scripts/level.gd").new()
	arena.prototype = true
	add_child(arena)
	arena.set_physics_process(false)
	arena.player.position = Vector2(500,620)
	var enemy = arena.spawn_enemy("bamboo_guardian",Vector2(580,620))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hit = load("res://scripts/hit.gd").new(Vector2(220,160),16)
	var found = hit.targets(arena.player,Vector2(580,530))
	check(found.size()==1,"active query hits existing overlapping hurtbox")
	check(hit.targets(arena.player,Vector2(580,530)).is_empty(),"same attack target deduplicated")
	enemy.mark_time = 4
	arena.player.action = {}
	arena.player.deal_hit(enemy,1.15,true,false,hit)
	var hp = enemy.hp
	check(enemy.bursts==1 and enemy.mark_time==0,"skill consumes mark once")
	hit.next_pass()
	check(hit.targets(arena.player,Vector2(580,530)).size()==1,"wheel return pass gets one new hit")
	enemy.mark_time = 4
	arena.player.deal_hit(enemy,1.15,true,false,hit)
	check(enemy.bursts==1 and hp-enemy.hp==18,"same wheel cannot detonate twice even after remark")
	var player_hp = arena.player.hp
	arena.player.take_damage(8)
	arena.player.take_damage(24)
	check(arena.player.hp==player_hp-8,"target invulnerability rejects simultaneous damage")
	check(not arena.player.try_skill("dash"),"hurt state blocks skill")
	arena.queue_free()
	await get_tree().process_frame
	# Save corruption recovery, using only the isolated verification save.
	Session.commit()
	Session.commit()
	var corrupt = FileAccess.open(Session.save_path,FileAccess.WRITE)
	corrupt.store_string("{corrupt")
	corrupt.close()
	check(Session.load_game() and Session.recovered_backup,"corrupt primary restores valid backup")
	check(Session.profile.level is int,"loaded levels normalize to integers")
	var before_xp = Session.profile.xp
	Session.reward(12,2)
	check(Session.profile.xp==before_xp+12,"reward works after JSON round-trip")
	var main = get_parent()
	main.load_level()
	await get_tree().process_frame
	await get_tree().process_frame
	var icon_ok = true
	for child in main.hud.get_children():
		if child is TextureRect:
			print("ICON ",child.position," size=",child.size," mode=",child.expand_mode)
			icon_ok = icon_ok and child.size.x<=52
	check(icon_ok,"HUD icons respect configured size")
	main.level.player.cooldowns.dash = 3
	var previous_position = main.level.player.position
	main.open_character()
	var previous_cooldown = main.level.player.cooldowns.dash
	await get_tree().create_timer(0.2,true).timeout
	check(main.level.player.position==previous_position and main.level.player.cooldowns.dash==previous_cooldown,"character panel pauses physics and cooldowns")
	main.close_overlay()
	await send_key(KEY_C)
	check(main.panel_open and get_tree().paused,"C input event opens character panel")
	await send_key(KEY_ESCAPE)
	check(not main.panel_open and not get_tree().paused,"Escape input event closes panel")
	await send_key(KEY_ESCAPE)
	check(is_instance_valid(main.overlay) and get_tree().paused,"Escape input event pauses gameplay")
	await send_key(KEY_ESCAPE)
	check(not get_tree().paused,"Escape input event resumes gameplay")
	var attacks_before = main.level.player.attacks_started.size()
	Input.action_press("attack")
	await get_tree().create_timer(0.65).timeout
	Input.action_release("attack")
	check(main.level.player.attacks_started.size()==attacks_before+1,"held attack does not auto-repeat")
	main.discard_level()
	var report = FileAccess.open("res://validation/rules.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failed":failed},"\t"))
	report.close()
	print("RULES: ",checks," checks, ",failed," failures")
	GameAudio.quit_game(0 if failed==0 else 1)

func send_key(code: int) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame
