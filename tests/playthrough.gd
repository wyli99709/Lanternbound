extends Node

var game
var tick = 0
var time = 0.0
var stage = "boot"
var stage_time = 0.0
var seen: Dictionary = {}
var screenshots: Dictionary = {}
var pre_retry_done = false
var boss_retry_done = false
var results: Array = []
var resume_run = false
var replay_run = false
var last_log = -1
var initial_claims = 0
var initial_level = 1
var desired: Array = []
var avoided: Dictionary = {}
var last_phase = ""
var windup_hp = 0
var boss_instance = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100
	resume_run = "--resume-stage" in OS.get_cmdline_user_args()
	replay_run = "--replay" in OS.get_cmdline_user_args()
	call_deferred("boot")

func boot() -> void:
	await snapshot("menu")
	if resume_run:
		game.continue_game()
		check(Session.profile.level==3 and Session.profile.xp==62,"process restart: level 3, 62 xp")
		check(game.level.cleared.size()==4 and game.level.living.is_empty(),"process restart: cleared rooms do not respawn")
		check(Session.checkpoint.checkpoint_id=="pre_boss_lamp","process restart: lamp checkpoint")
		pre_retry_done = true
		stage = "boss_die"
	elif replay_run:
		game.continue_game()
		initial_claims = Session.profile.first_clear_claims.size()
		initial_level = Session.profile.level
		game.start_run()
		pre_retry_done = true
		boss_retry_done = true
		stage = "fight"
	else:
		game.new_game()
		game.start_run()
		stage = "early_die"
	stage_time = 0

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
	stage_time += delta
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
			print("DRIVE t=",snapped(time,0.1)," stage=",stage," x=",snapped(game.level.player.position.x,1)," hp=",game.level.player.hp," kills=",game.level.total_kills," lvl=",Session.profile.level)
	if game.mode=="dead":
		if stage=="early_die":
			check(Session.committed.profile.level==1,"pre-checkpoint death leaves initial committed profile")
			game.retry()
			check(Session.profile.xp==0 and Session.profile.materials.spirit_sand==0 and game.level.cleared.is_empty(),"pre-checkpoint retry rolls back rewards and rooms together")
			pre_retry_done = true
			stage = "fight"
			stage_time = 0
		elif stage=="boss_die":
			snapshot("boss_death")
			check(game.level.checkpoint_active,"natural Boss death after lamp")
			game.retry()
			check(game.level.cleared.size()==4 and game.level.living.is_empty(),"Boss retry skips all cleared rooms")
			check(game.level.player.hp==Session.stats().hp,"Boss retry heals to checkpoint max HP")
			boss_retry_done = true
			stage = "fight"
			stage_time = 0
		else:
			print("Unexpected combat death")
			finish(false)
		return
	if game.mode=="clear":
		stage = "done"
		release_inputs()
		final_checks.call_deferred()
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
		if boss.phase=="recover" and last_phase=="active" and player.hp==windup_hp and stage!="boss_die":
			avoided[boss.move_name] = true
			print("EVADED ",boss.move_name)
		last_phase = boss.phase
		for move in boss.moves_seen:
			seen[move] = true
		if boss.phase=="windup" and not screenshots.has(boss.move_name):
			screenshots[boss.move_name] = true
			snapshot("boss_"+boss.move_name)
	if stage=="early_die":
		if arena.total_kills==0:
			fight(arena,player)
		elif arena.living.is_empty():
			pulse("move_right")
		else:
			approach(player,arena.living[0].position.x,28)
		return
	if stage=="boss_die":
		if arena.boss_done:
			finish(false)
		elif is_instance_valid(arena.boss):
			approach(player,arena.boss.position.x,30)
		else:
			pulse("move_right")
		return
	if arena.boss_done:
		pulse("move_right")
		return
	if arena.can_rest() and not arena.checkpoint_active:
		check(Session.profile.level>=3,"normal clears unlock level 3 before Boss")
		if not replay_run:
			check(Session.profile.level==3 and Session.profile.xp==62 and Session.profile.materials.spirit_sand==32,"exact normal rewards: 192 xp, 32 sand")
		check(arena.rest(),"explicit lamp transaction")
		var sand = Session.profile.materials.spirit_sand
		arena.rest()
		check(Session.profile.materials.spirit_sand==sand,"repeated lamp interaction gives no extra reward")
		check(Session.learn_wheel(true) or "lantern_wheel" in Session.profile.learned_skills,"learn wheel free at safe lamp")
		check(Session.equip("bamboo_charm",true),"equip guaranteed charm")
		if not replay_run:
			check(Session.enhance("weapon",true),"weapon enhancement 8 sand")
			check(Session.enhance("weapon",true),"weapon enhancement 14 sand")
			check(Session.profile.materials.spirit_sand==10,"enhancement costs exactly 22 total")
		player.hp = Session.stats().hp
		save_checkpoint_and_exit.call_deferred()
		stage = "boot"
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

func save_checkpoint_and_exit() -> void:
	game.open_character()
	await snapshot("lamp_character")
	game.close_overlay()
	await snapshot("lamp_checkpoint")
	check(Session.committed.profile.learned_skills.has("lantern_wheel"),"skill included in committed save")
	if replay_run:
		stage = "fight"
		return
	print("CHECKPOINT_WRITTEN: process will close; next invocation must continue")
	finish(true,"checkpoint")

func final_checks() -> void:
	await snapshot("clear")
	check(Session.profile.first_clear_claims.count("level_01_first_clear")==1,"first-clear claim exists once")
	check(Session.profile.owned_equipment.count("bamboo_staff")==1,"Boss weapon exists once")
	if not replay_run:
		check(Session.profile.level==4 and Session.profile.xp==22 and Session.profile.materials.spirit_sand==25,"Boss grants exactly 80 xp and 15 sand after reload")
	var saved = Session.profile.duplicate(true)
	check(Session.complete_level() and Session.profile==saved,"re-enter completion does not grant again")
	if replay_run:
		check(Session.profile.first_clear_claims.size()==initial_claims,"full replay preserves first-clear claims")
		check(Session.profile.level>=initial_level,"full replay grants regular progression")
	else:
		check(boss_retry_done,"Boss died and retried through death UI")
		check(seen.has("charge") and seen.has("sweep"),"both Boss attacks executed")
	check(avoided.has("charge") and avoided.has("sweep"),"both Boss attacks avoided with ordinary movement and jump")
	check(not DB.level_entry("level_02").enabled,"next level remains disabled")
	game.show_camp()
	await snapshot("camp_after_clear")
	finish(true,"replay" if replay_run else "complete")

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
