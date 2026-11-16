extends "res://scripts/level.gd"

const CloudArt = preload("res://scripts/cloud_art.gd")
const CloudPlatform = preload("res://scripts/cloud_platform.gd")
const CloudScenery = preload("res://scripts/cloud_scenery.gd")
const CloudEnemy = preload("res://scripts/cloud_enemy.gd")
const CloudBoss = preload("res://scripts/cloud_boss.gd")
const CloudShot = preload("res://scripts/cloud_shot.gd")
const CloudStrike = preload("res://scripts/cloud_strike.gd")
const LanternArt = preload("res://scripts/lantern_art.gd")
const EMBER_FLIGHT_TIME := 1.65

var settings: Dictionary
var platforms: Dictionary = {}
var claimed: Array
var scenery: CloudScenery
var summit: CloudPlatform
var lantern: LanternArt
var summit_touching := false
var rest_visited := false
var ember: Sprite2D
var ember_source := Vector2.ZERO
var flight_time := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	victory_scroll_delay = EMBER_FLIGHT_TIME
	popup_outline = Color("3e2b51")
	settings = DB.read_json("level_03")
	world_width = float(settings.world_size[0])
	bounds = Vector2(0, world_width)
	scenery = CloudScenery.new()
	add_child(scenery)
	for id: String in settings.platforms:
		var entry: Array = settings.platforms[id]
		var platform := CloudPlatform.new()
		platform.name = id
		platform.arena = self
		platform.width = entry[1] - entry[0]
		platform.position = Vector2((entry[0] + entry[1]) * 0.5, entry[2])
		platform.style = entry[3]
		add_child(platform)
		platforms[id] = platform
	summit = platforms.P24
	boss_left = summit.left()
	boss_right = summit.right()
	boss_camera_x = summit.position.x
	wall(Vector2(-20, 1300), Vector2(40, 4200), self)
	wall(Vector2(world_width + 20, 1300), Vector2(40, 4200), self)

	cleared = Session.checkpoint.get("cleared_encounter_ids", []).duplicate()
	claimed = Session.checkpoint.get("encounter_reward_claims", []).duplicate()
	boss_done = Session.checkpoint.get("boss_defeated", false)
	victory_finished = boss_done
	if Session.checkpoint.get("checkpoint_id", "run_start") == "run_start":
		var first: Dictionary = settings.encounters[0]
		remember_landing(first.id, first.entry, first.rest_x)

	actors = Node2D.new()
	shots = Node2D.new()
	gates = Node2D.new()
	add_child(actors)
	add_child(shots)
	add_child(gates)
	player = Player.new()
	player.arena = self
	var spawn: Array = Session.checkpoint.spawn
	player.position = Vector2(spawn[0], spawn[1] - 1.0)
	actors.add_child(player)
	camera = Camera2D.new()
	camera.position = camera_position()
	camera.zoom = Vector2.ONE * 0.92
	add_child(camera)
	scenery.update_height(player.position, 0)
	lantern = LanternArt.new()
	lantern.index = 2
	lantern.lit = boss_done
	lantern.world_fixture = true
	lantern.side = 108
	lantern.glow_strength = 1.6
	lantern.position = Vector2(settings.restored_shrine.position[0], -91.0)
	lantern.z_index = -1
	add_child(lantern)
	if boss_done:
		scenery.light_pavilion()

func floor_platform(body: CharacterBody2D) -> CloudPlatform:
	if not body.is_on_floor():
		return null
	for i in body.get_slide_collision_count():
		var collision := body.get_slide_collision(i)
		var surface := collision.get_collider()
		if surface is CloudPlatform and collision.get_normal().y < -0.7:
			return surface
	return null

func remember_landing(id: String, platform: String, x: float) -> void:
	Session.checkpoint.checkpoint_id = id
	Session.checkpoint.spawn = [x, platforms[platform].position.y]

func camera_position() -> Vector2:
	var falling := smoothstep(90.0, 650.0, player.velocity.y)
	var lead := lerpf(151.0, 65.0, falling)
	return Vector2(world_width * 0.5, -126.0 if boss_started else clampf(player.position.y - lead, -126.0, 2883.0))

func _physics_process(delta: float) -> void:
	elapsed += delta
	if player.dead:
		return
	if player.position.y > float(settings.world_size[1]):
		player.fall_into_abyss()
		return
	if not boss_started and not boss_done:
		update_progress(floor_platform(player))
	if cutscene_active:
		update_ember(delta)
	camera.position = camera.position.lerp(camera_position(), 1.0 - exp(-delta * 7.8))
	camera.zoom = camera.zoom.lerp(Vector2.ONE * (0.95 if boss_started else 0.92), 1.0 - exp(-delta * 5.0))
	scenery.update_height(player.position, elapsed)
	shake = maxf(0, shake - delta * 15.0)
	camera.offset = Vector2(sin(elapsed * 84.0), cos(elapsed * 72.0)) * shake if shake_enabled else Vector2.ZERO

func update_progress(floor_: CloudPlatform) -> void:
	if active.is_empty() and cleared.size() < settings.encounters.size() and floor_ != null:
		var next: Dictionary = settings.encounters[cleared.size()]
		if floor_.position.y <= platforms[next.entry].position.y and floor_.position.y >= platforms[next.highest].position.y:
			begin_encounter(next)
	if floor_ == platforms.P01 and not rest_visited:
		rest_visited = true
		if not "level_03_rest" in Session.profile.get("shop_flags", []) and Session.unlock_spirit_at_rest():
			message("已抵达云顶崖口 · 灯市开放灵品装备")

	var standing_on_top := floor_ == summit
	if standing_on_top and not summit_touching:
		if cleared.size() == settings.encounters.size():
			start_boss()
		else:
			message("清理剩余小怪 · 可从长台右沿退回下方")
	if floor_ == platforms[settings.boss.retry_platform] and cleared.size() == settings.encounters.size() and Session.checkpoint.checkpoint_id != "cloud_stag":
		remember_landing("cloud_stag", settings.boss.retry_platform, settings.boss.retry_x)
	summit_touching = standing_on_top

func begin_encounter(encounter: Dictionary) -> void:
	active = encounter
	remember_landing(encounter.id, encounter.entry, encounter.rest_x)
	var slot := 0
	for entry: Array in encounter.ground:
		spawn_cloud_enemy(entry[0], Vector2(entry[2], platforms[entry[1]].position.y - 1.0), slot)
		slot += 1
	for entry: Array in encounter.birds:
		spawn_cloud_enemy("crow", Vector2(entry[1], platforms[entry[0]].position.y - entry[2]), slot)
		slot += 1
	message("%s · 清理拦路敌群" % encounter.name)

func spawn_cloud_enemy(kind: String, at: Vector2, slot: int) -> void:
	var enemy := CloudEnemy.new()
	enemy.kind = kind
	enemy.arena = self
	enemy.position = at
	enemy.reward_id = "%s_%d" % [active.id, slot]
	enemy.slot = slot
	enemy.lower_limit = float(active.lower_limit)
	enemy.upper_limit = platforms[active.highest].position.y - 106.0
	actors.add_child(enemy)
	living.append(enemy)

func start_boss() -> void:
	if boss_started:
		return
	boss_started = true
	active = {"id": "cloud_stag"}
	remember_landing("cloud_stag", settings.boss.retry_platform, settings.boss.retry_x)
	clear_shots()
	bounds = Vector2(boss_left, boss_right)
	# Short side walls leave P23 and the upward one-way route available for a retry.
	for x in [boss_left - 10.0, boss_right + 10.0]:
		wall(Vector2(x, -2000.0), Vector2(20, 4040), gates)
	player.position.x = clampf(player.position.x, boss_left + 21.0, boss_right - 21.0)
	player.hp = Session.stats().hp
	begin_boss_fight()
	message("曜角云鹿现身 · 角下悬着云顶灯的火种")

func begin_boss_fight() -> void:
	if is_instance_valid(boss) or boss_done:
		return
	boss = CloudBoss.new()
	boss.arena = self
	boss.position = Vector2(settings.boss.spawn_x, summit.position.y)
	actors.add_child(boss)
	living.append(boss)

func wind_clear(from: Vector2, to: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(from, to, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func fire_cloud_shot(owner_actor: Node2D, kind: String, at: Vector2, direction: Vector2, damage: int, speed := 365.0, life := 1.75) -> void:
	var shot := CloudShot.new()
	shot.arena = self
	shot.owner_actor = owner_actor
	shot.kind = kind
	shot.position = at
	shot.direction = direction
	shot.damage = damage
	shot.speed = speed
	shot.lifetime = life
	shots.add_child(shot)

func place_strike(owner_actor: Node2D, kind: String, x: float, width: float, height: float, warning: float, damage: int) -> void:
	var strike := CloudStrike.new()
	strike.arena = self
	strike.owner_actor = owner_actor
	strike.kind = kind
	strike.position = Vector2(x, summit.position.y)
	strike.width = width
	strike.height = height
	strike.delay = warning
	strike.damage = damage
	shots.add_child(strike)

func enemy_defeated(enemy) -> void:
	living.erase(enemy)
	total_kills += 1
	if enemy == boss:
		boss_moves = enemy.moves_seen.duplicate()
		ember_source = enemy.ember_position()
		victory_boss_position = lantern.position
		begin_victory_cutscene.call_deferred()
		return
	if not enemy.reward_id in claimed:
		claimed.append(enemy.reward_id)
		Session.checkpoint.encounter_reward_claims = claimed.duplicate()
		var hp_gain := Session.reward(int(enemy.config.xp), int(enemy.config.sand))
		player.hp = mini(Session.stats().hp, player.hp + hp_gain)
		popup(enemy.position + Vector2(-22, -174), "灵砂 +%d" % enemy.config.sand, Color("ffdda0"))
	if living.is_empty():
		cleared.append(active.id)
		Session.checkpoint.cleared_encounter_ids = cleared.duplicate()
		active = {}
		clear_shots()
		message("敌群已清 · 登上峰顶长台" if cleared.size() == settings.encounters.size() else "敌群已清 · 沿云台继续上行")

func begin_victory_cutscene() -> void:
	if cutscene_active or victory_finished:
		return
	super.begin_victory_cutscene()
	player.clear_action()
	player.pose("cast")
	if player.position.y < summit.position.y:
		create_tween().tween_property(player, "position:y", summit.position.y, 0.23)
	ember = Sprite2D.new()
	ember.texture = CloudArt.cut("ember")
	ember.scale = Vector2.ONE * 0.27
	ember.position = ember_source
	ember.z_index = 4
	add_child(ember)

func update_ember(delta: float) -> void:
	if not is_instance_valid(ember):
		return
	flight_time += delta
	var p := smoothstep(0.0, EMBER_FLIGHT_TIME, flight_time)
	ember.position = ember_point(p)
	ember.rotation = sin(p * TAU) * 0.32
	ember.scale = Vector2.ONE * lerpf(0.29, 0.16, p)
	if p >= 1.0:
		light_summit()
		ember.queue_free()
	queue_redraw()

func ember_point(p: float) -> Vector2:
	var target := lantern.position
	return ember_source.bezier_interpolate(ember_source + Vector2(120, -230), target + Vector2(-130, -206), target, p)

func finish_victory_cutscene() -> void:
	if victory_finished:
		return
	cutscene_active = false
	if is_instance_valid(ember):
		ember.queue_free()
	light_summit()
	queue_redraw()
	if not Session.complete_level():
		pending_victory = true
		victory_save_failed.emit()
		return
	pending_victory = false
	boss_done = true
	victory_finished = true
	active = {}
	clear_gates()
	victory_ready.emit()

func light_summit() -> void:
	if not lantern.lit:
		lantern.set_lit(true)
		scenery.light_pavilion()

func objective_text() -> String:
	if boss_done:
		return "云顶灯已归藏"
	if cutscene_active:
		return "灯焰归亭"
	if is_instance_valid(boss):
		return boss.objective_text()
	if summit_touching:
		return "清理剩余小怪"
	if not active.is_empty():
		return "%s · 剩余 %d 只" % [active.name, living.size()]
	if cleared.size() == settings.encounters.size():
		return "登上峰顶长台"
	return "前往%s · 清场 %d / 4" % [settings.encounters[cleared.size()].name, cleared.size()]

func retry_point_text() -> String:
	var id: String = Session.checkpoint.get("checkpoint_id", "")
	if id == "cloud_stag":
		return "峰顶下方的高台"
	for encounter: Dictionary in settings.encounters:
		if encounter.id == id:
			return encounter.name + "入口"
	return "崖口入口"

func _draw() -> void:
	if not cutscene_active or not is_instance_valid(ember) or flight_time >= EMBER_FLIGHT_TIME:
		return
	var p := smoothstep(0.0, EMBER_FLIGHT_TIME, flight_time)
	for i in range(1, 19):
		var t := maxf(0, p - i * 0.013)
		var alpha := 1.0 - i / 19.0
		var point := ember_point(t)
		draw_circle(point, 1.0 + alpha * 4.0, Color(1.0, 0.68, 0.25, alpha * 0.84), true, -1, true)
