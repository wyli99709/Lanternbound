extends Node2D
## A tide seal on an actual detour, connected to its visible sluice.
const Art = preload("res://scripts/sea_art.gd")
var arena
var config: Dictionary
var opened = false
var gate: StaticBody2D
var gate_rect: Rect2
var near = false
var flash = 0.0

func _ready() -> void:
	position = Vector2(config.position[0],config.position[1])
	var r = config.gate
	gate_rect = Rect2(r[0],r[1],r[2],r[3])
	opened = config.id in Session.checkpoint.get("opened_sea_seals",[])
	if not opened: gate = arena.wall(gate_rect.get_center(),gate_rect.size,arena)
	z_index = -1

func _physics_process(delta: float) -> void:
	flash+=delta
	if not is_instance_valid(arena.player): return
	near = absf(arena.player.position.x-position.x)<80 and absf(arena.player.position.y-position.y)<45
	if near and not opened and Input.is_action_just_pressed("interact"):
		opened = true
		gate.get_child(0).set_deferred("disabled",true)
		var seals = Session.checkpoint.get("opened_sea_seals",[]).duplicate()
		if not config.id in seals: seals.append(config.id)
		Session.checkpoint.opened_sea_seals = seals
		arena.message(config.label+"已开启 · 水流通向右侧出口。")
	queue_redraw()

func _draw() -> void:
	var color = Color("8ee8d2") if opened else Color("efc67b")
	draw_texture_rect(Art.texture("stone"),Rect2(-55,-32,110,38),false)
	draw_circle(Vector2(0,-64),25,Color(color,0.15))
	draw_arc(Vector2(0,-64),27+sin(flash*3)*2,0,TAU,32,color,3,true)
	draw_polyline(PackedVector2Array([Vector2(-10,-64),Vector2(0,-77),Vector2(10,-64),Vector2(0,-51),Vector2(-10,-64)]),color,3,true)
	var font = ThemeDB.fallback_font
	if near and not opened: draw_string(font,Vector2(-42,-107),"E 开启潮闸",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("fff2ce"))
	elif not opened: draw_string(font,Vector2(-20,-103),"潮印",HORIZONTAL_ALIGNMENT_LEFT,-1,16,color)
	var r = Rect2(gate_rect.position-position,gate_rect.size)
	if not opened:
		draw_rect(r.grow(8),Color(0.12,0.25,0.28,0.7))
		for x in [r.position.x+8,r.position.x+30,r.end.x-8]:
			draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),Color("678f92"),7,true)
		for y in range(int(r.position.y),int(r.end.y),90):
			draw_line(Vector2(r.position.x-8,y),Vector2(r.end.x+8,y),color.darkened(0.25),5,true)
		draw_arc(r.get_center(),36,0,TAU,32,color,4,true)
	else:
		draw_line(Vector2(r.position.x-8,r.end.y),Vector2(r.end.x+8,r.end.y),color,4,true)
