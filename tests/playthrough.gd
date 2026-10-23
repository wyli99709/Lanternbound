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
		if not replay_run:
			check(Session.profile.materials.spirit_sand>0,"death/retry keeps collected sand")
		if not Session.profile.owned_equipment.has("bamboo_charm"):
			for pickup in arena.pickups:
				if str(pickup.get_script().resource_path).ends_with("charm_pickup.gd"):
					pickup.collect()
					break
		check(Session.learn_wheel() or "lantern_wheel" in Session.profile.learned_skills,"learn wheel from skill panel")
		check(Session.equip("bamboo_charm"),"pick up and equip C-room charm")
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
	var nearest
	var gap = INF
	for enemy in arena.living:
		if not enemy.dead and absf(enemy.position.x-player.position.x)<gap:
			nearest = enemy
			gap = absf(enemy.position.x-player.position.x)
	if not is_instance_valid(nearest):
		pulse("move_right")
		return
	var boss = nearest.group=="boss"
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
			elif player.cooldowns.dash<=0 and (not boss or nearest.mark_time>0):
				pulse("dash")
	elif gap<310 and player.state=="idle" and player.is_on_floor() and player.cooldowns.dash<=0 and not boss:
		pulse("dash")

func final_checks() -> void:
	await snapshot("clear")
	check(Session.has_lamp("level_01") and Session.lamp_count()==1,"Boss lights exactly one lamp")
	check(not Session.profile.owned_equipment.has("bamboo_staff"),"Boss no longer grants equipment")
	check(not Session.all_lamps_lit(),"three-lamp goal not complete after the first level")
	var saved = Session.profile.duplicate(true)
	check(Session.complete_level() and Session.profile==saved,"re-enter completion does not grant again")
	if replay_run:
		check(Session.lamp_count()==1,"full replay does not duplicate the lamp")
		check(Session.profile.level>=initial_level,"full replay grants regular progression")
	check(seen.has("charge") and seen.has("sweep"),"both Boss attacks executed")
	check(avoided.has("charge") and avoided.has("sweep"),"both Boss attacks avoided with ordinary movement and jump")
	check(not DB.level_entry("level_02").enabled,"next level remains disabled")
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
	get_tree().quit(0 if passed else 1)
