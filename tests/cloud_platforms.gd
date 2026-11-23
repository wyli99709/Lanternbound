extends "res://tests/cloud_level.gd"

# Exercise the live hero, enemy and one-way colliders. These checks deliberately
# leave the chapter's encounter scheduler idle so only terrain affects the result.
const SCATTER_FALLS := [
	["P04", 681.0, "P02"], ["P05", 910.0, "R01"],
	["P12", 650.0, "P10"], ["P16", 710.0, "P14"],
	["P18", 710.0, "P16"], ["P21", 757.0, "P20"],
]

func settle(at: Vector2) -> void:
	release()
	hero.clear_action()
	hero.position = at
	hero.velocity = Vector2.ZERO
	await frames(7)

func park_hero() -> void:
	await settle(Vector2(260.0, level.platforms.P01.position.y - 1.0))

func setup_terrain() -> void:
	session = root.get_node("Session")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/cloud_platforms"))
	session.save_path = "res://validation/cloud_platforms/verification.json"
	session.presentation_path = "res://validation/cloud_platforms/presentation.json"
	session.presentation.opening_seen = true
	session.new_game()
	session.profile.level = 7
	session.profile.cleared_levels = ["level_01", "level_02"]
	session.commit()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.start_run("level_03")
	bind_level()
	level.set_physics_process(false)
	level.active = {"id": "terrain_fixture", "name": "云台"}
	for enemy in level.living:
		enemy.queue_free()
	level.living.clear()
	hero.invulnerable = 10000.0
	await park_hero()

func layout_checks() -> void:
	var dispersing: Array[String] = []
	var fixed: Array[String] = []
	var physical_tops_match := true
	var readable_proportions := true
	var hero_body := hero.get_child(0) as CollisionShape2D
	var body_height: float = hero_body.shape.size.y
	for id: String in level.platforms:
		var platform = level.platforms[id]
		if platform.style == "dispersing":
			dispersing.append(id)
		elif platform.style != "moving":
			fixed.append(id)
		var collision_top: float = platform.collider.position.y - platform.collider.shape.size.y * 0.5
		physical_tops_match = physical_tops_match and absf(collision_top) < 0.01 and platform.collider.one_way_collision
		readable_proportions = readable_proportions and platform.visual_height() >= 35.0 and platform.visual_height() < body_height * 0.4
	dispersing.sort()
	check(dispersing == ["P04", "P05", "P12", "P16", "P18", "P21"], "six dispersing decks are distributed across the climb")
	check(fixed.size() == 19 and level.platforms.P09.style == "moving", "nineteen fixed decks and one moving deck keep safe standing space")
	check(physical_tops_match, "thicker artwork preserves every one-way collision top")
	check(readable_proportions, "cloud bodies retain a clear proportion below the 128px hero collider")
	for id in ["P01", "P06", "P14", "P20", "P23", "P24", "R01", "R02"]:
		check(id in fixed, id + " remains a permanent resting or return deck")
	var db = root.get_node("DB")
	var alpha_bounds: Rect2i = db.pose("hero", "idle").get_image().get_used_rect()
	var standing_height: float = -(hero.sprite.position.y + alpha_bounds.position.y) * hero.art_scale
	var animated_height := standing_height * 1.008 + 2.0
	var minimum_clearance := INF
	for i in range(1, 24):
		var lower = level.platforms["P%02d" % i]
		var upper = level.platforms["P%02d" % (i + 1)]
		var gap: float = lower.position.y - upper.position.y
		var clearance: float = gap - upper.visual_height() - animated_height
		minimum_clearance = minf(minimum_clearance, clearance)
		check(gap >= 201.5 and gap <= 212.5 and clearance >= 6.0,
			"P%02d to P%02d gives a real jump and %.1fpx animated head clearance" % [i, i + 1, clearance])
	for pair in [["P02", "R01"], ["P20", "R02"]]:
		var lower = level.platforms[pair[0]]
		var upper = level.platforms[pair[1]]
		var clearance: float = lower.position.y - upper.position.y - upper.visual_height() - animated_height
		check(clearance >= 6.0, "%s above %s no longer intersects a standing hero" % [pair[1], pair[0]])
	check(is_equal_approx(float(level.settings.floor_y), 4770.0) and level.platforms.P24.position.y == 0.0,
		"the 90-percent climb preserves a clear character-sized vertical layout")
	var previous_y := [5300, 5068, 4836, 4612, 4388, 4156, 3924, 3692, 3460, 3228, 2996, 2764,
		2532, 2300, 2068, 1844, 1612, 1388, 1156, 924, 700, 468, 236, 0]
	var scaled := true
	for i in previous_y.size():
		scaled = scaled and absf(level.platforms["P%02d" % (i + 1)].position.y - float(previous_y[i]) * 0.9) < 0.002
	scaled = scaled and absf(level.platforms.R01.position.y - 4836.0 * 0.9) < 0.002 and absf(level.platforms.R02.position.y - 700.0 * 0.9) < 0.002
	check(scaled, "every platform pair keeps exactly 90 percent of its previous vertical separation")
	print("CLOUD PLATFORMS visible_standing_height=", standing_height, " animated_height=", animated_height,
		" min_head_clearance=", minimum_clearance)

func jump_height_checks() -> void:
	var rises: Array[float] = []
	for double in [false, true]:
		await park_hero()
		var start_y: float = hero.position.y
		var highest := start_y
		Input.action_press("jump")
		await frames(2)
		Input.action_release("jump")
		var second := false
		for i in 150:
			highest = minf(highest, hero.position.y)
			if double and not second and hero.jump_count == 1 and hero.velocity.y >= -15.0:
				Input.action_press("jump")
				second = true
			else:
				Input.action_release("jump")
			if i > 5 and hero.is_on_floor():
				break
			await physics_frame
		release()
		rises.append(start_y - highest)
	check(rises[0] > 134.0 and rises[0] < 146.0, "single jump retains its measured ~138px rise")
	check(rises[1] > 241.0 and rises[1] < 261.0, "double jump retains ~250px rise above the 201.6-212.4px steps")
	check(rises[0] < level.platforms.P01.position.y - level.platforms.P02.position.y,
		"a single jump cannot skip the deliberately taller main climbing steps")
	print("CLOUD PLATFORMS measured jump rises=", rises)

func landing_readability_checks() -> void:
	var anchor: Array = root.get_node("DB").art.actors.hero.anchor_px
	var worst_sole_error := 0.0
	for direction in [-1, 1]:
		await park_hero()
		hero.facing = direction
		Input.action_press("jump")
		await frames(2)
		Input.action_release("jump")
		for i in 60:
			await physics_frame
			if hero.is_on_floor():
				break
			var pixels: Rect2i = hero.sprite.texture.get_image().get_used_rect()
			var sole: Vector2 = hero.sprite.to_global(Vector2(pixels.get_center().x, pixels.end.y))
			worst_sole_error = maxf(worst_sole_error, absf(sole.y - hero.global_position.y))
		await frames(2)
		check(hero.is_on_floor() and absf(hero.sprite.position.y + float(anchor[1])) < 0.01,
			"landing restores the standing anchor when facing %d" % direction)
	check(worst_sole_error < 2.5, "visible jump soles stay aligned with physical feet throughout ascent and descent")
	print("CLOUD PLATFORMS max_visible_sole_error=", worst_sole_error)
	# Human input is not always a second tap exactly at the first jump's apex.
	# Exercise representative ordinary, dispersing and summit approaches with a
	# range of early/late taps, using only the actual controls after staging.
	for route_index in [0, 2, 22]:
		var route: Array = ROUTE[route_index]
		var from_id := "P%02d" % (route_index + 1)
		for tap_delay in [12, 16, 22, 28, 34]:
			await settle(Vector2(route[1], level.platforms[from_id].position.y - 1.0))
			var destination = level.platforms[route[0]]
			for i in 240:
				if destination.state == "solid" and destination.weight_time == 0.0:
					break
				await physics_frame
			var landed := false
			for tick in 110:
				release()
				if tick > 0 and level.floor_platform(hero) == level.platforms[route[0]]:
					landed = true
					break
				var dx: float = float(route[2]) - hero.position.x
				if absf(dx) > 6.0:
					Input.action_press("move_right" if dx > 0.0 else "move_left")
				if tick == 0 or tick == tap_delay:
					Input.action_press("jump")
				await physics_frame
			release()
			check(landed, "%s to %s lands with the second tap after %d frames" % [from_id, route[0], tap_delay])

func empty_motion_checks() -> void:
	await park_hero()
	var platform = level.platforms.P09
	var min_x: float = platform.position.x
	var max_x := min_x
	var top_y: float = platform.position.y
	var fixed_y := true
	var reversals := 0
	var direction := 0
	var previous := min_x
	for i in ceili(platform.motion_period * 60.0) + 12:
		await physics_frame
		var x: float = platform.position.x
		min_x = minf(min_x, x)
		max_x = maxf(max_x, x)
		fixed_y = fixed_y and absf(platform.position.y - top_y) < 0.01
		var next_direction := signi(roundi((x - previous) * 1000.0))
		if next_direction != 0:
			if direction != 0 and next_direction != direction:
				reversals += 1
			direction = next_direction
		previous = x
	check(min_x < 310.0 and max_x > 910.0 and reversals >= 2, "unoccupied P09 completes both turns of its horizontal loop")
	check(fixed_y and platform.left() >= 94.0 and platform.right() <= 1126.0, "P09 keeps its jump height and stays inside the cliff gap")
	check(level.floor_platform(hero) == level.platforms.P01, "P09 movement starts independently of the hero's occupancy")
	var phase: float = platform.motion_time
	var location: Vector2 = platform.position
	paused = true
	await frames(12)
	check(is_equal_approx(platform.motion_time, phase) and platform.position.is_equal_approx(location), "pausing freezes the moving platform without advancing its phase")
	paused = false
	await frames(3)
	check(not is_equal_approx(platform.motion_time, phase), "unpausing resumes the same platform loop")

func rider_checks() -> void:
	var platform = level.platforms.P09
	await settle(Vector2(platform.position.x, platform.position.y - 1.0))
	check(level.floor_platform(hero) == platform, "hero lands on the moving deck")
	var offset: float = hero.position.x - platform.position.x
	var max_drift := 0.0
	var lost_floor := 0
	var idle_run_weight := 0.0
	for i in ceili(platform.motion_period * 60.0) + 12:
		await physics_frame
		max_drift = maxf(max_drift, absf(hero.position.x - platform.position.x - offset))
		idle_run_weight = maxf(idle_run_weight, hero.run_weight)
		if level.floor_platform(hero) != platform:
			lost_floor += 1
	check(max_drift < 5.0 and lost_floor < 3, "idle hero follows P09 through both turns without slipping")
	check(idle_run_weight < 0.01, "standing on P09 keeps the idle pose instead of running in place")
	print("CLOUD PLATFORMS rider max_relative_drift=", max_drift, " lost_floor_frames=", lost_floor)
	Input.action_press("move_right")
	await frames(12)
	check(hero.run_weight > 0.5 and hero.velocity.x > 100.0, "walking across P09 still shows the running pose")
	Input.action_release("move_right")
	await frames(12)
	# Depart during the fast part of the loop; an idle jump should retain the
	# established vertical arc rather than inherit the platform's lateral velocity.
	for i in 500:
		if absf(platform.get_constant_linear_velocity().x) > 70.0 or absf(sin(platform.motion_time / platform.motion_period * TAU)) > 0.75:
			break
		await physics_frame
	var departure_x: float = hero.position.x
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	await frames(8)
	check(not hero.is_on_floor() and hero.velocity.y < 0.0, "a normal jump detaches cleanly from P09")
	check(absf(hero.velocity.x) < 1.0 and absf(hero.position.x - departure_x) < 6.0, "jumping off adds no unexpected horizontal launch speed")
	await park_hero()
	var beast = load("res://scripts/cloud_enemy.gd").new()
	beast.arena = level
	beast.kind = "beast"
	beast.slot = 0
	beast.reward_id = "platform_carry_fixture"
	beast.lower_limit = float(level.settings.world_size[1])
	beast.upper_limit = 0.0
	beast.position = Vector2(platform.position.x + 65.0, platform.position.y - 1.0)
	level.actors.add_child(beast)
	beast.state = "windup"
	beast.timer = 1000.0
	await frames(9)
	check(level.floor_platform(beast) == platform, "a real ground enemy can land on P09")
	var enemy_offset: float = beast.position.x - platform.position.x
	var enemy_drift := 0.0
	for i in ceili(platform.motion_period * 60.0) + 12:
		await physics_frame
		enemy_drift = maxf(enemy_drift, absf(beast.position.x - platform.position.x - enemy_offset))
	check(enemy_drift < 5.0 and level.floor_platform(beast) == platform, "a winding-up enemy is carried through both turns with the deck")
	print("CLOUD PLATFORMS enemy max_relative_drift=", enemy_drift)
	beast.queue_free()
	await frames(2)

func boarding_phase_checks() -> void:
	var platform = level.platforms.P09
	# Advance the real loop while waiting on P01. Do not reset its phase, move its
	# collider or disable movement to manufacture a successful jump.
	for target_phase in [0.2, 3.5, 8.8]:
		await park_hero()
		var wait_seconds := fposmod(target_phase - float(platform.motion_time), float(platform.motion_period))
		await frames(ceili(wait_seconds * 60.0))
		await settle(Vector2(600.0, level.platforms.P08.position.y - 1.0))
		var boarding_phase: float = platform.motion_time
		var boarded := await follow_step(ROUTE[7])
		check(boarded and level.floor_platform(hero) == platform,
			"P08 can board moving P09 from arrival phase %.2fs" % boarding_phase)
		var reached := false
		if boarded:
			reached = await follow_step(ROUTE[8])
		check(reached and level.floor_platform(hero) == level.platforms.P10,
			"P09 can carry the hero into a normal P10 jump from phase %.2fs" % boarding_phase)

func scatter_checks() -> void:
	for entry: Array in SCATTER_FALLS:
		var platform = level.platforms[entry[0]]
		await park_hero()
		for i in 210:
			if platform.state == "solid":
				break
			await physics_frame
		await settle(Vector2(entry[1], platform.position.y - 1.0))
		check(level.floor_platform(hero) == platform and platform.state == "solid" and platform.weight_time > 0.0,
			entry[0] + " starts its hold countdown on a real landing")
		var initial_weight: float = platform.weight_time
		# Leaving does not cancel a triggered dispersal.
		hero.position = Vector2(260.0, level.platforms.P01.position.y - 1.0)
		hero.velocity = Vector2.ZERO
		var hold_frames := 0
		while platform.state == "solid" and hold_frames < 90:
			await physics_frame
			hold_frames += 1
		var hold_seconds := initial_weight + hold_frames / 60.0
		check(platform.state == "thinning" and not platform.collider.disabled and hold_seconds >= 0.98 and hold_seconds < 1.08,
			entry[0] + " warns after one second even after the hero leaves")
		var thin_frames := 0
		while platform.state == "thinning" and thin_frames < 30:
			await physics_frame
			thin_frames += 1
		await frames(2)
		check(platform.state == "dispersed" and platform.collider.disabled and thin_frames >= 17 and thin_frames <= 20,
			entry[0] + " loses collision after its 0.3s thinning warning")
		var return_frames := 2
		while platform.state == "dispersed" and return_frames < 140:
			await physics_frame
			return_frames += 1
		await frames(2)
		check(platform.state == "solid" and not platform.collider.disabled and return_frames >= 118 and return_frames <= 124,
			entry[0] + " restores its collision two seconds after dispersing")
		await settle(Vector2(entry[1], platform.position.y - 1.0))
		var landed_below := ""
		for i in 150:
			await physics_frame
			if hero.position.y > platform.position.y + 10.0:
				var floor_ = level.floor_platform(hero)
				if floor_ != null:
					landed_below = str(floor_.name)
					break
		check(landed_below == entry[2], entry[0] + " safely releases the hero to " + entry[2])
		if landed_below != entry[2]:
			print("CLOUD PLATFORMS fall ", entry[0], " actual=", landed_below, " hero=", hero.position)
		if entry[0] == "P18":
			var reached_fixed := false
			for i in 210:
				await physics_frame
				if level.floor_platform(hero) == level.platforms.P14:
					reached_fixed = true
					break
			check(reached_fixed and not hero.dead, "P18 then P16 dispersal ultimately lands on permanent P14")
	await park_hero()
	var fixed_solid := true
	for id: String in level.platforms:
		var platform = level.platforms[id]
		if platform.style not in ["dispersing", "moving"]:
			fixed_solid = fixed_solid and platform.state == "solid" and not platform.collider.disabled
	check(fixed_solid, "all permanent decks remain solid after the terrain cycles")

func capture_platforms(id: String) -> void:
	if not visual:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://validation/cloud_platforms/" + id + ".png")

func checkpoint_layout_checks() -> void:
	var sand: int = session.profile.materials.spirit_sand
	var hero_level: int = session.profile.level
	for prior: Dictionary in [
		{"version": 1, "heights": [3000, 2350, 1315, 555]},
		{"version": 2, "heights": [5300, 4156, 2300, 924]},
	]:
		for i in level.settings.encounters.size():
			var encounter: Dictionary = level.settings.encounters[i].duplicate(true)
			var cleared_ids: Array = []
			for j in i:
				cleared_ids.append(level.settings.encounters[j].id)
			session.checkpoint.checkpoint_id = encounter.id
			session.checkpoint.spawn = [encounter.rest_x, prior.heights[i]]
			session.checkpoint.cloud_layout_version = prior.version
			session.checkpoint.cleared_encounter_ids = cleared_ids
			session.checkpoint.encounter_reward_claims = ["previous_layout_reward"]
			game.retry()
			bind_level()
			await frames(7)
			var label := "v%d %s" % [prior.version, encounter.id]
			check(level.floor_platform(hero) == level.platforms[encounter.entry]
				and session.checkpoint.spawn[1] == level.platforms[encounter.entry].position.y,
				label + " checkpoint relocates to its logical entry deck")
			check(level.cleared == cleared_ids and "previous_layout_reward" in level.claimed
				and session.profile.materials.spirit_sand == sand and session.profile.level == hero_level,
				label + " retains cleared groups, claimed rewards and growth")

func preview() -> void:
	if not visual:
		return
	await park_hero()
	await frames(180)
	var platform = level.platforms.P09
	await settle(Vector2(platform.position.x, platform.position.y - 1.0))
	level.camera.position = Vector2(660.0, platform.position.y - 110.0)
	await capture_platforms("moving_deck")
	await park_hero()
	platform = level.platforms.P12
	for i in 210:
		if platform.state == "solid":
			break
		await physics_frame
	await settle(Vector2(650.0, platform.position.y - 1.0))
	level.camera.position = Vector2(660.0, platform.position.y - 110.0)
	await capture_platforms("scatter_armed")
	while platform.state == "solid":
		await physics_frame
	await capture_platforms("scatter_warning")
	while platform.state == "thinning":
		await physics_frame
	await capture_platforms("scatter_dispersed")

func run() -> void:
	visual = DisplayServer.get_name() != "headless"
	await setup_terrain()
	if "--cloud-platform-preview" in OS.get_cmdline_user_args():
		await preview()
		print("CLOUD PLATFORMS preview screenshots saved")
		root.get_node("GameAudio").quit_game()
		return
	layout_checks()
	await jump_height_checks()
	await landing_readability_checks()
	await empty_motion_checks()
	await rider_checks()
	await boarding_phase_checks()
	await scatter_checks()
	await preview()
	await checkpoint_layout_checks()
	release()
	print("CLOUD PLATFORMS ", checks, " checks, ", failures, " failures")
	root.get_node("GameAudio").quit_game(0 if failures == 0 else 1)
