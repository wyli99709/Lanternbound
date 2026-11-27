extends Node

var game
var tick = 0
var time = 0.0
var stage = "boot"
var seen: Dictionary = {}
var screenshots: Dictionary = {}
var results: Array = []
var replay_run = false
var clean_run = false
var last_log = -1
var initial_claims = 0
var initial_level = 1
var desired: Array = []
var avoided: Dictionary = {}
var last_phase = ""
var windup_hp = 0
var boss_instance = 0
var lamp_prep_done = false
var dialogue_seen = false
var next_dialogue_advance = 0.0
var ascent_deck := Rect2()
var ascent_airborne := false
var ascent_double := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100
	replay_run = "--replay" in OS.get_cmdline_user_args()
	clean_run = "--clean" in OS.get_cmdline_user_args()
	call_deferred("boot")

func boot() -> void:
	await snapshot("menu")
	if replay_run:
		initial_claims = Session.profile.first_clear_claims.size()
		initial_level = Session.profile.level
		game.start_run()
		stage = "fight"
	elif clean_run:
		game.new_game()
		game.start_run()
		stage = "fight"
	else:
		game.new_game()
		game.start_run()
		stage = "early_die"

func check(condition: bool, label: String) -> void:
	results.append({"check":label,"passed":condition})
	print("PASS " if condition else "FAIL ",label)
	if not condition:
		finish(false)

func pulse(action: String) -> void:
	if not action in desired:
		desired.append(action)

func release_inputs() -> void:
	desired.clear()

func _process(_delta: float) -> void:
	for action in DB.combat.input:
		if action in desired:
			if not Input.is_action_pressed(action):
				Input.action_press(action)
		elif Input.is_action_pressed(action):
			Input.action_release(action)

func _physics_process(delta: float) -> void:
	tick += 1
	time += delta
	release_inputs()
	if stage=="boot" or stage=="done":
		return
	if time>480:
		print("TIMEOUT at ",stage)
		finish(false)
		return
	if int(time/10)!=last_log:
		last_log = int(time/10)
		if is_instance_valid(game.level):
			print("DRIVE t=",snapped(time,0.1)," stage=",stage," x=",snapped(game.level.player.position.x,1)," hp=",game.level.player.hp," kills=",game.level.total_kills," lvl=",Session.profile.level," sand=",Session.profile.materials.spirit_sand)
	if game.mode=="dead":
		if stage=="early_die":
			check(Session.profile.xp>0 or Session.profile.materials.spirit_sand>0,"death keeps collected xp/sand")
			var kept_xp = Session.profile.xp
			var kept_sand = Session.profile.materials.spirit_sand
			game.retry()
			check(Session.profile.xp==kept_xp and Session.profile.materials.spirit_sand==kept_sand,"retry keeps xp/sand")
			check(Session.profile.learned_skills.has("dash") and game.level.cleared.is_empty(),"retry restarts level state, keeps profile")
			check(game.level.player.position.x<300,"retry starts at the mountain path entrance")
			stage = "fight"
		else:
			print("Unexpected combat death")
			finish(false)
		return
	if game.mode=="clear":
		stage = "done"
		release_inputs()
		final_checks.call_deferred()
		return
	if game.mode in ["finishing","portal_entering"]:
		release_inputs()
		return
	if game.mode == "play" and is_instance_valid(game.level) and game.level.victory_finished:
		release_inputs()
		var portal = game.level.exit_portal
		if is_instance_valid(portal):
			var distance = portal.position.x-game.level.player.position.x
			if absf(distance) > 55:
				Input.action_press("move_right" if distance > 0 else "move_left")
			elif portal.can_enter():
				var enter = InputEventKey.new()
				enter.keycode = KEY_W
				enter.physical_keycode = KEY_W
				enter.pressed = true
				Input.parse_input_event(enter)
				var released = enter.duplicate()
				released.pressed = false
				Input.parse_input_event(released)
		return
	if game.dialogue_open:
		if not dialogue_seen:
			dialogue_seen = true
			check(game.dialogue_lines.size()==8,"Boss dialogue has eight alternating lines")
			check(game.dialogue_speaker.text=="竹甲守卫" and "灯台重地" in game.dialogue_body.text,"dialogue starts with the guardian warning")
			snapshot("boss_dialogue")
		if time>=next_dialogue_advance:
			var press = InputEventKey.new()
			press.keycode = KEY_SPACE
			press.physical_keycode = KEY_SPACE
			press.pressed = true
			Input.parse_input_event(press)
			var release_event = press.duplicate()
			release_event.pressed = false
			Input.parse_input_event(release_event)
			next_dialogue_advance = time+0.25
		return
	if not is_instance_valid(game.level) or get_tree().paused:
		return
	var arena = game.level
	var player = arena.player
	if is_instance_valid(arena.boss) and not arena.boss.dead:
		var boss = arena.boss
		if boss_instance!=boss.get_instance_id():
			boss_instance = boss.get_instance_id()
			last_phase = ""
		if boss.phase=="windup" and last_phase!="windup":
			windup_hp = player.hp
		if boss.phase=="recover" and last_phase=="active" and player.hp==windup_hp:
			avoided[boss.move_name] = true
			print("EVADED ",boss.move_name)
		last_phase = boss.phase
		for move in boss.moves_seen:
			seen[move] = true
		if boss.phase=="windup" and not screenshots.has(boss.move_name):
			screenshots[boss.move_name] = true
			snapshot("boss_"+boss.move_name)
	if not lamp_prep_done and "encounter_c" in arena.cleared:
		check(Session.profile.level>=3,"normal clears unlock level 3 before Boss")
		if clean_run:
			var budget: Dictionary = DB.level.expected_rewards_before_boss
			check(arena.total_kills==budget.wood_puppets+budget.lantern_moths,"both layers cleared in all rooms")
			check(Session.profile.level==budget.level and Session.profile.xp==budget.current_level_xp,"clean route reaches Boss at the expected level and XP")
			var sand := int(Session.profile.materials.spirit_sand)
			for pickup in arena.pickups:
				sand += int(pickup.value)
			check(sand==budget.sand,"all expected sand was collected or remains on the terrain")
		if not replay_run:
			check(Session.profile.materials.spirit_sand>0,"death/retry keeps collected sand")
		check(not Session.profile.owned_equipment.has("bamboo_charm"),"C room grants no equipment")
		check(Session.learn_wheel() or "lantern_wheel" in Session.profile.learned_skills,"learn wheel from skill panel")

		# 途中可学习/升级技能；不能强化装备（强化只在营地）。沙不够时只学技能。
		if not replay_run:
			if Session.profile.materials.spirit_sand>=10:
				Session.upgrade_skill("dash")
			if Session.profile.materials.spirit_sand>=10:
				Session.upgrade_skill("lantern_wheel")
		lamp_prep_done = true
	if arena.boss_done:
		pulse("move_right")
		return
	if stage=="early_die":
		if arena.total_kills==0:
			fight(arena,player)
		elif arena.living.is_empty():
			pulse("move_right")
		else:
			approach(player,arena.living[0].position.x,28)
		return
	if arena.total_kills==0:
		fight(arena,player)
		return
	fight(arena,player)

func approach(player, x: float, distance: float) -> void:
	var dx = x-player.position.x
	if absf(dx)>distance:
		pulse("move_right" if dx>0 else "move_left")
	elif int(sign(dx))!=player.facing and absf(dx)>1:
		pulse("move_right" if dx>0 else "move_left")

func fight(arena, player) -> void:
	if follow_ascent(player):
		return
	var nearest
	var best = INF
	for enemy in arena.living:
		var score := absf(enemy.position.x-player.position.x)+3.0*maxf(0.0,absf(enemy.position.y-player.position.y)-75.0)
		if not enemy.dead and score<best:
			nearest = enemy
			best = score
	if not is_instance_valid(nearest):
		pulse("move_right")
		return
	var gap := absf(nearest.position.x-player.position.x)
	var boss = nearest.group=="boss"
	if not boss and change_height(arena,player,nearest,gap):
		return
	if boss and nearest.move_name=="charge" and nearest.phase in ["windup","active"]:
		if gap<350:
			pulse("move_left" if nearest.position.x>player.position.x else "move_right")
		return
	approach(player,nearest.position.x,78 if boss else 55)
	if boss and nearest.phase in ["windup","active"]:
		if nearest.phase=="windup" and nearest.phase_time<0.36 and player.state=="idle" and player.is_on_floor():
			pulse("jump")
		if player.position.y<550 and tick%4==0:
			pulse("attack")
		return
	if gap<145:
		if tick%4==0:
			pulse("attack")
		if player.state=="idle" and player.is_on_floor():
			if "lantern_wheel" in Session.profile.learned_skills and player.cooldowns.lantern_wheel<=0:
				pulse("lantern_wheel")
			elif player.position.y>=590 and player.cooldowns.dash<=0 and (not boss or nearest.mark_time>0):
				pulse("dash")
	elif gap<310 and player.position.y>=590 and player.state=="idle" and player.is_on_floor() and player.cooldowns.dash<=0 and not boss:
		pulse("dash")

func follow_ascent(player) -> bool:
	if not ascent_deck.has_area():
		return false
	if player.is_on_floor() and ascent_airborne:
		ascent_deck = Rect2()
		ascent_airborne = false
		return false
	var x := clampf(player.position.x,ascent_deck.position.x+32.0,ascent_deck.end.x-32.0)
	approach(player,x,8.0)
	if player.is_on_floor():
		if player.state=="idle":
			pulse("jump")
	else:
		ascent_airborne = true
		if ascent_double and player.jump_count==1 and player.velocity.y>=-250.0:
			pulse("jump")
	return true

func change_height(arena, player, enemy, gap: float) -> bool:
	var deck: Rect2 = enemy.guard_deck
	if deck.has_area() and absf(enemy.position.y-deck.position.y)<5.0 and player.is_on_floor():
		var on_target: bool = absf(player.position.y-deck.position.y)<5.0 and player.position.x>=deck.position.x-10.0 and player.position.x<=deck.end.x+10.0
		if not on_target:
			var destination := deck
			if player.position.y-deck.position.y>240.0:
				var closest := INF
				for step: Rect2 in arena.terrain.decks.values():
					var distance := absf(step.get_center().x-deck.get_center().x)
					if step.position.y>deck.position.y+120.0 and distance<closest:
						closest = distance
						destination = step
			var x := clampf(player.position.x,destination.position.x+32.0,destination.end.x-32.0)
			var rise: float = player.position.y-destination.position.y
			var launch_distance := 195.0 if rise>138.0 else (175.0 if rise<40.0 else 135.0)
			approach(player,x,8.0)
			if absf(x-player.position.x)<launch_distance and player.state=="idle":
				ascent_deck = destination
				ascent_double = rise>138.0
				pulse("jump")
			return true
	if player.is_on_floor() and enemy.position.y>player.position.y+42.0:
		for support: Rect2 in arena.terrain.decks.values():
			if absf(player.position.y-support.position.y)<2.0 and player.position.x>support.position.x-20.0 and player.position.x<support.end.x+20.0:
				pulse("move_left" if player.position.x<support.get_center().x else "move_right")
				return true
	if enemy.group=="moth" and player.position.y>enemy.position.y+125.0:
		approach(player,enemy.position.x,65.0)
		if gap<125.0 and player.is_on_floor() and player.state=="idle":
			pulse("jump")
		return true
	return false

func final_checks() -> void:
	await snapshot("clear")
	check(Session.has_cleared("level_01"),"Boss records the first chapter clear")
	if not Session.quest_claimed("level_01"):
		check(Session.claim_quest("level_01"),"claim the first chapter task reward")
	check(Session.has_lamp("level_01") and Session.lamp_count()==1,"task reward grants exactly one lamp")
	check(not Session.profile.owned_equipment.has("bamboo_staff"),"Boss no longer grants equipment")
	check(not Session.all_lamps_lit(),"three-lamp goal not complete after the first level")
	var saved = Session.profile.duplicate(true)
	check(Session.complete_level() and Session.profile==saved,"re-enter completion does not grant again")
	if replay_run:
		check(Session.lamp_count()==1,"full replay does not duplicate the lamp")
		check(Session.profile.level>=initial_level,"full replay grants regular progression")
	check(seen.has("charge") and seen.has("sweep"),"both Boss attacks executed")
	check(avoided.has("charge") and avoided.has("sweep"),"both Boss attacks avoided with ordinary movement and jump")
	check(DB.level_enterable("level_02",Session.profile),"first clear opens undersea second level")
	game.show_camp()
	await snapshot("camp_after_clear")
	finish(true,"replay" if replay_run else ("clean" if clean_run else "complete"))

func snapshot(id: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://validation/"+("replay_" if replay_run else "")+id+".png")

func finish(passed: bool, suffix: String="failed") -> void:
	stage = "done"
	release_inputs()
	var file = FileAccess.open("res://validation/playthrough_"+suffix+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":passed,"elapsed_game_seconds":time,"checks":results,"boss_moves":seen,"boss_attacks_avoided":avoided,"profile":Session.profile},"\t"))
	file.close()
	print("PLAYTHROUGH ",suffix," ","PASS" if passed else "FAIL")
	get_tree().paused = false
	GameAudio.quit_game(0 if passed else 1)
