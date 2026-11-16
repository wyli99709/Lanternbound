extends Control
signal ceremony_finished
var game
var index := 0
var kind := "ceremony"
var age := 0.0
var complete_sent := false
var lamp
var heading: Label
var verse: Label
var completion: Control
var stamp: Label
const CREAM = Color("fff0ce")
const GOLD = Color("eac477")
const MUTED = Color("c0d1cc")
const START = Vector2(530,510)
const DEST = Vector2(279,329)
const DURATION = 4.8
const BACKGROUNDS := ["art/ending_v2/homecoming_landscape.png", "assets/sea/homecoming_sea.png", "assets/cloud/homecoming.png"]
const CHAPTERS := ["第一章", "第二章", "第三章"]
const LAMP_STAMPS := ["青 竹 灯", "海 渊 灯", "云 顶 灯"]
const OPENINGS := ["一盏灯，照一程归途。", "一盏海灯，照见归舟。", "一盏云灯，照见万家。"]
const INTRO_VERSES := ["竹影渐静，散落的灯火正循着山风归来。", "潮声渐息，沉入海底的灯火正循着归潮升起。", "晨风吹散最后一层云，灯焰沿山脊飞回望乡亭。"]
const CLEAR_TITLES := ["灯火归来，山径重明。", "海灯归来，归舟有岸。", "云开灯明，万里同归。"]
const CLEAR_VERSES := [
	"你修复的不只是一盏灯，\n也是山下人回家的路。",
	"螭龙放下百年的执守，\n海渊灯重新照亮了归舟的方向。",
	"曜角云鹿收起了角上的雷光。\n晨雾尽头，山下的人看见了回家的路。",
]
const NEXT_TITLES := ["下一程 · 沉灯海渊", "下一程 · 云顶归灯", "三灯齐明 · 归灯之旅完成"]
const NEXT_TEXT := ["前往旅程地图，可潜入海渊寻找第二盏灯。", "前往旅程地图，可循云台寻找最后一盏灯。", "青竹灯、海渊灯与云顶灯均已归藏。"]
const REVISIT := ["回望山径", "回望海渊", "回望云顶"]
var destination := DEST

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	if index == 2:
		destination = Vector2(327, 353)
	var bg = TextureRect.new()
	bg.texture = DB.texture(BACKGROUNDS[index])
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var tint = ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.02,0.07,0.09,0.13)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)
	if index == 2:
		var falloff := Gradient.new()
		falloff.offsets = PackedFloat32Array([0.0, 0.5, 0.64, 1.0])
		falloff.colors = PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT, Color(0.12, 0.08, 0.19, 0.44), Color(0.12, 0.08, 0.19, 0.50)])
		var shade := GradientTexture2D.new()
		shade.gradient = falloff
		var scrim := TextureRect.new()
		scrim.texture = shade
		scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(scrim)
	var hero = TextureRect.new()
	hero.texture = DB.pose("hero","idle")
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.position = Vector2(434,419)
	hero.size = Vector2(290,290)
	hero.modulate = Color(0.86,0.92,0.88,1)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero)
	label("归 灯 记  /  " + CHAPTERS[index],Rect2(748,130,420,30),15,GOLD)
	heading = label(OPENINGS[index],Rect2(744,187,490,66),34,CREAM)
	verse = label(INTRO_VERSES[index],Rect2(748,278,420,75),18,MUTED)
	verse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lamp = preload("res://scripts/lantern_art.gd").new()
	lamp.index = index
	lamp.side = 145 if index == 2 else 187
	lamp.position = destination if kind=="clear" else START
	lamp.ambient = false
	add_child(lamp)
	stamp = label(LAMP_STAMPS[index] + "  ·  归 藏",Rect2(741,377,425,38),18,GOLD)
	stamp.modulate.a = 0.0
	var skip = game.action_button(self,"跳过演出  Enter",Vector2(990,648),Vector2(230,38),skip_to_completion,"quiet")
	skip.name = "CeremonySkip"
	var fade = create_tween()
	modulate.a = 0.0
	fade.tween_property(self,"modulate:a",1.0,0.65)
	if kind=="clear":
		show_completion()

func label(value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var l = game.text(self,value,rect.position,font_size,color)
	l.size = rect.size
	l.clip_text = true
	l.add_theme_color_override("font_outline_color",Color(0.025,0.08,0.09,0.8))
	l.add_theme_constant_override("outline_size",2)
	return l

func _process(delta: float) -> void:
	age += delta
	if kind=="ceremony":
		var p = clampf((age-0.6)/2.8,0.0,1.0)
		var eased = p*p*(3.0-2.0*p)
		lamp.position = START.bezier_interpolate(Vector2(560,190),Vector2(300,170),destination,eased)
		lamp.rotation = sin(p*PI)*0.10
		lamp.modulate.a = clampf(age/0.8,0.0,1.0)
		lamp.glow_strength = 1.0+p*0.8
		stamp.modulate.a = clampf((age-3.4)/0.7,0.0,1.0)
		if age>=DURATION and not complete_sent:
			complete_sent = true
			ceremony_finished.emit()
	else:
		lamp.position = destination+Vector2(0,sin(age)*2.5)
		lamp.rotation = sin(age*0.7)*0.012
	queue_redraw()

func _draw() -> void:
	# 稀疏的萤光围绕灯台流动，留出右侧文字区域。
	for i in 24:
		var phase = age*0.22+float(i)*1.91
		var x = 140.0+fmod(float(i)*71.0,475.0)+sin(phase)*25.0
		var y = 610.0-fmod(float(i)*37.0+age*(8.0+float(i%4)),400.0)
		var alpha = (0.18+0.12*sin(phase*2))*minf(age,1.0)
		draw_circle(Vector2(x,y),1.2+float(i%3)*0.4,Color(1.0,0.81,0.39,alpha))
	if kind=="ceremony":
		var p = clampf((age-0.6)/2.8,0.0,1.0)
		for i in 18:
			var q = maxf(0.0,p-float(i)*0.014)
			var eased = q*q*(3.0-2.0*q)
			var point = START.bezier_interpolate(Vector2(560,190),Vector2(300,170),destination,eased)
			draw_circle(point,2.0,Color(1,0.83,0.42,(1.0-float(i)/18.0)*0.3))

func skip_to_completion() -> void:
	if not complete_sent and kind=="ceremony":
		complete_sent = true
		ceremony_finished.emit()

func show_completion() -> void:
	if kind=="clear" and is_instance_valid(completion):
		return
	if is_instance_valid(completion):
		remove_child(completion)
		completion.queue_free()
	kind = "clear"
	lamp.position = destination
	lamp.modulate.a = 1.0
	lamp.glow_strength = 1.8
	var reveal = create_tween()
	reveal.tween_property(heading,"modulate:a",0.0,0.12)
	reveal.parallel().tween_property(verse,"modulate:a",0.0,0.12)
	reveal.tween_callback(func():
		heading.text = CLEAR_TITLES[index]
		verse.text = CLEAR_VERSES[index])
	reveal.tween_property(heading,"modulate:a",1.0,0.35)
	reveal.parallel().tween_property(verse,"modulate:a",1.0,0.35)
	stamp.modulate.a = 1.0
	var skip = get_node_or_null("CeremonySkip")
	if skip:
		remove_child(skip)
		skip.queue_free()
	completion = Control.new()
	completion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	completion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(completion)
	var seal = game.text(completion,"归\n藏",Vector2(1129,362),22,Color("e9a188"))
	seal.size = Vector2(50,67)
	seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var seal_style = game.style(Color(0.5,0.14,0.08,0.18),Color("b5654d"))
	seal_style.set_border_width_all(2)
	seal.add_theme_stylebox_override("normal",seal_style)
	game.text(completion,"三灯归藏  %d / 3   ·   灯市已开启" % Session.lamp_count(),Vector2(748,438),16,GOLD)
	game.text(completion,NEXT_TITLES[index],Vector2(748,483),20,CREAM)
	game.text(completion,NEXT_TEXT[index],Vector2(748,517),14,MUTED)
	game.action_button(completion,"三灯长卷",Vector2(748,571),Vector2(140,46),game.show_codex,"secondary")
	game.action_button(completion,"逛逛灯市",Vector2(902,571),Vector2(140,46),game.show_shop,"secondary")
	game.action_button(completion,REVISIT[index],Vector2(1056,571),Vector2(140,46),game.revisit_cleared_path,"secondary")
	game.action_button(completion,"返回旅程地图  W",Vector2(748,637),Vector2(448,46),game.show_menu,"primary").grab_focus()
	completion.modulate.a = 0.0
	create_tween().tween_property(completion,"modulate:a",1.0,0.6)

func show_save_error(message: String) -> void:
	kind = "save_error"
	complete_sent = true
	heading.text = "灯火暂歇，归藏未记。"
	verse.text = message+"\n原有旅程已保留，恢复写入后可以重试。"
	stamp.modulate.a = 0.0
	var skip = get_node_or_null("CeremonySkip")
	if skip:
		remove_child(skip)
		skip.queue_free()
	if is_instance_valid(completion):
		remove_child(completion)
		completion.queue_free()
	completion = Control.new()
	add_child(completion)
	var retry = game.action_button(completion,"重新记录归藏",Vector2(748,571),Vector2(448,46),func():
		if is_instance_valid(game.level):
			game.level.finish_victory_cutscene(),"primary")
	retry.name = "RetryVictorySave"
