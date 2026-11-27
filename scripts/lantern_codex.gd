extends Control
var game
var selected := 0
var artifacts: Array = []
var underlines: Array = []
var detail_title: Label
var detail_body: Label
const INK = Color("493d28")
const MUTED = Color("7f755b")
const DATA = [
	["level_01","青竹灯","青竹山径","竹影守山，灯芯初醒。","竹木不再躁动，山径重新有了方向。\n这一盏青竹灯，替山下的人守着归途。",Color("497b50")],
	["level_02","海渊灯","沉灯海渊","潮退渊明，灯引归舟。","越过珊瑚断崖与沉船，螭龙终于放下百年的执守。\n沉入海底的灯火升起，照亮归舟的方向。",Color("477c8c")],
	["level_03","云顶灯","云顶归灯","云开见顶，万灯归乡。","行过竹径，潜过海渊，终见云顶灯火。\n愿每一条远路，都有人点灯相迎。",Color("9a6b27")]
]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg = TextureRect.new()
	bg.texture = DB.texture("art/ending_v2/codex_landscape.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	centered("三 灯 归 藏",Rect2(390,105,500,52),35,INK)
	game.text(self,"修 灯 手 记  /  山 海 卷",Vector2(127,121),12,MUTED)
	var count = game.text(self,"已归藏  %d / 3" % Session.lamp_count(),Vector2(1000,119),17,Color("8e6a2e"))
	count.size = Vector2(180,28)
	for i in 3:
		build_lamp(i)
	var rule = ColorRect.new()
	rule.position = Vector2(145,508)
	rule.size = Vector2(990,1)
	rule.color = Color("c3b281")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	detail_title = game.text(self,"",Vector2(153,530),22,INK)
	detail_title.size = Vector2(250,66)
	detail_title.clip_text = true
	detail_body = game.text(self,"",Vector2(435,527),16,MUTED)
	detail_body.size = Vector2(675,72)
	detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_body.clip_text = true
	select_lamp(0)
	var footer = "三灯归藏，万里同明。" if Session.all_lamps_lit() else ("一盏灯已归藏，还有山海待重逢。" if Session.lamp_count()>0 else "尚有三处灯火，等待你踏遍山海。")
	var caption = centered(footer,Rect2(140,626,1000,25),15,Color("f0ddad"))
	caption.add_theme_color_override("font_outline_color",Color("19332c"))
	caption.add_theme_constant_override("outline_size",2)
	game.action_button(self,"合上长卷  Esc",Vector2(489,662),Vector2(302,40),game.close_overlay,"quiet").grab_focus()
	modulate.a = 0.0
	create_tween().tween_property(self,"modulate:a",1.0,0.4)

func centered(value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var l = game.text(self,value,rect.position,font_size,color)
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	return l

func build_lamp(index: int) -> void:
	var entry: Array = DATA[index]
	var x = 275.0+float(index)*365.0
	var lit: bool = Session.has_lamp(entry[0])
	var button = game.button(self,"",Vector2(x-128,188),Vector2(256,307),func(): select_lamp(index))
	button.name = "CodexLamp_"+str(index)
	for state in ["normal","pressed","focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var hover = StyleBoxFlat.new()
	hover.bg_color = Color(1.0,0.89,0.61,0.09)
	hover.set_corner_radius_all(28)
	button.add_theme_stylebox_override("hover",hover)
	var art = preload("res://scripts/lantern_art.gd").new()
	art.index = index
	art.side = 218
	art.lit = lit
	art.position = Vector2(x,309)
	add_child(art)
	artifacts.append(art)
	centered(["壹","贰","叁"][index],Rect2(x-40,182,80,25),16,MUTED)
	var title = centered(entry[1],Rect2(x-140,428,280,37),26,entry[5] if lit else Color("6f705a"))
	title.add_theme_color_override("font_outline_color",Color(1,0.96,0.82,0.8))
	title.add_theme_constant_override("outline_size",3)
	var place = centered(entry[2]+"  /  "+("已归藏" if lit else "待寻灯火"),Rect2(x-145,471,290,23),13,INK if lit else MUTED)
	place.add_theme_color_override("font_outline_color",Color(1,0.96,0.82,0.8))
	place.add_theme_constant_override("outline_size",2)
	var underline = ColorRect.new()
	underline.position = Vector2(x-27,499)
	underline.size = Vector2(54,2)
	underline.color = entry[5]
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(underline)
	underlines.append(underline)

func select_lamp(index: int) -> void:
	selected = index
	for i in underlines.size():
		underlines[i].visible = i==index
	if not is_instance_valid(detail_title):
		return
	var entry: Array = DATA[index]
	var lit: bool = Session.has_lamp(entry[0])
	detail_title.text = entry[1]+" · "+("归藏记" if lit else "寻灯记")
	detail_title.add_theme_color_override("font_color",entry[5] if lit else INK)
	if lit:
		detail_body.text = entry[4]
	elif Session.has_cleared(entry[0]):
		detail_body.text = entry[2]+"已通关，灯火尚未归藏。\n前往任务页领取主线奖励，将这盏灯带回长卷。"
	elif index==0:
		detail_body.text = "竹影深处，第一盏灯正在等你。\n通关青竹山径并领取任务奖励后归藏。"
	else:
		detail_body.text = "灯影尚藏在"+("雾里。" if index==1 else "云间。")+"\n通关"+entry[2]+"并领取任务奖励后归藏。"
