extends Control
signal collection_finished
var game
var index := 0
var target := Vector2(430,214)
var final_state := false
var age := 0.0
var sent := false
var artifacts: Array = []
var incoming
var start := Vector2(900,540)
var title: Label
var collected := false
var status_labels: Array = []
const TARGET = Vector2(430,214)
const LIT_TITLES := ["青 竹 灯 已 归 藏", "海 渊 灯 已 归 藏", "云 顶 灯 已 归 藏"]

func _ready() -> void:
	target = TARGET+Vector2(index*210,0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var delay := 0.0
	if is_instance_valid(game.level):
		start = game.level.get_canvas_transform()*game.level.victory_boss_position+Vector2(0,-40)
		if not final_state:
			delay = game.level.victory_scroll_delay
			age = -delay
	start.x = clampf(start.x,80,1200)
	start.y = clampf(start.y,420,600)
	var frame = TextureRect.new()
	frame.name = "VictoryScrollFrame"
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.texture = DB.texture("art/ending_v2/victory_scroll_frame.png")
	frame.position = Vector2(230,35)
	frame.size = Vector2(820,339)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.set_deferred("size",Vector2(820,339))
	frame.pivot_offset = Vector2(410,169.5)
	frame.scale.x = 0.18
	var unfold := create_tween()
	unfold.tween_interval(delay)
	unfold.tween_property(frame,"scale:x",1.0,0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	title = centered("灯 火 归 藏",Rect2(440,110,400,34),24,Color("654721"))
	var labels = ["青竹灯","海渊灯","云顶灯"]
	for i in 3:
		var art = preload("res://scripts/lantern_art.gd").new()
		art.index = i
		art.side = 117
		art.position = Vector2(430+i*210,214)
		art.lit = Session.has_lamp("level_0"+str(i+1))
		add_child(art)
		art.modulate.a = 0.0
		var reveal = create_tween()
		reveal.tween_interval(delay+0.25+float(i)*0.09)
		reveal.tween_property(art,"modulate:a",1.0,0.28)
		artifacts.append(art)
		centered(labels[i],Rect2(357+i*210,278,146,25),17,Color("5b5038"))
		var status = centered("已归藏" if art.lit else "待寻灯火",Rect2(357+i*210,304,146,18),10,Color("8e7852"))
		status.visible = false
		status_labels.append(status)
	incoming = preload("res://scripts/lantern_art.gd").new()
	incoming.index = index
	incoming.side = 115
	incoming.ambient = false
	incoming.position = start
	add_child(incoming)
	incoming.visible = not final_state
	if final_state:
		game.action_button(self,"查看通关结算  Enter",Vector2(431,636),Vector2(270,46),game.show_clear,"primary")
		game.action_button(self,"返回地图  W",Vector2(721,636),Vector2(190,46),game.show_menu,"quiet")
		title.text = LIT_TITLES[index]
	else:
		centered("灯火正在归位……   Enter 查看结算 · W 返回地图",Rect2(310,649,660,28),14,Color("fff0c9")).add_theme_constant_override("outline_size",3)
	modulate.a = 0.0
	var fade := create_tween()
	fade.tween_interval(delay)
	fade.tween_property(self,"modulate:a",1.0,0.45)

func centered(value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var l = game.text(self,value,rect.position,font_size,color)
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.add_theme_color_override("font_outline_color",Color("294936"))
	return l

func _process(delta: float) -> void:
	age += delta
	if not final_state:
		var p = clampf((age-0.4)/2.2,0.0,1.0)
		var e = p*p*(3.0-2.0*p)
		incoming.position = start.bezier_interpolate(start+Vector2(-80,-240),target+Vector2(130,-150),target,e)
		incoming.rotation = sin(p*PI)*0.12
		incoming.glow_strength = 1.0+p
		if p>=1.0 and not collected:
			collected = true
			incoming.visible = false
			artifacts[index].set_lit(true)
			status_labels[index].text = "已归藏"
			title.text = LIT_TITLES[index]
		if age>=3.7 and not sent:
			sent = true
			collection_finished.emit()
	queue_redraw()

func _draw() -> void:
	if not final_state and age>0.4 and age<3.3:
		var p = clampf((age-0.4)/2.2,0.0,1.0)
		for i in 16:
			var q = maxf(0,p-float(i)*0.018)
			var e = q*q*(3.0-2.0*q)
			var pos = start.bezier_interpolate(start+Vector2(-80,-240),target+Vector2(130,-150),target,e)
			draw_circle(pos,1.7,Color(1,0.8,0.36,(1-float(i)/16.0)*0.5))
