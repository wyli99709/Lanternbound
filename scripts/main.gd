extends Node

var level
var current_level_id = "level_01"
var ui: Control
var hud: Control
var overlay: Control
var mode = "menu"
var panel_open = false
var hud_text: Label
var objective: Label
var hint: Label
var field_hud: Control
var hp_bar: ProgressBar
var xp_bar: ProgressBar
var boss_bar: ProgressBar
var boss_title: Label
var status_frame: Control
var hp_text: Label
var xp_text: Label
var readiness_text: Label
var portrait_level: Label
var hint_panel: Panel
var map_buttons: Dictionary = {}
var menu_buttons: Dictionary = {}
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
var victory_portal: Node2D
var equipment_tooltip: Control
var ending_view
var world_ceremony
var opening_view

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
const SunfallArt = preload("res://scripts/sunfall_art.gd")
const GoldenArt = preload("res://scripts/golden_art.gd")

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
	var args := OS.get_cmdline_user_args()
	if Session.uses_slots(): show_save_slots()
	elif not is_validation_launch() and not Session.opening_seen(): show_opening(false)
	else: show_menu()
	if "--save-slots-test" in args or "--save-slots-restart" in args:
		add_child(load("res://tests/save_slots.gd").new())
	if "--ranged-test" in args or "--ranged-visible" in args:
		var test = load("res://tests/ranged_hero.gd").new()
		test.game = self
		add_child(test)
	if "--vfx-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/vfx.gd").new()
		test.game = self
		add_child(test)
	if "--armor-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/armor.gd").new()
		test.game = self
		add_child(test)
	if "--sunfall-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/sunfall.gd").new()
		test.game = self
		add_child(test)
	if "--awakening-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/awakening.gd").new()
		test.game = self
		add_child(test)
	if "--sea-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/sea.gd").new()
		test.game = self
		add_child(test)
	if "--sea-preview" in OS.get_cmdline_user_args():
		Session.new_game()
		Session.profile.level = 4
		Session.profile.cleared_levels = ["level_01"]
		Session.profile.materials.spirit_sand = 50
		Session.learn_skill("lantern_wheel")
		Session.learn_skill("tidal_spin")
		start_run("level_02")
		for flag in ["--sea-capture","--sea-route","--sea-boss","--sea-theme","--sea-layout"]:
			if flag in OS.get_cmdline_user_args():
				var test = load("res://tests/"+flag.trim_prefix("--").replace("-","_")+".gd").new()
				test.game = self
				add_child(test)
	if "--journal-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/journal.gd").new()
		test.game = self
		add_child(test)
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

	if "--ending-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/ending.gd").new()
		test.game = self
		add_child(test)
	if "--progress-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/journey_progress.gd").new()
		test.game = self
		add_child(test)
	if "--weapon-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/weapons.gd").new()
		test.game = self
		add_child(test)

	if "--audio-test" in OS.get_cmdline_user_args():
		var test = load("res://tests/audio.gd").new()
		test.game = self
		add_child(test)

func equipment_icon(parent: Node, id: String, pos: Vector2, side: float) -> void:
	var image = preload("res://scripts/equipment_icon.gd").new()
	image.item_id = id
	image.display_side = side
	image.position = pos
	parent.add_child(image)

func hero_portrait(parent: Node, pos: Vector2, side: float) -> Sprite2D:
	var portrait = preload("res://scripts/equipped_hero_portrait.gd").new()
	portrait.position = pos
	portrait.scale = Vector2.ONE * side / 512.0
	parent.add_child(portrait)
	return portrait

func is_validation_launch() -> bool:
	if "--armor-test" in OS.get_cmdline_user_args(): return true
	if "--audio-test" in OS.get_cmdline_user_args(): return true
	if "--opening-boot-test" in OS.get_cmdline_user_args(): return false
	for arg in OS.get_cmdline_user_args():
		if arg in ["--performance-probe","--vfx-test","--sunfall-test","--awakening-test","--armor-test","--progress-test","--sea-test","--sea-preview","--journal-test","--test-drive","--rules","--feedback-test","--anim-preview","--shop-test","--ending-test","--weapon-test","--ui-smoke"]: return true
	return false

func show_opening(allow_skip: bool) -> void:
	discard_level()
	GameAudio.play_music(&"menu")
	clear_ui()
	mode = "opening"
	opening_view = preload("res://scripts/opening_view.gd").new()
	opening_view.game = self
	opening_view.can_skip = allow_skip
	opening_view.watched.connect(func():
		if Session.mark_opening_seen(): opening_view.authorize_departure()
		else: opening_view.save_failed(Session.save_error))
	opening_view.departed.connect(show_menu)
	ui.add_child(opening_view)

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

func icon(parent: Node, id: String, pos: Vector2, side: float=52) -> TextureRect:
	if id == "sunfall":
		return texture_icon(parent, SunfallArt.detail(SunfallArt.Detail.ICON), pos, side)
	if id == "golden_avatar":
		return texture_icon(parent, GoldenArt.detail(GoldenArt.Detail.ICON), pos, side)
	return icon_path(parent,"assets/sea/tidal_spin.png" if id=="tidal_spin" else "assets/ui/"+id+".png",pos,side)

## 装备图标来自 data/equipment.json 的 icon 字段，允许 assets/ui 以外的路径。
func icon_path(parent: Node, path: String, pos: Vector2, side: float=52) -> TextureRect:
	return texture_icon(parent, DB.texture(path), pos, side)

func texture_icon(parent: Node, texture: Texture2D, pos: Vector2, side: float) -> TextureRect:
	var image = TextureRect.new()
	image.texture = texture
	image.position = pos
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = Vector2.ONE*side
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.set_deferred("size",Vector2.ONE*side)
	return image

func clear_ui() -> void:
	hide_equipment_tooltip()
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	overlay = null
	hud = null
	ending_view = null
	world_ceremony = null
	opening_view = null
	panel_open = false

func backdrop() -> void:
	var background = TextureRect.new()
	background.texture = DB.texture(DB.level.get("menu_background", DB.level.background))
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
	hero.texture = DB.pose(DB.character_def(Session.character_id()).get("art_group", "hero"), "idle")
	hero.position = Vector2(565,208)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.size = Vector2(430,430)
	ui.add_child(hero)
	hero.set_deferred("size",Vector2(430,430))

func show_menu() -> void:
	if Session.uses_slots() and Session.active_slot_id.is_empty():
		show_save_slots()
		return
	discard_level()
	GameAudio.play_music(&"menu")
	DB.select_level("level_01")
	mode = "menu"
	get_tree().paused = false
	clear_ui()
	var background = TextureRect.new()
	background.texture = DB.texture(DB.read_json("menu_ui").background)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(background)

	var chapter_font := SystemFont.new()
	chapter_font.font_names = PackedStringArray(["STXinwei", "华文新魏", "KaiTi", "Microsoft YaHei UI", "sans-serif"])
	var brush_font := SystemFont.new()
	brush_font.font_names = PackedStringArray(["STXingkai", "华文行楷", "KaiTi", "Microsoft YaHei UI", "sans-serif"])
	var title := text(ui, "归灯记", Vector2(62, 23), 73, Color("fff0d1"))
	title.add_theme_font_override("font", brush_font)
	title.add_theme_color_override("font_shadow_color", Color("193d39d9"))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 3)
	var subtitle := text(ui, "山海归途 · 三灯归藏", Vector2(310, 69), 20, Color("fff0d1"))
	subtitle.add_theme_font_override("font", chapter_font)
	subtitle.add_theme_color_override("font_outline_color", Color("264442"))
	subtitle.add_theme_constant_override("outline_size", 4)

	var profile := box(ui, Rect2(959, 41, 266, 48), Color("153832e8"))
	var profile_style := profile.get_theme_stylebox("panel") as StyleBoxFlat
	profile_style.border_color = Color("c5a36b")
	text(profile, Session.character_name(), Vector2(14, 13), 15, C_TEXT)
	text(profile, "Lv.%d" % Session.profile.level, Vector2(52, 11), 18, C_GOLD)
	icon(profile, "spirit_sand", Vector2(117, 8), 31)
	text(profile, str(Session.profile.materials.spirit_sand), Vector2(155, 11), 18, C_GOLD)
	if Session.recovered_backup:
		var recovered := text(ui, "已从上一份有效存档恢复", Vector2(1009, 97), 14, C_TEXT)
		recovered.add_theme_color_override("font_outline_color", C_INK)
		recovered.add_theme_constant_override("outline_size", 4)

	var world_map = preload("res://scripts/map_canvas.gd").new()
	world_map.name = "JourneyMap"
	world_map.game = self
	world_map.title_font = chapter_font
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(world_map)
	map_buttons = world_map.buttons
	var footer = Control.new()
	footer.position = Vector2(0,565)
	footer.size = Vector2(1280,155)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(footer)
	menu_buttons.clear()
	var actions = [
		["equipment","装备","人物与行装",open_character],
		["skills","技能","灵技与心法",open_skills],
		["camp","营地整备","休整与强化",show_camp],
		["tasks","任务","三章主线",show_tasks],
		["achievements","成就","记录与奖励",show_achievements],
		["shop","灯市","灵砂交易" if Session.shop_unlocked() else "首关通关开放",show_shop],
		["codex","三灯图鉴","归藏 %d / 3" % Session.lamp_count(),show_codex],
	]
	if not Session.supports_equipment():
		actions[0][1] = "人物"
		actions[0][2] = "属性与操作"
		actions[1][2] = "开放计划"
		actions[2][2] = "行旅档案"
		actions[5][2] = "行囊与灵砂"
	for index in actions.size():
		var item = actions[index]
		var b = preload("res://scripts/illustrated_menu_button.gd").new()
		b.name = "Menu_"+item[0]
		b.menu_id = item[0]
		b.text = item[1]
		b.subtitle = item[2]
		b.position = Vector2(10+index*180,0)
		b.size = Vector2(178,145)
		b.add_theme_font_override("font",chapter_font)
		b.pressed.connect(item[3])
		footer.add_child(b)
		menu_buttons[item[0]] = b
	var slot_label := "选择存档" if Session.uses_slots() else "开始新旅程"
	menu_buttons["new"] = action_button(ui,slot_label,Vector2(672,48),Vector2(128,39),confirm_new,"secondary")
	menu_buttons["quit"] = action_button(ui,"退出",Vector2(813,48),Vector2(126,39),GameAudio.quit_game,"secondary")
	map_buttons.level_01.grab_focus()

func show_shop() -> void:
	if not Session.supports_equipment():
		show_ranged_page("shop")
		return
	if not Session.shop_unlocked():
		open_overlay("灯市","击败竹甲守卫、通关青竹山径后，货架便会开放。")
		action_button(overlay,"返回旅程地图",Vector2(360,410),Vector2(560,52),show_menu,"secondary")
		return
	discard_level()
	GameAudio.play_music(&"menu")
	get_tree().paused = false
	clear_ui()
	mode = "shop"
	var shop = preload("res://scripts/shop_view.gd").new()
	shop.game = self
	ui.add_child(shop)

func show_codex() -> void:
	panel_open = true
	open_overlay("","")
	for child in overlay.get_children():
		overlay.remove_child(child)
		child.queue_free()
	var codex = preload("res://scripts/lantern_codex.gd").new()
	codex.game = self
	overlay.add_child(codex)

func show_tasks(selected: String = "level_01") -> void:
	show_progress_page("tasks", selected)

func show_achievements() -> void:
	show_progress_page("achievements")

func show_progress_page(page: String, selected: String = "level_01") -> void:
	panel_open = true
	create_overlay()
	var view = preload("res://scripts/journey_progress_view.gd").new()
	view.game = self
	view.page = page
	view.selected = selected
	overlay.add_child(view)

func show_lantern_reward(id: String) -> void:
	discard_level()
	clear_ui()
	mode = "reward"
	var view = preload("res://scripts/lantern_reward_view.gd").new()
	view.game = self
	view.level_id = id
	view.completed.connect(func():
		show_menu()
		show_tasks(id))
	ending_view = view
	ui.add_child(view)

func select_map(id: String) -> bool:
	if not DB.level_enterable(id,Session.profile):
		return false
	start_run(id)
	return true

func confirm_new() -> void:
	if Session.uses_slots():
		if Session.leave_slot():
			show_save_slots()
		else:
			show_error(Session.save_error)
		return
	open_overlay("开启新的旅程","这将覆盖本机的旅程存档。")
	action_button(overlay,"开启新旅程",Vector2(335,410),Vector2(280,54),new_game,"danger")
	action_button(overlay,"保留现有旅程",Vector2(635,410),Vector2(310,54),show_menu,"secondary")

func new_game() -> void:
	if Session.new_game():
		show_opening(Session.opening_seen())
	else:
		show_error(Session.save_error)

func show_save_slots(message: String = "") -> void:
	remove_world_ceremony()
	discard_level()
	clear_ui()
	for action in InputMap.get_actions():
		Input.action_release(action)
	dialogue_open = false
	dialogue_lines.clear()
	dialogue_index = 0
	dialogue_speaker = null
	dialogue_body = null
	dialogue_progress = null
	dialogue_accent = null
	field_hud = null
	map_buttons.clear()
	menu_buttons.clear()
	toast_text = ""
	toast_time = 0.0
	current_level_id = "level_01"
	DB.select_level(current_level_id)
	mode = "save_slots"
	GameAudio.play_music(&"menu")
	slot_backdrop()
	var view = preload("res://scripts/save_select_view.gd").new()
	view.game = self
	view.message = message
	ui.add_child(view)

func slot_backdrop() -> void:
	var background := TextureRect.new()
	background.texture = DB.texture(DB.read_json("menu_ui").background)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(background)
	var shade := ColorRect.new()
	shade.color = Color("112a27a6")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)

func show_character_select(slot_id: String, message: String = "") -> void:
	clear_ui()
	mode = "character_select"
	slot_backdrop()
	var view = preload("res://scripts/character_select_view.gd").new()
	view.game = self
	view.slot_id = slot_id
	view.message = message
	ui.add_child(view)

func activate_slot(slot_id: String) -> void:
	if Session.open_slot(slot_id):
		show_menu()
	else:
		show_save_slots(Session.save_error)

func create_character(slot_id: String, character_id: String) -> void:
	if not Session.create_slot(slot_id, character_id):
		show_character_select(slot_id, Session.save_error)
	elif Session.opening_seen():
		show_menu()
	else:
		show_opening(false)

func confirm_delete_slot(slot: Dictionary) -> void:
	var who: String = DB.character_def(slot.character_id).get("display_name", "损坏的存档")
	var detail := "%s · %s" % [slot.slot_id.trim_prefix("slot_"), who]
	if int(slot.level) > 0:
		detail += " · Lv.%d" % slot.level
	open_overlay("删除存档", "%s\n确认后将删除这个槽的旅程进度及其备份。" % detail)
	action_button(overlay, "取消", Vector2(335,410), Vector2(275,54), show_save_slots, "secondary").grab_focus()
	action_button(overlay, "确认删除", Vector2(630,410), Vector2(310,54), func():
		var deleted: bool = Session.delete_slot(slot.slot_id)
		show_save_slots("存档已删除。" if deleted else Session.save_error), "danger")

func discard_level() -> void:
	get_tree().paused = false
	victory_portal = null
	GameAudio.stop_gameplay_sfx()
	if is_instance_valid(level):
		remove_child(level)
		level.queue_free()
	level = null

func show_camp() -> void:
	if Session.has_unsaved_growth() and not Session.commit():
		show_error(Session.save_error)
		return
	discard_level()
	GameAudio.play_music(&"menu")
	Session.rollback()
	mode = "camp"
	clear_ui()
	if not Session.supports_equipment():
		open_ranged_panel("camp")
		return
	var view = preload("res://scripts/travel_journal.gd").new()
	view.game = self
	view.page = "camp"
	ui.add_child(view)

func start_run(id: String = "level_01") -> void:
	if not DB.level_enterable(id,Session.profile):
		return
	current_level_id = id
	DB.select_level(id)
	if Session.begin_run(id):
		load_level()
	else:
		show_error(Session.save_error)

func load_level() -> void:
	discard_level()
	GameAudio.play_music(StringName(current_level_id))
	clear_ui()
	mode = "play"
	DB.select_level(current_level_id)
	level = load(DB.level_entry(current_level_id).scene_path).instantiate()
	level.notice.connect(show_notice)
	level.died.connect(show_death)
	level.dialogue_requested.connect(show_dialogue)
	level.victory_started.connect(show_victory_result)
	level.victory_ready.connect(show_victory_portal)
	level.victory_save_failed.connect(show_victory_save_error)
	level.shake_enabled = shake_enabled
	add_child(level)
	if not is_instance_valid(level.player):
		discard_level()
		mode = "menu"
		show_error("无法创建当前角色，请返回旅程地图重试。")
		return
	build_hud()
	if level.boss_done:
		if Session.run_result.is_empty():
			Session.run_result = Session.chapter_record(current_level_id).get("last",{}).duplicate(true)
		show_victory_portal()

func chapter_index() -> int:
	return int(DB.level_entry(current_level_id).chapter_number) - 1

func build_hud() -> void:
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	status_frame = preload("res://scripts/hud_frame.gd").new()
	status_frame.position = Vector2(18,16)
	hud.add_child(status_frame)
	var portrait = preload("res://scripts/portrait.gd").new()
	portrait.position = Vector2(23,21)
	hud.add_child(portrait)
	portrait_level = text(hud,"",Vector2(27,101),20)
	portrait_level.size = Vector2(36,28)
	portrait_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_text = text(hud,Session.character_name(),Vector2(139,24),18,C_GOLD)
	hp_bar = progress(hud,Rect2(135,54,270,22),Color("df7665"))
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
	var entry := DB.level_entry(current_level_id)
	var chapter: String = ["第一章", "第二章", "第三章"][chapter_index()]
	text(quest_panel, "%s  /  %s" % [entry.title, chapter], Vector2(15,9), 13, C_GOLD)
	objective = text(quest_panel,"",Vector2(15,32),17,C_TEXT)
	field_hud = preload("res://scripts/field_hud.gd").new()
	field_hud.game = self
	hud.add_child(field_hud)
	hint_panel = Panel.new()
	var sea_notice: bool = current_level_id=="level_02"
	hint_panel.position = Vector2(310,185) if sea_notice else Vector2(450,22)
	hint_panel.size = Vector2(660,52) if sea_notice else Vector2(420,52)
	hint_panel.visible = false
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel",style(Color(0.035,0.075,0.065,0.93),Color("557a69")))
	hud.add_child(hint_panel)
	hint = text(hint_panel,"",Vector2(16,0),16,C_TEXT)
	hint.size = hint_panel.size-Vector2(32,0)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var boss_name: String = ["竹甲守卫", "沉灯螭龙", DB.level.boss.get("name", "曜角云鹿")][chapter_index()]
	boss_title = text(hud, boss_name, Vector2(420,111), 23)
	boss_title.size.x = 440
	boss_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	if not get_tree().paused and not dialogue_open and not level.player.dead and not level.cutscene_active and not level.victory_finished:
		Session.tick_run(delta)
	var p = Session.profile
	var st = Session.stats()
	hud_text.text = "%s      灵砂 %d" % [Session.character_name(), p.materials.spirit_sand]
	portrait_level.text = str(p.level)
	hp_text.text = "HP   %d / %d" % [level.player.hp,st.hp]
	hp_bar.max_value = st.hp
	hp_bar.value = level.player.hp
	xp_bar.max_value = DB.growth.xp_to_next_level.get(str(int(p.level)),1)
	xp_bar.value = p.xp
	xp_text.text = "EXP   %d / %d" % [p.xp,int(xp_bar.max_value)] if p.level<DB.growth.max_level else "EXP   已达最高等级"
	var learned = 0
	var ready = 0
	var skill_states: Array = []
	for skill in DB.combat.skills:
		if skill in p.learned_skills:
			learned+=1
			var off_cooldown: bool = level.player.cooldowns.get(skill, 0.0) <= 0.0
			if off_cooldown:
				ready+=1
			skill_states.append(1 if off_cooldown else 0)
		else: skill_states.append(-1)
	var awakening_points := Session.awakening_points()
	var avatar_unlocked := awakening_points >= int(DB.combat.awakening.unlock_points)
	var avatar_ready: bool = avatar_unlocked and level.player.cooldowns.get("golden_avatar", 0.0) <= 0.0
	skill_states.append(int(avatar_ready) if avatar_unlocked else -1)
	learned += int(avatar_unlocked)
	ready += int(avatar_ready)
	status_frame.update_skills(skill_states if Session.supports_equipment() else [])
	readiness_text.text = "技能就绪  %d / %d" % [ready,learned] if Session.supports_equipment() else "J 普攻射箭   K 二段跳"
	readiness_text.tooltip_text = "已学技能中，冷却完成并可使用的数量" if Session.supports_equipment() else ""
	objective.text = current_objective()
	var avatar_remaining := 0.0
	if level.player.state == "golden_avatar":
		avatar_remaining = maxf(0.0, float(DB.combat.awakening.duration) - level.player.action_time)
	field_hud.update_cooldowns(level.player.cooldowns, awakening_points, avatar_remaining)
	boss_title.visible = is_instance_valid(level.boss) and not level.boss.dead
	boss_bar.visible = boss_title.visible
	if boss_bar.visible:
		boss_bar.max_value = level.boss.max_hp
		boss_bar.value = level.boss.hp
	if not get_tree().paused:
		toast_time = maxf(0,toast_time-delta)
	if level.pending_victory or (Session.has_unsaved_growth() and not Session.save_error.is_empty()):
		hint.text = "存档失败，请检查写入权限。"
		hint_panel.visible = true
	elif toast_time>0:
		hint.text = toast_text
		hint_panel.visible = true
	else:
		hint_panel.visible = false

func current_objective() -> String:
	if level.victory_finished:
		return "Boss 已击败 · 靠近金色传送阵，按 W 结算"
	if level.has_method("objective_text"):
		return level.objective_text()
	if level.boss_done:
		return "灵灯已修复 · 前往出口"
	var total: int = DB.level.encounters.size()
	return "清理机关  %d / %d" % [mini(level.cleared.size(), total), total]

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
	var is_hero: bool = speaker in ["{hero}", "阿烁"]
	var hero_color := Color("a9e6ff") if Session.character_id() == "shuangzhi" else Color("f6a04d")
	dialogue_speaker.text = Session.character_name() if is_hero else speaker
	dialogue_speaker.add_theme_color_override("font_color",hero_color if is_hero else Color("9fd4a8"))
	dialogue_accent.color = hero_color if is_hero else Color("5f9f74")
	dialogue_body.text = str(line.get("text","")).replace("{hero}", Session.character_name())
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
	if mode == "reward":
		if event is InputEventKey and event.pressed and not event.is_echo() and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_SPACE,KEY_W]:
			ending_view.finish()
			get_viewport().set_input_as_handled()
		return
	if mode=="opening":
		if event is InputEventKey:
			opening_view.handle_key(event)
			get_viewport().set_input_as_handled()
		return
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
		get_viewport().set_input_as_handled()
		return
	if mode in ["finishing","portal_entering"]:
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("victory_exit") and not event.is_echo():
		if mode=="play" and is_instance_valid(level) and level.victory_finished:
			if not panel_open and not get_tree().paused:
				enter_victory_portal()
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
		if mode == "character_select" or (mode == "save_slots" and is_instance_valid(overlay)):
			show_save_slots()
		elif is_instance_valid(overlay) and mode in ["play","camp","shop","menu","clear"]:
			close_overlay()
		elif mode=="menu":
			var journey_map = ui.get_node_or_null("JourneyMap")
			if journey_map != null:
				journey_map.close_selection()
		elif mode=="play":
			show_pause()
		elif mode in ["shop","clear"]:
			show_menu()
		get_viewport().set_input_as_handled()

func create_overlay() -> void:
	hide_equipment_tooltip()
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	get_tree().paused = is_instance_valid(level)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(overlay)

func open_overlay(title: String, subtitle: String="") -> void:
	create_overlay()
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
	elif mode=="menu":
		show_menu()

func show_pause() -> void:
	show_field_interlude(false)

func show_death() -> void:
	if mode == "dead":
		return
	Session.note_death()
	mode = "dead"
	hud.hide()
	show_field_interlude(true)

func show_field_interlude(defeated: bool) -> void:
	create_overlay()
	if not defeated and hud.visible:
		var run_hud := hud
		hud.hide()
		overlay.tree_exited.connect(func():
			if is_instance_valid(run_hud) and run_hud.is_inside_tree():
				run_hud.show(), CONNECT_ONE_SHOT)
	var shade := ColorRect.new()
	shade.color = Color("0b151abd") if current_level_id == "level_02" else Color("141913ad")
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var view = preload("res://scripts/field_interlude.gd").new()
	view.game = self
	view.defeated = defeated
	overlay.add_child(view)

func retry() -> void:
	load_level()

func show_victory_result() -> void:
	mode = "finishing"
	toast_time = 0.0
	if is_instance_valid(hud):
		boss_bar.hide()
		boss_title.hide()
		hint_panel.hide()
		objective.text = "最后一击 · Boss 已击败"
	hide_equipment_tooltip()
	if is_instance_valid(overlay):
		close_overlay()
	Session.freeze_run(level.player.hp,Session.stats().hp)
	level.shake = 0
	level.camera.offset = Vector2.ZERO
	level.camera.force_update_scroll()
	GameAudio.stop_gameplay_sfx()
	world_ceremony = preload("res://scripts/boss_finish_sequence.gd").new()
	world_ceremony.arena = level
	world_ceremony.completed.connect(finish_boss_defeat)
	ui.add_child(world_ceremony)
	ui.move_child(world_ceremony,0)
	level.process_mode = Node.PROCESS_MODE_DISABLED

func finish_boss_defeat() -> void:
	if is_instance_valid(level):
		level.finish_victory_cutscene()

func show_victory_portal() -> void:
	remove_world_ceremony()
	if is_instance_valid(ending_view):
		ui.remove_child(ending_view)
		ending_view.queue_free()
	ending_view = null
	mode = "play"
	toast_time = 0
	level.enable_victory_exploration()
	victory_portal = level.exit_portal
	if is_instance_valid(hud):
		hud.show()
	GameAudio.play_sfx(&"wheel_catch",0.85)

func enter_victory_portal() -> void:
	if not is_instance_valid(victory_portal) or not victory_portal.activate():
		level.message("靠近金色传送阵后，按 W 进入结算")
		return
	mode = "portal_entering"
	level.player.clear_action(true)
	level.player.velocity = Vector2.ZERO
	level.player.set_physics_process(false)
	var entering_level = level
	var tween = create_tween()
	tween.tween_property(level.player.visual,"modulate:a",0.0,0.18)
	await get_tree().create_timer(0.24,true).timeout
	if is_instance_valid(entering_level) and level == entering_level and mode == "portal_entering":
		show_clear()

func remove_world_ceremony() -> void:
	if is_instance_valid(world_ceremony):
		ui.remove_child(world_ceremony)
		world_ceremony.queue_free()
	world_ceremony = null

func show_clear() -> void:
	if mode=="clear":
		return
	mode = "clear"
	remove_world_ceremony()
	toast_time = 0.0
	if is_instance_valid(hud):
		hud.visible = false
	if is_instance_valid(ending_view):
		ending_view.show_completion()
	else:
		ending_view = preload("res://scripts/ending_view.gd").new()
		ending_view.game = self
		ending_view.index = chapter_index()
		ending_view.kind = "clear"
		ui.add_child(ending_view)

func show_victory_save_error() -> void:
	remove_world_ceremony()
	mode = "save_error"
	if not is_instance_valid(ending_view):
		ending_view = preload("res://scripts/ending_view.gd").new()
		ending_view.game = self
		ending_view.index = chapter_index()
		ending_view.kind = "save_error"
		ui.add_child(ending_view)
	ending_view.show_save_error(Session.save_error)

func revisit_cleared_path() -> void:
	if not is_instance_valid(level):
		show_menu()
		return
	if is_instance_valid(ending_view):
		ui.remove_child(ending_view)
		ending_view.queue_free()
	ending_view = null
	mode = "play"
	level.player.set_physics_process(true)
	hud.show()

func show_error(value: String) -> void:
	open_overlay("灯火暂未记下",value)
	action_button(overlay,"返回旅程地图",Vector2(315,410),Vector2(560,52),show_menu,"secondary")

func open_journal(page: String) -> void:
	panel_open = true
	create_overlay()
	var view = preload("res://scripts/travel_journal.gd").new()
	view.game = self
	view.page = page
	overlay.add_child(view)

func open_bag() -> void:
	if Session.supports_equipment(): open_journal("bag")
	else: open_ranged_panel("character")

func open_skills() -> void:
	if Session.supports_equipment(): open_journal("skills")
	else: open_ranged_panel("skills")

func open_awakening() -> void:
	if Session.supports_equipment(): open_journal("awakening")
	else: open_ranged_panel("skills")

func open_character() -> void:
	open_bag()

func show_ranged_page(page: String) -> void:
	discard_level()
	clear_ui()
	mode = page
	open_ranged_panel(page)

func open_ranged_panel(page: String) -> void:
	if mode == "camp" or mode == "shop":
		if ui.get_child_count() == 0:
			slot_backdrop()
		if page == "camp" or page == "shop":
			var page_view = preload("res://scripts/ranged_character_view.gd").new()
			page_view.game = self
			page_view.page = page
			page_view.back = show_menu
			ui.add_child(page_view)
			return
	create_overlay()
	panel_open = true
	var view = preload("res://scripts/ranged_character_view.gd").new()
	view.game = self
	view.page = page
	view.back = close_overlay
	overlay.add_child(view)

func adjust_hp(_old_hp: int) -> void:
	if is_instance_valid(level):
		level.player.hp = mini(level.player.hp,Session.stats().hp)

func hide_equipment_tooltip() -> void:
	if is_instance_valid(equipment_tooltip):
		# Mouse-exit may fire while the UI tree itself is being removed.
		equipment_tooltip.hide()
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
