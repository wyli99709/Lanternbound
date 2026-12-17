extends Control
## Existing homecoming artwork, now played only for a newly claimed task lamp.
signal completed
const BACKGROUNDS = ["art/ending_v2/homecoming_landscape.png","assets/sea/homecoming_sea.png","assets/cloud/homecoming.png"]
const Front = preload("res://scripts/front_art.gd")
const Brush = preload("res://scripts/brush_action.gd")
const GOLD := Color("ffd98b")
const IVORY := Color("fff2cd")
const Rules = preload("res://scripts/journey_rules.gd")
var game
var level_id = "level_01"
var age = 0.0
var lamp
var destination = Vector2(279,329)
var stamp: Control
var settled := false
var done_button: Button
var sent = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var index = int(level_id.trim_prefix("level_")) - 1
	if index == 2:
		destination = Vector2(327,353)
	var bg = TextureRect.new()
	bg.texture = DB.texture(BACKGROUNDS[index])
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Shade the lettering side while keeping the lit shrine bright.
	var tint: Color = [Color("0b201e"),Color("081a2c"),Color("21172b")][index]
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0.0,0.36,0.70,1.0])
	wash.gradient.colors = PackedColorArray([Color(tint,0.10),Color(tint,0.04),Color(tint,0.79),Color(tint,0.66)])
	wash.width = 1280
	Front.image(self,wash,Rect2(0,0,1280,720))
	lamp = preload("res://scripts/lantern_art.gd").new()
	lamp.index = index
	lamp.side = 145 if index == 2 else 187
	lamp.ambient = false
	add_child(lamp)
	var entry := Rules.chapter(level_id)
	var chapter: String = ["壹","贰","叁"][index]
	var verses := ["竹影渐静，山路重新有了灯火。","潮声渐息，归舟终于有岸可寻。","云开灯明，山海归途有了回应。"]
	var poem := Control.new()
	poem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(poem)
	ink_text(poem, "第%s章   ·   %s" % [chapter,entry.title], Rect2(695,89,490,50),28,GOLD)
	var title := ink_text(poem,entry.lamp,Rect2(738,140,352,140),105,IVORY)
	title.rotation = -0.034
	var seal := Control.new()
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.position = Vector2(1081,162)
	seal.rotation = 0.056
	poem.add_child(seal)
	var red := Brush.paint(seal,Rect2(53,-8,94,65),Color("bd3820"))
	red.rotation = PI/2
	for i in 2:
		ink_text(seal, "归藏"[i], Rect2(1,4+i*31,40,39),29,IVORY)
	var flourish := Front.region(DB.texture("art/boss_dialogue/button_brush.png"),[63,200,2034,335])
	Front.image(poem,flourish,Rect2(738,277,404,5)).modulate = GOLD
	ink_text(poem,verses[index],Rect2(675,302,530,64),32,IVORY,false)
	poem.modulate.a = 0
	var entrance := create_tween().set_parallel()
	entrance.tween_property(poem,"modulate:a",1.0,0.55)
	entrance.tween_property(poem,"position:y",0.0,0.7).from(16.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	stamp = Control.new()
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stamp)
	Brush.paint(stamp,Rect2(772,386,336,87),Color("101419be"))
	Front.image(stamp, DB.texture("assets/ui/spirit_sand.png"), Rect2(825,406,44,44))
	ink_text(stamp,"灵砂  +%d" % int(entry.reward_sand),Rect2(861,394,194,68),38,GOLD)
	stamp.modulate.a = 0
	done_button = Brush.new().setup(self,"跳过演出",Rect2(796,528,288,79),finish,"ReturnToTasks",true)
	done_button.grab_focus()
	ink_text(self,"奖励已保存   ·   回车键确认",Rect2(698,625,484,40),20,Color("edd9b6"),false)

func ink_text(parent: Node, value: String, rect: Rect2, font_size: int, color: Color, brush := true) -> Label:
	var line := Front.label(parent,value,rect,font_size,color,true,brush)
	line.pivot_offset = rect.size/2
	line.add_theme_color_override("font_shadow_color",Color("100c0bd9"))
	line.add_theme_constant_override("shadow_offset_y",3 if font_size>50 else 2)
	line.add_theme_constant_override("shadow_offset_x",1)
	return line

func _process(delta: float) -> void:
	age += delta
	var p = smoothstep(0,1,clampf((age-0.6)/2.8,0,1))
	lamp.position = Vector2(530,510).bezier_interpolate(Vector2(560,190),Vector2(300,170),destination,p)
	lamp.rotation = sin(p*PI)*0.10
	lamp.modulate.a = clampf(age/0.8,0,1)
	lamp.glow_strength = 1.0+p*0.8
	stamp.modulate.a = clampf((age-3.4)/0.7,0,1)
	if age >= 4.8:
		if not settled:
			settled = true
			done_button.text = "返回任务"
			done_button.lettering.text = done_button.text
		lamp.position = destination + Vector2(0,sin(age)*2.5)
	queue_redraw()

func _draw() -> void:
	for i in 24:
		var phase = age*0.22 + i*1.91
		var point = Vector2(140+fmod(i*71.0,475)+sin(phase)*25,610-fmod(i*37.0+age*(8+i%4*6),400))
		draw_circle(point,1.2+i%3*0.4,Color(1,0.81,0.39,(0.18+0.12*sin(phase*2))*minf(age,1)))

func finish() -> void:
	if sent:
		return
	sent = true
	completed.emit()
