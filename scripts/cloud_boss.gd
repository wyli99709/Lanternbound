extends "res://scripts/cloud_combatant.gd"

const OPENING_MOVES := ["ram", "curtain", "trail"]
const STORM_MOVES := ["crosswind", "curtain", "ram", "trail"]
const MOVE_NAMES := {
	"ram": "踏岚冲锋", "curtain": "鹿角雷幕", "trail": "追迹蹄雷", "crosswind": "断风双刃",
}
const WINDUP := {"ram": 0.78, "curtain": 1.10, "trail": 1.02, "crosswind": 0.91}
const RECOVERY := {"ram": 1.43, "curtain": 1.64, "trail": 1.43, "crosswind": 1.54}
const BLADE_SPEED := 735.0
const LOW_BLADE := -34.0
const HIGH_BLADE := -184.0
const STORM_SWITCH_TIME := 1.24
const BLADE_GAP_TIME := 0.73
const GOLD := Color("ffe5a3")
const PURPLE := Color("604384")
const RAM_HITBOX := Vector2(146, 72)
const RAM_LEAD := 62.0
const RAM_HEIGHT := -40.0

var state := "arrival"
var phase := 1
var timer := 0.93
var state_time := 0.0
var move_name := ""
var moves_seen: Dictionary = {}
var next_move := 0
var impact: Hit
var arrival_x: float
var ram_end: float
var ram_start: float
var safe_gap := Vector2.ZERO
var extra_wave := false
var hoof_count := 0
var blade_side := 1
var blade_origin := 0.0
var hit_shape: CollisionShape2D

func _ready() -> void:
	kind = "stag"
	group = "boss"
	art_scale = 0.56
	hp = int(arena.settings.boss.hp)
	arrival_x = position.x
	position.x -= 112.0
	facing = 1
	build(Vector2(164, 132), Vector2(192, 159), false)
	hit_shape = hurtbox.get_child(0)
	z_index = 1
	present("idle", 1)
	sprite.modulate.a = 0.0

func _physics_process(delta: float) -> void:
	if dead or arena.player.dead or arena.cutscene_active:
		return
	advance_feedback(delta)
	state_time += delta
	timer -= delta
	var hero_x: float = arena.player.position.x
	match state:
		"arrival":
			var p := smoothstep(0.0, 0.93, state_time)
			position.x = lerpf(arrival_x - 112.0, arrival_x, p)
			if timer <= 0.0:
				enter("idle", 0.62)
		"idle":
			facing = 1 if hero_x >= position.x else -1
			if absf(hero_x - position.x) > 203.0:
				var walk_speed := 155.0 if phase == 2 else 115.0
				position.x = clampf(position.x + facing * walk_speed * delta, arena.boss_left + 100.0, arena.boss_right - 100.0)
			if hp * 2 <= max_hp and phase == 1:
				phase = 2
				next_move = 0
				enter("storm", 0.95)
				arena.message("曜角聚雷 · 风势骤急")
			elif timer <= 0.0:
				begin_windup(hero_x)
		"storm":
			if timer <= 0.0:
				begin_windup(hero_x)
		"windup":
			if move_name == "trail":
				trace_step()
			if timer <= 0.0:
				execute_move()
		"strike":
			update_strike(delta)
			if timer <= 0.0:
				enter("recover", RECOVERY[move_name])
		"recover":
			if timer <= 0.0:
				enter("idle", 0.46 if phase == 2 else 0.68)
	show_pose()

func enter(next: String, duration: float) -> void:
	state = next
	state_time = 0.0
	timer = duration
	var size := Vector2(230, 117) if next == "recover" else Vector2(192, 159)
	(hit_shape.shape as RectangleShape2D).size = size
	hit_shape.position = Vector2(facing * 26.0 if next == "recover" else 0.0, -size.y * 0.5)

func begin_windup(hero_x: float) -> void:
	var moves := STORM_MOVES if phase == 2 else OPENING_MOVES
	move_name = moves[next_move % moves.size()]
	next_move += 1
	extra_wave = false
	enter("windup", WINDUP[move_name])
	match move_name:
		"ram":
			facing = 1 if hero_x >= position.x else -1
			var travel := clampf(absf(hero_x - position.x) + 136.0, 218.0, 700.0)
			ram_start = position.x
			ram_end = clampf(ram_start + facing * travel, arena.boss_left + 89.0, arena.boss_right - 89.0)
		"curtain":
			var side := 1 if hero_x < (arena.boss_left + arena.boss_right) * 0.5 else -1
			place_curtain(hero_x + side * 206.0, timer)
		"trail":
			hoof_count = 0
			trace_step()
		"crosswind":
			blade_side = 1 if position.x < (arena.boss_left + arena.boss_right) * 0.5 else -1
			blade_origin = arena.boss_left - 128.0 if blade_side > 0 else arena.boss_right + 128.0

func place_curtain(x: float, warning: float) -> void:
	var half_gap := 108.0 if phase == 2 else 120.0
	var center := clampf(x, arena.boss_left + half_gap, arena.boss_right - half_gap)
	safe_gap = Vector2(center - half_gap, center + half_gap)
	var damage := 52 if phase == 2 else 43
	for band in [Vector2(arena.boss_left, safe_gap.x), Vector2(safe_gap.y, arena.boss_right)]:
		var width: float = band.y - band.x
		if width > 1.0:
			arena.place_strike(self, "thunder", (band.x + band.y) * 0.5, width, 430.0, warning, damage)

func trace_step() -> void:
	var count := 4 if phase == 2 else 3
	var interval := 0.30 if phase == 2 else 0.33
	if hoof_count >= count or state_time + 0.001 < hoof_count * interval:
		return
	hoof_count += 1
	var width := 169.0 if phase == 2 else 148.0
	var x := clampf(arena.player.position.x, arena.boss_left + width * 0.5, arena.boss_right - width * 0.5)
	arena.place_strike(self, "hoof", x, width, 107.0, 0.67 if phase == 2 else 0.73, 40 if phase == 2 else 34)

func execute_move() -> void:
	moves_seen[move_name] = moves_seen.get(move_name, 0) + 1
	match move_name:
		"ram":
			enter("strike", maxf(0.23, absf(ram_end - position.x) / (910.0 if phase == 2 else 820.0)))
			impact = Hit.new(RAM_HITBOX, 8)
		"curtain":
			enter("strike", 0.31 + STORM_SWITCH_TIME + 0.27 if phase == 2 else 0.31)
			arena.shake = 3.0
		"trail":
			enter("strike", 0.84 if phase == 2 else 0.69)
		"crosswind":
			enter("strike", 2.95)
			launch_blade(LOW_BLADE)

func update_strike(delta: float) -> void:
	match move_name:
		"ram":
			position.x = move_toward(position.x, ram_end, (910.0 if phase == 2 else 820.0) * delta)
			for target in impact.targets(self, position + Vector2(facing * RAM_LEAD, RAM_HEIGHT)):
				target.take_damage(49 if phase == 2 else 41, facing)
		"curtain":
			if phase == 2 and not extra_wave and state_time >= 0.31:
				var center := (safe_gap.x + safe_gap.y) * 0.5
				var side := 1.0 if center < (arena.boss_left + arena.boss_right) * 0.5 else -1.0
				place_curtain(center + side * 218.0, STORM_SWITCH_TIME)
				extra_wave = true
		"crosswind":
			if not extra_wave and state_time >= BLADE_GAP_TIME:
				launch_blade(HIGH_BLADE)
				extra_wave = true

func launch_blade(height: float) -> void:
	arena.fire_cloud_shot(self, "blade", Vector2(blade_origin, height), Vector2(blade_side, 0), 45, BLADE_SPEED, 2.14)

func damage_received(amount: int) -> int:
	if state == "arrival":
		return 0
	if state == "recover":
		return maxi(1, roundi(amount * 1.27))
	return maxi(1, roundi(amount * (0.70 if phase == 2 else 0.80)))

func ember_position() -> Vector2:
	var pose: String = sprite.get_meta("pose", "")
	var offset := Vector2(10, -191)
	match pose.get_slice("/", 1):
		"windup":
			offset = Vector2(156, -91)
		"strike":
			offset = Vector2(175, -123)
		"gallop":
			offset = Vector2(16, -157)
		"recover":
			offset = Vector2(154, -49)
	return position + Vector2(facing * offset.x, offset.y)

func show_pose() -> void:
	var frame := "idle"
	match state:
		"windup", "storm":
			frame = "windup"
		"strike":
			frame = "windup"
			if move_name == "ram":
				frame = "strike" if int(state_time / 0.102) % 2 == 0 else "gallop"
		"recover":
			frame = "recover"
	present(frame, 1)
	if frame == "gallop":
		sprite.scale *= Vector2(0.43, 0.52)
	sprite.position.y = sin(clock * 5.0) * 1.25 if frame == "idle" else 0.0
	if state == "arrival":
		sprite.modulate.a = smoothstep(0.05, 0.93, state_time)

func objective_text() -> String:
	match state:
		"arrival":
			return "云鹿现身 · 守住峰顶"
		"windup", "strike":
			if state == "windup":
				match move_name:
					"ram":
						return "踏岚冲锋 · 跳过冲锋线"
					"curtain":
						return "鹿角雷幕 · 移入青色空隙"
					"trail":
						return "追迹蹄雷 · 离开蹄印"
					"crosswind":
						return "断风双刃 · 先跳再落地"
			return MOVE_NAMES[move_name]
		"recover":
			return "云鹿伏低 · 趁势反击"
		"storm":
			return "曜角聚雷 · 风势骤急"
	return "夺回云顶灯"

func _draw() -> void:
	if dead:
		return
	var shadow := Color(0.19, 0.12, 0.25, 0.25)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.15))
	draw_circle(Vector2.ZERO, 98.0, shadow, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	if state == "arrival" or state == "storm":
		var p := clampf(state_time / 0.95, 0.0, 1.0)
		draw_texture_rect(Art.cut("mist"), Rect2(-186, -82 + p * 55, 370, 80), false, Color(1, 1, 1, sin(p * PI) * 0.8))
	if state == "windup" and move_name == "ram":
		draw_ram_warning()
	if state == "strike" and move_name == "ram":
		for i in 3:
			var drift := fposmod(state_time * 480.0 + i * 53.0, 150.0)
			var x := -facing * (117.0 + drift)
			draw_texture_rect(Art.cut("mist"), Rect2(x - 53.0, -18.0 + i * 3.0, 105.0, 29.0), false, Color(1, 1, 1, 0.45 * (1.0 - drift / 150.0)))
	if state in ["windup", "strike"] and move_name == "curtain":
		var lane := Rect2(safe_gap.x - position.x + 1.0, -8.0, safe_gap.y - safe_gap.x - 2.0, 8.0)
		draw_rect(lane, Color("7adbc7c9"))
		draw_rect(lane, Color("d4ffdf"), false, 1.5)
	if move_name == "crosswind" and (state == "windup" or (state == "strike" and not extra_wave)):
		if state == "windup":
			draw_blade_warning(LOW_BLADE, GOLD)
		draw_blade_warning(HIGH_BLADE, Color("9372bf"))
	if state == "recover":
		var ember := ember_position() - position
		draw_circle(ember, 21.0 + sin(clock * 13.0) * 3.0, Color(1, 0.63, 0.21, 0.26), true, -1, true)
		draw_arc(ember, 24.0, 0, TAU, 32, Color(GOLD, 0.62), 2.0, true)

func draw_ram_warning() -> void:
	var near := minf(ram_start, ram_end) - position.x
	var far := maxf(ram_start, ram_end) - position.x
	var lane := Rect2(near + facing * RAM_LEAD - RAM_HITBOX.x * 0.5, RAM_HEIGHT - RAM_HITBOX.y * 0.5,
		far - near + RAM_HITBOX.x, RAM_HITBOX.y)
	draw_rect(lane, Color(PURPLE, 0.27))
	draw_line(Vector2(lane.position.x, lane.end.y), Vector2(lane.end.x, lane.end.y), GOLD, 3.0, true)
	for i in int((far - near) / 56.0) + 1:
		var x := near + i * 56.0
		draw_polyline(PackedVector2Array([Vector2(x - facing * 11, -55), Vector2(x, -40), Vector2(x - facing * 11, -25)]), GOLD, 2.5, true)

func draw_blade_warning(height: float, color: Color) -> void:
	var edge: float = arena.boss_left - position.x
	var width: float = arena.boss_right - arena.boss_left
	draw_rect(Rect2(edge, height - 17.0, width, 34.0), Color(color, 0.20))
	draw_dashed_line(Vector2(edge, height), Vector2(edge + width, height), Color(color, 0.9), 3.0, 16.0)
