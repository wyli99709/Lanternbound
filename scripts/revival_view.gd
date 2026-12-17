extends Control

const Front = preload("res://scripts/front_art.gd")
const Brush = preload("res://scripts/brush_action.gd")
const Dialogue = preload("res://scripts/boss_dialogue_art.gd")
const CLOCK := Vector2(1007, 253)
const FEATHER := Vector2(473, 206)
const HALF_ICON := Vector2(65,65)
var game
var countdown: Label
var message: Label
var deadline: int
var feather: TextureRect
var effects: Node2D
var remaining := 1.0
var elapsed := 0.0
var has_feather: bool

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var palette: Dictionary = Dialogue.THEMES[game.current_level_id]
	var shade := ColorRect.new()
	shade.color = Color(palette.veil.darkened(0.65), 0.73)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var paper := DB.texture(palette.paper)
	var page := Rect2(20,-61,1240,754) if game.current_level_id != "level_01" else Rect2(20,-23,1240,701)
	Front.image(self, paper, Rect2(page.position+Vector2(0,12), page.size)).modulate = Color(palette.veil,0.6)
	Front.image(self, paper, page)
	var stock := Session.supply_count("feather")
	has_feather = stock > 0
	var portrait = preload("res://scripts/fall_view.gd").new()
	portrait.still = true
	portrait.position = Vector2(307,437)
	portrait.scale = Vector2.ONE*0.91
	add_child(portrait)
	effects = Node2D.new()
	effects.draw.connect(draw_effects)
	add_child(effects)
	feather = Front.image(self, DB.texture(Session.SUPPLIES.feather.icon), Rect2(FEATHER-HALF_ICON,HALF_ICON*2))
	feather.pivot_offset = feather.size/2
	if not has_feather:
		feather.material = Front.shade_material(1.0, 0.72)
		feather.modulate.a = 0.65
	Front.image(self, DB.texture("art/relight/breath.png"), Rect2(550,167,352,118))
	Front.label(self, "回生翎  × %d" % stock if has_feather else "回生翎已用尽", Rect2(573,294,334,49), 35, Color("982e17"), false, true)
	var detail := "燃翎一枚，恢复 %d%% 生命，护身 %d 秒" % [Session.SUPPLIES.feather.percent, Session.PROTECTION_SECONDS]
	message = Front.label(self, detail if has_feather else "灯市有回生翎，下回记得带上一枚。", Rect2(571,347,537,48), 26, palette.ink)
	countdown = Front.label(self, str(Session.REVIVE_SECONDS), Rect2(CLOCK-Vector2(55,48),Vector2(110,96)), 65, Color("ffdf92"), true, true)
	countdown.name = "Countdown"
	countdown.pivot_offset = countdown.size/2
	Front.label(self, "秒后落败", Rect2(927,314,160,41), 24, palette.ink, true, true)
	var confirm := Brush.new().setup(self, "燃翎复活", Rect2(544,413,242,73), choose, "Revive", true, not has_feather)
	var leave := Brush.new().setup(self, "结束本局", Rect2(817,423,220,65), game.show_failure, "GiveUp")
	(confirm if has_feather else leave).grab_focus()
	deadline = Time.get_ticks_msec() + Session.REVIVE_SECONDS * 1000

func draw_effects() -> void:
	# Brush the outer rim down to a single ember as the real-time deadline approaches.
	effects.draw_circle(CLOCK, 56, Color("281f1b"), true, -1, true)
	for i in 11:
		var start := i*2.4
		var offset := Vector2.from_angle(start)*3.4
		effects.draw_arc(CLOCK+offset,55+i%4, start, start+1.3+i*0.24, 45, Color("281f1bba"), 1.4+i%5, true)
	for i in 20:
		var offset := Vector2.from_angle(i*2.4)*(60+sin(i*1.7)*6)
		effects.draw_circle(CLOCK+offset, 0.5+i%3, Color("341e16b9"),true,-1,true)
	var gold := Color("ffc658") if remaining > 0.3 else Color("ff6135")
	var tip := -PI/2 + TAU*remaining
	effects.draw_arc(CLOCK, 53, -PI/2, tip, 80, gold, 3.5, true)
	effects.draw_arc(CLOCK+Vector2(1,-2), 49, -PI/2, tip, 80, Color(gold, 0.66), 1.4, true)
	var ember := CLOCK + Vector2.from_angle(tip)*53
	effects.draw_circle(ember, 9, Color(gold,0.29))
	effects.draw_circle(ember, 4, Color("fff2ae"), true, -1, true)
	if not has_feather:
		return
	for i in 11:
		effects.draw_circle(FEATHER, 25+i*6, Color(1.0,0.62,0.12,0.054+0.016*sin(elapsed*3.0)))
	for i in 22:
		var t := fmod(i*0.618+elapsed*0.48,1.0)
		var point := FEATHER + Vector2(cos(i*5.1+t*3.0)*(36+i*2), 73-146*t)
		var radius := (2+i%4)*sin(PI*t)
		effects.draw_circle(point, radius, Color("ef6d2078"), true, -1, true)
		effects.draw_circle(point, radius*0.57, Color("fff69e"), true, -1, true)

func choose() -> void:
	if Time.get_ticks_msec() >= deadline:
		game.show_failure()
		return
	game.revive_player()
	if game.mode == "dead":
		message.text = "存档写入失败，回生翎已保留，请重试。"

func _process(_delta: float) -> void:
	var left := deadline - Time.get_ticks_msec()
	if left <= 0:
		game.show_failure()
		return
	remaining = left / (Session.REVIVE_SECONDS * 1000.0)
	elapsed = Session.REVIVE_SECONDS - left/1000.0
	feather.position.y = FEATHER.y-HALF_ICON.y+sin(elapsed*3.2)*6
	feather.rotation = 0.08*sin(elapsed*2.4)
	countdown.text = str(ceili(left / 1000.0))
	if left <= 3000:
		countdown.add_theme_color_override("font_color", Color("ff9a67"))
		countdown.scale = Vector2.ONE * (1.0+0.11*pow(1.0-fmod(elapsed,1.0),4))
	effects.queue_redraw()
