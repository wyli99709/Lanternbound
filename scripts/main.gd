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
var skills: Label
var wheel_text: Label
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
		map_button.tooltip_text = "点击启程" if enterable else ("已解锁，内容筹备中" if unlocked else "通关上一关后解锁")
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
		var state_text = ("已修复 · 可重游" if entry.id in Session.profile.cleared_levels else "已开放 · 点击启程") if enterable else ("已解锁 · 筹备中" if unlocked else "尚未解锁 · 需通关上一关")
		var caption = text(ui,state_text,pos+Vector2(-155,108),17,Color("f5e9c7"))
		caption.size = Vector2(310,30)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_color_override("font_outline_color",Color("183d36"))
		caption.add_theme_constant_override("outline_size",5)
	box(ui,Rect2(24,610,1232,88),Color(0.045,0.13,0.12,0.96))
	var exists = FileAccess.file_exists(Session.save_path) or FileAccess.file_exists(Session.save_path+".bak")
	button(ui,"继续归途",Vector2(44,631),Vector2(170,45),continue_game,not exists)
	button(ui,"新的旅程",Vector2(231,631),Vector2(170,45),confirm_new)
	button(ui,"营地整备",Vector2(418,631),Vector2(170,45),show_camp)
	button(ui,"离开",Vector2(1080,631),Vector2(150,45),func():get_tree().quit())
	text(ui,"K 二段跳 · J 普攻 · U / I 灵技",Vector2(652,641),18,Color("a9c4ad"))
	map_buttons.level_01.grab_focus()
	if Session.recovered_backup:
		text(ui,"已从上一份有效存档恢复。",Vector2(50,565),18)

func select_map(id: String) -> bool:
	if not DB.level_enterable(id,Session.profile):
		return false
	if id!="level_01":
		return false
	if not Session.checkpoint.is_empty() and not Session.checkpoint.get("boss_defeated",false):
		open_overlay("青竹山径","继续上次保存的归途，或从山径起点重新出发。")
		button(overlay,"继续归途",Vector2(350,390),Vector2(260,55),continue_game)
		button(overlay,"从山径出发",Vector2(650,390),Vector2(260,55),start_run)
		button(overlay,"返回地图",Vector2(350,465),Vector2(560,42),show_menu)
	else:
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

func continue_game() -> void:
	if not Session.load_game():
		show_error("未找到有效存档，请开始新的旅程。")
		return
	if not Session.checkpoint.is_empty() and not Session.checkpoint.get("boss_defeated",false):
		load_level()
	else:
		show_camp()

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
	box(ui,Rect2(65,65,500,590),Color(0.06,0.19,0.16,0.96))
	text(ui,"修灯人的营地",Vector2(102,95),38)
	text(ui,"阿烁 · Lv.%d    灵砂 %d" % [Session.profile.level,Session.profile.materials.spirit_sand],Vector2(106,155),23,Color("f6a04d"))
	text(ui,"师傅说，山路上的灯不只是照路，\n也记得每个人回家的方向。\n\n可今天，青竹山径的灯全都乱了。\n我得去灯台看看。",Vector2(106,210),22)
	button(ui,"出发 · 青竹山径" if not "level_01" in Session.profile.cleared_levels else "重游 · 青竹山径",Vector2(105,407),Vector2(420,52),start_run).grab_focus()
	button(ui,"修习 / 装备 / 强化  [C]",Vector2(105,476),Vector2(420,52),open_character)
	button(ui,"返回主菜单",Vector2(105,545),Vector2(420,52),show_menu)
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
	box(hud,Rect2(22,641,1236,61),Color(0.06,0.18,0.15,0.95))
	icon(hud,"staff",Vector2(33,646),45)
	icon(hud,"dash",Vector2(353,646),45)
	icon(hud,"lantern_wheel",Vector2(650,646),45)
	text(hud,"J 三段普攻",Vector2(88,658),17)
	text(hud,"K 跳跃 / 二段",Vector2(205,658),17)
	skills = text(hud,"",Vector2(405,658),17)
	wheel_text = text(hud,"",Vector2(705,658),17)
	text(hud,"C 角色   Esc 暂停",Vector2(1050,660),17,Color("a9c4ad"))
	hint = text(hud,"",Vector2(180,192),20)
	hint.size = Vector2(920,78)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_outline_color",Color("183d36"))
	hint.add_theme_constant_override("outline_size",7)
	boss_title = text(hud,"竹甲守卫",Vector2(575,111),23)
	boss_bar = progress(hud,Rect2(420,153,440,14),Color("d96a55"))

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
			recovery += 1-clampf(level.player.cooldowns[skill]/DB.combat.skills[skill].cooldown,0,1)
			if level.player.cooldowns[skill]<=0:
				ready+=1
	skill_bar.value = recovery/maxi(1,learned)*100
	readiness_text.text = "灵技   %d / %d 就绪" % [ready,learned]
	skill_bar.tooltip_text = "蓝条表示已习得技能的冷却恢复进度。"
	var room_total = DB.level.encounters.size()
	objective.text = "灵灯已修复 · 前往出口" if level.boss_done else "清理机关  %d / %d" % [mini(level.cleared.size(),room_total),room_total]
	var k = "就绪" if level.player.cooldowns.dash<=0 else "%.1fs" % level.player.cooldowns.dash
	var l = ("就绪" if level.player.cooldowns.lantern_wheel<=0 else "%.1fs" % level.player.cooldowns.lantern_wheel) if "lantern_wheel" in p.learned_skills else "三级修习"
	skills.text = "U 踏灯击  "+k
	wheel_text.text = "I 回灯轮  "+l
	boss_title.visible = is_instance_valid(level.boss) and not level.boss.dead
	boss_bar.visible = boss_title.visible
	if boss_bar.visible:
		boss_bar.max_value = level.boss.max_hp
		boss_bar.value = level.boss.hp
	if not get_tree().paused:
		toast_time = maxf(0,toast_time-delta)
	if level.pending_victory:
		hint.text = "保存遇到问题，请按 E 重试。"
		if Input.is_action_just_pressed("interact"):
			level.commit_victory()
	elif level.can_rest():
		hint.text = "E 休整并保存 · C 修习与装备" if not level.checkpoint_active else "归途已保存 · C 修习、换装与强化"
	elif toast_time>0:
		hint.text = toast_text
	else:
		hint.text = "第三击施加灯印 · U / I 技能引爆" if p.level>=2 else "A/D 移动 · K 二段跳 · 逐次按 J 衔接三段"

func show_notice(value: String) -> void:
	toast_text = value
	toast_time = 6

func _input(event: InputEvent) -> void:
	if "--ui-smoke" in OS.get_cmdline_user_args() and event is InputEventKey and event.pressed:
		print("DESKTOP_KEY ",event.as_text()," physical=",event.physical_keycode," logical=",event.keycode," C=",event.is_action_pressed("character_panel")," Esc=",event.is_action_pressed("pause"))
	if event.is_action_pressed("character_panel") and not event.is_echo():
		if panel_open:
			close_overlay()
		elif mode in ["play","camp"]:
			open_character()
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
	open_overlay("歇一会儿","灯火会等你。返回营地将回到上次保存的进度。")
	button(overlay,"继续归途",Vector2(350,360),Vector2(260,55),close_overlay).grab_focus()
	button(overlay,"返回营地",Vector2(650,360),Vector2(260,55),show_camp)
	button(overlay,"镜头震动："+("开" if shake_enabled else "关"),Vector2(350,440),Vector2(560,45),func():
		shake_enabled = not shake_enabled
		level.shake_enabled = shake_enabled
		show_pause())

func show_death() -> void:
	mode = "dead"
	open_overlay("灯火未熄，再试一次","未保存的收获已回退。归途从最近的灯火重新开始。")
	button(overlay,"重试 Boss" if level.checkpoint_active else "重试青竹山径",Vector2(350,390),Vector2(260,58),retry).grab_focus()
	button(overlay,"返回营地",Vector2(650,390),Vector2(260,58),show_camp)

func retry() -> void:
	Session.rollback()
	load_level()

func show_clear() -> void:
	if mode=="clear":
		return
	mode = "clear"
	open_overlay("第一盏灯，亮了","第一关完成 · 后续旅程尚未开放\n竹心短棍已收入装备，成长与收获已保存。")
	button(overlay,"返回营地",Vector2(350,410),Vector2(260,56),show_camp).grab_focus()
	button(overlay,"后续旅程",Vector2(650,410),Vector2(260,56),func():
		if not DB.level_entry(DB.level.exit.next_level_id).get("enabled",false):
			show_notice("山路尚待修整，后续旅程尚未开放。")
			text(overlay,"山路尚待修整，后续旅程尚未开放。",Vector2(350,480),19,Color("f6a04d")))

func show_error(value: String) -> void:
	open_overlay("灯火暂未记下归途",value)
	button(overlay,"返回",Vector2(350,410),Vector2(560,55),show_menu)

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
	var safe = mode=="camp" or (is_instance_valid(level) and level.safe_menu())
	var p = Session.profile
	var st = Session.stats()
	text(overlay,"阿烁 · 修灯手记",Vector2(135,70),33)
	text(overlay,"Lv.%d    攻击 %d    生命 %d    灵砂 %d" % [p.level,st.attack,st.hp,p.materials.spirit_sand],Vector2(137,124),22,Color("f6a04d"))
	text(overlay,"灯火安稳，可修习与整备。" if safe else "战斗中仅可查看。请到已保存的灯台整备。",Vector2(137,169),19,Color("a9c4ad"))
	text(overlay,"当前装备",Vector2(137,222),23)
	text(overlay,"修习",Vector2(725,222),23)
	var y = 267
	for slot in ["weapon","charm"]:
		var item = DB.items[p.equipped[slot]]
		icon(overlay,"staff" if slot=="weapon" else "charm",Vector2(135,y),52)
		var rank = int(p.enhancement_levels[slot])
		text(overlay,item.name+"  +"+str(rank),Vector2(202,y),21)
		var cost = int(DB.growth.enhancement.cost_by_next_level.get(str(rank+1),999))
		text(overlay,("攻击 +2" if slot=="weapon" else "生命 +5")+" / 下次 "+(str(cost) if rank<3 else "—")+" 灵砂",Vector2(202,y+31),17,Color("a9c4ad"))
		button(overlay,"强化" if rank<3 else "已满级",Vector2(505,y+3),Vector2(150,49),func():
			var old_hp = Session.stats().hp
			if Session.enhance(slot,safe):
				adjust_hp(old_hp)
			open_character(),not safe or rank>=3 or p.materials.spirit_sand<cost)
		y += 86
	var learned = "lantern_wheel" in p.learned_skills
	icon(overlay,"lantern_wheel",Vector2(720,265),66)
	text(overlay,"回灯轮  [I]",Vector2(802,269),23)
	text(overlay,"飞出再回转，每程命中一次。",Vector2(728,345),18,Color("a9c4ad"))
	button(overlay,"已习得" if learned else "免费学习 · 需三级",Vector2(728,389),Vector2(310,52),func():
		Session.learn_wheel(safe)
		open_character(),not safe or learned or p.level<3)
	text(overlay,"灯印连携："+("已自动习得" if p.level>=2 else "二级自动习得"),Vector2(728,465),21)
	text(overlay,"第三击施印，技能命中引爆。",Vector2(728,504),18,Color("a9c4ad"))
	text(overlay,"行囊 · 点击切换装备",Vector2(137,455),19,Color("a9c4ad"))
	var index = 0
	for id in p.owned_equipment:
		var item = DB.items[id]
		button(overlay,item.name+(" ✓" if p.equipped[item.slot]==id else ""),Vector2(137+(index%2)*265,495+floori(index/2.0)*52),Vector2(250,43),func():
			var old_hp = Session.stats().hp
			if Session.equip(id,safe):
				adjust_hp(old_hp)
			open_character(),not safe)
		index+=1
	button(overlay,"合上手记  [C / Esc]",Vector2(728,585),Vector2(310,50),close_overlay).grab_focus()
	if not Session.save_error.is_empty():
		text(overlay,Session.save_error,Vector2(135,632),16,Color("d96a55"))

func adjust_hp(_old_hp: int) -> void:
	if is_instance_valid(level):
		level.player.hp = mini(level.player.hp,Session.stats().hp)
