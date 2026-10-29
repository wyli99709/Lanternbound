extends Node

var level
var ui: Control
var hud: Control
var overlay: Control
var mode = "menu"
var panel_open = false
var hud_text: Label
var objective: Label
var hint: Label
var skill_icons: Dictionary = {}
var skill_status: Dictionary = {}
var hp_bar: ProgressBar
var xp_bar: ProgressBar
var boss_bar: ProgressBar
var boss_title: Label
var skill_bar: ProgressBar
var hp_text: Label
var xp_text: Label
var readiness_text: Label
var portrait_level: Label
var hint_panel: Panel
var map_buttons: Dictionary = {}
var toast_text = ""
var toast_time = 0.0
var shake_enabled = true
var dialogue_open = false
var dialogue_lines: Array = []
var dialogue_index = 0
var dialogue_speaker: Label
var dialogue_body: Label
var dialogue_progress: Label
var dialogue_accent: ColorRect
var victory_portal: Control
var equipment_tooltip: Control

const C_INK := Color("102622")
const C_PANEL := Color("183b34")
const C_PANEL_RAISED := Color("204a40")
const C_LINE := Color("557b6d")
const C_TEXT := Color("f3efdf")
const C_MUTED := Color("a8c0b4")
const C_GOLD := Color("e9b85f")
const C_MINT := Color("70c6a2")
const C_SKY := Color("71b9d2")
const C_CORAL := Color("df7867")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme = Theme.new()
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","sans-serif"])
	theme.default_font = font
	theme.default_font_size = 18
	theme.set_color("font_color","Label",C_TEXT)
	theme.set_color("font_color","Button",C_TEXT)
	theme.set_color("font_hover_color","Button",Color.WHITE)
	theme.set_color("font_pressed_color","Button",C_GOLD)
	theme.set_color("font_disabled_color","Button",Color("71867d"))
	theme.set_constant("h_separation","Button",10)
	theme.set_constant("outline_size","Label",0)
	theme.set_stylebox("normal","Button",style(C_PANEL_RAISED,C_LINE))
	theme.set_stylebox("hover","Button",style(Color("2a5b4b"),C_MINT))
	theme.set_stylebox("pressed","Button",style(Color("142f29"),C_GOLD))
	theme.set_stylebox("disabled","Button",style(Color("1a332e"),Color("344f46")))
	theme.set_stylebox("focus","Button",style(Color("244d40"),C_GOLD))
	theme.set_stylebox("background","ProgressBar",style(Color("0e211e"),Color("38574d")))
	theme.set_stylebox("fill","ProgressBar",style(C_MINT,C_MINT))
	ui.theme = theme
	layer.add_child(ui)
	show_menu()
	if "--test-drive" in OS.get_cmdline_user_args():
		var test = load("res://tests/playthrough.gd").new()
		test.game = self
		add_child(test)
	if "--rules" in OS.get_cmdline_user_args():
		add_child(load("res://tests/rules.gd").new())
	if "--feedback-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/feedback.gd").new()
		test.game = self
		add_child(test)
	if "--anim-preview" in OS.get_cmdline_user_args():
		var preview = load("res://tests/animation_preview.gd").new()
		preview.game = self
		add_child(preview)

	if "--shop-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/shop.gd").new()
		test.game = self
		add_child(test)

func equipment_icon(parent: Node, id: String, pos: Vector2, side: float) -> void:
	var image = preload("res://scripts/equipment_icon.gd").new()
	image.item_id = id
	image.display_side = side
	image.position = pos
	parent.add_child(image)

func style(fill: Color, border: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

func box(parent: Node, rect: Rect2, fill: Color=Color("183d36")) -> Panel:
	var panel = Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	var panel_style = style(fill,Color("46695d"))
	panel_style.shadow_color = Color(0.01,0.04,0.035,0.25)
	panel_style.shadow_size = 10
	panel_style.shadow_offset = Vector2(0,4)
	panel.add_theme_stylebox_override("panel",panel_style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func text(parent: Node, value: String, pos: Vector2, font_size: int=20, color: Color=Color("f5e9c7")) -> Label:
	var label = Label.new()
	label.text = value
	label.position = pos
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func button(parent: Node, caption: String, pos: Vector2, dims: Vector2, callback: Callable, disabled: bool=false) -> Button:
	var b = Button.new()
	b.text = caption
	b.position = pos
	b.size = dims
	b.disabled = disabled
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func action_button(parent: Node, caption: String, pos: Vector2, dims: Vector2, callback: Callable, variant: String="primary", disabled: bool=false) -> Button:
	var b = button(parent,caption,pos,dims,callback,disabled)
	var colors := {
		"primary":[Color("8d6432"),C_GOLD,Color("a97739")],
		"secondary":[C_PANEL_RAISED,C_LINE,Color("2a5b4b")],
		"quiet":[Color(0.055,0.12,0.105,0.82),Color("48685c"),Color("1a3a32")],
		"danger":[Color("5a3935"),Color("a76559"),Color("71443d")]
	}
	var palette: Array = colors.get(variant,colors.secondary)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var fill: Color = palette[0]
		var border: Color = palette[1]
		if state=="hover":
			fill = palette[2]
		elif state=="pressed":
			fill = C_INK
		elif state=="disabled":
			fill = Color("1b302b")
			border = Color("344b43")
		elif state=="focus":
			border = C_GOLD
		b.add_theme_stylebox_override(state,style(fill,border))
	return b

func panel_header(parent: Node, title: String, subtitle: String, right_text: String="", origin: Vector2=Vector2.ZERO) -> void:
	text(parent,title,origin+Vector2(46,28),30,C_TEXT)
	var rule = ColorRect.new()
	rule.position = origin+Vector2(46,76)
	rule.size = Vector2(54,3)
	rule.color = C_GOLD
	parent.add_child(rule)
	if not subtitle.is_empty():
		text(parent,subtitle,origin+Vector2(46,91),16,C_MUTED)
	if not right_text.is_empty():
		var badge = text(parent,right_text,origin+Vector2(775,38),17,C_GOLD)
		badge.size = Vector2(270,28)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func stat_chip(parent: Node, label: String, value: String, pos: Vector2, width: float=145.0, accent: Color=C_GOLD) -> void:
	var chip = Panel.new()
	chip.position = pos
	chip.size = Vector2(width,54)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel",style(Color("142f29"),Color("36584d")))
	parent.add_child(chip)
	text(chip,label,Vector2(12,6),12,C_MUTED)
	text(chip,value,Vector2(12,24),19,accent)

func icon(parent: Node, id: String, pos: Vector2, side: float=52) -> void:
	icon_path(parent,"assets/ui/"+id+".png",pos,side)

## 装备图标来自 data/equipment.json 的 icon 字段，允许 assets/ui 以外的路径。
func icon_path(parent: Node, path: String, pos: Vector2, side: float=52) -> void:
	var image = TextureRect.new()
	image.texture = DB.texture(path)
	image.position = pos
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = Vector2.ONE*side
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.set_deferred("size",Vector2.ONE*side)

func clear_ui() -> void:
	hide_equipment_tooltip()
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	overlay = null
	hud = null
	panel_open = false

func backdrop() -> void:
	var background = TextureRect.new()
	background.texture = DB.texture(DB.level.background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ui.add_child(background)
	var shade = ColorRect.new()
	shade.color = Color(0.035,0.12,0.10,0.28)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var shrine = TextureRect.new()
	shrine.texture = DB.texture("assets/environment/lantern_shrine.png")
	shrine.position = Vector2(930,285)
	shrine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shrine.size = Vector2(190,255)
	ui.add_child(shrine)
	shrine.set_deferred("size",Vector2(190,255))
	var hero = TextureRect.new()
	hero.texture = DB.pose("hero","idle")
	hero.position = Vector2(565,208)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.size = Vector2(430,430)
	ui.add_child(hero)
	hero.set_deferred("size",Vector2(430,430))

func show_menu() -> void:
	discard_level()
	mode = "menu"
	get_tree().paused = false
	clear_ui()
	var background = TextureRect.new()
	background.texture = DB.texture(DB.level.background)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.modulate = Color(0.67,0.82,0.78)
	ui.add_child(background)
	var shade = ColorRect.new()
	shade.color = Color(0.04,0.15,0.17,0.19)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var world_map = preload("res://scripts/map_canvas.gd").new()
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(world_map)
	var header = Panel.new()
	header.position = Vector2(24,20)
	header.size = Vector2(1232,88)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_stylebox_override("panel",style(Color(0.035,0.095,0.082,0.94),Color("4b7061")))
	ui.add_child(header)
	text(header,"归灯记",Vector2(24,13),36)
	text(header,"山海归途  /  青竹山径",Vector2(175,28),17,C_GOLD)
	var accent = ColorRect.new()
	accent.position = Vector2(24,70)
	accent.size = Vector2(52,3)
	accent.color = C_GOLD
	header.add_child(accent)
	text(header,"阿烁",Vector2(930,15),15,C_MUTED)
	text(header,"Lv.%d" % Session.profile.level,Vector2(930,39),22,C_TEXT)
	icon(header,"spirit_sand",Vector2(1090,22),34)
	text(header,str(Session.profile.materials.spirit_sand),Vector2(1132,24),19,C_GOLD)
	var map_kicker = text(ui,"旅程地图",Vector2(34,126),14,C_TEXT)
	map_kicker.add_theme_color_override("font_outline_color",C_INK)
	map_kicker.add_theme_constant_override("outline_size",3)
	map_buttons.clear()
	for entry in DB.registry.levels:
		var pos = Vector2(entry.map_position[0],entry.map_position[1]-52)
		var enterable = DB.level_enterable(entry.id,Session.profile)
		var unlocked = DB.level_unlocked(entry.id,Session.profile)
		var map_button = button(ui,"",pos+Vector2(-113,-190),Vector2(226,251),func():select_map(entry.id),not enterable)
		map_button.name = "Map_"+entry.id
		map_button.tooltip_text = "从山径出发" if enterable else ("已解锁，内容筹备中" if unlocked else "通关上一关后解锁")
		for state in ["normal","pressed","disabled"]:
			map_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		map_button.add_theme_stylebox_override("hover",style(Color(1,0.9,0.6,0.035),Color(1,0.9,0.6,0.06)))
		map_button.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		map_buttons[entry.id] = map_button
		var title = text(ui,"%02d  %s" % [entry.chapter_number,entry.title],pos+Vector2(-145,66),23,C_TEXT)
		title.size = Vector2(260,38)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_outline_color",C_INK)
		title.add_theme_constant_override("outline_size",5)
		var state_text = ("已修复 · 可重游" if entry.id in Session.profile.cleared_levels else "从山径出发") if enterable else ("已解锁 · 筹备中" if unlocked else "尚未解锁 · 需通关上一关")
		var caption = text(ui,state_text,pos+Vector2(-155,105),15,C_TEXT)
		caption.size = Vector2(310,30)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var footer = Panel.new()
	footer.position = Vector2(24,615)
	footer.size = Vector2(1232,80)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_theme_stylebox_override("panel",style(Color(0.035,0.095,0.082,0.97),Color("4b7061")))
	ui.add_child(footer)
	action_button(footer,"开始新旅程",Vector2(16,16),Vector2(190,48),confirm_new,"primary")
	action_button(footer,"营地整备  C",Vector2(218,16),Vector2(190,48),show_camp,"secondary")
	action_button(footer,"灯市" if Session.shop_unlocked() else "灯市 · 未开启",Vector2(420,16),Vector2(170,48),show_shop,"quiet")
	action_button(footer,"三灯图鉴  %d/3" % Session.lamp_count(),Vector2(603,16),Vector2(205,48),show_codex,"secondary")
	var journey_state = text(footer,"第一盏灯尚待点亮",Vector2(842,27),15,C_MUTED)
	if Session.has_lamp("level_01"):
		journey_state.text = "青竹灯已归位  ·  下一段旅程筹备中"
	action_button(footer,"退出",Vector2(1086,16),Vector2(124,48),func():get_tree().quit(),"quiet")
	map_buttons.level_01.grab_focus()
	if Session.recovered_backup:
		text(ui,"已从上一份有效存档恢复。",Vector2(50,565),18)

func show_shop() -> void:
	if not Session.shop_unlocked():
		open_overlay("灯市","击败青竹山径的竹甲守卫，点亮第一盏灯后，货架便会开放。")
		action_button(overlay,"返回旅程地图",Vector2(360,410),Vector2(560,52),show_menu,"secondary")
		return
	discard_level()
	get_tree().paused = false
	clear_ui()
	mode = "shop"
	var shop = preload("res://scripts/shop_view.gd").new()
	shop.game = self
	ui.add_child(shop)

func show_codex() -> void:
	open_overlay("","")
	for child in overlay.get_children():
		overlay.remove_child(child)
		child.queue_free()
	var shade = ColorRect.new()
	shade.color = Color(0.02,0.08,0.065,0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(70,42,1140,636),Color("102922"))
	text(overlay,"三灯图鉴",Vector2(110,67),32)
	text(overlay,"收集进度  %d / 3" % Session.lamp_count(),Vector2(850,78),17,C_GOLD)
	var header_rule = ColorRect.new()
	header_rule.position = Vector2(110,116)
	header_rule.size = Vector2(52,3)
	header_rule.color = C_GOLD
	overlay.add_child(header_rule)
	var lamps := [
		["level_01","青竹灯","青竹山径","竹影守山，灯芯初醒","art/ui/lamps/lamp_01_bamboo.png",Color("8fda96")],
		["level_02","雾桥灯","雾桥旧渡","雾渡旧桥，灯照归人","art/ui/lamps/lamp_02_mist.png",Color("89c9e6")],
		["level_03","云顶灯","云顶归灯","云开见顶，万灯归乡","art/ui/lamps/lamp_03_cloud.png",Color("e2ad6b")]
	]
	var index = 0
	for lamp in lamps:
		var lit: bool = Session.has_lamp(lamp[0])
		var x = 110+index*350
		var card = Panel.new()
		card.position = Vector2(x,155)
		card.size = Vector2(320,390)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card_style = style(Color("142f29"),lamp[5].darkened(0.25))
		card.add_theme_stylebox_override("panel",card_style)
		overlay.add_child(card)
		var image = TextureRect.new()
		image.texture = DB.texture(lamp[4])
		image.position = Vector2(35,18)
		image.size = Vector2(250,250)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.modulate = Color.WHITE if lit else Color(0.46,0.53,0.56,0.95)
		card.add_child(image)
		var title = text(card,lamp[1],Vector2(0,278),25,C_TEXT)
		title.size = Vector2(320,34)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var place = text(card,lamp[2],Vector2(0,312),14,lamp[5] if lit else C_MUTED)
		place.size = Vector2(320,22)
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var status = text(card,"已点亮" if lit else "尚未点亮",Vector2(0,342),14,lamp[5] if lit else Color("71867d"))
		status.size = Vector2(320,20)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var desc = text(card,lamp[3],Vector2(18,370),13,C_MUTED)
		desc.size = Vector2(284,20)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		index += 1
	var footer = "三灯归位 · 归灯之旅完成" if Session.all_lamps_lit() else "第一关的灯已亮，后续两盏灯等待点亮"
	text(overlay,footer,Vector2(110,570),17,C_GOLD)
	action_button(overlay,"合上图鉴  Esc",Vector2(470,606),Vector2(340,46),close_overlay,"secondary").grab_focus()

func select_map(id: String) -> bool:
	if not DB.level_enterable(id,Session.profile):
		return false
	if id!="level_01":
		return false
	start_run()
	return true

func confirm_new() -> void:
	open_overlay("开启新的旅程","这将覆盖本机的旅程存档。")
	action_button(overlay,"开启新旅程",Vector2(335,410),Vector2(280,54),new_game,"danger")
	action_button(overlay,"保留现有旅程",Vector2(635,410),Vector2(310,54),show_menu,"secondary")

func new_game() -> void:
	if Session.new_game():
		show_menu()
	else:
		show_error(Session.save_error)

func discard_level() -> void:
	get_tree().paused = false
	if is_instance_valid(level):
		remove_child(level)
		level.queue_free()
	level = null

func show_camp() -> void:
	discard_level()
	Session.rollback()
	mode = "camp"
	clear_ui()
	backdrop()
	var left_panel = Panel.new()
	left_panel.position = Vector2(40,44)
	left_panel.size = Vector2(470,632)
	left_panel.add_theme_stylebox_override("panel",style(Color("102922"),Color("4d7564")))
	ui.add_child(left_panel)
	text(left_panel,"营地整备",Vector2(28,24),13,C_GOLD)
	text(left_panel,"修灯人的营地",Vector2(28,50),34,C_TEXT)
	text(left_panel,"阿烁的行前记录",Vector2(30,96),16,C_MUTED)
	var divider = ColorRect.new()
	divider.position = Vector2(28,130)
	divider.size = Vector2(414,1)
	divider.color = Color("46675a")
	left_panel.add_child(divider)
	text(left_panel,"山路上的灯，记得每个人回家的方向。",Vector2(28,154),17,C_TEXT)
	text(left_panel,"青竹山径的灯火失序了。\n我得去灯台看看。",Vector2(28,186),16,C_MUTED)
	var stats = Session.stats()
	stat_chip(left_panel,"角色等级","Lv.%d" % Session.profile.level,Vector2(28,257),120,C_GOLD)
	stat_chip(left_panel,"攻击力",str(stats.attack),Vector2(160,257),120,C_CORAL)
	stat_chip(left_panel,"生命上限",str(stats.hp),Vector2(292,257),150,C_MINT)
	var materials = Panel.new()
	materials.position = Vector2(28,327)
	materials.size = Vector2(414,48)
	materials.add_theme_stylebox_override("panel",style(Color("142f29"),Color("36584d")))
	left_panel.add_child(materials)
	icon(materials,"spirit_sand",Vector2(10,8),32)
	text(materials,"灵砂",Vector2(54,12),15,C_MUTED)
	text(materials,str(Session.profile.materials.spirit_sand),Vector2(352,8),22,C_GOLD)
	action_button(left_panel,"出发 · 青竹山径" if not "level_01" in Session.profile.cleared_levels else "重游 · 青竹山径",Vector2(28,395),Vector2(414,50),start_run,"primary").grab_focus()
	action_button(left_panel,"装备 / 强化  C",Vector2(28,455),Vector2(198,48),open_character,"secondary")
	action_button(left_panel,"技能修习  V",Vector2(244,455),Vector2(198,48),open_skills,"secondary")
	action_button(left_panel,"返回主菜单",Vector2(28,516),Vector2(414,44),show_menu,"quiet")
	var right_panel = Panel.new()
	right_panel.position = Vector2(785,70)
	right_panel.size = Vector2(445,240)
	right_panel.add_theme_stylebox_override("panel",style(Color(0.06,0.13,0.11,0.88),Color("527762")))
	ui.add_child(right_panel)
	text(right_panel,"当前旅程",Vector2(24,19),13,C_GOLD)
	text(right_panel,"第一章  /  青竹山径",Vector2(24,47),23,C_TEXT)
	text(right_panel,"竹影深处的灵灯，等待重新点亮。",Vector2(24,86),15,C_MUTED)
	var map_status = "已完成 · 可重游" if Session.has_lamp("level_01") else "进行中 · 从起点出发"
	text(right_panel,map_status,Vector2(24,128),16,C_MINT)
	var progress_track = ColorRect.new()
	progress_track.position = Vector2(24,163)
	progress_track.size = Vector2(397,6)
	progress_track.color = Color("29473e")
	right_panel.add_child(progress_track)
	var progress_fill = ColorRect.new()
	progress_fill.size = Vector2(132 if Session.has_lamp("level_01") else 34,6)
	progress_fill.color = C_GOLD
	progress_track.add_child(progress_fill)
	text(right_panel,"下一章 · 雾桥旧渡",Vector2(24,187),14,C_MUTED)

func start_run() -> void:
	if not DB.level_enterable("level_01",Session.profile):
		return
	if Session.begin_run():
		load_level()
	else:
		show_error(Session.save_error)

func load_level() -> void:
	discard_level()
	clear_ui()
	mode = "play"
	level = load(DB.level_entry("level_01").scene_path).instantiate()
	level.notice.connect(show_notice)
	level.died.connect(show_death)
	level.finished.connect(show_clear)
	level.dialogue_requested.connect(show_dialogue)
	level.victory_ready.connect(show_victory_portal)
	level.shake_enabled = shake_enabled
	add_child(level)
	build_hud()

func build_hud() -> void:
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	box(hud,Rect2(22,19,405,125),Color(0.035,0.075,0.065,0.94))
	var portrait = preload("res://scripts/portrait.gd").new()
	portrait.position = Vector2(23,21)
	hud.add_child(portrait)
	portrait_level = text(hud,"",Vector2(27,101),20)
	portrait_level.size = Vector2(36,28)
	portrait_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_text = text(hud,"阿烁",Vector2(139,24),18,C_GOLD)
	hp_bar = progress(hud,Rect2(135,54,270,22),Color("df7665"))
	skill_bar = progress(hud,Rect2(135,83,270,18),C_SKY)
	xp_bar = progress(hud,Rect2(135,108,270,14),C_GOLD)
	hp_text = text(hud,"",Vector2(143,56),13)
	readiness_text = text(hud,"",Vector2(143,83),12)
	xp_text = text(hud,"",Vector2(143,106),11)
	var quest_panel = Panel.new()
	quest_panel.position = Vector2(885,20)
	quest_panel.size = Vector2(360,77)
	quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_panel.add_theme_stylebox_override("panel",style(Color(0.035,0.075,0.065,0.9),Color("47685b")))
	hud.add_child(quest_panel)
	text(quest_panel,"青竹山径  /  第一章",Vector2(15,9),13,C_GOLD)
	objective = text(quest_panel,"",Vector2(15,32),17,C_TEXT)
	build_bottom_bar(hud)
	hint_panel = Panel.new()
	hint_panel.position = Vector2(310,108)
	hint_panel.size = Vector2(660,52)
	hint_panel.visible = false
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel",style(Color(0.035,0.075,0.065,0.93),Color("557a69")))
	hud.add_child(hint_panel)
	hint = text(hint_panel,"",Vector2(16,0),16,C_TEXT)
	hint.size = Vector2(628,52)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_title = text(hud,"竹甲守卫",Vector2(575,111),23)
	boss_bar = progress(hud,Rect2(420,153,440,14),Color("d96a55"))

func build_bottom_bar(parent: Node) -> void:
	# 不再铺满整条底栏：只保留四个半透明技能卡和右侧两个按钮，
	# 让中间的台阶、地面和人物脚下保持可见。
	var definitions := [
		["attack","staff","J","普攻",18],
		["jump","","K","跳跃",120],
		["dash","dash","U","踏灯击",222],
		["lantern_wheel","lantern_wheel","I","回灯轮",324]
	]
	for definition in definitions:
		var card := Panel.new()
		card.position = Vector2(18+definition[4],647)
		card.size = Vector2(94,56)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card_style = style(Color(0.035,0.09,0.078,0.84),Color(0.48,0.68,0.57,0.82))
		card_style.set_corner_radius_all(6)
		card.add_theme_stylebox_override("panel",card_style)
		parent.add_child(card)
		var icon_control: Control
		if definition[1]!="":
			var image := TextureRect.new()
			image.texture = DB.texture("assets/ui/"+definition[1]+".png")
			image.position = Vector2(6,12)
			image.size = Vector2(32,32)
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(image)
			image.set_deferred("size",Vector2(32,32))
			icon_control = image
		else:
			var arrow = text(card,"↑",Vector2(6,9),28,Color("f5e9c7"))
			arrow.size = Vector2(32,36)
			arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			icon_control = arrow
		skill_icons[definition[0]] = icon_control
		# 只给文字加一条半透明暗底，图标区和卡片外仍然透出石阶。
		var text_back = Panel.new()
		text_back.position = Vector2(40,0)
		text_back.size = Vector2(58,58)
		text_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var text_back_style = style(Color(0.015,0.055,0.045,0.84),Color(0,0,0,0))
		text_back_style.set_corner_radius_all(0)
		text_back.add_theme_stylebox_override("panel",text_back_style)
		card.add_child(text_back)
		var key_label = text(card,definition[2],Vector2(42,0),17,Color("fff6da"))
		key_label.add_theme_color_override("font_outline_color",Color("050c0a"))
		key_label.add_theme_constant_override("outline_size",2)
		var name_label = text(card,definition[3],Vector2(42,21),10,Color("e4eedb"))
		name_label.add_theme_color_override("font_outline_color",Color("050c0a"))
		name_label.add_theme_constant_override("outline_size",2)
		var status = text(card,"",Vector2(42,37),9,C_GOLD)
		status.size = Vector2(50,16)
		status.add_theme_color_override("font_outline_color",Color("050c0a"))
		status.add_theme_constant_override("outline_size",2)
		skill_status[definition[0]] = status
	action_button(parent,"背包  B",Vector2(910,657),Vector2(122,46),open_bag,"secondary")
	action_button(parent,"技能  V",Vector2(1042,657),Vector2(122,46),open_skills,"secondary")
	var esc = text(parent,"Esc 暂停",Vector2(1176,671),12,Color("d9e4d5"))
	esc.add_theme_color_override("font_outline_color",Color("081412"))
	esc.add_theme_constant_override("outline_size",3)

func progress(parent: Node, rect: Rect2, color: Color=Color("72bca3")) -> ProgressBar:
	var bar = ProgressBar.new()
	bar.position = rect.position
	bar.size = rect.size
	bar.show_percentage = false
	var fill = style(color,color)
	fill.set_corner_radius_all(3)
	var background = style(Color("102c27"),Color("456653"))
	background.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill",fill)
	bar.add_theme_stylebox_override("background",background)
	parent.add_child(bar)
	bar.set_deferred("size",rect.size)
	return bar

func _process(delta: float) -> void:
	if mode!="play" or not is_instance_valid(level) or not is_instance_valid(hud):
		return
	var p = Session.profile
	var st = Session.stats()
	hud_text.text = "阿烁      灵砂 %d" % p.materials.spirit_sand
	portrait_level.text = str(p.level)
	hp_text.text = "HP   %d / %d" % [level.player.hp,st.hp]
	hp_bar.max_value = st.hp
	hp_bar.value = level.player.hp
	xp_bar.max_value = DB.growth.xp_to_next_level.get(str(int(p.level)),1)
	xp_bar.value = p.xp
	xp_text.text = "EXP   %d / %d" % [p.xp,int(xp_bar.max_value)] if p.level<6 else "EXP   已达最高等级"
	var recovery = 0.0
	var learned = 0
	var ready = 0
	for skill in ["dash","lantern_wheel"]:
		if skill in p.learned_skills:
			learned+=1
			recovery += 1-clampf(level.player.cooldowns[skill]/Session.skill_cooldown(skill),0,1)
			if level.player.cooldowns[skill]<=0:
				ready+=1
	skill_bar.value = recovery/maxi(1,learned)*100
	readiness_text.text = "灵技   %d / %d 就绪" % [ready,learned]
	skill_bar.tooltip_text = "蓝条表示已习得技能的冷却恢复进度。"
	var room_total = DB.level.encounters.size()
	objective.text = "灵灯已修复 · 前往出口" if level.boss_done else "清理机关  %d / %d" % [mini(level.cleared.size(),room_total),room_total]
	skill_status["attack"].text = "三段"
	skill_status["jump"].text = "二段"
	skill_status["dash"].text = "就绪" if level.player.cooldowns.dash<=0 else "%.1fs" % level.player.cooldowns.dash
	var wheel_learned = "lantern_wheel" in p.learned_skills
	skill_status["lantern_wheel"].text = ("就绪" if level.player.cooldowns.lantern_wheel<=0 else "%.1fs" % level.player.cooldowns.lantern_wheel) if wheel_learned else "未习得"
	var dim = Color(0.35,0.42,0.38,0.85)
	var lit = Color.WHITE
	for key in ["attack","jump","dash"]:
		if skill_icons.has(key):
			skill_icons[key].modulate = lit
	if skill_icons.has("lantern_wheel"):
		skill_icons["lantern_wheel"].modulate = lit if wheel_learned else dim
	boss_title.visible = is_instance_valid(level.boss) and not level.boss.dead
	boss_bar.visible = boss_title.visible
	if boss_bar.visible:
		boss_bar.max_value = level.boss.max_hp
		boss_bar.value = level.boss.hp
	if not get_tree().paused:
		toast_time = maxf(0,toast_time-delta)
	if level.pending_victory:
		hint.text = "存档失败，请检查写入权限。"
		hint_panel.visible = true
	elif toast_time>0:
		hint.text = toast_text
		hint_panel.visible = true
	else:
		hint_panel.visible = false

func show_notice(value: String) -> void:
	toast_text = value
	toast_time = 6

func show_dialogue(lines: Array) -> void:
	if dialogue_open:
		return
	if lines.is_empty():
		if is_instance_valid(level):
			level.begin_boss_fight()
		return
	dialogue_open = true
	dialogue_lines = lines
	dialogue_index = 0
	panel_open = true
	open_overlay("","")
	for child in overlay.get_children():
		overlay.remove_child(child)
		child.queue_free()
	var shade = ColorRect.new()
	shade.color = Color(0.015,0.06,0.05,0.34)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(110,465,1060,200),Color(0.035,0.11,0.09,0.97))
	dialogue_accent = ColorRect.new()
	dialogue_accent.position = Vector2(132,489)
	dialogue_accent.size = Vector2(4,76)
	dialogue_accent.color = Color("f6a04d")
	overlay.add_child(dialogue_accent)
	dialogue_speaker = text(overlay,"",Vector2(153,486),28,Color("f6a04d"))
	dialogue_body = text(overlay,"",Vector2(153,531),22,Color("eef2df"))
	dialogue_body.size = Vector2(980,76)
	dialogue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_progress = text(overlay,"",Vector2(1030,487),16,Color("9db9a6"))
	text(overlay,"点击 / 空格继续  ▸",Vector2(153,626),16,Color("9db9a6"))
	text(overlay,"对话结束后进入战斗",Vector2(950,626),15,Color("728f7c"))
	render_dialogue()

func render_dialogue() -> void:
	if dialogue_lines.is_empty():
		return
	dialogue_index = clampi(dialogue_index,0,dialogue_lines.size()-1)
	var line: Dictionary = dialogue_lines[dialogue_index]
	var speaker = str(line.get("speaker",""))
	dialogue_speaker.text = speaker
	dialogue_speaker.add_theme_color_override("font_color",Color("f6a04d") if speaker=="阿烁" else Color("9fd4a8"))
	dialogue_accent.color = Color("f6a04d") if speaker=="阿烁" else Color("5f9f74")
	dialogue_body.text = str(line.get("text",""))
	dialogue_progress.text = "%d / %d" % [dialogue_index+1,dialogue_lines.size()]

func advance_dialogue() -> void:
	if not dialogue_open:
		return
	if dialogue_index < dialogue_lines.size()-1:
		dialogue_index += 1
		render_dialogue()
	else:
		finish_dialogue()

func finish_dialogue() -> void:
	if not dialogue_open:
		return
	dialogue_open = false
	panel_open = false
	close_overlay()
	if is_instance_valid(level):
		level.begin_boss_fight()

func _input(event: InputEvent) -> void:
	if "--ui-smoke" in OS.get_cmdline_user_args() and event is InputEventKey and event.pressed:
		print("DESKTOP_KEY ",event.as_text()," physical=",event.physical_keycode," logical=",event.keycode," C=",event.is_action_pressed("character_panel")," Esc=",event.is_action_pressed("pause"))
	if dialogue_open:
		var advance = false
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			advance = true
		elif event is InputEventKey and event.pressed and not event.is_echo():
			if event.keycode in [KEY_SPACE,KEY_ENTER] or event.physical_keycode in [KEY_SPACE,KEY_ENTER]:
				advance = true
		if advance:
			advance_dialogue()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(level) and level.cutscene_active:
		if event.is_action_pressed("victory_exit") and not event.is_echo():
			level.skip_victory_cutscene()
			show_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("victory_exit") and not event.is_echo():
		if mode=="play" and is_instance_valid(level) and level.victory_finished:
			show_menu()
			get_viewport().set_input_as_handled()
			return
		if mode=="clear":
			show_menu()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("bag") and not event.is_echo():
		if panel_open:
			close_overlay()
		elif mode in ["play","camp","shop"]:
			open_bag()
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("skills") and not event.is_echo():
		if panel_open:
			close_overlay()
		elif mode in ["play","camp","shop"]:
			open_skills()
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("character_panel") and not event.is_echo():
		if panel_open:
			close_overlay()
		elif mode=="camp":
			open_character()
		elif mode=="play":
			open_bag()
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("pause") and not event.is_echo():
		if is_instance_valid(overlay) and mode in ["play","camp","shop"]:
			close_overlay()
		elif mode=="play":
			show_pause()
		elif mode=="shop":
			show_menu()
		get_viewport().set_input_as_handled()

func open_overlay(title: String, subtitle: String="") -> void:
	hide_equipment_tooltip()
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	get_tree().paused = is_instance_valid(level)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(overlay)
	var shade = ColorRect.new()
	shade.color = Color(0.012,0.035,0.03,0.76)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var modal = box(overlay,Rect2(250,145,780,430),Color("102922"))
	modal.add_theme_stylebox_override("panel",style(Color("102922"),Color("658575")))
	if not title.is_empty():
		panel_header(overlay,title,"", "",Vector2(250,145))
	if not subtitle.is_empty():
		var detail = text(overlay,subtitle,Vector2(315,255),17,C_MUTED)
		detail.size = Vector2(650,70)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func close_overlay() -> void:
	hide_equipment_tooltip()
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	overlay = null
	panel_open = false
	get_tree().paused = false
	if mode=="camp":
		show_camp()
	elif mode=="shop":
		for child in ui.get_children():
			if child.has_method("rebuild"):
				child.rebuild()

func show_pause() -> void:
	open_overlay("旅程暂停","已获得的经验、灵砂、装备和技能会保留。返回营地将结束本次关卡进度。")
	action_button(overlay,"继续旅程",Vector2(315,360),Vector2(270,54),close_overlay,"primary").grab_focus()
	action_button(overlay,"返回营地",Vector2(605,360),Vector2(270,54),show_camp,"secondary")
	action_button(overlay,"镜头震动  ·  "+("关闭" if shake_enabled else "开启"),Vector2(315,430),Vector2(560,48),func():
		shake_enabled = not shake_enabled
		level.shake_enabled = shake_enabled
		show_pause(),"quiet")

func show_death() -> void:
	mode = "dead"
	open_overlay("灯火未熄","成长与收获已记下。重新出发会从山径起点开始。")
	action_button(overlay,"从山径起点重试",Vector2(315,385),Vector2(270,54),retry,"primary").grab_focus()
	action_button(overlay,"返回营地",Vector2(605,385),Vector2(270,54),show_camp,"secondary")

func retry() -> void:
	load_level()

func show_clear() -> void:
	if mode=="clear":
		return
	mode = "clear"
	open_overlay("第一盏灯，亮了","青竹灯已收入三灯图鉴。灯市现已开放，后续旅程正在筹备。")
	action_button(overlay,"查看三灯图鉴",Vector2(315,385),Vector2(270,54),show_codex,"primary").grab_focus()
	action_button(overlay,"返回营地",Vector2(605,385),Vector2(270,54),show_camp,"secondary")
	text(overlay,"集齐三盏灵灯，完成归灯之旅。",Vector2(315,470),15,C_MUTED)

func show_victory_portal() -> void:
	if is_instance_valid(victory_portal) or not is_instance_valid(hud):
		return
	victory_portal = Control.new()
	victory_portal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	victory_portal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(victory_portal)
	var pillar = TextureRect.new()
	pillar.texture = DB.texture("art/ui/codex/exit_pillar.png")
	pillar.position = Vector2(990,145)
	pillar.size = Vector2(240,480)
	pillar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pillar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pillar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	victory_portal.add_child(pillar)
	var title = text(victory_portal,"通 关",Vector2(1020,120),28,Color("f4dfaa"))
	title.size = Vector2(180,34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color",Color("14281f"))
	title.add_theme_constant_override("outline_size",4)
	action_button(victory_portal,"返回主菜单  W",Vector2(970,600),Vector2(270,48),show_menu,"primary").grab_focus()


func show_error(value: String) -> void:
	open_overlay("灯火暂未记下",value)
	action_button(overlay,"返回旅程地图",Vector2(315,410),Vector2(560,52),show_menu,"secondary")

func open_bag() -> void:
	panel_open = true
	open_overlay("","")
	for child in overlay.get_children():
		overlay.remove_child(child)
		child.queue_free()
	var shade = ColorRect.new()
	shade.color = Color(0.025,0.09,0.07,0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(100,38,1080,644),Color("102922"))
	var can_enhance = mode=="camp"
	var p = Session.profile
	var st = Session.stats()
	# 只有“拥有但没穿”的装备才需要换装区；默认两件都已装备时整块不显示。
	var alternates: Array = []
	for id in p.owned_equipment:
		if p.equipped[DB.items[id].slot] != id:
			alternates.append(id)
	var subtitle := "整理装备并查看当前属性" if can_enhance else "当前关卡可更换装备，强化需回到营地。"
	if not can_enhance and alternates.is_empty():
		subtitle = "查看当前装备与属性；强化需回到营地。"
	panel_header(overlay,"装备与行囊" if can_enhance else "行囊装备",subtitle,"灵砂  %d" % p.materials.spirit_sand,Vector2(100,38))
	stat_chip(overlay,"角色等级","Lv.%d" % p.level,Vector2(150,155),140,C_GOLD)
	stat_chip(overlay,"攻击力",str(st.attack),Vector2(304,155),140,C_CORAL)
	stat_chip(overlay,"生命上限",str(st.hp),Vector2(458,155),150,C_MINT)
	var equipped_panel = Panel.new()
	equipped_panel.position = Vector2(140,224)
	equipped_panel.size = Vector2(1000 if alternates.is_empty() else 430,338)
	equipped_panel.add_theme_stylebox_override("panel",style(Color("142f29"),Color("3e6254")))
	overlay.add_child(equipped_panel)
	text(equipped_panel,"已装备",Vector2(20,16),18,C_TEXT)
	text(equipped_panel,"强化等级",Vector2(880 if alternates.is_empty() else 310,18),12,C_MUTED)
	var y = 64
	for slot in ["weapon","charm"]:
		var target_slot: String = slot
		var item = DB.items[p.equipped[target_slot]]
		var row = Panel.new()
		row.position = Vector2(14,y)
		row.size = Vector2(972 if alternates.is_empty() else 402,116)
		row.add_theme_stylebox_override("panel",style(Color("1b3b32"),Color("35574b")))
		equipped_panel.add_child(row)
		equipment_icon(row,p.equipped[target_slot],Vector2(12,24),62)
		attach_equipment_hover(row,p.equipped[target_slot])
		var rank = int(p.enhancement_levels[target_slot])
		text(row,"武器" if target_slot=="weapon" else "护符",Vector2(86,14),12,C_MUTED)
		text(row,item.name,Vector2(86,34),19,preload("res://scripts/equipment_icon.gd").rarity_color(item.get("rarity","")))
		var bonus_text = "攻击 +%d" % (item.attack+rank*DB.growth.enhancement.weapon_attack_per_level) if target_slot=="weapon" else "生命 +%d" % (item.max_hp+rank*DB.growth.enhancement.charm_hp_per_level)
		text(row,bonus_text,Vector2(86,66),14,C_MINT)
		text(row,"+%d" % rank,Vector2(900 if alternates.is_empty() else 330,31),22,C_GOLD)
		if can_enhance:
			var cost = int(DB.growth.enhancement.cost_by_next_level.get(str(rank+1),999))
			action_button(row,"强化  ·  %d 灵砂" % cost if rank<3 else "最高等级",Vector2(700 if alternates.is_empty() else 230,73),Vector2(158,34),func():
				var old_hp = Session.stats().hp
				if Session.enhance(target_slot,true):
					adjust_hp(old_hp)
				open_bag(),"secondary",rank>=3 or p.materials.spirit_sand<cost)
		y += 130
	var owned_panel = Panel.new()
	owned_panel.position = Vector2(590,224)
	owned_panel.size = Vector2(550,338)
	owned_panel.add_theme_stylebox_override("panel",style(Color("142f29"),Color("3e6254")))
	overlay.add_child(owned_panel)
	owned_panel.visible = not alternates.is_empty()
	text(owned_panel,"收藏装备",Vector2(20,16),18,C_TEXT)
	text(owned_panel,"可滚动查看",Vector2(424,20),12,C_MUTED)
	var scroll = ScrollContainer.new()
	scroll.name = "EquipmentScroll"
	scroll.position = Vector2(14,52)
	scroll.size = Vector2(522,272)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	owned_panel.add_child(scroll)
	var collection = Control.new()
	collection.custom_minimum_size = Vector2(500,ceilf(p.owned_equipment.size()/2.0)*124)
	scroll.add_child(collection)
	var index = 0
	for id in p.owned_equipment:
		var target_id: String = id
		var item = DB.items[target_id]
		var item_row = Panel.new()
		item_row.position = Vector2((index%2)*250,floori(index/2.0)*124)
		item_row.size = Vector2(240,116)
		item_row.add_theme_stylebox_override("panel",style(Color("1a3931"),Color("36594d")))
		collection.add_child(item_row)
		equipment_icon(item_row,target_id,Vector2(6,18),56)
		attach_equipment_hover(item_row,target_id)
		var rarity: String = item.get("rarity","")
		var accent = preload("res://scripts/equipment_icon.gd").rarity_color(rarity)
		text(item_row,preload("res://scripts/equipment_icon.gd").rarity_name(rarity)+" · "+("武器" if item.slot=="weapon" else "护符"),Vector2(68,9),11,accent)
		var name_label = text(item_row,item.name,Vector2(68,30),15,accent)
		name_label.size = Vector2(166,24)
		name_label.clip_text = true
		var item_bonus = "攻击 +%d" % item.attack if item.slot=="weapon" else "生命 +%d" % item.max_hp
		text(item_row,item_bonus,Vector2(68,54),12,C_MINT)
		var equipped_now: bool = p.equipped[item.slot]==target_id
		action_button(item_row,"当前装备" if equipped_now else "装备",Vector2(68,78),Vector2(160,28),func():
			var old_hp = Session.stats().hp
			if Session.equip(target_id):
				adjust_hp(old_hp)
			open_bag(),"secondary",equipped_now)
		index+=1

	action_button(overlay,"技能修习  V",Vector2(590,580),Vector2(205,46),open_skills,"secondary")
	action_button(overlay,"关闭  B / Esc",Vector2(935,580),Vector2(205,46),close_overlay,"primary").grab_focus()
	if not Session.save_error.is_empty():
		text(overlay,Session.save_error,Vector2(150,636),14,C_CORAL)

func open_skills() -> void:
	panel_open = true
	open_overlay("","")
	for child in overlay.get_children():
		overlay.remove_child(child)
		child.queue_free()
	var shade = ColorRect.new()
	shade.color = Color(0.012,0.035,0.03,0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(150,38,980,644),Color("102922"))
	var p = Session.profile
	var st = Session.stats()
	panel_header(overlay,"技能修习","查看技能等级、战斗参数与灯印连携","灵砂  %d" % p.materials.spirit_sand,Vector2(150,38))
	stat_chip(overlay,"角色等级","Lv.%d" % p.level,Vector2(205,155),140,C_GOLD)
	stat_chip(overlay,"攻击力",str(st.attack),Vector2(360,155),140,C_CORAL)
	stat_chip(overlay,"生命上限",str(st.hp),Vector2(515,155),150,C_MINT)
	var definitions := [
		["dash","dash","踏灯击","U  ·  向前突进并造成一次伤害。"],
		["lantern_wheel","lantern_wheel","回灯轮","I  ·  灯轮飞出再返回，每程均可命中。"]
	]
	var y = 225
	for i in definitions.size():
		var data: Array = definitions[i]
		var skill: String = data[0]
		var target_skill: String = skill
		var learned = target_skill in p.learned_skills
		var skill_level = Session.skill_level(target_skill)
		var skill_card = Panel.new()
		skill_card.position = Vector2(195,y)
		skill_card.size = Vector2(890,136)
		skill_card.add_theme_stylebox_override("panel",style(Color("142f29"),Color("3e6254")))
		overlay.add_child(skill_card)
		icon(skill_card,data[1],Vector2(20,32),66)
		text(skill_card,data[2],Vector2(104,19),21,C_TEXT)
		text(skill_card,data[3],Vector2(104,51),14,C_MUTED)
		if learned:
			text(skill_card,"Lv.%d / %d" % [skill_level,int(DB.growth.skill_upgrade.max_level)],Vector2(104,79),14,C_GOLD)
			var base = float(DB.combat.skills[target_skill].get("damage_multiplier",DB.combat.skills[target_skill].get("damage_multiplier_per_pass",1.0)))
			text(skill_card,"冷却 %.1fs  ·  伤害倍率 %.2f" % [Session.skill_cooldown(target_skill),base*Session.skill_damage_multiplier(target_skill)],Vector2(104,103),13,C_MUTED)
			var cost = Session.skill_upgrade_cost(target_skill)
			var maxed = cost<0
			text(skill_card,"最高等级" if maxed else "升级需要 %d 灵砂" % cost,Vector2(650,46),13,C_MUTED)
			action_button(skill_card,"已满级" if maxed else "升级技能",Vector2(650,72),Vector2(205,42),func():
				if Session.upgrade_skill(target_skill):
					open_skills(),"primary",maxed or p.materials.spirit_sand<cost)
		else:
			text(skill_card,"尚未习得 · 角色三级时可免费学习",Vector2(650,48),13,C_CORAL)
			action_button(skill_card,"免费学习",Vector2(650,78),Vector2(205,42),func():
				if Session.learn_wheel():
					open_skills(),"primary",p.level<3)
		y += 150
	var passive = Panel.new()
	passive.position = Vector2(195,530)
	passive.size = Vector2(890,74)
	passive.add_theme_stylebox_override("panel",style(Color("142f29"),Color("3e6254")))
	overlay.add_child(passive)
	icon(passive,"lamp_mark",Vector2(16,9),54)
	text(passive,"灯印连携  ·  "+("已习得" if p.level>=2 else "二级自动习得"),Vector2(84,11),17,C_GOLD if p.level>=2 else C_CORAL)
	text(passive,"第三击施印，技能命中带印目标时引爆并造成额外伤害。",Vector2(84,39),13,C_MUTED)
	action_button(overlay,"行囊  B",Vector2(195,610),Vector2(205,44),open_bag,"secondary")
	action_button(overlay,"关闭  V / Esc",Vector2(880,610),Vector2(205,44),close_overlay,"primary").grab_focus()
	if not Session.save_error.is_empty():
		text(overlay,Session.save_error,Vector2(205,662),13,C_CORAL)

func open_character() -> void:
	open_bag()

func adjust_hp(_old_hp: int) -> void:
	if is_instance_valid(level):
		level.player.hp = mini(level.player.hp,Session.stats().hp)

func hide_equipment_tooltip() -> void:
	if is_instance_valid(equipment_tooltip):
		equipment_tooltip.get_parent().remove_child(equipment_tooltip)
		equipment_tooltip.queue_free()
	equipment_tooltip = null

func show_equipment_tooltip(id: String, avoid: Rect2) -> void:
	hide_equipment_tooltip()
	var tip = preload("res://scripts/equipment_tooltip.gd").new()
	tip.game = self
	tip.item_id = id
	tip.avoid_rect = avoid
	equipment_tooltip = tip
	ui.add_child(tip)

func attach_equipment_hover(control: Control, id: String) -> void:
	control.mouse_entered.connect(func(): show_equipment_tooltip(id,control.get_global_rect()))
	control.mouse_exited.connect(hide_equipment_tooltip)
