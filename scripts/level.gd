extends Node2D

const Enemy = preload("res://scripts/enemy.gd")
const MountainTerrain = preload("res://scripts/mountain_terrain.gd")
const Projectile = preload("res://scripts/projectile.gd")
const SandPickup = preload("res://scripts/sand_pickup.gd")
const ProceduralHitVFX = preload("res://scripts/procedural_hit_vfx.gd")
signal died
signal finished
signal notice(text: String)
signal dialogue_requested(lines: Array)
signal victory_started
signal victory_save_failed
signal victory_ready
var player
var camera: Camera2D
var actors: Node2D
var shots: Node2D
var procedural_hit_vfx: ProceduralHitVFX
var combat_hud_fx: Node2D
var gates: Node2D
var terrain: MountainTerrain
var cleared: Array = []
var bounds = Vector2(0,5120)
var active: Dictionary = {}
var wave = 0
var living: Array = []
var pickups: Array = []
var last_enemy_position := Vector2.ZERO
var boss
var boss_done = false
var boss_started = false
var boss_dialogue_pending = false
var victory_finished = false
var cutscene_active = false
var victory_root: Node2D
var victory_tween: Tween
var victory_boss_position := Vector2.ZERO
var victory_scroll_delay := 0.0
var popup_outline := Color.TRANSPARENT
var shake = 0.0
var shake_enabled = true
var elapsed = 0.0
var total_kills = 0
var boss_moves: Dictionary = {}
var prototype = false
var pending_victory = false
var exit_portal: Node2D

var world_width := 5120.0
var safe_shrine_x := 3280.0
var restored_shrine_x := 4820.0
var boss_left := 3480.0
var boss_right := 4760.0
var boss_camera_x := 4120.0
var exit_x := 4990.0
var lamp_notice_shown := false
var water_notice_shown := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	ensure_procedural_hit_vfx()
	world_width = float(DB.level.world_size[0])
	safe_shrine_x = float(DB.level.checkpoint.position[0])
	restored_shrine_x = float(DB.level.restored_shrine.position[0])
	boss_left = float(DB.level.boss.bounds[0])
	boss_right = float(DB.level.boss.bounds[1])
	boss_camera_x = (boss_left+boss_right)*0.5
	exit_x = float(DB.level.exit.position[0])
	bounds = Vector2(0,world_width)

	var background_layer = CanvasLayer.new()
	background_layer.name = "LevelBackground"
	background_layer.layer = -10
	var background = preload("res://scripts/bamboo_background.gd").new()
	background.name = "LivingBamboo"
	background.texture = DB.texture(DB.level.background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_layer.add_child(background)
	add_child(background_layer)
	terrain = MountainTerrain.new()
	add_child(terrain)
	wall(Vector2(-20,360),Vector2(40,1440),self)
	wall(Vector2(world_width+20,360),Vector2(40,1440),self)
	for x in [safe_shrine_x,restored_shrine_x]:
		var shrine = Sprite2D.new()
		shrine.texture = DB.texture("assets/environment/lantern_shrine.png")
		shrine.position = Vector2(x,492)
		shrine.scale = Vector2.ONE*0.5
		shrine.modulate = Color(0.65,0.72,0.65) if x==restored_shrine_x else Color.WHITE
		shrine.name = "RestoredShrine" if x==restored_shrine_x else "SafeShrine"
		add_child(shrine)
	actors = Node2D.new()
	add_child(actors)
	shots = Node2D.new()
	add_child(shots)
	gates = Node2D.new()
	add_child(gates)
	cleared = Session.checkpoint.get("cleared_encounter_ids",[]).duplicate()
	boss_done = Session.checkpoint.get("boss_defeated",false)
	victory_finished = boss_done
	if not create_active_player():
		return
	player.floor_snap_length = 5.0
	var spawn = Session.checkpoint.get("spawn",[160,620])
	player.position = Vector2(spawn[0],spawn[1])
	actors.add_child(player)
	camera = Camera2D.new()
	camera.position = Vector2(640,360)
	camera.position_smoothing_enabled = false
	add_child(camera)
	if prototype:
		cleared.clear()
		player.position = Vector2(160,620)
	message(DB.character_def(Session.character_id()).get("field_hint", "A/D 移动，K 二段跳，J 普攻。"))

func create_active_player() -> bool:
	player = DB.create_player(Session.character_id())
	if not is_instance_valid(player):
		set_physics_process(false)
		return false
	player.arena = self
	return true

func ensure_procedural_hit_vfx() -> void:
	if is_instance_valid(procedural_hit_vfx):
		return
	procedural_hit_vfx = ProceduralHitVFX.new()
	procedural_hit_vfx.name = "ProceduralHitVFX"
	add_child(procedural_hit_vfx)

func wall(pos: Vector2, size: Vector2, parent: Node) -> StaticBody2D:
	var body = StaticBody2D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var shape = CollisionShape2D.new()
	var rectangle = RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	body.add_child(shape)
	parent.add_child(body)
	return body

func _physics_process(delta: float) -> void:
	elapsed += delta
	if victory_finished:
		update_victory_aftermath(delta)
		return
	if player.dead:
		return
	if not water_notice_shown and player.is_on_floor() and ground_walk_scale(player.global_position)<1.0:
		water_notice_shown = true
		message("浅水减慢脚步 · K 跳离水面，踩上干地即恢复")
	if active.is_empty() and not pending_victory:
		for encounter in DB.level.encounters:
			if prototype and encounter.id!="tutorial":
				continue
			if not encounter.id in cleared and player.position.x>=encounter.trigger_x and prerequisites(encounter.requires_encounters):
				start_encounter(encounter)
				break
		if not prototype and not boss_done and player.position.x>=DB.level.boss.trigger_x and prerequisites(["encounter_c"]):
			start_boss()
	# 灯台只作为 Boss 前的场景提示，不存档、不回血、不打开面板。
	if not lamp_notice_shown and "encounter_c" in cleared and player.position.x>safe_shrine_x-260.0:
		lamp_notice_shown = true
		message("灯台已亮 · 前方竹甲守卫即将出现。")
	update_camera(delta)
	shake = maxf(0,shake-delta*15)
	camera.offset = Vector2(sin(elapsed*84),cos(elapsed*72))*shake if shake_enabled else Vector2.ZERO
	queue_redraw()

func update_camera(delta: float) -> void:
	if active.get("id","")=="boss_01":
		camera.position = Vector2(boss_camera_x,360.0)
		return
	var x := clampf(player.position.x,640.0,world_width-640.0)
	var target_y := 360.0
	if DB.level.camera.get("vertical_follow",false):
		var creek_start := terrain.water_surfaces[0].position.x
		var blend_in := smoothstep(creek_start-200.0,creek_start-20.0,player.position.x)
		var blend_out := 1.0-smoothstep(safe_shrine_x-510.0,safe_shrine_x-100.0,player.position.x)
		var height := clampf((float(DB.level.floor_y)-player.position.y)/270.0,0.0,1.0)
		var terrain_y := lerpf(416.0,380.0,height)-maxf(0.0,255.0-player.position.y)*0.76
		target_y = lerpf(target_y,terrain_y,blend_in*blend_out)
	camera.position = Vector2(x,lerpf(camera.position.y,target_y,1.0-exp(-8.0*delta)))

func ground_walk_scale(feet: Vector2) -> float:
	return terrain.walk_scale_at(feet) if terrain!=null else 1.0

func prerequisites(ids: Array) -> bool:
	for id in ids:
		if not id in cleared:
			return false
	return true

func start_encounter(encounter: Dictionary) -> void:
	active = encounter
	wave = 0
	lock_bounds(Vector2(encounter.bounds[0],encounter.bounds[1]))
	spawn_wave()
	if encounter.id=="tutorial":
		message(DB.character_def(Session.character_id()).get("combat_hint", "J 普攻，K 二段跳。"))
	else:
		message(encounter.get("notice","竹影扰动 · 清理机关后前路开放"))

func lock_bounds(value: Vector2) -> void:
	clear_gates()
	bounds = value
	player.position.x = clampf(player.position.x,bounds.x+45,bounds.y-45)
	add_gate(bounds.x)
	add_gate(bounds.y)

## 战斗区域仅保留不可见碰撞，不生成竹栅、雾墙或封印图标。
func add_gate(x: float) -> void:
	wall(Vector2(x,300),Vector2(20,1200),gates)

func clear_gates() -> void:
	for child in gates.get_children():
		child.queue_free()
	bounds = Vector2(0,world_width)

func spawn_enemy(kind: String, pos: Vector2, override_hp: int=0, guard_deck := Rect2()):
	var enemy = (DB.resource(DB.enemies[kind].scene_path) as PackedScene).instantiate()
	enemy.enemy_type = kind
	enemy.arena = self
	enemy.position = pos
	enemy.guard_deck = guard_deck
	if override_hp>0:
		enemy.hp = override_hp
	actors.add_child(enemy)
	living.append(enemy)
	return enemy

func spawn_wave() -> void:
	for entry in active.waves[wave]:
		var deck: Rect2 = terrain.decks.get(entry.get("platform",""),Rect2())
		spawn_enemy(entry.type,Vector2(entry.position[0],entry.position[1]),int(entry.get("hp_override",0)),deck)

func start_boss() -> void:
	if boss_started:
		return
	boss_started = true
	active = {"id":"boss_01"}
	lock_bounds(Vector2(boss_left,boss_right))
	player.position.x = maxf(player.position.x,float(DB.level.boss.player_entry_min_x))
	request_boss_dialogue()

func request_boss_dialogue() -> void:
	var lines: Array = DB.level.get("boss", {}).get("dialogue", [])
	if lines.is_empty() or not dialogue_requested.has_connections():
		begin_boss_fight()
		return
	boss_dialogue_pending = true
	dialogue_requested.emit(lines)

func begin_boss_fight() -> void:
	if boss_done or is_instance_valid(boss):
		return
	boss_dialogue_pending = false
	boss = spawn_enemy(DB.level.boss.type,Vector2(DB.level.boss.spawn[0],DB.level.boss.spawn[1]))
	message("竹甲守卫举杖拦路 · 战斗开始")

func enemy_defeated(enemy) -> void:
	living.erase(enemy)
	total_kills += 1
	last_enemy_position = enemy.global_position
	if enemy.group=="boss":
		boss_moves = enemy.moves_seen.duplicate()
		clear_shots()
		victory_boss_position = enemy.global_position
		pending_victory = false
		begin_victory_cutscene.call_deferred()
		return
	var old_level = Session.profile.level
	# 经验仍然即时结算；灵砂以地面掉落物形式存在，接触后才计入数量。
	var xp_gain = int(enemy.config.xp)
	var sand_gain = int(enemy.config.sand)
	player.hp = mini(player.hp+Session.reward(xp_gain,0),Session.stats().hp)
	spawn_sand_pickup(enemy.global_position,sand_gain)
	drop_effect(enemy.global_position)
	if Session.profile.level>old_level:
		var tip := ""
		var cid := Session.character_id()
		if Session.supports_equipment():
			if Session.profile.level == 2:
				tip = "第三击留下%s，再用灵技引爆。" % str(DB.lamp_mark_def(cid).get("name", "灯印"))
			elif Session.profile.level == 3:
				tip = "%s已可学习，按 V 打开技能面板修习。" % str(DB.skill_def(cid, "lantern_wheel").get("name", "回灯轮"))
			elif Session.profile.level == 4:
				tip = "%s已可学习，按 V 打开技能面板修习。" % str(DB.skill_def(cid, "tidal_spin").get("name", "回潮舞"))
			elif Session.profile.level == 6:
				tip = "%s已可学习，按 V 打开技能面板修习。" % str(DB.skill_def(cid, "sunfall").get("name", "坠日斩"))
		message("升至 %d 级！%s" % [Session.profile.level, tip])
	if living.is_empty():
		advance_wave.call_deferred()

func spawn_sand_pickup(pos: Vector2, amount: int) -> void:
	if amount<=0:
		return
	var pickup = SandPickup.new()
	pickup.arena = self
	pickup.player = player
	pickup.value = amount
	var bottom := Vector2(pos.x,DB.level.world_size[1]+60.0)
	var query := PhysicsRayQueryParameters2D.create(pos-Vector2(0,3),bottom,1)
	var support := get_world_2d().direct_space_state.intersect_ray(query)
	pickup.position = support.get("position",Vector2(pos.x,DB.level.floor_y))
	pickups.append(pickup)
	add_child(pickup)

func advance_wave() -> void:
	clear_shots()
	wave += 1
	if wave<active.waves.size():
		spawn_wave()
		message("第二波 · 清理地面与竹台上的敌人")
	else:
		cleared.append(active.id)
		active = {}
		clear_gates()
		message("山门已开 · 左右均可通行")

func begin_victory_cutscene() -> void:
	if cutscene_active or victory_finished:
		return
	cutscene_active = true
	pending_victory = false
	clear_shots()
	player.clear_action(true)
	player.run_rig.hide()
	player.sprite.show()
	player.visual.show()
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	victory_started.emit()

func skip_victory_cutscene() -> void:
	# W belongs exclusively to the nearby portal after the final-blow sequence.
	pass

func finish_victory_cutscene() -> void:
	if victory_finished:
		return
	cutscene_active = false
	victory_tween = null
	if not Session.complete_level():
		pending_victory = true
		message(Session.save_error+" 存档失败，请检查写入权限。")
		victory_save_failed.emit()
		return
	pending_victory = false
	boss_done = true
	cleared.append("boss_01")
	active = {}
	clear_gates()
	get_node("RestoredShrine").modulate = Color.WHITE
	victory_finished = true
	victory_ready.emit()

func victory_exit_position() -> Vector2:
	return Vector2(boss_right-190.0,float(DB.level.floor_y))

func victory_walk_bounds() -> Vector2:
	return Vector2(boss_left+35,boss_right-35)

func enable_victory_exploration() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_physics_process(true)
	actors.process_mode = Node.PROCESS_MODE_INHERIT
	clear_shots()
	for actor in actors.get_children():
		if actor != player:
			actor.queue_free()
	for child in get_children():
		if child is Label:
			child.queue_free()
	living.clear()
	boss = null
	active = {}
	bounds = victory_walk_bounds()
	if not is_instance_valid(exit_portal):
		exit_portal = preload("res://scripts/victory_portal.gd").new()
		exit_portal.player = player
		exit_portal.position = victory_exit_position()
		add_child(exit_portal)
	player.clear_action(true)
	player.run_rig.hide()
	player.sprite.show()
	player.visual.show()
	player.dead = false
	player.hp = maxi(1,player.hp)
	player.invulnerable = 3600.0
	player.hurt_lock = 0.0
	player.velocity = Vector2.ZERO
	player.position.x = clampf(player.position.x,bounds.x+30,bounds.y-30)
	if absf(player.position.y-exit_portal.position.y) > 320:
		player.position.y = exit_portal.position.y-3
	player.set_physics_process(true)
	message("Boss 已击败 · 靠近金色传送阵，按 W 进入结算")

func restore_victory_footing() -> void:
	if is_instance_valid(exit_portal):
		player.position = exit_portal.position+Vector2(-115,-3)
		player.velocity = Vector2.ZERO

func update_victory_aftermath(delta: float) -> void:
	if not is_instance_valid(exit_portal):
		return
	player.invulnerable = maxf(player.invulnerable,2.0)
	if player.position.y > exit_portal.position.y+100:
		restore_victory_footing()
	# Leave the ground prompt above the illustrated bottom controls.
	var target = Vector2((bounds.x+bounds.y)*0.5,exit_portal.position.y-180)
	camera.position = camera.position.lerp(target,1.0-exp(-delta*5.0))
	camera.zoom = camera.zoom.lerp(Vector2.ONE,1.0-exp(-delta*4.0))
	camera.offset = Vector2.ZERO



func recovery_position() -> Vector2:
	if Session.checkpoint.level_id == "level_01":
		return player.position
	var spawn: Array = Session.checkpoint.spawn
	return Vector2(spawn[0], spawn[1] - 2.0)

func player_died() -> void:
	clear_shots()
	died.emit()

func message(text: String) -> void:
	notice.emit(text)

func spawn_projectile(enemy) -> void:
	var projectile = Projectile.new()
	projectile.arena = self
	projectile.owner_actor = enemy
	projectile.position = enemy.position
	projectile.direction = (player.position+Vector2(0,-35)-enemy.position).normalized()
	shots.add_child(projectile)

func spawn_wheel(hero) -> void:
	var projectile = Projectile.new()
	projectile.arena = self
	projectile.owner_actor = hero
	projectile.wheel = true
	projectile.position = hero.position+Vector2(55*hero.facing,-85)
	projectile.direction = Vector2(hero.facing,0)
	shots.add_child(projectile)

func projectile_count(enemy) -> int:
	var count = 0
	for shot in shots.get_children():
		if shot.owner_actor==enemy and not shot.is_queued_for_deletion():
			count += 1
	return count

func clear_shots() -> void:
	for child in shots.get_children():
		child.queue_free()

func popup(pos: Vector2, text: String, color: Color) -> void:
	var label = Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size",23)
	if popup_outline.a > 0.0:
		label.add_theme_color_override("font_outline_color", popup_outline)
		label.add_theme_constant_override("outline_size", 5)
	label.modulate = color
	add_child(label)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label,"position:y",pos.y-42,0.65)
	tween.tween_property(label,"modulate:a",0,0.65)
	tween.chain().tween_callback(label.queue_free)

func drop_effect(pos: Vector2) -> void:
	# 灵砂已经是地面拾取物，这里只保留经验图标的飞行动画。
	for icon in ["experience"]:
		var sprite = Sprite2D.new()
		sprite.texture = DB.texture("assets/ui/"+icon+".png")
		sprite.position = pos+Vector2(randf_range(-20,20),-65)
		sprite.scale = Vector2.ONE*0.13
		add_child(sprite)
		var tween = create_tween().set_parallel(true)
		tween.tween_property(sprite,"position",player.position+Vector2(0,-80),0.45)
		tween.tween_property(sprite,"modulate:a",0,0.45)
		tween.chain().tween_callback(sprite.queue_free)

func _draw() -> void:
	if "encounter_c" in cleared:
		draw_circle(Vector2(safe_shrine_x,430),12+sin(elapsed*3)*3,Color(1,0.76,0.38,0.35))
