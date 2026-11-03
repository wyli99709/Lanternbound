extends Control

var leaves: Array = []
var elapsed = 0.0
var wind_strength = 0.85
var rng = RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.seed = 841731
	var settings: Dictionary = DB.level.get("background_motion",{})
	wind_strength = float(settings.get("wind_strength",0.85))
	for i in clampi(int(settings.get("leaf_count",18)),0,36):
		leaves.append({"x":rng.randf_range(-0.1,1.0),"y":rng.randf_range(-0.12,0.85),
			"speed":rng.randf_range(0.038,0.074),"drift":rng.randf_range(0.013,0.035),
			"phase":rng.randf_range(0,TAU),"length":rng.randf_range(8,17),
			"turn":rng.randf_range(-0.7,0.9),"alpha":rng.randf_range(0.38,0.73)})

func _process(delta: float) -> void:
	elapsed += delta
	for leaf in leaves:
		leaf.y += leaf.speed*delta
		leaf.x += leaf.drift*delta*(0.65+wind_strength*0.45)
		if leaf.y>0.89 or leaf.x>1.06:
			leaf.y = rng.randf_range(-0.12,-0.025)
			leaf.x = rng.randf_range(-0.1,0.97)
	queue_redraw()

func _draw() -> void:
	draw_canopy()
	for leaf in leaves:
		var flutter = sin(elapsed*1.7+leaf.phase)
		var p = Vector2(leaf.x*size.x+flutter*19*wind_strength,leaf.y*size.y)
		var angle = leaf.phase+elapsed*leaf.turn+sin(elapsed*0.8+leaf.phase)*0.6
		var length = float(leaf.length)
		var color = Color(0.37,0.52,0.23,leaf.alpha)
		draw_set_transform(p,angle,Vector2(0.35+0.65*absf(sin(elapsed*1.4+leaf.phase)),1))
		draw_colored_polygon(PackedVector2Array([Vector2(-0.6*length,0),Vector2(-0.18*length,-0.15*length),Vector2(0.3*length,-0.12*length),Vector2(0.65*length,0),Vector2(0.1*length,0.14*length),Vector2(-0.35*length,0.08*length)]),color)
		draw_line(Vector2(-length*0.45,0),Vector2(length*0.45,0),Color(0.7,0.73,0.39,leaf.alpha*0.5),0.7,true)
	draw_set_transform(Vector2.ZERO)

func draw_canopy() -> void:
	# Each branch rotates as one rigid piece; there is no per-pixel warping.
	var anchors = [Vector2(0.03,0.025),Vector2(0.24,-0.035),Vector2(0.70,-0.035),Vector2(0.97,0.035)]
	var directions = [0.50,0.95,2.12,2.64]
	for i in anchors.size():
		var gentle = sin(elapsed*0.63+i*1.9)*0.016*wind_strength
		draw_set_transform(anchors[i]*size,directions[i]+gentle)
		var length = 145.0 if i%2==0 else 170.0
		draw_line(Vector2.ZERO,Vector2(length,7),Color(0.15,0.28,0.17,0.72),1.4,true)
		for j in 7:
			var base = Vector2(20+j*19,7.0*(20+j*19)/length)
			var side = -1.0 if j%2==0 else 1.0
			var tip = base+Vector2(29,side*(25+(j%3)*6))
			var mid = (base+tip)*0.5
			var spread = Vector2(-side*4.5,2.5)
			draw_colored_polygon(PackedVector2Array([base,mid+spread,tip,mid-spread]),Color(0.19+0.015*(j%3),0.34+0.013*(j%3),0.21,0.76))
	draw_set_transform(Vector2.ZERO)
