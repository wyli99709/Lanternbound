extends Node2D
const Art = preload("res://scripts/sea_effect_art.gd")

var clip = "details"
var first = 4
var count = 4
var size = Vector2(76,64)
var offset = Vector2(-38,-32)
var facing = 1.0
var warm = false
var age = 0.0
var duration = 0.24

func _ready() -> void:
	z_index = -1 if clip=="column" else 3

func _physics_process(delta: float) -> void:
	age += delta
	if age>=duration: queue_free()
	queue_redraw()

func _draw() -> void:
	var progress = clampf(age/duration,0,1)
	var index = first+mini(count-1,int(progress*count))
	draw_set_transform(Vector2.ZERO,0,Vector2(facing,1))
	var tint = Color("ffe6a6") if warm else Color.WHITE
	tint.a = 1.0-smoothstep(0.65,1.0,progress)
	var rectangle = Rect2(offset,size)
	if clip=="column":
		var height = size.y*(1.0-0.75*progress)
		rectangle = Rect2(offset.x,-height+3,size.x,height)
	draw_texture_rect(Art.frame(clip,index),rectangle,false,tint)
