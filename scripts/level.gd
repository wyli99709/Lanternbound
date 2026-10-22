extends Node2D

const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Projectile = preload("res://scripts/projectile.gd")
signal died
signal finished
signal notice(text: String)
var player
var camera: Camera2D
var actors: Node2D
var shots: Node2D
var gates: Node2D
var cleared: Array = []
var bounds = Vector2(0,5120)
var active: Dictionary = {}
var wave = 0
var living: Array = []
var boss
var boss_done = false
var checkpoint_active = false
var shake = 0.0
var shake_enabled = true
var elapsed = 0.0
var total_kills = 0
var boss_moves: Dictionary = {}
var prototype = false
var pending_victory = false
var progress_floor_x = 0.0
var backtrack_barrier: StaticBody2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var background_layer = CanvasLayer.new()
	background_layer.layer = -10
	var background = TextureRect.new()
	background.texture = DB.texture(DB.level.background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_layer.add_child(background)
	add_child(background_layer)
	for floor_data in DB.level.floors:
		wall(Vector2(floor_data.x+floor_data.width/2, floor_data.y+floor_data.height/2),Vector2(floor_data.width,floor_data.height),self)
	wall(Vector2(-20,360),Vector2(40,1440),self)
	wall(Vector2(5140,360),Vector2(40,1440),self)
	for x in range(0,5120,1022):
		var ground = Sprite2D.new()
		ground.texture = DB.texture(DB.level.ground)
		ground.centered = false
		ground.position = Vector2(x,612)
		add_child(ground)
	for x in [3280,4820]:
		var shrine = Sprite2D.new()
		shrine.texture = DB.texture("assets/environment/lantern_shrine.png")
		shrine.position = Vector2(x,492)
		shrine.scale = Vector2.ONE*0.5
		shrine.modulate = Color(0.65,0.72,0.65) if x==4820 else Color.WHITE
		shrine.name = "RestoredShrine" if x==4820 else "SafeShrine"
		add_child(shrine)
	actors = Node2D.new()
	add_child(actors)
	shots = Node2D.new()
	add_child(shots)
	gates = Node2D.new()
	add_child(gates)
	cleared = Session.checkpoint.get("cleared_encounter_ids",[]).duplicate()
	checkpoint_active = Session.checkpoint.get("checkpoint_id","")=="pre_boss_lamp"
	boss_done = Session.checkpoint.get("boss_defeated",false)
	player = Player.new()
	player.arena = self
	var spawn = Session.checkpoint.get("spawn",[160,620])
	player.position = Vector2(spawn[0],spawn[1])
	actors.add_child(player)
	if checkpoint_active:
		commit_entry(3150)
	camera = Camera2D.new()
	camera.position = Vector2(640,360)
	camera.position_smoothing_enabled = false
	add_child(camera)
	if prototype:
		cleared.clear()
		player.position = Vector2(160,620)
	message("A/D 移动，K 跳跃，空中再按 K 二段跳。J 普攻，U / I 灵技。")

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
	if player.dead:
		return
	if active.is_empty() and not pending_victory:
		for encounter in DB.level.encounters:
			if prototype and encounter.id!="tutorial":
				continue
			if not encounter.id in cleared and player.position.x>=encounter.trigger_x and prerequisites(encounter.requires_encounters):
				start_encounter(encounter)
				break
		if not prototype and prerequisites(["encounter_b"]) and not boss_done and player.position.x>=DB.level.boss.trigger_x:
			if checkpoint_active:
				start_boss()
			else:
				player.position.x = 3480-30
				message("先回灯台按 E 休整保存，再挑战守卫。")
	if Input.is_action_just_pressed("interact") and can_rest():
		rest()
	if not boss_done and not checkpoint_active and player.position.x>3450:
		player.position.x = 3450
	if boss_done and player.position.x>=4990:
		finished.emit()
	var camera_x = 4120.0 if active.get("id","")=="boss_01" else clampf(player.position.x,640,4480)
	camera.position = Vector2(camera_x,360)
	shake = maxf(0,shake-delta*15)
	camera.offset = Vector2(sin(elapsed*84),cos(elapsed*72))*shake if shake_enabled else Vector2.ZERO
	queue_redraw()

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
	message("竹影扰动 · 清理机关后前路开放" if encounter.id!="tutorial" else "J 衔接三段；K 二段跳；U 踏灯击，突进不提供无敌。")

func lock_bounds(value: Vector2) -> void:
	clear_gates()
	commit_entry(value.x)
	bounds = value
	player.position.x = clampf(player.position.x,bounds.x+45,bounds.y-45)
	wall(Vector2(bounds.x-10,300),Vector2(20,1200),gates)
	wall(Vector2(bounds.y+10,300),Vector2(20,1200),gates)

func clear_gates() -> void:
	for child in gates.get_children():
		child.queue_free()
	bounds = Vector2(progress_floor_x,5120)

func commit_entry(x: float) -> void:
	progress_floor_x = maxf(progress_floor_x,x)
	# Shrine interaction may start left of the new backstop: keep the whole
	# body on its playable side before enabling/repositioning the collider.
	if is_instance_valid(player):
		player.position.x = maxf(player.position.x,progress_floor_x+26)
	if is_instance_valid(backtrack_barrier):
		backtrack_barrier.position.x = progress_floor_x-10
	elif progress_floor_x>0:
		backtrack_barrier = wall(Vector2(progress_floor_x-10,300),Vector2(20,1500),self)
		backtrack_barrier.name = "OneWayProgress"

func spawn_enemy(kind: String, pos: Vector2, override_hp: int=0):
	var enemy = load(DB.enemies[kind].scene_path).instantiate()
	enemy.enemy_type = kind
	enemy.arena = self
	enemy.position = pos
	if override_hp>0:
		enemy.hp = override_hp
	actors.add_child(enemy)
	living.append(enemy)
	return enemy

func spawn_wave() -> void:
	for entry in active.waves[wave]:
		spawn_enemy(entry.type,Vector2(entry.position[0],entry.position[1]),int(entry.get("hp_override",0)))

func start_boss() -> void:
	active = {"id":"boss_01"}
	lock_bounds(Vector2(DB.level.boss.bounds[0],DB.level.boss.bounds[1]))
	player.position.x = maxf(player.position.x,DB.level.boss.player_entry_min_x)
	boss = spawn_enemy(DB.level.boss.type,Vector2(DB.level.boss.spawn[0],DB.level.boss.spawn[1]))
	message("竹甲守卫：灯台重地，来者止步！\n阿烁：别急，我是来修灯的！")

func enemy_defeated(enemy) -> void:
	living.erase(enemy)
	total_kills += 1
	if enemy.group=="boss":
		boss_moves = enemy.moves_seen.duplicate()
		clear_shots()
		pending_victory = true
		commit_victory.call_deferred()
		return
	var old_level = Session.profile.level
	player.hp = mini(player.hp+Session.reward(int(enemy.config.xp),int(enemy.config.sand)),Session.stats().hp)
	drop_effect(enemy.global_position)
	if Session.profile.level>old_level:
		message("升至 %d 级！%s" % [Session.profile.level,"第三击留下灯印，再用技能引爆。" if Session.profile.level==2 else "回灯轮已可学习，前往灯台按 C 修习。"])
	if living.is_empty():
		advance_wave.call_deferred()

func advance_wave() -> void:
	clear_shots()
	wave += 1
	if wave<active.waves.size():
		spawn_wave()
	else:
		cleared.append(active.id)
		active = {}
		clear_gates()
		message("山门已开 · 继续向右" if not "encounter_b" in cleared else "灯台已安全：按 E 休整保存；按 C 修习、换装和强化。")

func can_rest() -> bool:
	return active.is_empty() and "encounter_b" in cleared and absf(player.position.x-3280)<160 and not boss_done

func safe_menu() -> bool:
	return can_rest() and checkpoint_active or boss_done

func rest() -> bool:
	if not can_rest():
		return false
	if Session.claim_shrine(cleared):
		checkpoint_active = true
		commit_entry(3150)
		player.hp = Session.stats().hp
		message("灯火已记住归途 · 已回复并保存。C 打开修习与装备。")
		return true
	message(Session.save_error)
	return false

func commit_victory() -> void:
	if not Session.complete_level():
		message(Session.save_error+" 按 E 重新提交。")
		return
	pending_victory = false
	boss_done = true
	cleared.append("boss_01")
	active = {}
	clear_gates()
	get_node("RestoredShrine").modulate = Color.WHITE
	message("守卫：原来……是灯火乱了我的心神。\n第一盏灯亮了。向右前往出口。")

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
	label.modulate = color
	add_child(label)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label,"position:y",pos.y-42,0.65)
	tween.tween_property(label,"modulate:a",0,0.65)
	tween.chain().tween_callback(label.queue_free)

func drop_effect(pos: Vector2) -> void:
	for icon in ["experience","spirit_sand"]:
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
	if checkpoint_active:
		draw_circle(Vector2(3280,430),12+sin(elapsed*3)*3,Color(1,0.76,0.38,0.35))
