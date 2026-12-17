extends "res://scripts/cloud_combatant.gd"

const Motion = preload("res://scripts/cloud_mob_motion.gd")
const MobFX = preload("res://scripts/cloud_mob_fx.gd")
const Burst = preload("res://scripts/cloud_mob_burst.gd")

const MOBS := {
	"beast": {"hp": 238, "damage": 22, "xp": 31, "sand": 6, "scale": 0.32, "windup": 0.53, "strike": 0.32, "recover": 0.83},
	"banner": {"hp": 194, "damage": 24, "xp": 34, "sand": 6, "scale": 0.27, "windup": 0.86, "strike": 0.26, "recover": 1.10},
	"crow": {"hp": 148, "damage": 18, "xp": 32, "sand": 5, "scale": 0.29, "windup": 0.46, "strike": 0.66, "recover": 1.14},
}

var config: Dictionary
var reward_id: String
var slot: int
var home := Vector2.ZERO
var lower_limit: float
var upper_limit: float
var footing
var state := "seek"
var timer := 0.0
var impact: Hit
var impulse := 0.0
var patrol_side := 1
var orbit_side := 1
var locked := Vector2.ZERO
var aim := Vector2.LEFT
var jump_cooldown := 0.0
var motion := Motion.new()
var effects := MobFX.new()

func _ready() -> void:
	config = MOBS[kind]
	hp = int(config.hp)
	art_scale = float(config.scale)
	var bird := kind == "crow"
	group = "moth" if bird else "ground"
	var body_size := Vector2(50, 52) if bird else Vector2(48, 92)
	var hurt_size := Vector2(83, 56) if bird else Vector2(88, 97)
	build(body_size, hurt_size, not bird)
	home = position
	orbit_side = -1 if slot % 2 == 0 else 1
	timer = 0.50 + slot * 0.15
	motion.setup(self)
	effects.actor = self
	add_child(effects)
	motion.animate(self, 0.0, 0.0)

func _physics_process(delta: float) -> void:
	if dead or arena.player.dead or arena.cutscene_active:
		effects.hide()
		return
	effects.show()
	var previous_x := position.x
	advance_feedback(delta)
	jump_cooldown = maxf(0.0, jump_cooldown - delta)
	timer -= delta
	var hero: Vector2 = arena.player.position
	if state != "seek" and timer <= 0.0:
		advance_attack()
	if kind == "crow":
		update_crow(hero, delta)
	else:
		update_ground(hero, delta)
	var platform_travel := get_platform_velocity().x * delta if is_on_floor() else 0.0
	motion.animate(self, delta, position.x - previous_x - platform_travel)
	effects.queue_redraw()

func update_ground(hero: Vector2, delta: float) -> void:
	footing = arena.floor_platform(self)
	var dx := hero.x - position.x
	var dy := hero.y - position.y
	var speed := 0.0
	if state == "seek" and footing != null and jump_cooldown <= 0.0:
		var target_platform = arena.floor_platform(arena.player)
		var target_is_grounded: bool = target_platform != null
		var target_is_different_platform: bool = target_is_grounded and target_platform != footing
		var at_edge: bool = position.x <= footing.left() + 28.0 or position.x >= footing.right() - 28.0
		var target_is_lower: bool = target_is_different_platform and target_platform.position.y > footing.position.y + 24.0
		var target_is_upper: bool = target_is_different_platform and target_platform.position.y < footing.position.y - 24.0
		if target_is_grounded and (target_is_upper or (at_edge and target_is_lower and absf(dx) > 34.0)):
			facing = 1 if dx >= 0.0 else -1
			velocity.y = -560.0
			velocity.x = facing * 210.0
			jump_cooldown = 0.9
			move_and_slide()
			return
	match state:
		"seek":
			if footing != null:
				var in_reach := absf(dx) < 147.0 and absf(dy) < 65.0
				if kind == "banner":
					in_reach = can_cast(hero)
				if timer <= 0.0 and in_reach:
					wind_up(hero)
				elif kind == "beast" and absf(dy) < 95.0 and absf(dx) > 46.0:
					speed = signf(dx) * 124.0
				elif not in_reach:
					speed = patrol_speed()
		"strike":
			if kind == "beast":
				speed = facing * 374.0
	impulse = move_toward(impulse, 0.0, 900.0 * delta)
	velocity.x = safe_speed(speed, delta) + impulse
	velocity.y = minf(velocity.y + 1800.0 * delta, 1020.0)
	move_and_slide()
	if state == "strike" and kind == "beast":
		attack_at(position + Vector2(facing * 53.0, -43))
	if position.y > lower_limit or position.x < -40.0 or position.x > arena.world_width + 40.0:
		position = home
		velocity = Vector2.ZERO
		impulse = 0.0
		state = "seek"
		timer = 0.46

func patrol_speed() -> float:
	if position.x < footing.left() + 32.0:
		patrol_side = 1
	elif position.x > footing.right() - 32.0:
		patrol_side = -1
	return patrol_side * (69.0 if kind == "beast" else 44.0)

func safe_speed(speed: float, delta: float) -> float:
	if footing == null:
		return 0.0
	var target := clampf(position.x + speed * delta, footing.left() + 19.0, footing.right() - 19.0)
	var allowed := (target - position.x) / delta
	if signf(allowed) != signf(speed):
		return 0.0
	if state == "seek" and absf(allowed) > 2.0:
		facing = 1 if allowed > 0.0 else -1
	return allowed

func can_cast(hero: Vector2) -> bool:
	var distance := hero - position
	if absf(distance.x) > 435.0 or absf(distance.y) > 280.0:
		return false
	var side := 1 if distance.x >= 0.0 else -1
	var from := position + Vector2(side * 43, -89)
	var to := hero + Vector2(0, -66)
	return arena.wind_clear(from, to)

func update_crow(hero: Vector2, delta: float) -> void:
	match state:
		"seek":
			var spread := 141.0 + (slot % 3) * 30.0
			var hover_x := clampf(hero.x + orbit_side * spread, 70.0, arena.world_width - 70.0)
			var hover_y := clampf(hero.y - 125.0 - (slot % 3) * 18.0, upper_limit, lower_limit - 24.0)
			position = position.move_toward(Vector2(hover_x, hover_y + sin(clock * 5.1 + slot) * 14.0), 215.0 * delta)
			facing = 1 if hero.x >= position.x else -1
			if timer <= 0.0 and position.distance_to(hero) < 270.0:
				wind_up(hero)
		"windup":
			position.y -= 10.0 * delta
		"strike":
			position = position.move_toward(locked, 455.0 * delta)
			attack_at(position + Vector2(facing * 18.0, -25))
			if position.distance_squared_to(locked) < 4.0:
				recover()

func wind_up(hero: Vector2) -> void:
	facing = 1 if hero.x >= position.x else -1
	state = "windup"
	timer = float(config.windup)
	if kind == "banner":
		aim = (hero + Vector2(0, -66) - muzzle()).normalized()
	elif kind == "crow":
		var lead := clampf(arena.player.velocity.x * 0.16, -42.0, 42.0)
		locked = Vector2(clampf(hero.x + lead, 38.0, arena.world_width - 38.0), clampf(hero.y - 6.0, upper_limit, lower_limit - 24.0))

func muzzle() -> Vector2:
	return position + Vector2(facing * 43.0, -89.0)

func advance_attack() -> void:
	match state:
		"windup":
			state = "strike"
			timer = float(config.strike)
			match kind:
				"beast":
					impact = Hit.new(Vector2(96, 73), 8)
				"crow":
					aim = (locked - position).normalized()
					impact = Hit.new(Vector2(74, 61), 8)
				"banner":
					if not aim.is_zero_approx():
						arena.fire_cloud_shot(self, "orb", muzzle(), aim, int(config.damage))
		"strike":
			recover()
		"recover", "hurt":
			state = "seek"
			timer = 0.32 + float(slot % 4) * 0.14

func recover() -> void:
	state = "recover"
	timer = float(config.recover)

func attack_at(center: Vector2) -> void:
	for target in impact.targets(self, center):
		if target.take_damage(int(config.damage), facing):
			# Keep the flash on the near shoulder when a dive clips the top of the hurtbox.
			var offset: Vector2 = center - target.global_position
			contact_effect(target.global_position + offset.clamp(Vector2(-22, -67), Vector2(22, -16)))
			GameAudio.play_sfx(&"mob_hit")

func contact_effect(point: Vector2, deflected := false) -> void:
	if dead or arena.player.dead or arena.cutscene_active:
		return
	var burst := Burst.new()
	burst.owner_actor = self
	burst.deflected = deflected
	arena.shots.add_child(burst)
	burst.global_position = point

func react_to_hit(direction: int, knock: float, burst: bool) -> void:
	if kind == "crow":
		position.x = clampf(position.x + direction * minf(knock * 0.15, 25.0), 24.0, arena.world_width - 24.0)
	else:
		impulse = direction * minf(knock * 3.2, 470.0)
	if state != "windup" and state != "strike" and state != "recover" or knock >= 120.0 or burst:
		state = "hurt"
		timer = 0.35 if kind == "crow" else 0.20

func _draw() -> void:
	if dead:
		return
	if hp < max_hp:
		var height := -128.0 if kind == "banner" else -110.0
		draw_segmented_bar(Vector2(76, 7), height)
