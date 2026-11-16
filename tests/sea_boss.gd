extends Node
var game

func _ready() -> void:
	seed(73)
	await get_tree().process_frame
	await get_tree().process_frame
	var level = game.level
	Session.profile.level = 7
	Session.profile.enhancement_levels = {"weapon":2,"charm":2}
	Session.profile.skill_levels = {"dash":2,"lantern_wheel":2,"tidal_spin":2}
	Session.profile.equipped.weapon = "mist_staff"
	if not "mist_staff" in Session.profile.owned_equipment: Session.profile.owned_equipment.append("mist_staff")
	Session.commit()
	# Boss arena fixture only; after setup all movement, attack and skill use is input.
	level.player.hp = Session.stats().hp
	level.player.position = Vector2(14620,620)
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	level.active = {"id":"sea_boss"}
	level.lock_bounds(Vector2(14320,15500))
	level.begin_boss_fight()
	var hero = level.player
	var boss = level.boss
	var reflections = 0
	var passed = false
	for tick in 18000:
		for action in ["move_left","move_right","jump","attack","dash","lantern_wheel","tidal_spin"]: Input.action_release(action)
		if hero.dead:
			print("BOSS INPUT death hp=",hero.hp," boss=",boss.hp," tick=",tick," moves=",boss.moves_seen)
			break
		if boss.dead:
			passed = true
			print("BOSS INPUT PASS hp=",hero.hp," tick=",tick," moves=",boss.moves_seen," reflections=",reflections)
			break
		var dx = boss.position.x-hero.position.x
		var move = signf(dx)
		if boss.state=="windup" and boss.move_name=="wave" and boss.timer<0.3 and hero.is_on_floor(): Input.action_press("jump")
		if boss.state=="windup" and boss.move_name=="jet" and hero.is_on_floor(): Input.action_press("jump")
		for shot in level.shots.get_children():
			if not "kind" in shot: continue
			if shot.kind=="column" and shot.clock<shot.warning and absf(shot.position.x-hero.position.x)<100:
				move = -1 if hero.position.x<shot.position.x else 1
			if shot.kind=="wave" and absf(shot.position.x-hero.position.x)<180 and hero.is_on_floor(): Input.action_press("jump")
			if shot.kind=="pearl" and not shot.reflected and shot.position.distance_to(hero.position+Vector2(0,-70))<235:
				if hero.cooldowns.tidal_spin<=0 and hero.state=="idle":
					Input.action_press("tidal_spin")
					reflections+=1
				elif hero.is_on_floor(): Input.action_press("jump")
		if absf(dx)<85: move = 0
		if move!=0: Input.action_press("move_right" if move>0 else "move_left")
		if absf(dx)<145 and tick%20==0: Input.action_press("attack")
		if absf(dx)<380 and absf(dx)>110 and hero.cooldowns.lantern_wheel<=0 and hero.state=="idle": Input.action_press("lantern_wheel")
		if absf(dx)<155 and hero.cooldowns.tidal_spin<=0 and hero.state=="idle" and boss.state=="recover": Input.action_press("tidal_spin")
		if absf(dx)>150 and absf(dx)<330 and hero.cooldowns.dash<=0 and hero.is_on_floor() and boss.state=="recover": Input.action_press("dash")
		if tick%1200==0: print("BOSS INPUT ",tick," hero=",hero.hp," boss=",boss.hp," pos=",hero.position)
		await get_tree().physics_frame
	for action in DB.combat.input: Input.action_release(action)
	GameAudio.quit_game(0 if passed else 1)
