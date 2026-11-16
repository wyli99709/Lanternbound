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

func reset_dodge_fixture() -> void:
	boss.set_physics_process(false)
	for action in ["jump","move_left","move_right"]: Input.action_release(action)
	await clear()
	boss.position = Vector2(15200,620)
	boss.state = "idle"
	boss.timer = 99
	level.player.position = Vector2(14800,620)
	level.player.velocity = Vector2.ZERO
	level.player.state = "idle"
	level.player.hp = root.get_node("Session").stats().hp
	level.player.invulnerable = 0
	level.player.hurt_lock = 0
	await frames(4)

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
	# Sample every charge pose and its transitions in both directions. The
	# entire opaque quad must stay in front of the mouth, even at full size.
	for facing_ in [-1,1]:
		for move_ in ["pearl","jet"]:
			await clear()
			level.player.position.x = boss.position.x+facing_*500
			boss.begin_move(move_,0.85)
			var face_clear = true
			for p in [0.0,0.08,0.2,0.34,0.35,0.5,0.69,0.7,0.9,0.96,1.0]:
				boss.timer = boss.windup_duration*(1-p)
				boss.update_visual(0)
				boss.cast_fx.refresh()
				var charge = boss.cast_fx.charge
				var clearance: float = facing_*(charge.position.x-boss.mouth_offset().x)-charge.scale.x
				face_clear = face_clear and charge.visible and clearance>4
			check(face_clear,"%s charge stays clear of all face poses on facing %d"%[move_,facing_])
			if move_=="pearl":
				var charge_origin: Vector2 = boss.position+boss.cast_fx.charge.position
				boss.execute_move()
				check(attacks("pearl")[0].position.distance_to(charge_origin)<0.1,"pearl release joins the final charge position on facing %d"%facing_)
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
		check(jet.damage==26 and jet.duration==0.48 and jet.damage_rect().size.y==152,"jet retains damage and duration with a wider cone")
		check(is_instance_valid(jet.visual_fx) and jet.visual_fx.body.visible,"live jet uses animated water surface")
		var near_probe = Rect2(jet.position+Vector2(facing_*40-4,-65),Vector2(8,8))
		var far_probe = Rect2(jet.position+Vector2(facing_*jet.length*0.9-4,-62),Vector2(8,8))
		check(not jet.intersects_hurt(near_probe),"near nozzle has no invisible rectangular side damage")
		check(jet.intersects_hurt(far_probe),"far water breath expands into a real area attack")
		check(jet.visual_fx.body.material.get_shader_parameter("sprite_sheet")!=null,"water material uses the painted sequence atlas")
		var before: float = jet.clock
		var material_age = jet.visual_fx.body.material.get_shader_parameter("age")
		paused = true
		for i in 8: await process_frame
		check(jet.clock==before,"pause freezes projectile and water clock")
		check(jet.visual_fx.body.material.get_shader_parameter("age")==material_age,"pause freezes water frame interpolation")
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
		check(columns[0].damage_rect().size==Vector2(140,350),"column body has a matching wider area footprint")
		check(columns[0].visual_fx.body.material!=columns[1].visual_fx.body.material,"overlapping columns own independent shader state")
	await clear()
	boss.phase = 1
	boss.position = Vector2(15140,620)
	level.player.position = Vector2(14620,620)
	boss.begin_move("pearl",0.1)
	boss.execute_move()
	var pearl = attacks("pearl")[0]
	var release = load("res://scripts/dragon_cast_layout.gd").release_socket(boss.facing)
	check(pearl.position.distance_to(boss.position+release)<0.1,"pearl launches from the clear charge socket")
	check(pearl.damage==22 and pearl.speed==265,"pearl retains damage and projectile speed")
	await clear()
	for facing_ in [-1,1]:
		var wave = boss.make_attack("wave",Vector2(14900,600),Vector2(facing_,0),0,3,23)
		check(wave.intersects_hurt(Rect2(wave.position+Vector2(facing_*50-4,-110),Vector2(8,8))),"wave crest is a damaging area on facing %d"%facing_)
		check(not wave.intersects_hurt(Rect2(wave.position+Vector2(0,-205),Vector2(8,8))),"jumping above the wave clears the attack")
		check(not wave.intersects_hurt(Rect2(wave.position+Vector2(-facing_*80-4,-125),Vector2(8,8))),"upper trailing spray does not cause phantom damage")
	await clear()
	level.player.position = Vector2(14620,620)
	level.player.invulnerable = 0
	level.player.hp = 500
	var blast = boss.make_attack("pearl",level.player.position+Vector2(80,-70),Vector2.LEFT,0,4,22)
	blast.detonate()
	check(level.player.hp==478,"pearl explosion damages within its 112px area")
	blast.detonate()
	check(level.player.hp==478,"pearl explosion cannot damage twice")
	level.player.invulnerable = 0
	var outside = boss.make_attack("pearl",level.player.position+Vector2(160,-70),Vector2.LEFT,0,4,22)
	outside.detonate()
	check(level.player.hp==478,"pearl blast does not damage outside its radius")
	level.player.invulnerable = 99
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
	await reset_dodge_fixture()
	var before_hp: int = level.player.hp
	boss.begin_move("jet",0.85)
	boss.set_physics_process(true)
	var used_double = false
	for tick in 100:
		Input.action_release("jump")
		if tick in [27,45]: Input.action_press("jump")
		used_double = used_double or level.player.jump_count==2
		await frames(1)
	check(level.player.hp==before_hp and used_double,"real double-jump input clears the expanded water breath")
	await reset_dodge_fixture()
	before_hp = level.player.hp
	boss.make_attack("wave",Vector2(15130,600),Vector2.LEFT,0,3,23)
	used_double = false
	for tick in 100:
		Input.action_release("jump")
		if tick in [16,28]: Input.action_press("jump")
		used_double = used_double or level.player.jump_count==2
		await frames(1)
	check(level.player.hp==before_hp and used_double,"real double-jump input clears the rolling wave wall")
	await reset_dodge_fixture()
	before_hp = level.player.hp
	boss.make_attack("column",Vector2(14800,620),Vector2.LEFT,0.9,0.6,24)
	for tick in 100:
		Input.action_release("move_left")
		if tick<36: Input.action_press("move_left")
		await frames(1)
	check(level.player.hp==before_hp,"real horizontal movement clears the wider water column")
	for action in ["jump","move_left","move_right"]: Input.action_release(action)
	await clear()
	check(level.shots.get_child_count()==0,"clearing arena also clears boss effects")
	print("DRAGON RESULT ",checks," checks; failures=",failures)
	root.get_node("GameAudio").quit_game(0 if failures.is_empty() else 1)
