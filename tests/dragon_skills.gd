extends SceneTree
var failures: Array[String] = []
var checks = 0
var game
var level
var boss

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count: await physics_frame

func check(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message)
	print("DRAGON ","PASS " if value else "FAIL ",message)

func clear() -> void:
	level.clear_shots()
	await frames(2)

func attacks(kind: String) -> Array:
	var result: Array = []
	for shot in level.shots.get_children():
		if "boss_attack" in shot and shot.kind==kind: result.append(shot)
	return result

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	level = game.level
	for enemy in level.living: enemy.queue_free()
	level.living.clear()
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	level.active = {"id":"sea_boss"}
	level.lock_bounds(Vector2(14320,15500))
	level.player.position = Vector2(14620,620)
	level.player.invulnerable = 99
	boss = level.spawn_sea_enemy("dragon",Vector2(15140,620))
	level.boss = boss
	boss.set_physics_process(false)
	await frames(2)
	for facing_ in [-1,1]:
		await clear()
		level.player.position.x = boss.position.x+facing_*400
		boss.begin_move("jet",0.03)
		boss.execute_move()
		await frames(4)
		var shots = attacks("jet")
		check(shots.size()==1,"one jet on facing %d"%facing_)
		if shots.is_empty(): continue
		var jet = shots[0]
		check(jet.position.distance_to(boss.position+boss.mouth_offset())<0.1,"jet starts at release mouth on facing %d"%facing_)
		check(absf(jet.position.x+facing_*jet.length-(boss.position.x+facing_*650))<0.1,"jet preserves far endpoint on facing %d"%facing_)
		check(jet.damage==26 and jet.duration==0.48 and jet.damage_rect().size.y==52,"jet preserves damage and active duration")
		check(is_instance_valid(jet.visual_fx) and jet.visual_fx.body.visible,"live jet uses animated water surface")
		var before: float = jet.clock
		paused = true
		for i in 8: await process_frame
		check(jet.clock==before,"pause freezes projectile and water clock")
		paused = false
		await frames(32)
		check(not is_instance_valid(jet),"jet stops dealing damage after active window")
		await frames(15)
		check(level.shots.get_child_count()==0,"jet and residual water clean up")
	await clear()
	boss.phase = 2
	level.player.position = Vector2(14620,620)
	boss.begin_move("columns",0.1)
	var columns = attacks("column")
	check(columns.size()==2,"phase two keeps two water columns")
	if columns.size()==2:
		check(columns[1].warning>columns[0].warning,"second water column remains staggered")
		await frames(40)
		check(columns[0].activated and not columns[1].activated,"warning and active windows remain distinct")
		check(columns[0].damage_rect().size==Vector2(84,350),"column effect retains existing danger rectangle")
		check(columns[0].visual_fx.body.material!=columns[1].visual_fx.body.material,"overlapping columns own independent shader state")
	await clear()
	boss.phase = 1
	boss.position = Vector2(15140,620)
	level.player.position = Vector2(14620,620)
	boss.begin_move("pearl",0.1)
	boss.execute_move()
	var pearl = attacks("pearl")[0]
	check(pearl.position.distance_to(boss.position+boss.mouth_offset())<0.1,"pearl launches from release mouth")
	check(pearl.damage==22 and pearl.speed==265,"pearl retains damage and projectile speed")
	await clear()
	seed(109)
	var expected = randf()
	seed(109)
	load("res://scripts/dragon_vfx.gd").burst(level.shots,boss.position,"ground")
	check(randf()==expected,"visual droplets do not consume boss selection RNG")
	await clear()
	var released = boss.make_attack("pearl",boss.position+Vector2(-200,-100),Vector2.LEFT,0,4,22)
	boss.begin_move("jet",2.0)
	var queued = attacks("jet")[0]
	boss.countered()
	await frames(3)
	check(not is_instance_valid(queued),"counter cancels a jet that has not been released")
	check(is_instance_valid(released),"counter does not erase an already released pearl")
	await clear()
	boss.begin_move("dive",0.03)
	var destination: Vector2 = boss.locked
	boss.set_physics_process(true)
	await frames(6)
	check(boss.state=="dive" and not boss.take_damage(100),"dive preserves invulnerability")
	await frames(40)
	check(absf(boss.position.x-destination.x)<0.1 and boss.state=="recover","dive surfaces at locked destination with recovery")
	boss.set_physics_process(false)
	check(is_instance_valid(boss.sprite.texture),"surfacing retains character animation")
	await clear()
	check(level.shots.get_child_count()==0,"clearing arena also clears boss effects")
	print("DRAGON RESULT ",checks," checks; failures=",failures)
	quit(0 if failures.is_empty() else 1)
