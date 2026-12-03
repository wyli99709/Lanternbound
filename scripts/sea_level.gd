extends "res://scripts/level.gd"

const SeaEnemy = preload("res://scripts/sea_enemy.gd")
const SeaArt = preload("res://scripts/sea_art.gd")
const SeaBackgroundMotion = preload("res://scripts/sea_background_motion.gd")
const SeaNavigation = preload("res://scripts/sea_navigation.gd")
var background_motion: SeaBackgroundMotion
var surfaces: Array = []
var decorations: Array = []
var stages: Array = []
var lifts: Array = []
var mechanisms: Array = []
var hazards: Array = []
var current_section = -1
var claimed: Array = []
var spawn_frames: Dictionary = {}
var scenery_chunks: Array = []
var last_draw_usec = 0
var redraw_count = 0
var navigation: SeaNavigation
var navigation_bounds = Vector2.ZERO
var navigation_gates = -1

func _ready() -> void:
	world_width = float(DB.level.world_size[0])
	ensure_procedural_hit_vfx()
	boss_left = float(DB.level.boss.bounds[0])
	boss_right = float(DB.level.boss.bounds[1])
	boss_camera_x = (boss_left+boss_right)*0.5
	bounds = Vector2(0,world_width)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var layer = CanvasLayer.new()
	layer.layer = -10
	var bg = TextureRect.new()
	bg.texture = DB.texture("assets/sea/background.png")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_motion = SeaBackgroundMotion.new()
	background_motion.name = "SeaBackgroundMotion"
	bg.add_child(background_motion)
	layer.add_child(bg)
	add_child(layer)
	actors = Node2D.new()
	shots = Node2D.new()
	gates = Node2D.new()
	add_child(actors)
	add_child(shots)
	add_child(gates)
	stages = DB.level.stages
	build_terrain()
	build_scenery_cache()
	cleared = Session.checkpoint.get("cleared_encounter_ids",[]).duplicate()
	claimed = Session.checkpoint.get("encounter_reward_claims",[]).duplicate()
	boss_done = Session.checkpoint.get("boss_defeated",false)
	victory_finished = boss_done
	# Old safe positions no longer match the redesigned platforms.
	if Session.checkpoint.get("sea_layout_version",0)!=int(DB.level.layout_version):
		var index = mini(cleared.size(),8)
		Session.checkpoint.spawn = stages[index].spawn.duplicate() if index<8 else [boss_left+40,620]
		Session.checkpoint.sea_layout_version = int(DB.level.layout_version)
	if not create_active_player():
		return
	var start = Session.checkpoint.get("spawn",[160,620])
	player.position = Vector2(start[0],start[1])
	actors.add_child(player)
	camera = Camera2D.new()
	camera.position = Vector2(clampf(player.position.x+120,640,world_width-640),360)
	add_child(camera)
	message("沉灯海渊")

func add_surface(rect: Rect2, style: String, one_way: bool=false) -> void:
	var body = wall(rect.get_center(),rect.size,self)
	body.get_child(0).one_way_collision = one_way
	surfaces.append({"rect":rect,"style":style,"one_way":one_way,"body":body})

func build_terrain() -> void:
	wall(Vector2(-20,400),Vector2(40,1600),self)
	wall(Vector2(world_width+20,400),Vector2(40,1600),self)
	for entry in DB.level.surfaces:
		var r = entry.rect
		add_surface(Rect2(r[0],r[1],r[2],r[3]),entry.style,entry.one_way)
	for entry in DB.level.lifts:
		var lift = preload("res://scripts/sea_platform.gd").new()
		lift.lift_id = entry.id
		lift.origin = Vector2(entry.start[0],entry.start[1])
		lift.destination = Vector2(entry.end[0],entry.end[1])
		lift.width = entry.width
		lift.speed = entry.speed
		lift.dwell = entry.dwell
		add_child(lift)
		lifts.append(lift)
	for entry in DB.level.mechanisms:
		var mechanism = preload("res://scripts/sea_mechanism.gd").new()
		mechanism.arena = self
		mechanism.config = entry
		add_child(mechanism)
		mechanisms.append(mechanism)
	for entry in DB.level.get("hazards",[]):
		var hazard = preload("res://scripts/sea_hazard.gd").new()
		hazard.arena = self
		hazard.config = entry
		add_child(hazard)
		hazards.append(hazard)
	for entry in DB.level.decorations:
		decorations.append({"pos":Vector2(entry.pos[0],entry.pos[1]),"style":entry.style,"size":Vector2(entry.size[0],entry.size[1])})

func build_scenery_cache() -> void:
	var chunk_count = ceili(world_width/1450.0)
	for index in chunk_count:
		var chunk = preload("res://scripts/sea_scenery_chunk.gd").new()
		chunk.name = "SeaScenery"+str(index)
		chunk.z_index = -2
		for tile in surfaces:
			if mini(chunk_count-1,int(tile.rect.position.x/1450))==index:
				chunk.surfaces.append(tile)
				chunk.cull_left = minf(chunk.cull_left,tile.rect.position.x)
				chunk.cull_right = maxf(chunk.cull_right,tile.rect.end.x)
		for decor in decorations:
			if mini(chunk_count-1,int(decor.pos.x/1450))==index:
				chunk.decorations.append(decor)
				chunk.cull_left = minf(chunk.cull_left,decor.pos.x-decor.size.x*0.5)
				chunk.cull_right = maxf(chunk.cull_right,decor.pos.x+decor.size.x*0.5)
		chunk.visible = false
		add_child(chunk)
		scenery_chunks.append(chunk)

func update_scenery_visibility() -> void:
	for i in scenery_chunks.size():
		var chunk = scenery_chunks[i]
		var margin = 640.0/camera.zoom.x+90
		chunk.visible = camera.position.x+margin>=chunk.cull_left and camera.position.x-margin<=chunk.cull_right

func surface_y(x: float) -> float:
	var floor_y = 620.0
	# Telegraphed columns grow from the platform beneath the target.
	var best = INF
	for tile in surfaces:
		var r: Rect2 = tile.rect
		if x>=r.position.x and x<=r.end.x and r.position.y>=player.position.y-15 and r.position.y<best:
			best = r.position.y
			floor_y = best
	return floor_y

func environment_current(hero) -> Vector2:
	var current = Vector2.ZERO
	for hazard in hazards: current+=hazard.current_for(hero)
	return current

func enemy_navigation() -> SeaNavigation:
	var closed = 0
	for i in mechanisms.size():
		if not mechanisms[i].opened: closed |= 1 << i
	if navigation==null or navigation_bounds!=bounds or navigation_gates!=closed:
		var obstacles: Array[Rect2] = []
		for mechanism in mechanisms:
			if not mechanism.opened: obstacles.append(mechanism.gate_rect)
		navigation = SeaNavigation.new(surfaces,bounds,obstacles)
		navigation_bounds = bounds
		navigation_gates = closed
	return navigation

func save_landing(index: int) -> void:
	Session.checkpoint.spawn = stages[index].spawn.duplicate() if index<8 else [boss_left+40,620]
	Session.checkpoint.sea_layout_version = int(DB.level.layout_version)
	Session.checkpoint.cleared_encounter_ids = cleared.duplicate()
	Session.checkpoint.encounter_reward_claims = claimed.duplicate()

func camera_framing() -> Dictionary:
	# Frame reachable upper shelves and lower landings before a jump/drop.
	# The extra lower view must not depend on the hero already falling.
	var top = player.position.y-180.0
	var bottom = player.position.y+120.0
	var ahead = Rect2(player.position.x-150 if player.facing>0 else player.position.x-500,-500,650,1800)
	for tile in surfaces:
		var r: Rect2 = tile.rect
		if r.end.x<ahead.position.x or r.position.x>ahead.end.x: continue
		var difference = r.position.y-player.position.y
		if difference>45 and difference<=540:
			bottom = maxf(bottom,r.position.y+70)
		elif difference < -45 and difference >= -260:
			top = minf(top,r.position.y-160)
	var zoom = clampf(590.0/maxf(590,bottom-top),0.88,1.0)
	var half_width = 640.0/zoom
	var center_y = player.position.y-200
	var half_safe_height = 300.0/zoom
	if bottom-top>half_safe_height*2:
		center_y = (top+bottom)*0.5
	else:
		center_y = clampf(center_y,bottom-half_safe_height,top+half_safe_height)
	var center = Vector2(clampf(player.position.x+player.facing*120,half_width,world_width-half_width),clampf(center_y,180,760))
	# Show the destination shore before boarding the long-gap ferry.
	for lift in lifts:
		if lift.lift_id=="ferry" and player.position.x>=lift.origin.x-130 and player.position.x<lift.destination.x+100:
			zoom = 0.88
			center.x = (lift.origin.x+lift.destination.x)*0.5+40
			center.y = maxf(center.y,535)
	return {"position":center,"zoom":Vector2.ONE*zoom}

func _physics_process(delta: float) -> void:
	elapsed+=delta
	if victory_finished:
		update_victory_aftermath(delta)
		update_scenery_visibility()
		return
	if player.dead: return
	if player.position.y>1050:
		player.fall_into_abyss()
		return
	if active.is_empty() and not cutscene_active and not boss_done and not pending_victory:
		for i in 8:
			var id = "sea_"+str(i)
			if not id in cleared and player.position.x>stages[i].trigger_x:
				start_sea_encounter(i)
				break
		if cleared.size()>=8 and player.position.x>=boss_left+15 and not boss_started: start_boss()
	for i in stages.size():
		if player.position.x>=stages[i].span[0] and player.position.x<stages[i].span[1] and current_section!=i:
			current_section = i
	background_motion.at_coral_terrace = player.position.x < stages[0].span[1]
	background_motion.boss_encounter = boss_started and not boss_done
	var framing = camera_framing()
	camera.position = camera.position.lerp(framing.position,minf(1,delta*5))
	camera.zoom = camera.zoom.lerp(framing.zoom,minf(1,delta*3))
	update_scenery_visibility()
	shake = maxf(0,shake-delta*15)
	camera.offset = Vector2(sin(elapsed*83),cos(elapsed*72))*shake if shake_enabled else Vector2.ZERO
	queue_redraw()

func start_sea_encounter(index: int) -> void:
	active = {"id":"sea_"+str(index),"index":index}
	save_landing(index)
	var stage = stages[index]
	lock_bounds(Vector2(stage.bounds[0],stage.bounds[1]))
	for entry in stage.enemies:
		var id = active.id+"_"+str(entry.get("id",entry.kind))
		if id in claimed: continue
		var enemy = spawn_sea_enemy(entry.kind,Vector2(entry.position[0],entry.position[1]))
		enemy.reward_id = id
	spawn_frames[active.id] = Engine.get_physics_frames()
	message(stage.name+" · 潮卫来袭")
	if living.is_empty(): finish_stage.call_deferred()

func spawn_sea_enemy(type: String, pos: Vector2):
	var enemy = SeaEnemy.new()
	enemy.kind = type
	enemy.arena = self
	enemy.position = pos
	actors.add_child(enemy)
	living.append(enemy)
	return enemy

func start_boss() -> void:
	if boss_started: return
	boss_started = true
	active = {"id":"sea_boss"}
	save_landing(8)
	lock_bounds(Vector2(boss_left,boss_right))
	player.hp = Session.stats().hp
	player.velocity = Vector2.ZERO
	SeaEnemy.Motion.warm_up()
	SeaEnemy.DragonFx.Art.warm_up()
	boss_dialogue_pending = true
	dialogue_requested.emit(DB.level.boss.dialogue)

func begin_boss_fight() -> void:
	if is_instance_valid(boss) or boss_done: return
	boss_dialogue_pending = false
	boss = spawn_sea_enemy("dragon",Vector2(DB.level.boss.spawn[0],DB.level.boss.spawn[1]))
	message("沉灯螭龙 · 守灯者苏醒")

func enemy_defeated(enemy) -> void:
	living.erase(enemy)
	total_kills+=1
	if enemy.group=="boss":
		boss_moves = enemy.moves_seen.duplicate()
		clear_shots()
		victory_boss_position = enemy.global_position
		begin_victory_cutscene.call_deferred()
		return
	if not enemy.reward_id in claimed:
		claimed.append(enemy.reward_id)
		Session.checkpoint.encounter_reward_claims = claimed.duplicate()
		var old = Session.profile.level
		var hp_gain = Session.reward(int(enemy.config.xp),int(enemy.config.sand))
		player.hp = mini(Session.stats().hp,player.hp+hp_gain)
		popup(enemy.position+Vector2(0,-170),"灵砂 +%d" % enemy.config.sand,Color("e6d58a"))
		if Session.profile.level>old:
			var tip := ""
			var cid := Session.character_id()
			if Session.supports_equipment() and Session.profile.level == 4:
				tip = "四级可免费学习 O %s，按 V 打开技能修习。" % str(DB.skill_def(cid, "tidal_spin").get("name", "回潮舞"))
			message("升至%d级！%s" % [Session.profile.level, tip])
	if living.is_empty(): finish_stage.call_deferred()

func finish_stage() -> void:
	if active.is_empty(): return
	clear_shots()
	if not active.id in cleared: cleared.append(active.id)
	Session.checkpoint.cleared_encounter_ids = cleared.duplicate()
	Session.checkpoint.encounter_reward_claims = claimed.duplicate()
	# This bonus is claimed together with the stage, never once per retry.
	Session.add_sand(5)
	active = {}
	clear_gates()
	message("潮障消退")

func begin_victory_cutscene() -> void:
	super.begin_victory_cutscene()

func finish_victory_cutscene() -> void:
	if victory_finished: return
	cutscene_active = false
	if not Session.complete_level():
		pending_victory = true
		victory_save_failed.emit()
		return
	pending_victory = false
	boss_done = true
	victory_finished = true
	active = {}
	background_motion.boss_encounter = false
	clear_gates()
	victory_ready.emit()

func objective_text() -> String:
	if cutscene_active: return "正在记录通关成绩"
	if active.get("id","")=="sea_boss": return "寻破绽 · 夺回海渊灯"
	var name_ = stages[current_section].name if current_section>=0 else "珊瑚阶地"
	return "%s  ·  潮卫 %d / 8" % [name_,mini(cleared.size(),8)]

func _draw() -> void:
	var draw_started = Time.get_ticks_usec()
	var visible_range = 700.0 / camera.zoom.x if camera != null else INF
	var opacity = 0.22 * lerpf(0.45, 1.0, background_motion.activity)
	for i in 72:
		var y = fposmod(i * 131 - elapsed * (12 + i % 5 * 6), 1000.0)
		var drift = (1000.0 - y) * 0.095 + sin(elapsed * 0.68 + i * 0.71) * 7.0
		var x = fposmod(i * 227 + drift, world_width)
		if camera != null and absf(x - camera.position.x) > visible_range:
			continue
		var fade = smoothstep(0.0, 55.0, minf(y, 1000.0 - y))
		draw_arc(Vector2(x, y), 2 + i % 4, 0, TAU, 8, Color(0.7, 0.95, 1, opacity * fade), 1, false)
	last_draw_usec = Time.get_ticks_usec()-draw_started
	redraw_count+=1
