extends Node
var game
var failed = false
var hero
var level
var left_travel = 0.0
var last_x = 0.0

func tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	Input.action_release(action)

func frame() -> void:
	await get_tree().physics_frame
	left_travel+=maxf(0,last_x-hero.position.x)
	last_x = hero.position.x

func release() -> void:
	for action in ["move_left","move_right","jump","interact"]: Input.action_release(action)

func go(x: float,y: float,jump: bool=false) -> bool:
	var jump_down = false
	for tick in 900:
		release()
		if hero.dead: break
		var dx = x-hero.position.x
		if absf(dx)<12 and absf(y-hero.position.y)<16 and hero.is_on_floor():
			print("ROUTE landed ",Vector2(x,y)," actual=",hero.position)
			return true
		if absf(dx)>7: Input.action_press("move_right" if dx>0 else "move_left")
		var press_jump = jump and not jump_down and (hero.is_on_floor() or hero.jump_count==1 and hero.velocity.y>=-30 and hero.velocity.y<100)
		if press_jump: Input.action_press("jump")
		jump_down = press_jump
		await frame()
	print("ROUTE FAIL target=",Vector2(x,y)," actual=",hero.position," dead=",hero.dead)
	failed = true
	return false

func seal(index: int) -> bool:
	release()
	await tap("interact")
	await frame()
	var opened = level.mechanisms[index].opened
	print("ROUTE seal ",index," opened=",opened)
	if not opened: failed = true
	return opened

func ride(id: String) -> bool:
	release()
	for tick in 1500:
		await frame()
		if hero.dead: break
		if id=="well" and hero.position.y<365 and hero.is_on_floor():
			print("ROUTE water well carried hero=",hero.position)
			return true
		if id=="ferry" and hero.position.x>level.lifts[1].destination.x-50 and hero.is_on_floor():
			print("ROUTE water ferry carried hero=",hero.position)
			return true
	failed = true
	print("ROUTE FAIL lift=",id," hero=",hero.position)
	return false

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	level = game.level
	hero = level.player
	# Only enemies are disabled. Movement, jumps, lift riding and E use real input;
	# there are no position writes along this continuous route.
	level.cleared = ["sea_0","sea_1","sea_2","sea_3","sea_4","sea_5","sea_6","sea_7"]
	level.boss_started = true
	last_x = hero.position.x
	var route = [
		[340,620,false],[600,510,true],[900,400,true],[1250,620,false],
		[1550,700,false],[2060,700,false],[2320,580,true],[2210,580,false],
		[2070,380,true],[1910,380,false],[1690,180,true],["seal",0],
		[2580,700,false],[3060,700,false],[3180,700,false],[3390,580,true],
		[3670,650,true],[4000,790,true],[4380,800,true],
		[4760,800,false],["ride","well"],[5060,420,true],
		[5940,420,false],[6250,360,true],[6700,420,false],[7040,800,false],[6880,760,true],[6450,800,false],["seal",1],
		[6700,800,false],[6890,760,true],[7100,800,false],[7380,800,false],[7580,680,true],[7830,560,true],[8090,440,true],
		[7800,330,true],[7710,330,false],[7480,210,true],["seal",2],[7770,330,false],[8090,440,false],[8600,680,false],[8830,800,false],
		[9210,680,true],[9340,680,false],[9570,560,true],[9670,560,false],[9910,620,true],[10090,620,false],[10540,800,false],[10760,680,true],
		[10890,680,false],["ride","ferry"],[12000,500,true],[12250,500,false],
		[12460,500,false],[12750,620,false],[13050,500,true],[13360,380,true],[13650,260,true],[13420,380,false],[13240,380,false],
		[13000,200,true],["seal",3],[13420,380,false],[13650,260,true],[13970,500,false],[14150,700,false],[14350,620,true],
	]
	var lower_route = "--sea-low-route" in OS.get_cmdline_user_args()
	if lower_route:
		# Separate lower-branch fixture; no position writes after this initial setup.
		hero.position = Vector2(8830,800)
		last_x = hero.position.x
		for i in 5: await frame()
		route = [[8860,800,false],[9210,680,true],[9630,860,false],[9860,740,true],[10070,620,true],[10540,800,false],[10760,680,true]]
	for point in route:
		var ok = false
		if point[0] is String:
			ok = await seal(point[1]) if point[0]=="seal" else await ride(point[1])
		else: ok = await go(point[0],point[1],point[2])
		if not ok: break
	release()
	if not failed and not lower_route and left_travel<900:
		failed = true
		print("ROUTE FAIL insufficient switchback travel ",left_travel)
	print("ROUTE ","FAIL" if failed else "PASS"," lower wreck detour" if lower_route else " eight distinct sections","; leftward=",left_travel," final=",hero.position)
	GameAudio.quit_game(1 if failed else 0)
