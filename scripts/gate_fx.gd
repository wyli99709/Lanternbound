extends Node2D
## 战斗区边界的可见竹栅/雾墙。sealed=true 时用于 Boss 入口的封印门。
## 只负责表现；阻挡由 level.gd 的 StaticBody2D 和位置夹取负责。

var sealed := false
var t := 0.0

func _ready() -> void:
	z_index = 3

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	var accent := Color("f6a04d") if sealed else Color("72bca3")
	var wood := Color("7a3b2a") if sealed else Color("2f5d45")
	var mist := Color(0.95,0.45,0.25,0.06) if sealed else Color(0.55,0.85,0.78,0.055)

	# 雾墙：四层薄雾，轻微左右流动。
	for i in 4:
		var drift := sin(t*1.6+float(i)*1.3)*3.0
		draw_rect(Rect2(-46.0+drift,-244.0+float(i)*55.0,92.0,56.0),mist)
	# 中间淡淡的灵力场，强调“过不去”。
	var field := 0.05+sin(t*2.4)*0.015
	draw_rect(Rect2(-30,-228,60,228),Color(accent.r,accent.g,accent.b,field))

	# 两根竹柱。
	for px in [-38.0,38.0]:
		draw_line(Vector2(px,0),Vector2(px,-250),wood,9,true)
		draw_line(Vector2(px-2,0),Vector2(px-2,-250),accent.darkened(0.25),2,true)
		for y in range(-18,-242,-36):
			draw_line(Vector2(px-6,float(y)),Vector2(px+6,float(y)),wood,2,true)

	# 横梁与斜撑。
	for y in [-62.0,-124.0,-186.0]:
		draw_line(Vector2(-38,y),Vector2(38,y),wood,7,true)
		draw_line(Vector2(-38,y-3),Vector2(38,y-3),accent,2,true)
	draw_line(Vector2(-34,-42),Vector2(34,-92),wood,4,true)
	draw_line(Vector2(34,-142),Vector2(-34,-192),wood,4,true)

	# 顶部竹叶，让它更像竹栅而不是梯子。
	var leaf_color := Color("4f7f4f") if not sealed else Color("8a5a3c")
	for i in 6:
		var leaf_pos := Vector2(-43.0+(i%2)*86.0,-246.0+float(i)*11.0)
		var leaf_angle := -0.8+float(i%3)*0.55
		draw_set_transform(leaf_pos,leaf_angle,Vector2(2.8,0.65))
		draw_circle(Vector2.ZERO,10,leaf_color)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(0,-250),Vector2(0,-206),wood,3,true)

	# 中央灯印封印。
	var pulse := 0.55+sin(t*3.0)*0.15
	draw_circle(Vector2(0,-124),22,Color(accent.r,accent.g,accent.b,0.18*pulse))
	draw_arc(Vector2(0,-124),18,0,TAU,32,Color(accent.r,accent.g,accent.b,0.85),2,true)
	var mark_color := Color(1,0.45,0.25,0.95) if sealed else Color(1,0.85,0.4,0.95)
	draw_texture_rect(DB.texture("assets/ui/lamp_mark.png"),Rect2(-18,-142,36,36),false,mark_color)

	# 地面光晕。
	draw_circle(Vector2(0,-2),28,Color(accent.r,accent.g,accent.b,0.12))
