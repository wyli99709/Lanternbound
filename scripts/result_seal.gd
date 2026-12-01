extends Control
## Four hand-painted grades, each isolated in one transparent atlas cell.
var grade = "甲"
var rank = 2
var texture: AtlasTexture

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture = AtlasTexture.new()
	texture.atlas = DB.texture("art/ui_journey_v2/result_ranks.png")
	var side = texture.atlas.get_width()/2
	var index = {"至尊":0,"甲":1,"乙":2,"丙":3}.get(grade,3)
	texture.region = Rect2((index%2)*side,(index/2)*side,side,side)
	texture.filter_clip = true
	pivot_offset = size/2
	scale = Vector2.ONE*0.88
	rotation = -0.035
	var reveal = create_tween().set_parallel()
	reveal.tween_property(self,"scale",Vector2.ONE,0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reveal.tween_property(self,"rotation",0.0,0.2)
	queue_redraw()

func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture,Rect2(Vector2.ZERO,size),false)
