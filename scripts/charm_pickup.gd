extends Node2D
## 青竹护符地面掉落物：与灵砂相同的静态落地、脚底接触拾取。
## 已有护符时拾取转为 5 灵砂。

var arena
var player
var collected := false
var t := 0.0
var icon: Sprite2D

func _ready() -> void:
	z_index = 1
	icon = Sprite2D.new()
	icon.texture = DB.texture("art/ui/items/bamboo_charm.png")
	icon.scale = Vector2.ONE*0.20
	icon.position = Vector2(0,-28)
	add_child(icon)
	queue_redraw()

func _process(delta: float) -> void:
	if collected:
		return
	t += delta
	queue_redraw()
	if not is_instance_valid(player) or player.dead:
		return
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
	var result: Dictionary = Session.collect_bamboo_charm()
	if is_instance_valid(arena):
		if result.get("duplicate",false):
			arena.popup(global_position+Vector2(0,-76),"+5 灵砂",Color("f6a04d"))
		elif result.get("error",false):
			arena.message(Session.save_error)
		else:
			arena.popup(global_position+Vector2(0,-76),"获得 青竹护符",Color("8fda96"))
	queue_free()

func _draw() -> void:
	draw_set_transform(Vector2(0,-2),0,Vector2(1,0.25))
	draw_circle(Vector2.ZERO,28,Color(0.03,0.12,0.10,0.26))
	draw_set_transform(Vector2.ZERO)
	var glow := 0.08+sin(t*2.2)*0.02
	draw_circle(Vector2(0,-28),30,Color(0.42,0.95,0.52,glow))
