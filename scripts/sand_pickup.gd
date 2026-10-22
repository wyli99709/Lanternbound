extends Node2D
## 灵砂地面掉落物：不吸附、不浮动、不跟随。
## 只有人物脚底接触（水平接近且脚在地面高度）时才计入数量。

var value := 2
var arena
var player
var collected := false
var t := 0.0
var icon: Sprite2D

func _ready() -> void:
	z_index = 1
	icon = Sprite2D.new()
	icon.texture = DB.texture("assets/ui/spirit_sand.png")
	icon.scale = Vector2.ONE*0.18
	icon.position = Vector2(0,-24)
	add_child(icon)
	queue_redraw()

func _process(delta: float) -> void:
	if collected:
		return
	t += delta
	queue_redraw()
	if not is_instance_valid(player) or player.dead:
		return
	# 以人物根节点（脚底）判断接触：水平靠近 + 脚已落到地面高度。
	var dx: float = absf(player.global_position.x-global_position.x)
	var dy: float = player.global_position.y-global_position.y
	if dx<32.0 and dy>-16.0 and dy<18.0:
		collect()

func collect() -> void:
	if collected:
		return
	collected = true
	set_process(false)
	if is_instance_valid(arena) and self in arena.pickups:
		arena.pickups.erase(self)
	Session.add_sand(value)
	if is_instance_valid(arena):
		arena.popup(global_position+Vector2(0,-72),"+"+str(value)+" 灵砂",Color("f6a04d"))
	# 拾取后立刻消失，不生成跟随人物的图标。
	queue_free()

func _draw() -> void:
	# 地面阴影和一圈缓慢呼吸的灵光；图标本身保持静止。
	draw_set_transform(Vector2(0,-2),0,Vector2(1,0.25))
	draw_circle(Vector2.ZERO,24,Color(0.03,0.12,0.10,0.26))
	draw_set_transform(Vector2.ZERO)
	var glow := 0.075+sin(t*2.4)*0.02
	draw_circle(Vector2(0,-24),26,Color(1,0.75,0.30,glow))
