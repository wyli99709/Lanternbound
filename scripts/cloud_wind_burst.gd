extends Node2D
## Cosmetic wind only. This node never queries targets or applies damage.
const Art = preload("res://scripts/cloud_stag_blade_art.gd")
var arena
var owner_actor: Node2D
var mode := "hit"
var travel := Vector2.RIGHT
var variant := 0
var age := 0.0
var lifetime := 0.30

func _ready() -> void:
	z_index = 3
	rotation = travel.angle()
	var data: Dictionary = Art.settings().vfx
	lifetime = float(data.impact_lifetime if mode == "hit" else (data.launch_lifetime if mode == "launch" else data.fade_lifetime))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(owner_actor) or owner_actor.dead or arena.player.dead or arena.cutscene_active:
		queue_free()
		return
	age += delta
	if age >= lifetime:
		queue_free()
		return
	queue_redraw()

func paint(key: String,at: Vector2,size_: Vector2,alpha: float,rotation_: float = 0.0) -> void:
	draw_set_transform(at,rotation_)
	draw_texture_rect(Art.effect(key),Rect2(-size_*0.5,size_),false,Color(1,1,1,clampf(alpha,0,1)))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not is_instance_valid(owner_actor) or owner_actor.dead or arena.player.dead or arena.cutscene_active:
		return
	var p := clampf(age/lifetime,0,1)
	var fade := 1.0-smoothstep(0.20,1.0,p)
	if mode == "hit":
		paint("impact",Vector2(10,0),Vector2(178,118)*(0.68+p*0.55),fade*0.90)
		paint("spark",Vector2.ZERO,Vector2(74,79)*(0.75+p*0.8),fade*0.9,0.18)
		for i in 7:
			var at := Vector2(-p*(30+i%3*45),(i-3)*p*21)
			paint("shard",at,Vector2(7+i%3*3,18+i%2*9),fade*0.8,-0.8+i*0.25+p*0.7)
	elif mode == "launch":
		paint("wrap",Vector2(-10,0),Vector2(138,78)*(0.68+p*0.50),sin(p*PI)*0.73,p*0.26)
		paint("tail",Vector2(-42,0),Vector2(160,52),fade*0.54)
	else:
		paint("wrap",Vector2(-21,0),Vector2(139,56)*(0.7+p*0.5),fade*0.38,p*0.18)
		paint("tail",Vector2(-62,0),Vector2(163,44),fade*0.34)
