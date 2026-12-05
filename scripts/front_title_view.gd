extends Control
const Art = preload("res://scripts/front_art.gd")
var game
var age := 0.0
var start_button: Button
var motes: Control

func _ready() -> void:
	name = "TitleView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Art.image(self,Art.texture("cover"),Rect2(0,0,1280,720))
	var title := Art.label(self,"归灯记",Rect2(347,116,586,150),132,Color("ffe2a4"),true,true)
	Art.shadow(title,4)
	var motto := Art.label(self,"灯火不熄，归途未远",Rect2(345,276,590,42),24,Color("efdaad"),true)
	Art.shadow(motto)
	var seal := Art.label(self,"山\n海\n寻\n灯",Rect2(850,168,31,89),18,Color("f7dab0"),true)
	seal.add_theme_constant_override("line_spacing",0)
	var stamp := StyleBoxFlat.new()
	stamp.bg_color = Color("9d4834")
	stamp.border_color = Color("d4ae70")
	stamp.set_border_width_all(1)
	seal.add_theme_stylebox_override("normal",stamp)
	start_button = preload("res://scripts/front_button.gd").new()
	start_button.name = "StartJourney"
	start_button.text = "执灯启程"
	start_button.art_id = "start"
	start_button.position = Vector2(522,504)
	start_button.size = Vector2(236,194)
	start_button.pressed.connect(game.enter_journey)
	add_child(start_button)
	start_button.grab_focus()
	Art.button(self,"退出",Rect2(1145,29,91,38),GameAudio.quit_game)
	var hint := Art.label(self,"点击启程 · Enter",Rect2(482,697,316,21),14,Color("dec89d"),true)
	Art.shadow(hint,1)
	motes = Control.new()
	motes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	motes.draw.connect(draw_motes)
	add_child(motes)

func draw_motes() -> void:
	for i in 11:
		var at := Vector2(96+i*109+sin(age*0.4+i)*9,fposmod(540+i*97-age*(5+i%3),710))
		motes.draw_circle(at,1.1+(i%2)*0.4,Color(1.0,0.79,0.38,0.16+sin(age+i)*0.09))

func _process(delta: float) -> void:
	age += delta
	motes.queue_redraw()
