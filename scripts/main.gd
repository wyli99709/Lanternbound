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
	theme.default_font_size = 20
	theme.set_color("font_color","Label",Color("f5e9c7"))
	theme.set_color("font_color","Button",Color("f5e9c7"))
	theme.set_color("font_disabled_color","Button",Color("81968a"))
	for state in ["normal","hover","pressed","disabled","focus"]:
		theme.set_stylebox(state,"Button",style(Color("386852") if state=="hover" else Color("244c41"),Color("f6a04d") if state in ["hover","focus"] else Color("668d72")))
	theme.set_stylebox("background","ProgressBar",style(Color("102c27"),Color("456653")))
	theme.set_stylebox("fill","ProgressBar",style(Color("72bca3"),Color("72bca3")))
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

func style(fill: Color, border: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	return s

func box(parent: Node, rect: Rect2, fill: Color=Color("183d36")) -> Panel:
	var panel = Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel",style(fill,Color("668d72")))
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

func icon(parent: Node, id: String, pos: Vector2, side: float=52) -> void:
	var image = TextureRect.new()
	image.texture = DB.texture("assets/ui/"+id+".png")
	image.position = pos
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = Vector2.ONE*side
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.set_deferred("size",Vector2.ONE*side)

func clear_ui() -> void:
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
	shade.color = Color(0.035,0.12,0.10,0.38)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var shrine = TextureRect.new()
	shrine.texture = DB.texture("assets/environment/lantern_shrine.png")
	shrine.position = Vector2(895,300)
	shrine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shrine.size = Vector2(220,294)
	ui.add_child(shrine)
	shrine.set_deferred("size",Vector2(220,294))
	var hero = TextureRect.new()
	hero.texture = DB.pose("hero","idle")
	hero.position = Vector2(590,208)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.size = Vector2(440,440)
	ui.add_child(hero)
	hero.set_deferred("size",Vector2(440,440))
	text(ui,"山间的灯，记得每个人回家的方向。",Vector2(695,635),20)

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
	box(ui,Rect2(24,20,1232,94),Color(0.045,0.13,0.12,0.94))
	text(ui,"归灯记",Vector2(49,31),38)
	text(ui,"山 海 归 途",Vector2(225,46),24,Color("dfc78c"))
	text(ui,"三盏灯，一条归乡路",Vector2(50,124),20,Color("163c36"))
	text(ui,"阿烁  Lv.%d     灵砂 %d" % [Session.profile.level,Session.profile.materials.spirit_sand],Vector2(905,52),20)
	map_buttons.clear()
	for entry in DB.registry.levels:
		var pos = Vector2(entry.map_position[0],entry.map_position[1])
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
		var title = text(ui,"%02d  %s" % [entry.chapter_number,entry.title],pos+Vector2(-130,68),25,Color("f5e9c7"))
		title.size = Vector2(260,38)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_outline_color",Color("183d36"))
		title.add_theme_constant_override("outline_size",6)
		var state_text = ("已修复 · 可重游" if entry.id in Session.profile.cleared_levels else "从山径出发") if enterable else ("已解锁 · 筹备中" if unlocked else "尚未解锁 · 需通关上一关")
		var caption = text(ui,state_text,pos+Vector2(-155,108),17,Color("f5e9c7"))
		caption.size = Vector2(310,30)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_color_override("font_outline_color",Color("183d36"))
		caption.add_theme_constant_override("outline_size",5)
	box(ui,Rect2(24,610,1232,88),Color(0.045,0.13,0.12,0.96))
	button(ui,"新的旅程",Vector2(44,631),Vector2(170,45),confirm_new)
	button(ui,"营地整备",Vector2(231,631),Vector2(170,45),show_camp)
	button(ui,"灯市" if Session.shop_unlocked() else "灯市 · 未开启",Vector2(418,631),Vector2(170,45),show_shop)
	button(ui,"三灯图鉴 %d/3" % Session.lamp_count(),Vector2(605,631),Vector2(170,45),show_codex)
	button(ui,"离开",Vector2(1080,631),Vector2(150,45),func():get_tree().quit())
	text(ui,"B 背包 · V 技能 · Esc 暂停",Vector2(800,641),15,Color("a9c4ad"))
	map_buttons.level_01.grab_focus()
	if Session.recovered_backup:
		text(ui,"已从上一份有效存档恢复。",Vector2(50,565),18)

func show_shop() -> void:
	if not Session.shop_unlocked():
		open_overlay("灯市","击败青竹山径的竹甲守卫，点亮第一盏灯后，灯市才会开门。")
		button(overlay,"返回地图",Vector2(350,410),Vector2(560,52),show_menu)
		return
	open_overlay("灯市","灵砂 %d    第一档货架筹备中" % Session.profile.materials.spirit_sand)
	box(overlay,Rect2(350,330,580,130),Color(0.04,0.12,0.10,0.9))
	text(overlay,"武器 · 护符 · 消耗品",Vector2(385,350),20,Color("dfc78c"))
	text(overlay,"后续装备上架后，这里会显示价格和购买按钮。",Vector2(385,390),17,Color("a9c4ad"))
	button(overlay,"返回地图",Vector2(350,500),Vector2(560,52),show_menu)

func show_codex() -> void:
	open_overlay("","")
	for child in overlay.get_children():
		child.queue_free()
	var shade = ColorRect.new()
	shade.color = Color(0.02,0.08,0.065,0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(70,50,1140,620),Color(0.035,0.11,0.09,0.97))
	text(overlay,"三灯图鉴",Vector2(110,78),34)
	text(overlay,"%d / 3    集齐三盏灯，山海归途" % Session.lamp_count(),Vector2(850,88),18,Color("dfc78c"))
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
		var card_style = style(Color(0.055,0.16,0.13,0.95),lamp[5].darkened(0.25))
		card_style.set_corner_radius_all(10)
		card.add_theme_stylebox_override("panel",card_style)
		overlay.add_child(card)
		var image = TextureRect.new()
		image.texture = DB.texture(lamp[4])
		image.position = Vector2(35,18)
		image.size = Vector2(250,250)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.modulate = Color.WHITE if lit else Color(0.25,0.32,0.28,0.9)
		card.add_child(image)
		var title = text(card,lamp[1],Vector2(0,278),27,Color("f4e6c8"))
		title.size = Vector2(320,34)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var place = text(card,lamp[2],Vector2(0,312),15,lamp[5] if lit else Color("7d9582"))
		place.size = Vector2(320,22)
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var status = text(card,"已点亮" if lit else "未点亮",Vector2(0,342),14,lamp[5] if lit else Color("6f8372"))
		status.size = Vector2(320,20)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var desc = text(card,lamp[3],Vector2(18,370),13,Color("9bb19d"))
		desc.size = Vector2(284,20)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		index += 1
	var footer = "三灯归位 · 归灯之旅完成" if Session.all_lamps_lit() else "第一关的灯已亮，后续两盏灯等待点亮"
	text(overlay,footer,Vector2(110,575),20,Color("dfc78c"))
	button(overlay,"合上图鉴  [Esc]",Vector2(470,600),Vector2(340,48),close_overlay).grab_focus()

func select_map(id: String) -> bool:
	if not DB.level_enterable(id,Session.profile):
		return false
	if id!="level_01":
		return false
	start_run()
	return true

func confirm_new() -> void:
	open_overlay("开启新的旅程","这将覆盖本机的旅程存档。")
	button(overlay,"确认新游戏",Vector2(350,410),Vector2(260,55),new_game)
	button(overlay,"保留现有旅程",Vector2(650,410),Vector2(260,55),show_menu)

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
	box(ui,Rect2(65,65,500,620),Color(0.06,0.19,0.16,0.96))
	text(ui,"修灯人的营地",Vector2(102,95),38)
	text(ui,"阿烁 · Lv.%d    灵砂 %d" % [Session.profile.level,Session.profile.materials.spirit_sand],Vector2(106,155),23,Color("f6a04d"))
	text(ui,"师傅说，山路上的灯不只是照路，\n也记得每个人回家的方向。\n\n可今天，青竹山径的灯全都乱了。\n我得去灯台看看。",Vector2(106,210),22)
	button(ui,"出发 · 青竹山径" if not "level_01" in Session.profile.cleared_levels else "重游 · 青竹山径",Vector2(105,407),Vector2(420,52),start_run).grab_focus()
	button(ui,"装备 / 强化  [C]",Vector2(105,476),Vector2(420,52),open_character)
	button(ui,"技能学习 / 升级  [V]",Vector2(105,545),Vector2(420,52),open_skills)
	button(ui,"返回主菜单",Vector2(105,614),Vector2(420,52),show_menu)
	text(ui,"第二章 · 后续旅程尚未开放",Vector2(650,110),24)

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
	box(hud,Rect2(22,19,405,125),Color(0.035,0.07,0.065,0.95))
	var portrait = preload("res://scripts/portrait.gd").new()
	portrait.position = Vector2(23,21)
	hud.add_child(portrait)
	portrait_level = text(hud,"",Vector2(27,101),20)
	portrait_level.size = Vector2(36,28)
	portrait_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_text = text(hud,"阿烁",Vector2(139,25),19,Color("e6bd6d"))
	hp_bar = progress(hud,Rect2(135,57,270,21),Color("dc4047"))
	skill_bar = progress(hud,Rect2(135,85,270,18),Color("39a9da"))
	xp_bar = progress(hud,Rect2(135,111,270,15),Color("e2c445"))
	hp_text = text(hud,"",Vector2(143,57),14)
	readiness_text = text(hud,"",Vector2(143,84),13)
	xp_text = text(hud,"",Vector2(143,108),12)
	objective = text(hud,"",Vector2(900,27),20,Color("183d36"))
	text(hud,"青竹山径  /  第一章",Vector2(930,60),19,Color("183d36"))
	build_bottom_bar(hud)
	hint = text(hud,"",Vector2(180,192),20)
	hint.size = Vector2(920,78)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_outline_color",Color("183d36"))
	hint.add_theme_constant_override("outline_size",7)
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
		card.position = Vector2(definition[4],652)
		card.size = Vector2(98,58)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card_style = style(Color(0.03,0.105,0.085,0.55),Color(0.62,0.78,0.62,0.72))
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
		var text_back_style = style(Color(0.015,0.055,0.045,0.80),Color(0,0,0,0))
		text_back_style.set_corner_radius_all(0)
		text_back.add_theme_stylebox_override("panel",text_back_style)
		card.add_child(text_back)
		var key_label = text(card,definition[2],Vector2(42,0),18,Color("fff6da"))
		key_label.add_theme_color_override("font_outline_color",Color("050c0a"))
		key_label.add_theme_constant_override("outline_size",2)
		var name_label = text(card,definition[3],Vector2(42,21),11,Color("e4eedb"))
		name_label.add_theme_color_override("font_outline_color",Color("050c0a"))
		name_label.add_theme_constant_override("outline_size",2)
		var status = text(card,"",Vector2(42,37),10,Color("ffc05a"))
		status.size = Vector2(50,16)
		status.add_theme_color_override("font_outline_color",Color("050c0a"))
		status.add_theme_constant_override("outline_size",2)
		skill_status[definition[0]] = status
	var bag_button = button(parent,"背包  B",Vector2(916,657),Vector2(122,46),open_bag)
	var skills_button = button(parent,"技能  V",Vector2(1048,657),Vector2(122,46),open_skills)
	for target in [bag_button,skills_button]:
		for state in ["normal","hover","pressed","disabled","focus"]:
			var button_style = style(Color(0.03,0.105,0.085,0.78),Color(0.62,0.78,0.62,0.72))
			button_style.set_corner_radius_all(6)
			target.add_theme_stylebox_override(state,button_style)
	var esc = text(parent,"Esc 暂停",Vector2(1180,672),14,Color("d9e4d5"))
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
	elif toast_time>0:
		hint.text = toast_text
	else:
		hint.text = "第三击施加灯印 · U / I 技能引爆 · B 背包 · V 技能" if p.level>=2 else "A/D 移动 · K 二段跳 · 逐次按 J 衔接三段 · B 背包 · V 技能"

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
		elif mode in ["play","camp"]:
			open_bag()
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("skills") and not event.is_echo():
		if panel_open:
			close_overlay()
		elif mode in ["play","camp"]:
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
		if is_instance_valid(overlay) and mode in ["play","camp"]:
			close_overlay()
		elif mode=="play":
			show_pause()
		get_viewport().set_input_as_handled()

func open_overlay(title: String, subtitle: String="") -> void:
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	get_tree().paused = is_instance_valid(level)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(overlay)
	var shade = ColorRect.new()
	shade.color = Color(0.025,0.09,0.07,0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(300,170,680,360))
	text(overlay,title,Vector2(350,205),35)
	text(overlay,subtitle,Vector2(350,282),21)

func close_overlay() -> void:
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	overlay = null
	panel_open = false
	get_tree().paused = false
	if mode=="camp":
		show_camp()

func show_pause() -> void:
	open_overlay("歇一会儿","经验、灵砂、装备和技能都会保留；返回营地将放弃本关进度。")
	button(overlay,"继续战斗",Vector2(350,360),Vector2(260,55),close_overlay).grab_focus()
	button(overlay,"返回营地",Vector2(650,360),Vector2(260,55),show_camp)
	button(overlay,"镜头震动："+("开" if shake_enabled else "关"),Vector2(350,440),Vector2(560,45),func():
		shake_enabled = not shake_enabled
		level.shake_enabled = shake_enabled
		show_pause())

func show_death() -> void:
	mode = "dead"
	open_overlay("灯火未熄，再试一次","本局获得的经验、灵砂、装备和技能都已保留。\n这一关从山径起点重新开始。")
	button(overlay,"从山径起点重试",Vector2(350,390),Vector2(260,58),retry).grab_focus()
	button(overlay,"返回营地",Vector2(650,390),Vector2(260,58),show_camp)

func retry() -> void:
	load_level()

func show_clear() -> void:
	if mode=="clear":
		return
	mode = "clear"
	open_overlay("第一盏灯，亮了","第一关完成 · 第一盏灯已收入三灯图鉴\n灯市已开启，后续旅程尚未开放。")
	button(overlay,"三灯图鉴",Vector2(350,410),Vector2(260,56),show_codex).grab_focus()
	button(overlay,"返回营地",Vector2(650,410),Vector2(260,56),show_camp)
	text(overlay,"集齐三盏灯，即可完成归灯之旅。",Vector2(350,480),18,Color("a9c4ad"))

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
	button(victory_portal,"W 返回主菜单",Vector2(970,600),Vector2(270,48),show_menu).grab_focus()


func show_error(value: String) -> void:
	open_overlay("灯火暂未记下",value)
	button(overlay,"返回",Vector2(350,410),Vector2(560,55),show_menu)

func open_bag() -> void:
	panel_open = true
	open_overlay("","")
	for child in overlay.get_children():
		child.queue_free()
	var shade = ColorRect.new()
	shade.color = Color(0.025,0.09,0.07,0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(120,45,1040,630))
	var can_enhance = mode=="camp"
	var p = Session.profile
	var st = Session.stats()
	text(overlay,"行囊 · 装备",Vector2(155,70),33)
	text(overlay,"Lv.%d    攻击 %d    生命 %d    灵砂 %d" % [p.level,st.attack,st.hp,p.materials.spirit_sand],Vector2(157,124),22,Color("f6a04d"))
	text(overlay,"营地内可强化；战斗中可换装，但不能强化。" if can_enhance else "战斗中可换装；强化只能在营地。",Vector2(157,169),19,Color("a9c4ad"))
	text(overlay,"当前装备",Vector2(157,215),23)
	var y = 260
	for slot in ["weapon","charm"]:
		var target_slot: String = slot
		var item = DB.items[p.equipped[target_slot]]
		icon(overlay,"staff" if target_slot=="weapon" else "charm",Vector2(155,y),52)
		var rank = int(p.enhancement_levels[target_slot])
		text(overlay,item.name+"  +"+str(rank),Vector2(222,y),21)
		if can_enhance:
			var cost = int(DB.growth.enhancement.cost_by_next_level.get(str(rank+1),999))
			text(overlay,("攻击 +2" if target_slot=="weapon" else "生命 +5")+" / 下次 "+(str(cost) if rank<3 else "—")+" 灵砂",Vector2(222,y+31),17,Color("a9c4ad"))
			button(overlay,"强化" if rank<3 else "已满级",Vector2(525,y+3),Vector2(150,49),func():
				var old_hp = Session.stats().hp
				if Session.enhance(target_slot,true):
					adjust_hp(old_hp)
				open_bag(),rank>=3 or p.materials.spirit_sand<cost)
		else:
			text(overlay,"强化请在营地",Vector2(222,y+31),17,Color("a9c4ad"))
		y += 92
	text(overlay,"行囊 · 点击换装",Vector2(157,455),19,Color("a9c4ad"))
	var index = 0
	for id in p.owned_equipment:
		var target_id: String = id
		var item = DB.items[target_id]
		button(overlay,item.name+(" ✓" if p.equipped[item.slot]==target_id else ""),Vector2(157+(index%2)*265,495+floori(index/2.0)*52),Vector2(250,43),func():
			var old_hp = Session.stats().hp
			if Session.equip(target_id):
				adjust_hp(old_hp)
			open_bag())
		index+=1
	button(overlay,"技能  [V]",Vector2(600,390),Vector2(240,52),open_skills)
	button(overlay,"合上行囊  [B / Esc]",Vector2(600,455),Vector2(240,52),close_overlay).grab_focus()
	if not Session.save_error.is_empty():
		text(overlay,Session.save_error,Vector2(157,632),16,Color("d96a55"))

func open_skills() -> void:
	panel_open = true
	open_overlay("","")
	for child in overlay.get_children():
		child.queue_free()
	var shade = ColorRect.new()
	shade.color = Color(0.025,0.09,0.07,0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(170,45,940,630))
	var p = Session.profile
	var st = Session.stats()
	text(overlay,"技能学习 / 升级",Vector2(205,70),33)
	text(overlay,"Lv.%d    灵砂 %d    攻击 %d    生命 %d" % [p.level,p.materials.spirit_sand,st.attack,st.hp],Vector2(207,124),22,Color("f6a04d"))
	text(overlay,"学习回灯轮免费；技能升级消耗灵砂。装备强化只能在营地。",Vector2(207,169),19,Color("a9c4ad"))
	var definitions := [
		["dash","dash","踏灯击  [U]","向前短距离突进，对沿途敌人造成一次伤害。"],
		["lantern_wheel","lantern_wheel","回灯轮  [I]","灯轮飞出再返回，对每个敌人去程/回程各命中一次。"]
	]
	var y = 215
	for data in definitions:
		var skill: String = data[0]
		var target_skill: String = skill
		var learned = target_skill in p.learned_skills
		var level = Session.skill_level(target_skill)
		icon(overlay,data[1],Vector2(205,y),64)
		text(overlay,data[2],Vector2(285,y+4),24)
		if learned:
			text(overlay,"Lv.%d / %d" % [level,int(DB.growth.skill_upgrade.max_level)],Vector2(520,y+7),19,Color("f6a04d"))
			var base = float(DB.combat.skills[target_skill].get("damage_multiplier",DB.combat.skills[target_skill].get("damage_multiplier_per_pass",1.0)))
			text(overlay,data[3],Vector2(285,y+42),17,Color("a9c4ad"))
			text(overlay,"冷却 %.1fs · 伤害倍率 %.2f" % [Session.skill_cooldown(target_skill),base*Session.skill_damage_multiplier(target_skill)],Vector2(285,y+74),16,Color("dfc78c"))
			var cost = Session.skill_upgrade_cost(target_skill)
			var maxed = cost<0
			text(overlay,"已满级" if maxed else "升级需要 %d 灵砂" % cost,Vector2(720,y+42),16,Color("a9c4ad"))
			button(overlay,"已满级" if maxed else "升级",Vector2(850,y+30),Vector2(180,48),func():
				if Session.upgrade_skill(target_skill):
					open_skills(),maxed or p.materials.spirit_sand<cost)
		else:
			text(overlay,"未习得 · 三级免费学习",Vector2(285,y+42),18,Color("d96a55"))
			text(overlay,data[3],Vector2(285,y+74),16,Color("a9c4ad"))
			button(overlay,"学习",Vector2(850,y+42),Vector2(180,48),func():
				if Session.learn_wheel():
					open_skills(),p.level<3)
		y += 155
	icon(overlay,"lamp_mark",Vector2(205,y),58)
	text(overlay,"灯印连携"+("  已习得" if p.level>=2 else "  二级自动习得"),Vector2(285,y+4),22)
	text(overlay,"第三击对存活敌人施印；技能命中带印目标时引爆，额外造成伤害。",Vector2(285,y+42),17,Color("a9c4ad"))
	button(overlay,"合上技能  [V / Esc]",Vector2(600,600),Vector2(260,50),close_overlay).grab_focus()
	button(overlay,"行囊  [B]",Vector2(880,600),Vector2(180,50),open_bag)
	if not Session.save_error.is_empty():
		text(overlay,Session.save_error,Vector2(207,632),16,Color("d96a55"))

func open_character() -> void:
	panel_open = true
	open_overlay("","")
	for child in overlay.get_children():
		child.queue_free()
	var shade = ColorRect.new()
	shade.color = Color(0.025,0.09,0.07,0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	box(overlay,Rect2(100,45,1080,630))
	var safe = mode=="camp"
	var p = Session.profile
	var st = Session.stats()
	text(overlay,"阿烁 · 修灯手记",Vector2(135,70),33)
	text(overlay,"Lv.%d    攻击 %d    生命 %d    灵砂 %d" % [p.level,st.attack,st.hp,p.materials.spirit_sand],Vector2(137,124),22,Color("f6a04d"))
	text(overlay,"营地内可强化与换装；战斗中请用底部背包换装。" if safe else "战斗中仅可查看，请用底部背包换装。",Vector2(137,169),19,Color("a9c4ad"))
	text(overlay,"当前装备",Vector2(137,222),23)
	text(overlay,"修习",Vector2(725,222),23)
	var y = 267
	for slot in ["weapon","charm"]:
		var target_slot: String = slot
		var item = DB.items[p.equipped[target_slot]]
		icon(overlay,"staff" if target_slot=="weapon" else "charm",Vector2(135,y),52)
		var rank = int(p.enhancement_levels[target_slot])
		text(overlay,item.name+"  +"+str(rank),Vector2(202,y),21)
		var cost = int(DB.growth.enhancement.cost_by_next_level.get(str(rank+1),999))
		text(overlay,("攻击 +2" if target_slot=="weapon" else "生命 +5")+" / 下次 "+(str(cost) if rank<3 else "—")+" 灵砂",Vector2(202,y+31),17,Color("a9c4ad"))
		button(overlay,"强化" if rank<3 else "已满级",Vector2(505,y+3),Vector2(150,49),func():
			var old_hp = Session.stats().hp
			if Session.enhance(target_slot,safe):
				adjust_hp(old_hp)
			open_character(),not safe or rank>=3 or p.materials.spirit_sand<cost)
		y += 86
	var learned = "lantern_wheel" in p.learned_skills
	icon(overlay,"lantern_wheel",Vector2(720,265),66)
	text(overlay,"回灯轮  [I]",Vector2(802,269),23)
	text(overlay,"飞出再回转，每程命中一次。",Vector2(728,345),18,Color("a9c4ad"))
	button(overlay,"已习得" if learned else "免费学习 · 需三级",Vector2(728,389),Vector2(310,52),func():
		Session.learn_wheel()
		open_character(),not safe or learned or p.level<3)
	text(overlay,"灯印连携："+("已自动习得" if p.level>=2 else "二级自动习得"),Vector2(728,465),21)
	text(overlay,"第三击施印，技能命中引爆。",Vector2(728,504),18,Color("a9c4ad"))
	text(overlay,"行囊 · 点击切换装备",Vector2(137,455),19,Color("a9c4ad"))
	var index = 0
	for id in p.owned_equipment:
		var target_id: String = id
		var item = DB.items[target_id]
		button(overlay,item.name+(" ✓" if p.equipped[item.slot]==target_id else ""),Vector2(137+(index%2)*265,495+floori(index/2.0)*52),Vector2(250,43),func():
			var old_hp = Session.stats().hp
			if Session.equip(target_id):
				adjust_hp(old_hp)
			open_character(),not safe)
		index+=1
	button(overlay,"技能升级  [V]",Vector2(350,585),Vector2(300,50),open_skills)
	button(overlay,"合上手记  [C / Esc]",Vector2(728,585),Vector2(310,50),close_overlay).grab_focus()
	if not Session.save_error.is_empty():
		text(overlay,Session.save_error,Vector2(135,632),16,Color("d96a55"))

func adjust_hp(_old_hp: int) -> void:
	if is_instance_valid(level):
		level.player.hp = mini(level.player.hp,Session.stats().hp)
