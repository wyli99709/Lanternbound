extends Node2D
## 小怪死亡后留在地面的灵砂。玩家靠近后图标飞向人物，
## 真正接触时才调用 Session.add_sand()，捡到之前不计入数量。

var value := 2
var arena
var player
var collected := false
var magnetized := false
var t := 0.0
var icon: Sprite2D

func _ready() -> void:
	z_index = 1
	icon = Sprite2D.new()
	icon.texture = DB.texture("assets/ui/spirit_sand.png")
	icon.scale = Vector2.ONE*0.18
	icon.position = Vector2(0,-32)
	add_child(icon)
	queue_redraw()

func _process(delta: float) -> void:
	if collected:
		return
	t += delta
	if not is_instance_valid(player) or player.dead:
		return
	var touch_point: Vector2 = player.global_position+Vector2(0,-24)
	var distance: float = touch_point.distance_to(global_position)
	if distance<170.0:
		magnetized = true
	if magnetized:
		icon.global_position = icon.global_position.move_toward(player.global_position+Vector2(0,-56),delta*300.0)
	else:
		icon.position = Vector2(0,-32.0+sin(t*3.0)*3.5)
		icon.rotation = sin(t*2.0)*0.08
	if distance<60.0:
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
		arena.popup(global_position+Vector2(0,-78),"+"+str(value)+" 灵砂",Color("f6a04d"))
	var target: Vector2 = player.global_position+Vector2(0,-62)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(icon,"global_position",target,0.24)
	tween.tween_property(icon,"scale",Vector2.ONE*0.03,0.24)
	tween.tween_property(icon,"modulate:a",0.0,0.24)
	tween.chain().tween_callback(queue_free)

func _draw() -> void:
	# 地面阴影和一圈很淡的灵光，让掉落物在草地上更醒目。
	draw_set_transform(Vector2(0,-2),0,Vector2(1,0.25))
	draw_circle(Vector2.ZERO,24,Color(0.03,0.12,0.10,0.26))
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(0,-32),26,Color(1,0.75,0.30,0.09))
