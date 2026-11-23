extends RefCounted

const Hit = preload("res://scripts/hit.gd")
const Motion = preload("res://scripts/player_combat_motion.gd")
const Art = preload("res://scripts/golden_art.gd")
const Avatar = preload("res://scripts/golden_avatar.gd")
const Effect = preload("res://scripts/golden_punch.gd")

var view: Node2D
var attack
var released := 0
var strike_origin := Vector2.ZERO
var strike_facing := 1
var strike_started := 0.0
var strike_hand := Vector2.ZERO
var made_contact := false

const PITCHES := [1.0, 0.92, 1.12, 0.86, 0.96]


func begin(hero) -> void:
	released = 0
	attack = Hit.new(Vector2.ONE, 16)
	view = Avatar.new()
	view.name = "GoldenAvatar"
	view.z_index = 1
	hero.add_child(view)
	GameAudio.play_sfx(&"avatar_summon")


func update(hero) -> void:
	var config: Dictionary = hero.action
	var time: float = hero.action_time
	if time >= config.duration:
		hero.clear_action()
		return
	var strikes: Array = config.strikes
	if released < strikes.size() and time >= float(strikes[released].at):
		release(hero, strikes[released], released == strikes.size() - 1, time)
	if released > 0:
		var profile: Dictionary = strikes[released - 1]
		var heavy := released == strikes.size()
		var elapsed := time - strike_started
		if elapsed < float(profile.active_for):
			strike(hero, profile, elapsed, heavy)
	if hero.state == "golden_avatar":
		update_view(hero, config, time)


func release(hero, profile: Dictionary, heavy: bool, time: float) -> void:
	strike_origin = hero.global_position
	strike_facing = hero.facing
	strike_started = time
	strike_hand = Art.fist(released, time)
	made_contact = false
	attack.next_pass()
	Effect.emit(hero.arena, strike_origin, strike_facing, profile, strike_hand, heavy)
	GameAudio.play_sfx(&"avatar_finisher" if heavy else &"avatar_punch", PITCHES[released])
	hero.arena.shake = maxf(hero.arena.shake, 5.0 if heavy else 1.65)
	released += 1


func strike(hero, profile: Dictionary, elapsed: float, heavy: bool) -> void:
	var leading := Effect.front_at(strike_hand, profile, elapsed)
	var near := 12.0
	var height := float(profile.height)
	var center_y := minf((strike_hand.y + leading.y) * 0.5 + 18.0, 9.0 - height * 0.5)
	var center := Vector2((near + leading.x) * 0.5 * strike_facing, center_y)
	var pass_hit = attack
	pass_hit.shape.size = Vector2(maxf(1.0, leading.x - near), height)
	for target in pass_hit.targets(hero, strike_origin + center):
		if hero.deal_hit(target, float(profile.damage), true, false, pass_hit,
				165.0 if heavy else 36.0, strike_facing):
			var spot: Vector2 = target.global_position
			spot.y -= 16.0 if target.group == "moth" else 73.0
			Effect.emit_hit(hero.arena, spot, strike_facing, heavy)
			if not made_contact:
				hero.arena.shake = maxf(hero.arena.shake, 8.1 if heavy else 3.55)
				made_contact = true


func update_view(hero, config: Dictionary, time: float) -> void:
	var strikes: Array = config.strikes
	var following_move: Dictionary = strikes[released] if released < strikes.size() else {}
	var windup := float(following_move.get("windup", 0.0))
	var windup_start := float(following_move.get("at", INF)) - windup
	var since_impact := time - strike_started
	var extension := float(strikes[released - 1].active_for) if released > 0 else 0.0
	var alpha := smoothstep(0.02, float(config.summon), time)
	alpha *= 1.0 - smoothstep(float(config.duration) - 0.39, float(config.duration), time)
	var pose := Art.Pose.READY
	var face: int = hero.facing
	var effort := 0.0
	var motion := Vector3.ZERO
	if time < float(config.summon) * 0.77:
		pose = Art.Pose.GATHER
	elif since_impact < extension:
		pose = Art.strike_pose(released - 1)
		face = strike_facing
		effort = 1.0 - smoothstep(0.022, extension, since_impact)
		motion = Art.punch_motion(released - 1, true, effort)
	elif time >= windup_start:
		pose = Art.coil_pose(released)
		effort = smoothstep(windup_start, windup_start + windup, time)
		motion = Art.punch_motion(released, false, effort)
	view.display(pose, face, alpha, time, effort, motion)


func pose_hero(hero) -> void:
	var time: float = hero.action_time
	if time < hero.action.summon:
		Motion.apply(hero, "avatar_call", clampf(time / float(hero.action.summon), 0.0, 1.0))
	else:
		hero.pose("idle")


func finish() -> void:
	if is_instance_valid(view):
		view.queue_free()
	view = null
	attack = null
