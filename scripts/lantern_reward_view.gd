extends Control
## Existing homecoming artwork, now played only for a newly claimed task lamp.
signal completed
const BACKGROUNDS = ["art/ending_v2/homecoming_landscape.png","assets/sea/homecoming_sea.png","assets/cloud/homecoming.png"]
const Rules = preload("res://scripts/journey_rules.gd")
var game
var level_id = "level_01"
var age = 0.0
var lamp
var destination = Vector2(279,329)
var stamp: Label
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
	var shade = ColorRect.new()
	shade.color = Color(0.02,0.07,0.09,0.28)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	lamp = preload("res://scripts/lantern_art.gd").new()
	lamp.index = index
	lamp.side = 145 if index == 2 else 187
	lamp.ambient = false
	add_child(lamp)
	var entry = Rules.chapter(level_id)
	label("主 线 任 务   /   " + entry.title,Vector2(748,133),17,Color("eac477"))
	label(entry.lamp + "归藏",Vector2(744,193),39,Color("fff0ce"))
	var verses = ["竹影渐静，山路重新有了灯火。","潮声渐息，归舟终于有岸可寻。","云开灯明，山海归途有了回应。"]
	label(verses[index],Vector2(748,283),20,Color("d1dccc"))
	stamp = label("灯火已归藏   ·   灵砂 +%d" % int(entry.reward_sand),Vector2(748,380),22,Color("eac477"))
	stamp.modulate.a = 0
	label("奖励已保存，可跳过演出。",Vector2(748,559),16,Color("d1dccc"))
	done_button = game.action_button(self,"跳过演出  Enter",Vector2(748,610),Vector2(448,47),finish,"primary")
	done_button.grab_focus()

func label(value: String, at: Vector2, font_size: int, color: Color) -> Label:
	var node = game.text(self,value,at,font_size,color)
	node.add_theme_color_override("font_outline_color",Color("18302c"))
	node.add_theme_constant_override("outline_size",3)
	return node

func _process(delta: float) -> void:
	age += delta
	var p = smoothstep(0,1,clampf((age-0.6)/2.8,0,1))
	lamp.position = Vector2(530,510).bezier_interpolate(Vector2(560,190),Vector2(300,170),destination,p)
	lamp.rotation = sin(p*PI)*0.10
	lamp.modulate.a = clampf(age/0.8,0,1)
	lamp.glow_strength = 1.0+p*0.8
	stamp.modulate.a = clampf((age-3.4)/0.7,0,1)
	if age >= 4.8:
		done_button.text = "完成归藏 · 返回任务"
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
