extends AnimatableBody2D

var lift_id = ""
var width = 240.0
var origin = Vector2.ZERO
var destination = Vector2.ZERO
var speed = 145.0
var dwell = 1.4
var clock = 0.0
var texture: Texture2D
var frozen = false

func _ready() -> void:
	position = origin
	collision_layer = 1
	collision_mask = 0
	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(width,18)
	collision.shape = shape
	collision.position.y = 9
	collision.one_way_collision = true
	add_child(collision)
	texture = preload("res://scripts/sea_art.gd").texture("bubble")
	z_index = -1

func _physics_process(delta: float) -> void:
	if frozen: return
	clock+=delta
	var duration = origin.distance_to(destination)/speed
	var t = fposmod(clock,2.0*(duration+dwell))
	var progress = 0.0
	if t<dwell: progress = 0.0
	elif t<dwell+duration: progress = (t-dwell)/duration
	elif t<2*dwell+duration: progress = 1.0
	else: progress = 1.0-(t-2*dwell-duration)/duration
	position = origin.lerp(destination,progress)
	queue_redraw()

func _draw() -> void:
	var bottom = Vector2(0,maxf(95,origin.y-position.y+55))
	draw_line(Vector2(-width*0.28,12),bottom+Vector2(-width*0.12,0),Color(0.35,0.86,0.95,0.12),22,true)
	draw_line(Vector2(width*0.28,12),bottom+Vector2(width*0.12,0),Color(0.35,0.86,0.95,0.12),22,true)
	for i in 6:
		var rise = fposmod(clock*90+i*45,maxf(90,bottom.y))
		draw_arc(Vector2(sin(i*7+clock)*width*0.18,bottom.y-rise),5+i%3,0,TAU,12,Color(0.65,0.95,1,0.38),1.5,true)
	draw_texture_rect(texture,Rect2(-width*0.5,-4,width,width*0.43),false,Color(0.8,1,1,0.95))
