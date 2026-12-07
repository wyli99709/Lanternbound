extends Node2D
## A tide seal on an actual detour, connected to its visible sluice.
const Art = preload("res://scripts/sea_effect_art.gd")
var arena
var config: Dictionary
var opened = false
var gate: StaticBody2D
var gate_rect: Rect2
var near = false
var flash = 0.0
var open_progress = 0.0

func _ready() -> void:
	position = Vector2(config.position[0],config.position[1])
	var r = config.gate
	gate_rect = Rect2(r[0],r[1],r[2],r[3])
	opened = config.id in Session.checkpoint.get("opened_sea_seals",[])
	open_progress = 1.0 if opened else 0.0
	if not opened: gate = arena.wall(gate_rect.get_center(),gate_rect.size,arena)
	z_index = -1

func _physics_process(delta: float) -> void:
	flash+=delta
	if opened: open_progress = move_toward(open_progress,1.0,delta*1.1)
	if not is_instance_valid(arena.player): return
	var was_near: bool = near
	near = absf(arena.player.position.x-position.x)<80 and absf(arena.player.position.y-position.y)<45
	if near and not opened and Input.is_action_just_pressed("interact"):
		opened = true
		gate.get_child(0).set_deferred("disabled",true)
		var seals = Session.checkpoint.get("opened_sea_seals",[]).duplicate()
		if not config.id in seals: seals.append(config.id)
		Session.checkpoint.opened_sea_seals = seals
		Art.burst(arena.shots,position+Vector2(0,-68),"details",4,4,Vector2(110,95),Vector2(-55,-47))
		arena.message(config.label+"已开启 · 水流通向右侧出口。")
	if opened or near or was_near:
		queue_redraw()

func _draw() -> void:
	draw_texture_rect(Art.frame("seal",1 if opened else 0),Rect2(-56,-132,112,136),false)
	var color = Color("8ee8d2") if opened else Color("efc67b")
	if near or opened:
		draw_arc(Vector2(0,-68),32,-PI*0.8+flash*0.35,PI*0.8+flash*0.35,36,Color(color,0.35),1.4,true)
	var font = ThemeDB.fallback_font
	if near and not opened: draw_string(font,Vector2(-46,-145),"E 开启潮闸",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("fff2ce"))
	elif not opened: draw_string(font,Vector2(-16,-145),"潮印",HORIZONTAL_ALIGNMENT_LEFT,-1,16,color)
	var r = Rect2(gate_rect.position-position,gate_rect.size)
	draw_sluice(r)

func draw_sluice(rect: Rect2) -> void:
	var center_x = rect.get_center().x
	var rise = smoothstep(0,1,open_progress)*rect.size.y
	# Repeating painted panels retract behind the crown. Crop the moving
	# section at the frame so it never floats above the stone support.
	var panel = Art.frame("gate",1)
	var panel_height = 114.0
	# Fixed guide rails keep the crown anchored after the grille retracts.
	for side in [0,1]:
		var rail_y = rect.position.y
		var source_x = 0.0 if side==0 else float(panel.get_width()-34)
		var rail_x = rect.position.x-6 if side==0 else rect.end.x-3
		while rail_y<rect.end.y:
			var height = minf(panel_height,rect.end.y-rail_y)
			var source = Rect2(source_x,0,34,height/panel_height*panel.get_height())
			draw_texture_rect_region(panel,Rect2(rail_x,rail_y,9,height),source)
			rail_y += panel_height
	var bottom = rect.end.y-rise
	var y = bottom-panel_height
	while y+panel_height>rect.position.y:
		var top = maxf(y,rect.position.y)
		var height = minf(y+panel_height,rect.end.y)-top
		if height>0:
			var source = Rect2(0,(top-y)/panel_height*panel.get_height(),panel.get_width(),height/panel_height*panel.get_height())
			draw_texture_rect_region(panel,Rect2(rect.position.x,top,rect.size.x,height),source)
		y -= panel_height
	if open_progress<1.0:
		var lock_y = rect.get_center().y-rise
		if lock_y>rect.position.y+48:
			draw_texture_rect(Art.frame("gate",3),Rect2(center_x-39,lock_y-40,78,80),false)
	draw_texture_rect(Art.frame("gate",0),Rect2(center_x-56,rect.position.y-48,112,65),false)
	draw_texture_rect(Art.frame("gate",2),Rect2(center_x-49,rect.end.y-14,98,45),false)
	if opened:
		var alpha = (1.0-open_progress)*0.65
		draw_texture_rect(Art.frame("details",int(flash*12)%4),Rect2(center_x-48,rect.end.y-26,96,30),false,Color(1,1,1,alpha))
