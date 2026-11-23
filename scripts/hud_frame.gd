extends Control
## A light jade-and-brass treatment, kept quieter than the main menu art.
var skill_states: Array = [-1,-1,-1,-1,-1]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(420,132)

func update_skills(values: Array) -> void:
	if values!=skill_states:
		skill_states = values.duplicate()
		queue_redraw()

func _draw() -> void:
	var contour = PackedVector2Array([Vector2(4,24),Vector2(28,4),Vector2(91,0),Vector2(401,4),Vector2(418,20),Vector2(414,111),Vector2(393,128),Vector2(29,128),Vector2(0,108)])
	var shadow = PackedVector2Array()
	for p in contour: shadow.append(p+Vector2(2,4))
	draw_colored_polygon(shadow,Color(0.015,0.035,0.035,0.35))
	var shades = PackedColorArray()
	for p in contour: shades.append(Color(0.055+0.035*(1-p.y/132),0.15+0.04*(1-p.y/132),0.135+0.035*(1-p.y/132),0.94))
	draw_polygon(contour,shades)
	contour.append(contour[0])
	draw_polyline(contour,Color("8b9870"),1.5,true)
	draw_polyline(PackedVector2Array([Vector2(112,13),Vector2(380,13),Vector2(401,27)]),Color(0.88,0.76,0.43,0.45),1,true)
	draw_line(Vector2(118,44),Vector2(389,44),Color(0.55,0.72,0.61,0.22),1,true)
	for i in skill_states.size():
		var x = 300+i*23
		var value = skill_states[i]
		var color = Color("8ae0cd") if value==1 else (Color("547d77") if value==0 else Color("314d47"))
		if i == skill_states.size() - 1 and value >= 0:
			color = Color("ffdb83") if value == 1 else Color("887551")
		var points = PackedVector2Array([Vector2(x,64),Vector2(x+7,72),Vector2(x,81),Vector2(x-7,72)])
		if value==1: draw_circle(Vector2(x,72),10,Color(0.4,0.9,0.77,0.07))
		draw_colored_polygon(points,color)
		draw_line(Vector2(x-3,62),Vector2(x+3,62),Color("b9aa72") if value>=0 else Color("476256"),2,true)
	for i in 3:
		var x = 392+i*5
		var y = 105+i*4
		draw_line(Vector2(x-7,y+9),Vector2(x,y),Color(0.52,0.71,0.56,0.3),1.5,true)
		draw_line(Vector2(x,y),Vector2(x+5,y+3),Color(0.7,0.74,0.46,0.24),1.5,true)
