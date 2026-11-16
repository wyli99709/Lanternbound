extends SceneTree

var game
var arena
var hero
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label_: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("MOUNTAIN ","PASS " if ok else "FAIL ",label_)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func release() -> void:
	for action in ["move_left","move_right","jump"]:
		Input.action_release(action)

func place(at: Vector2) -> void:
	release()
	hero.position = at
	hero.velocity = Vector2.ZERO
	await frames(5)

func press_jump(jumps: int, sent: int) -> int:
	var first: bool = sent==0 and hero.is_on_floor()
	var second: bool = sent==1 and hero.jump_count==1 and hero.velocity.y>=-15.0
	if sent<jumps and (first or second):
		Input.action_press("jump")
		return sent+1
	return sent

func jump_peak(jumps: int) -> float:
	var sent := 0
	var peak: float = hero.position.y
	for i in 120:
		release()
		sent = press_jump(jumps,sent)
		await physics_frame
		peak = minf(peak,hero.position.y)
		if i>10 and hero.is_on_floor():
			break
	release()
	return peak

func go(at: Vector2, jumps := 0) -> bool:
	var sent := 0
	for i in 230:
		release()
		var dx: float = at.x-hero.position.x
		if absf(dx)<10.0 and absf(at.y-hero.position.y)<2.0 and hero.is_on_floor():
			return true
		if absf(dx)>5.0:
			Input.action_press("move_right" if dx>0 else "move_left")
		sent = press_jump(jumps,sent)
		await physics_frame
	release()
	print("MOUNTAIN target ",at," actual ",hero.position)
	return false

func follow(points: Array) -> bool:
	for point in points:
		if not await go(Vector2(point[0],point[1]),point[2]):
			return false
	return true

func land_with_two_taps(at: Vector2, direction: String, interval: int, deck: Rect2, run_up := 0) -> bool:
	await place(at)
	Input.action_press(direction)
	await frames(run_up)
	for i in 110:
		if i==0 or i==interval:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		await physics_frame
		if i>interval+3 and hero.is_on_floor():
			release()
			return absf(hero.position.y-deck.position.y)<2.0 and hero.position.x>=deck.position.x and hero.position.x<=deck.end.x
	release()
	return false

func water_checks() -> void:
	arena.cleared = ["tutorial","encounter_a"]
	await place(Vector2(1960,620))
	var hp: int = hero.hp
	var wet_frames := 0
	var longest_wade := 0
	var stone_speed := false
	var creek_in_view := false
	Input.action_press("move_right")
	for i in 300:
		await physics_frame
		if hero.is_on_floor() and is_equal_approx(hero.velocity.x,195.0):
			wet_frames += 1
			longest_wade = maxi(longest_wade,wet_frames)
			var screen_y: float = hero.position.y-arena.camera.get_screen_center_position().y+360.0
			creek_in_view = creek_in_view or screen_y<630.0
		else:
			wet_frames = 0
		if hero.position.x>2335 and hero.position.x<2370:
			stone_speed = stone_speed or (is_equal_approx(hero.velocity.x,260.0) and absf(hero.position.y-624.0)<2.0)
		if hero.position.x>2680:
			break
	release()
	check(longest_wade>=40 and stone_speed and hero.position.x>2680,"walk through the longer creek and regain speed on its stepping stone")
	check(creek_in_view,"creek framing keeps the player's feet above the shortcut bar")
	check(hero.hp==hp and arena.water_notice_shown,"creek teaches the effect without damage")
	arena.set_physics_process(false)
	await place(Vector2(3210,660))
	Input.action_press("move_right")
	await frames(65)
	check(is_equal_approx(hero.velocity.x,195.0) and hero.is_on_floor() and absf(hero.position.y-660.0)<2.0 and hero.position.x<3490,
		"B recessed bed is 40 px below the shore and slows travel for over a second")
	Input.action_press("jump")
	await frames(8)
	check(hero.position.x<3550 and not hero.is_on_floor() and is_equal_approx(hero.velocity.x,260.0),"jumping out of B water restores speed before reaching shore")
	release()
	await place(Vector2(3090,620))
	check(await go(Vector2(3610,620)) and is_equal_approx(arena.ground_walk_scale(hero.position),1.0),"B connects both dry banks through walkable underwater slopes")
	await place(Vector2(5750,318))
	check(hero.is_on_floor() and is_equal_approx(arena.ground_walk_scale(hero.position),1.0),"C platform directly above water stays dry")
	await place(Vector2(5460,620))
	check(await follow([[5660,660,0],[5960,620,0],[6230,660,0],[6450,620,0]]),
		"C descends into both physical basins and climbs back to the central and far banks")

func deck_routes() -> void:
	await place(Vector2(3080,464))
	var single := await jump_peak(1)
	check(single>318.0 and absf(single-(464.0-138.0))<3.0,"single K cannot reach the upper deck from the raised low deck")
	await place(Vector2(3340,660))
	check(await jump_peak(2)>318.0,"a full double jump from the water bed cannot skip B's low deck")
	var decks: Dictionary = arena.terrain.decks
	for interval in [10,18,31]:
		check(await land_with_two_taps(Vector2(2875,620),"move_right",interval,decks.b_step),
			"B dry bank to low deck, two unassisted K taps "+str(interval)+" frames apart")
		check(await land_with_two_taps(Vector2(3090,464),"move_right",interval,decks.b_deck),
			"B low deck to upper deck, two unassisted K taps "+str(interval)+" frames apart")
		check(await land_with_two_taps(Vector2(5470,464),"move_right",interval,decks.c_left_deck,6),
			"C left ascent with a short run-up, two K taps "+str(interval)+" frames apart")
		check(await land_with_two_taps(Vector2(6485,460),"move_left",interval,decks.c_right_deck,6),
			"C right ascent with a short run-up, two K taps "+str(interval)+" frames apart")
	await place(Vector2(2915,620))
	check(await follow([[3050,464,2],[3120,464,0],[3320,318,2],[3510,318,0],[3630,620,0]]),
		"B double jumps both heights and descends to the dry bank")
	await place(Vector2(5275,620))
	check(await follow([[5405,464,2],[5480,464,0],[5690,318,2],[5870,318,0],[6090,310,1],[5965,620,0]]),
		"C left ascent and jump between high decks reach the central dry ground")
	await place(Vector2(6440,620))
	check(await follow([[6520,460,2],[6445,460,0],[6260,310,2]]),
		"C right bank reaches both decks by the same input pattern")

func guard_and_drop() -> void:
	await place(Vector2(3100,620))
	var content = root.get_node("DB")
	arena.start_encounter(content.level.encounters[2])
	var guard = arena.living[1]
	var ground_enemy = arena.living[0]
	arena.living[2].set_physics_process(false)
	await frames(185)
	check(guard.on_guard_deck() and absf(guard.position.x-3245.0)<2.0,"platform puppet holds the ledge while the hero runs below")
	check(absf(ground_enemy.position.y-660.0)<2.0,"ground puppet descends into the same basin while pursuing the hero")
	arena.living[2].take_damage(999)
	var ground_x: float = ground_enemy.position.x
	ground_enemy.take_damage(999)
	await frames(2)
	check(arena.pickups.any(func(pickup): return absf(pickup.position.x-ground_x)<1.0 and absf(pickup.position.y-660.0)<1.0),
		"ground sand lands on the recessed bed")
	check(arena.wave==0 and arena.gates.get_child_count()==2 and arena.living==[guard],"ground and moth kills do not advance while the platform guard lives")
	var drop_x: float = guard.position.x
	guard.take_damage(999)
	await frames(2)
	var drop
	for pickup in arena.pickups:
		if absf(pickup.position.x-drop_x)<1.0:
			drop = pickup
	check(is_instance_valid(drop) and absf(drop.position.y-318.0)<1.0,"platform sand lands on the deck")
	check(arena.wave==1 and arena.living.size()==3 and arena.gates.get_child_count()==2,"clearing both layers advances to B's second wave")
	await place(Vector2(drop_x,660))
	check(is_instance_valid(drop) and not drop.collected,"sand on the deck cannot be collected from the ground below")
	await place(Vector2(3325,318))
	check(await go(Vector2(3270,318)) and not is_instance_valid(drop),"walking over the deck collects its sand")

	await place(Vector2(3650,620))
	var second_guard = arena.living[1]
	for enemy in arena.living:
		enemy.set_physics_process(enemy==second_guard)
	await frames(245)
	var held_right_edge: bool = second_guard.on_guard_deck() and absf(second_guard.position.x-3545.0)<2.0
	second_guard.take_damage(1,1,70.0)
	await frames(62)
	check(held_right_edge and second_guard.is_on_floor() and absf(second_guard.position.y-620.0)<2.0 and not second_guard.dead,
		"a heavy hit at the ledge pushes a living puppet to the lower fight, landing at "+str(second_guard.position))
	for enemy in arena.living.duplicate():
		enemy.take_damage(999)
	await frames(3)
	check("encounter_b" in arena.cleared and arena.active.is_empty() and arena.gates.get_child_count()==0,
		"the exit opens when the last living puppet on either layer dies")

func run() -> void:
	var session = root.get_node("Session")
	if not session.save_path.begins_with("res://validation/"):
		push_error("Run the mountain layout test with --performance-probe for an isolated save.")
		root.get_node("GameAudio").quit_game(1)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	session.new_game()
	game.start_run()
	arena = game.level
	hero = arena.player
	await water_checks()
	await deck_routes()
	await guard_and_drop()
	release()
	print("MOUNTAIN RESULT ",checks," checks, ",failures," failures")
	root.get_node("GameAudio").quit_game(1 if failures else 0)
