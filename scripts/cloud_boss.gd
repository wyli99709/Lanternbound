extends "res://scripts/cloud_combatant.gd"

const Idle = preload("res://scripts/cloud_stag_idle.gd")
const ChargeMotion = preload("res://scripts/cloud_stag_charge_motion.gd")
const ChargeVFX = preload("res://scripts/cloud_stag_charge_vfx.gd")
const StompMotion = preload("res://scripts/cloud_stag_stomp_motion.gd")
const StompVFX = preload("res://scripts/cloud_stag_stomp_vfx.gd")
const MendMotion = preload("res://scripts/cloud_stag_mend_motion.gd")
const MendVFX = preload("res://scripts/cloud_stag_mend_vfx.gd")
const ThunderMotion = preload("res://scripts/cloud_stag_thunder_motion.gd")
const ThunderVFX = preload("res://scripts/cloud_stag_thunder_vfx.gd")
const BladeMotion = preload("res://scripts/cloud_stag_blade_motion.gd")
const BladeVFX = preload("res://scripts/cloud_stag_blade_vfx.gd")
const OPENING_MOVES := ["ram", "curtain", "stomp"]
const STORM_MOVES := ["crosswind", "curtain", "ram", "stomp"]
const MOVE_NAMES := {
	"ram": "踏岚冲锋", "curtain": "鹿角雷幕", "stomp": "裂云重踏", "crosswind": "断风双刃", "mend": "引云归元",
}
const WINDUP := {"ram": 0.78, "curtain": 1.10, "crosswind": 0.91}
const RECOVERY := {"ram": 1.43, "curtain": 1.64, "crosswind": 1.54}
const BLADE_SPEED := 735.0
const LOW_BLADE := -34.0
const HIGH_BLADE := -184.0
const STORM_SWITCH_TIME := 1.24
const BLADE_GAP_TIME := 0.73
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
var skills: Dictionary
var stomp_profile: Dictionary
var stomp_origin := 0.0
var damage_since_mend := 0
var pending_mends := 0
var total_healed := 0
var storm_pending := false
var blade_side := 1
var blade_origin := 0.0
var hit_shape: CollisionShape2D
var charge_vfx
var stomp_vfx
var mend_vfx
var thunder_vfx
var blade_vfx
var curtain_wave := 0

func _ready() -> void:
	kind = "stag"
	group = "boss"
	skills = DB.read_json("cloud_stag_skills")
	art_scale = 0.56
	hp = int(arena.settings.boss.hp)
	arrival_x = position.x
	position.x -= 112.0
	facing = 1
	build(Vector2(164, 132), Vector2(192, 159), false)
	hit_shape = hurtbox.get_child(0)
	z_index = 1
	charge_vfx = ChargeVFX.new()
	charge_vfx.actor = self
	add_child(charge_vfx)
	stomp_vfx = StompVFX.new()
	stomp_vfx.actor = self
	add_child(stomp_vfx)
	mend_vfx = MendVFX.new()
	mend_vfx.actor = self
	add_child(mend_vfx)
	thunder_vfx = ThunderVFX.new()
	thunder_vfx.actor = self
	add_child(thunder_vfx)
	blade_vfx = BladeVFX.new()
	blade_vfx.actor = self
	add_child(blade_vfx)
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
			if phase == 1 and (storm_pending or hp * 2 <= max_hp):
				phase = 2
				storm_pending = false
				next_move = 0
				enter("storm", 0.95)
				arena.message("曜角聚雷 · 风势骤急")
			elif try_begin_mend():
				pass
			elif timer <= 0.0:
				begin_windup(hero_x)
		"storm":
			if timer <= 0.0:
				if not try_begin_mend():
					begin_windup(hero_x)
		"windup":
			if timer <= 0.0:
				execute_move()
		"strike":
			update_strike(delta)
			if timer <= 0.0:
				enter("recover", recovery_duration())
		"recover":
			if timer <= 0.0:
				enter("idle", 0.46 if phase == 2 else 0.68)
	show_pose(delta)

func recovery_duration() -> float:
	if move_name == "stomp":
		return float(stomp_profile.recovery)
	if move_name == "mend":
		return float(skills.mend.recovery)
	return float(RECOVERY[move_name])

func try_begin_mend() -> bool:
	if dead or pending_mends <= 0 or hp >= max_hp:
		return false
	pending_mends -= 1
	move_name = "mend"
	enter("windup", float(skills.mend.windup))
	return true

func take_damage(amount: int, direction: int = 1, knock: float = 0.0, burst: bool = false) -> bool:
	var previous_hp := hp
	if not super.take_damage(amount, direction, knock, burst):
		return false
	if dead:
		pending_mends = 0
		damage_since_mend = 0
		return true
	if phase == 1 and hp * 2 <= max_hp:
		storm_pending = true
	damage_since_mend += previous_hp - hp
	var threshold := maxi(1, int(skills.mend.damage_threshold))
	while damage_since_mend >= threshold:
		damage_since_mend -= threshold
		pending_mends += 1
	return true

func restore_health() -> void:
	if dead or hp <= 0:
		return
	var restored := mini(int(skills.mend.heal_amount), max_hp - hp)
	hp += restored
	total_healed += restored
	display_hp = maxf(display_hp, float(hp))
	if restored > 0:
		mend_vfx.healed(restored)
		arena.popup(position + Vector2(-25, -308), "+%d" % restored, Color("80f5cf"))
		GameAudio.play_sfx(&"cooldown_ready")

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
	var windup: float
	if move_name == "stomp":
		stomp_profile = skills.stomp.storm if phase == 2 else skills.stomp.first
		windup = float(stomp_profile.windup)
	else:
		windup = float(WINDUP[move_name])
	enter("windup", windup)
	match move_name:
		"ram":
			facing = 1 if hero_x >= position.x else -1
			var travel := clampf(absf(hero_x - position.x) + 136.0, 218.0, 700.0)
			ram_start = position.x
			ram_end = clampf(ram_start + facing * travel, arena.boss_left + 89.0, arena.boss_right - 89.0)
		"curtain":
			curtain_wave = 0
			thunder_vfx.begin_cast()
			var side := 1 if hero_x < (arena.boss_left + arena.boss_right) * 0.5 else -1
			place_curtain(hero_x + side * 206.0, timer)
		"stomp":
			facing = 1 if hero_x >= position.x else -1
			stomp_origin = position.x
		"crosswind":
			blade_side = 1 if position.x < (arena.boss_left + arena.boss_right) * 0.5 else -1
			blade_origin = arena.boss_left - 128.0 if blade_side > 0 else arena.boss_right + 128.0
			facing = blade_side
			blade_vfx.begin_cast()

func place_curtain(x: float, warning: float) -> void:
	var half_gap := 108.0 if phase == 2 else 120.0
	var center := clampf(x, arena.boss_left + half_gap, arena.boss_right - half_gap)
	safe_gap = Vector2(center - half_gap, center + half_gap)
	var damage := 52 if phase == 2 else 43
	for band in [Vector2(arena.boss_left, safe_gap.x), Vector2(safe_gap.y, arena.boss_right)]:
		var width: float = band.y - band.x
		if width > 1.0:
			arena.place_strike(self, "thunder", (band.x + band.y) * 0.5, width, 430.0, warning, damage)

func release_spikes() -> void:
	var wave_hits: Dictionary = {}
	var width := float(stomp_profile.width)
	for i in stomp_profile.heights.size():
		var distance: float = float(stomp_profile.first_center) + i * float(stomp_profile.spacing)
		if distance + width * 0.5 > float(stomp_profile.range) + 0.01:
			break
		var center: float = stomp_origin + facing * distance
		var left := maxf(arena.boss_left, center - width * 0.5)
		var right := minf(arena.boss_right, center + width * 0.5)
		if right <= left:
			continue
		arena.place_cloud_spike(self, (left + right) * 0.5, right - left, float(stomp_profile.heights[i]), i * float(stomp_profile.interval), int(stomp_profile.damage), skills.stomp, wave_hits)
	arena.shake = 4.0
	GameAudio.play_sfx(&"boss_slam_spikes")

func execute_move() -> void:
	moves_seen[move_name] = moves_seen.get(move_name, 0) + 1
	match move_name:
		"ram":
			enter("strike", maxf(0.23, absf(ram_end - position.x) / (910.0 if phase == 2 else 820.0)))
			impact = Hit.new(RAM_HITBOX, 8)
			GameAudio.play_sfx(&"boss_charge", 1.05 if phase == 2 else 0.95)
		"curtain":
			enter("strike", 0.31 + STORM_SWITCH_TIME + 0.27 if phase == 2 else 0.31)
			arena.shake = 3.0
		"stomp":
			var duration: float = (stomp_profile.heights.size() - 1) * float(stomp_profile.interval) + float(skills.stomp.rise) + float(skills.stomp.hold) + float(skills.stomp.fall)
			enter("strike", duration)
			release_spikes()
		"mend":
			enter("strike", 0.18)
			restore_health()
		"crosswind":
			enter("strike", 2.95)
			launch_blade(LOW_BLADE)

func update_strike(delta: float) -> void:
	match move_name:
		"ram":
			position.x = move_toward(position.x, ram_end, (910.0 if phase == 2 else 820.0) * delta)
			for target in impact.targets(self, position + Vector2(facing * RAM_LEAD, RAM_HEIGHT)):
				if target.take_damage(49 if phase == 2 else 41, facing):
					charge_vfx.confirmed_hit(target.global_position + Vector2(0, -54))
					GameAudio.play_sfx(&"boss_hit")
		"curtain":
			if phase == 2 and not extra_wave and state_time >= 0.31:
				var center := (safe_gap.x + safe_gap.y) * 0.5
				var side := 1.0 if center < (arena.boss_left + arena.boss_right) * 0.5 else -1.0
				curtain_wave = 1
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

func present(pose: String, authored_facing: int) -> void:
	super.present(pose, authored_facing)
	if pose == "idle":
		Idle.apply(sprite, clock)

func ember_position() -> Vector2:
	if BladeMotion.active(self) and sprite.has_meta("blade_lamp"):
		return BladeMotion.marker(self,"lamp")
	if ThunderMotion.active(self) and sprite.has_meta("thunder_lamp"):
		return ThunderMotion.marker(self,"lamp")
	if MendMotion.active(self) and sprite.has_meta("mend_lamp"):
		return MendMotion.marker(self,"lamp")
	if StompMotion.active(self) and sprite.has_meta("stomp_lamp"):
		return StompMotion.marker(self,"lamp")
	if ChargeMotion.active(self) and sprite.has_meta("charge_lamp"):
		return ChargeMotion.marker(self, "lamp")
	var pose: String = sprite.get_meta("pose", "")
	var offset := (Idle.EMBER - Idle.ANCHOR) * art_scale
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

func show_pose(delta: float = 0.0) -> void:
	var frame := "idle"
	match state:
		"windup", "storm":
			frame = "windup"
		"strike":
			frame = "windup"
			if move_name == "stomp":
				frame = "recover"
			if move_name == "ram":
				frame = "strike"
		"recover":
			frame = "recover"
	present(frame, 1)
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	if ChargeMotion.active(self):
		ChargeMotion.apply(self)
	elif StompMotion.active(self):
		StompMotion.apply(self)
	elif MendMotion.active(self):
		MendMotion.apply(self)
	elif ThunderMotion.active(self):
		ThunderMotion.apply(self)
	elif BladeMotion.active(self):
		BladeMotion.apply(self)
	if is_instance_valid(charge_vfx):
		charge_vfx.sync(delta)
	if is_instance_valid(stomp_vfx):
		stomp_vfx.sync(delta)
	if is_instance_valid(mend_vfx):
		mend_vfx.sync(delta)
	if is_instance_valid(thunder_vfx):
		thunder_vfx.sync(delta)
	if is_instance_valid(blade_vfx):
		blade_vfx.sync(delta)
	if state == "arrival":
		sprite.modulate.a = smoothstep(0.05, 0.93, state_time)

func objective_text() -> String:
	match state:
		"arrival":
			return "云鹿现身 · 守住峰顶"
		"windup", "strike":
			return MOVE_NAMES[move_name]
		"recover":
			if move_name == "ram":
				return "冲势已尽 · 趁势反击"
			if move_name == "stomp":
				return "重踏余隙 · 趁势反击"
			if move_name == "mend":
				return "甘霖渐歇 · 趁势反击"
			if move_name == "curtain":
				return "雷势已尽 · 趁势反击"
			if move_name == "crosswind":
				return "风势渐息 · 趁势反击"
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
	var bar_alpha := sprite.modulate.a if state == "arrival" else 1.0
	draw_segmented_bar(Vector2(120, 10), -284.0, bar_alpha)
