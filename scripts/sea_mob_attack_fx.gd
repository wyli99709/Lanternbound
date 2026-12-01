extends Node2D
const Art = preload("res://scripts/sea_effect_art.gd")
var subject

func _ready() -> void:
	z_index = -1 if subject.kind=="column" else 2

func _physics_process(_delta: float) -> void:
	queue_redraw()

func impact(point: Vector2) -> void:
	match subject.kind:
		"claw":
			Art.burst(subject.arena.shots,point,"impacts",0,4,Vector2(68,55),Vector2(-34,-28),subject.direction.x,false,0.20)
		"spear":
			Art.burst(subject.arena.shots,point,"impacts",4,4,Vector2(60,46),Vector2(-30,-23),1.0,false,0.20)
		_:
			Art.burst(subject.arena.shots,point,"fish_details",4,4,Vector2(62,49),Vector2(-31,-25),1.0,false,0.24)

func dissipate() -> void:
	match subject.kind:
		"column":
			Art.burst(subject.arena.shots,subject.position,"column",5,3,Vector2(98,subject.length+3),Vector2(-49,-subject.length))
		"claw":
			Art.burst(subject.arena.shots,subject.position,"claw",6,2,Vector2(122,90),Vector2(6,-90),subject.direction.x,false,0.10)
		"staff":
			Art.burst(subject.arena.shots,subject.position,"sweep",6,2,Vector2(116,56),Vector2(0,-73),subject.direction.x,false,0.10)

func _draw() -> void:
	if not is_instance_valid(subject.owner_actor) or subject.owner_actor.dead: return
	var ready: bool = subject.clock>=subject.warning
	var age: float = maxf(0,subject.clock-subject.warning)
	var progress: float = clampf(subject.clock/maxf(0.001,subject.warning),0,1)
	match subject.kind:
		"spear":
			draw_set_transform(Vector2.ZERO,subject.direction.angle())
			draw_texture_rect(Art.frame("spear",int(subject.clock*20)%8),Rect2(-101,-22,118,44),false)
		"claw":
			draw_claw(ready,age,progress)
		"staff":
			draw_set_transform(Vector2.ZERO,0,Vector2(subject.direction.x,1))
			if ready:
				var index = 2+mini(3,int(age/subject.duration*4))
				draw_texture_rect(Art.frame("sweep",index),Rect2(0,-73,116,56),false)
			else:
				var index = 1 if subject.warning-subject.clock<0.06 else 0
				draw_texture_rect(Art.frame("sweep",index),Rect2(3,-66,54,34),false,Color(1,1,1,0.35+progress*0.55))
		"column":
			var ring_frame = int(subject.clock*12)%4
			var tint = Color(1,1,1,0.4+progress*0.6)
			draw_texture_rect(Art.frame("fish_details",ring_frame),Rect2(-52,-30,104,32),false,tint)
			if ready:
				var index = mini(2,int(age/0.022)) if age<0.066 else 2+int((age-0.066)*18)%3
				var height: float = subject.mob_column_height()
				draw_texture_rect(Art.frame("column",index),Rect2(-49,-height,98,height+3),false)

func draw_claw(ready: bool, age: float, progress: float) -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2(subject.direction.x,1))
	if ready:
		# A dense ivory cutting rim opens, then the opposed pincers snap together.
		var index = 3 if age<0.035 else (4 if age<0.10 else 5)
		draw_texture_rect(Art.frame("claw",index),Rect2(6,-90,122,90),false)
	else:
		# The short ground mark communicates reach while the pincer rises.
		draw_line(Vector2(18,-4),Vector2(123,-4),Color(1,0.76,0.4,0.18+0.45*progress),2,true)
		if subject.warning-subject.clock<0.12:
			var index = mini(2,int((0.12-subject.warning+subject.clock)/0.04))
			draw_texture_rect(Art.frame("claw",index),Rect2(6,-90,122,90),false,Color(1,1,1,0.85))
