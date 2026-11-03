extends Control

## 第二、三关整块用绘制好的章节图，rect 与灯位按各自的构图定。
const NODE_ICONS := {
	1: {"path": "art/ui/map/island_02_mist.png", "rect": Rect2(-130, -176, 260, 260), "lamp": Vector2(-12, -78)},
	2: {"path": "art/ui/map/island_03_cloud.png", "rect": Rect2(-130, -176, 260, 260), "lamp": Vector2(-3, -53)},
}

var clock = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

func _draw() -> void:
	# World-map scenery is drawn in the game's own palette and uses its own art.
	for i in 3:
		var entry = DB.registry.levels[i]
		var pos = Vector2(entry.map_position[0],entry.map_position[1]-52)
		if i>0:
			var previous = DB.registry.levels[i-1]
			var from = Vector2(previous.map_position[0],previous.map_position[1]-52)+Vector2(80,35)
			var to = pos+Vector2(-90,25)
			for step in 24:
				var point = from.bezier_interpolate(from+Vector2(80,65),to+Vector2(-80,65),to,step/23.0)
				draw_circle(point,2.6,Color("e6bd6d") if DB.level_unlocked(entry.id,Session.profile) else Color(0.75,0.85,0.8,0.35))
		island(pos,i,entry)
	# Drifting wisps sit below the clickable landmarks.
	for i in 8:
		var p = Vector2(fposmod(i*181+clock*5,1450)-85,510+sin(i*1.7)*35)
		draw_set_transform(p,0,Vector2(2.5,0.3))
		draw_circle(Vector2.ZERO,52,Color(0.84,0.94,0.86,0.06))
	draw_set_transform(Vector2.ZERO)

func island(pos: Vector2, index: int, entry: Dictionary) -> void:
	var enterable = DB.level_enterable(entry.id,Session.profile)
	var unlocked = DB.level_unlocked(entry.id,Session.profile)
	var light = Color("d7dba3")
	var rock = Color("476854")
	if not unlocked:
		light = Color("77918b")
		rock = Color("3c5558")
	draw_set_transform(pos+Vector2(0,68),0,Vector2(1.8,0.26))
	draw_circle(Vector2.ZERO,80,Color(0.04,0.17,0.15,0.18))
	draw_set_transform(pos)
	# 第二、三关整块换成画好的章节图：岛、亭、灯、石桥/云峰都在图里。
	if index==1:
		var reef = preload("res://scripts/sea_art.gd").texture("reef")
		var arch = preload("res://scripts/sea_art.gd").texture("arch")
		draw_texture_rect(reef,Rect2(-125,-12,250,75),false)
		draw_texture_rect(arch,Rect2(-78,-161,156,155),false)
		for i in 4: draw_arc(Vector2(-67+i*43,-72+sin(clock+i)*24),3.5,0,TAU,12,Color(0.77,0.92,0.85,0.24),1,true)
		island_badge(enterable,unlocked,index,Vector2(14,-71))
		draw_set_transform(Vector2.ZERO)
		return
	if index>=2:
		var cfg: Dictionary = NODE_ICONS[index]
		var tint := Color.WHITE if enterable else (Color(0.88,0.93,0.91,0.98) if unlocked else Color(0.72,0.81,0.79,0.95))
		draw_texture_rect(DB.texture(cfg.path),cfg.rect,false,tint)
		island_badge(enterable,unlocked,index,cfg.lamp)
		draw_set_transform(Vector2.ZERO)
		return
	var ridge = PackedVector2Array([Vector2(-118,-10),Vector2(-91,-31),Vector2(-42,-26),Vector2(-17,-41),Vector2(27,-33),Vector2(61,-43),Vector2(117,-12),Vector2(104,24),Vector2(66,34),Vector2(32,76),Vector2(4,60),Vector2(-30,88),Vector2(-63,48),Vector2(-107,30)])
	draw_colored_polygon(ridge,rock)
	var top = PackedVector2Array([Vector2(-118,-10),Vector2(-91,-31),Vector2(-42,-26),Vector2(-17,-41),Vector2(27,-33),Vector2(61,-43),Vector2(117,-12),Vector2(83,12),Vector2(23,21),Vector2(-43,13),Vector2(-96,14)])
	draw_colored_polygon(top,light)
	var top_uv = PackedVector2Array()
	for point in top:
		top_uv.append(Vector2((point.x+118)/236.0,(point.y+43)/85.0))
	draw_polygon(top,PackedColorArray([Color.WHITE if enterable else Color(0.6,0.77,0.75,0.7)]),top_uv,DB.texture("assets/environment/ground_strip.png"))
	for i in 4:
		var x = -77+i*48
		draw_line(Vector2(x,23),Vector2(x+9,46+(i%2)*13),Color(0.75,0.88,0.71,0.16),3,true)
	for x in [-78,83]:
		draw_line(Vector2(x,-12),Vector2(x-4,-126),Color("325a3b"),6,true)
		for y in [-50,-80,-105]:
			draw_line(Vector2(x,y),Vector2(x+22,y-14),Color("5b8b59"),5,true)
			draw_line(Vector2(x,y+5),Vector2(x-22,y-8),Color("4c7d50"),5,true)
	island_badge(enterable,unlocked,index)
	draw_set_transform(Vector2.ZERO)

## 灯、锁与可进入光圈；三种岛共用同一套状态标记。
func island_badge(enterable: bool, unlocked: bool, index: int, lamp_pos: Vector2 = Vector2(0,-89)) -> void:
	var glow_center := Vector2(0,-89) if index==0 else lamp_pos
	var glow = (0.19+sin(clock*2)*0.035) if enterable else 0.04
	draw_circle(glow_center,66,Color(1,0.77,0.35,glow))
	if index==0:
		var shrine = DB.texture("assets/environment/lantern_shrine.png")
		draw_texture_rect(shrine,Rect2(-58,-173,116,155),false,Color.WHITE if enterable else Color(0.69,0.8,0.78,0.7))
	if not enterable:
		var lock_center := Vector2(0,-72) if index==0 else lamp_pos+Vector2(0,2)
		draw_circle(lock_center,27,Color(0.06,0.18,0.18,0.92))
		if not unlocked:
			draw_arc(lock_center+Vector2(0,-5),9,PI,TAU,15,Color("d8d4b5"),3,true)
			draw_rect(Rect2(lock_center+Vector2(-12,-5),Vector2(24,20)),Color("d8d4b5"))
			draw_circle(lock_center+Vector2(0,3),3,Color("3c5558"))
		else:
			for x in [-10,0,10]:
				draw_circle(lock_center+Vector2(x,0),2.5,Color("d8d4b5"))
	else:
		draw_arc(Vector2(0,-10),42+sin(clock*2)*2,0,TAU,40,Color(1,0.78,0.36,0.7),2,true)
