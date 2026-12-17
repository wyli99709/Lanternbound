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
var boss_health: BossHealth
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
var dialogue_view: BossDialogueView
var victory_portal: Node2D
var equipment_tooltip: Control
var ending_view
var world_ceremony
var opening_view
var ending_comic: EndingComic
var loading_panel: ColorRect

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
const BossDialogueView = preload("res://scripts/boss_dialogue_view.gd")
const EndingComic = preload("res://scripts/ending_comic_view.gd")
const BossHealth = preload("res://scripts/boss_health_hud.gd")
const JourneyAssets = preload("res://scripts/journey_assets.gd")
const ShaderWarmup = preload("res://scripts/field_shader_warmup.gd")
const IllustratedMenu = preload("res://scripts/illustrated_menu_button.gd")
const MenuHeader = preload("res://scripts/menu_header.gd")
var shader_warmup: ShaderWarmup

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	shader_warmup = ShaderWarmup.new()
	add_child(shader_warmup)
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
	show_title()

func show_title() -> void:
	remove_world_ceremony()
	discard_level()
	clear_ui()
	mode = "title"
	GameAudio.play_music(&"menu")
	var view = preload("res://scripts/front_title_view.gd").new()
	view.game = self
	ui.add_child(view)

func enter_journey() -> void:
	if Session.uses_slots():
		show_save_slots()
	else:
		show_menu()

func _exit_tree() -> void:
	preload("res://scripts/front_art.gd").release_fonts()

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

func show_opening(allow_skip: bool = true) -> void:
	discard_level()
	GameAudio.play_music(&"menu")
	clear_ui()
	mode = "opening"
	opening_view = preload("res://scripts/opening_view.gd").new()
	opening_view.game = self
	opening_view.can_skip = allow_skip
	# Opening is tied to successful save creation, never to the legacy global seen flag.
	opening_view.watched.connect(opening_view.authorize_departure)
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
	if Session.character_id() == "xuanyan":
		if id == "golden_avatar":
			var aw_icon: String = str(DB.awakening_def("xuanyan").get("icon", ""))
			if not aw_icon.is_empty():
				return icon_path(parent, aw_icon, pos, side)
		var sdef := DB.skill_def("xuanyan", id)
		var sicon: String = str(sdef.get("icon", ""))
		if not sicon.is_empty():
			return icon_path(parent, sicon, pos, side)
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
	dialogue_view = null
	ending_view = null
	world_ceremony = null
	opening_view = null
	ending_comic = null
	loading_panel = null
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
	background.texture = DB.texture(IllustratedMenu.artwork_data().background)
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
		["shop","灯市","灵砂交易",show_shop],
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
		var b := IllustratedMenu.new()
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
	var header := MenuHeader.new()
	header.name = "MenuHeader"
	ui.add_child(header)
	header.build(self, chapter_font)
	menu_buttons["new"] = header.select_save
	menu_buttons["quit"] = header.quit
	map_buttons.level_01.grab_focus()
	var upcoming: String = DB.registry.start_level_id
	for entry in DB.registry.levels:
		if DB.level_enterable(entry.id, Session.profile):
			upcoming = entry.id
			if not Session.has_cleared(entry.id):
				break
	preview_level(upcoming)

func show_shop() -> void:
	if not Session.supports_equipment():
		show_basic_page("shop")
		return
	if not Session.shop_unlocked():
		open_overlay("灯市","选择或创建存档后即可进入灯市。")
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

func show_ending_comic() -> bool:
	if is_instance_valid(ending_comic) or not Session.has_cleared("level_03"):
		return false
	var from_portal: bool = mode == "portal_entering"
	var focused := get_viewport().gui_get_focus_owner()
	var covered: Array[CanvasItem] = []
	for child in ui.get_children():
		if child is CanvasItem and child.visible:
			covered.append(child)
			child.hide()
	if from_portal:
		discard_level()
	GameAudio.play_music(&"menu")
	var view := EndingComic.new()
	ending_comic = view
	view.return_label = "查看结算" if from_portal else ("返回结算" if mode == "clear" else "返回任务")
	view.closed.connect(func():
		ui.remove_child(view)
		view.queue_free()
		ending_comic = null
		if not Session.mark_ending_seen():
			push_warning("终章观看记录未能保存。 " + Session.save_error)
		if from_portal:
			show_clear()
		else:
			for child in covered:
				if is_instance_valid(child):
					child.show()
			if is_instance_valid(focused):
				focused.grab_focus()
	, CONNECT_ONE_SHOT)
	ui.add_child(view)
	return true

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
		show_opening(true)
	else:
		show_error(Session.save_error)

func show_save_slots(message: String = "") -> void:
	remove_world_ceremony()
	discard_level()
	clear_ui()
	for action in InputMap.get_actions():
		Input.action_release(action)
	field_hud = null
	map_buttons.clear()
	menu_buttons.clear()
	toast_text = ""
	toast_time = 0.0
	current_level_id = "level_01"
	DB.select_level(current_level_id)
	mode = "save_slots"
	GameAudio.play_music(&"menu")
	var view = preload("res://scripts/save_select_view.gd").new()
	view.game = self
	view.message = message
	ui.add_child(view)

func slot_backdrop() -> void:
	var background := TextureRect.new()
	background.texture = DB.texture(IllustratedMenu.artwork_data().background)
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
	else:
		show_opening(true)

func confirm_delete_slot(slot: Dictionary) -> void:
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	var confirmation = preload("res://scripts/front_delete_view.gd").new()
	confirmation.game = self
	confirmation.slot = slot
	overlay = confirmation
	panel_open = true
	ui.add_child(overlay)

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
		open_basic_panel("camp")
		return
	var view = preload("res://scripts/travel_journal.gd").new()
	view.game = self
	view.page = "camp"
	ui.add_child(view)

func start_run(id: String = "level_01") -> void:
	if not DB.level_enterable(id,Session.profile):
		return
	request_level(id)

func preview_level(id: String) -> void:
	DB.prefetch(JourneyAssets.entry_paths(id))
	shader_warmup.prepare(id)

func request_level(id: String) -> void:
	if GameAudio.shutting_down or is_instance_valid(loading_panel):
		return
	var required := JourneyAssets.entry_paths(id)
	DB.prefetch(required)
	shader_warmup.prepare(id)
	if DB.resources_pending(required):
		var panel := ColorRect.new()
		panel.color = Color("0c181bb0")
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui.add_child(panel)
		var caption := text(panel, "正在准备 · " + str(DB.level_entry(id).title), Vector2(0, 328), 26, C_TEXT)
		caption.size = Vector2(1280, 48)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		loading_panel = panel
		while DB.resources_pending(required):
			await get_tree().process_frame
			if GameAudio.shutting_down or loading_panel != panel or not is_instance_valid(panel) or not panel.is_inside_tree():
				return
		loading_panel = null
		panel.queue_free()
	if not DB.failed_resource(required).is_empty():
		show_error("关卡资源暂时无法加载，请重试。")
		return
	DB.select_level(id)
	if not Session.begin_run(id):
		show_error(Session.save_error)
		return
	current_level_id = id
	load_level()

func load_level() -> void:
	var scene := DB.resource(DB.level_entry(current_level_id).scene_path) as PackedScene
	if scene == null:
		show_error("关卡场景暂时无法加载，请重试。")
		return
	discard_level()
	GameAudio.play_music(StringName(current_level_id))
	clear_ui()
	mode = "play"
	DB.select_level(current_level_id)
	level = scene.instantiate()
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
	if Session.profile.level >= DB.growth.chapters[current_level_id].soft_cap and Session.profile.level < DB.growth.max_level:
		show_notice("本关小怪经验为 %d%% · 灵砂照常掉落" % roundi(DB.growth.repeat_xp_rate * 100))
	DB.prefetch(JourneyAssets.combat_paths(current_level_id))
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
	var feedback = preload("res://scripts/chapter_one_combat_hud.gd").new()
	feedback.arena = level
	hud.add_child(feedback)
	level.combat_hud_fx = feedback
	boss_health = BossHealth.new()
	boss_health.level_id = current_level_id
	var default_boss_name: String = ["竹甲守卫", "沉灯螭龙", "曜角云鹿"][chapter_index()]
	boss_health.boss_name = str(DB.level.get("boss", {}).get("name", default_boss_name))
	boss_health.position = Vector2(384, 101)
	boss_health.hide()
	hud.add_child(boss_health)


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
	if is_instance_valid(dialogue_view):
		return
	if not get_tree().paused and not level.player.dead and not level.cutscene_active and not level.victory_finished:
		Session.tick_run(delta)
	var p = Session.profile
	var st = Session.stats()
	var next_hud_text := "%s      灵砂 %d" % [Session.character_name(), p.materials.spirit_sand]
	if hud_text.text != next_hud_text:
		hud_text.text = next_hud_text
	var next_lvl := str(p.level)
	if portrait_level.text != next_lvl:
		portrait_level.text = next_lvl
	var next_hp_text := "HP   %d / %d" % [level.player.hp,st.hp]
	if hp_text.text != next_hp_text:
		hp_text.text = next_hp_text
	hp_bar.max_value = st.hp
	hp_bar.value = level.player.hp
	xp_bar.max_value = DB.growth.xp_to_next_level.get(str(int(p.level)),1)
	xp_bar.value = p.xp if p.level < DB.growth.max_level else xp_bar.max_value
	var next_xp_text := "EXP   %d / %d" % [p.xp,int(xp_bar.max_value)] if p.level<DB.growth.max_level else "EXP   已达最高等级"
	if xp_text.text != next_xp_text:
		xp_text.text = next_xp_text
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
	var avatar_unlocked := awakening_points >= int(DB.awakening_def(Session.character_id()).unlock_points)
	var avatar_ready: bool = avatar_unlocked and level.player.cooldowns.get("golden_avatar", 0.0) <= 0.0
	skill_states.append(int(avatar_ready) if avatar_unlocked else -1)
	learned += int(avatar_unlocked)
	ready += int(avatar_ready)
	status_frame.update_skills(skill_states if Session.supports_equipment() else [])
	var next_readiness: String = "技能就绪  %d / %d" % [ready,learned] if Session.supports_equipment() else str(DB.character_def(Session.character_id()).get("hud_hint", "J 普攻   K 二段跳"))
	if readiness_text.text != next_readiness:
		readiness_text.text = next_readiness
	var next_tooltip := "已学技能中，冷却完成并可使用的数量" if Session.supports_equipment() else ""
	if readiness_text.tooltip_text != next_tooltip:
		readiness_text.tooltip_text = next_tooltip
	var next_obj := current_objective()
	if objective.text != next_obj:
		objective.text = next_obj
	var avatar_remaining: float = level.player.awakening_time_left() if level.player.has_method("awakening_time_left") else 0.0
	field_hud.update_cooldowns(level.player.cooldowns, awakening_points, avatar_remaining)
	boss_health.visible = is_instance_valid(level.boss) and not level.boss.dead
	if boss_health.visible:
		var thresholds: Array[float] = []
		var consumed := 0
		if level.boss.has_method("wisp_threshold_ratios"):
			thresholds = level.boss.wisp_threshold_ratios()
			consumed = level.boss.wisp_thresholds_triggered
		boss_health.update_health(level.boss.hp, level.boss.max_hp, thresholds, consumed)
	if not get_tree().paused:
		toast_time = maxf(0,toast_time-delta)
	if level.pending_victory or (not Session.save_error.is_empty() and Session.has_unsaved_growth()):
		hint.text = "存档失败，请检查写入权限。"
		hint_panel.visible = true
	elif toast_time>0:
		hint.text = toast_text
		hint_panel.visible = true
	else:
		hint_panel.visible = false

func current_objective() -> String:
	if level.victory_finished:
		if is_instance_valid(victory_portal):
			return "Boss 已击败 · 靠近金色传送阵，" + victory_portal.enter_caption
		return "Boss 已击败 · 前往金色传送阵"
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
	if is_instance_valid(dialogue_view) or lines.is_empty():
		return
	create_overlay()
	panel_open = true
	hud.hide()
	dialogue_view = BossDialogueView.new()
	dialogue_view.level_id = current_level_id
	dialogue_view.pages.assign(lines)
	dialogue_view.finished.connect(finish_dialogue, CONNECT_ONE_SHOT)
	overlay.add_child(dialogue_view)

func finish_dialogue() -> void:
	if not is_instance_valid(dialogue_view):
		return
	dialogue_view = null
	close_overlay()
	hud.show()
	if is_instance_valid(level):
		level.begin_boss_fight()

func _input(event: InputEvent) -> void:
	if is_instance_valid(loading_panel):
		if event.is_action_pressed("pause") and not event.is_echo():
			loading_panel.queue_free()
			loading_panel = null
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(ending_comic):
		if event is InputEventKey and ending_comic.handle_key(event):
			get_viewport().set_input_as_handled()
		return
	if mode == "reward":
		if event is InputEventKey and event.pressed and not event.is_echo() and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_SPACE,KEY_W]:
			ending_view.finish()
			get_viewport().set_input_as_handled()
		return
	if mode=="opening":
		if event is InputEventKey and opening_view.handle_key(event):
			get_viewport().set_input_as_handled()
		return
	if mode in ["title","save_slots","character_select"]:
		if event.is_action_pressed("pause") and not event.is_echo():
			if mode == "character_select" or is_instance_valid(overlay):
				show_save_slots()
			elif mode == "save_slots":
				show_title()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(dialogue_view):
		if dialogue_view.handle_input(event):
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(level) and level.cutscene_active:
		get_viewport().set_input_as_handled()
		return
	if mode in ["finishing","portal_entering"]:
		get_viewport().set_input_as_handled()
		return

	if mode in ["falling", "dead"]:
		return
	if mode == "play" and event.is_action_pressed("heal") and not event.is_echo():
		if not get_tree().paused:
			use_dew()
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
		elif mode in ["shop","clear","failed"]:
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

func heal_block_reason() -> String:
	if mode != "play" or not is_instance_valid(level) or level.player.dead or level.cutscene_active or level.victory_finished:
		return "当前无法使用"
	if Session.supply_count("dew") == 0:
		return "青露葫已用尽，可到灯市补充"
	if Session.heals_left() == 0:
		return "本局次数已用完"
	if level.player.hp >= Session.stats().hp:
		return "生命已满"
	return ""

func use_dew() -> void:
	var reason := heal_block_reason()
	if not reason.is_empty():
		show_notice(reason)
		toast_time = 1.6
		return
	if not Session.consume_supply("dew"):
		if panel_open:
			open_bag()
		else:
			show_notice(Session.save_error)
		return
	if panel_open:
		close_overlay()
	toast_time = 0
	level.player.recover(Session.recovery_amount("dew"))

func show_death() -> void:
	if mode != "play" or level.cutscene_active or level.victory_finished:
		return
	Session.note_death()
	mode = "falling"
	level.player.hide()
	hud.hide()
	toast_time = 0
	panel_open = false
	create_overlay()
	if not Session.supports_equipment():
		mode = "dead"
		show_failure()
		return
	var fall = preload("res://scripts/fall_view.gd").new()
	fall.finished.connect(show_revival, CONNECT_ONE_SHOT)
	overlay.add_child(fall)

func show_revival() -> void:
	if mode != "falling":
		return
	mode = "dead"
	create_overlay()
	var view = preload("res://scripts/revival_view.gd").new()
	view.game = self
	overlay.add_child(view)

func revive_player() -> void:
	if mode != "dead" or not Session.consume_supply("feather"):
		return
	level.player.show()
	level.player.recover(Session.recovery_amount("feather"), true)
	mode = "play"
	close_overlay()
	hud.show()

func show_failure() -> void:
	if mode != "dead":
		return
	mode = "failed"
	Session.run_stats.frozen = true
	discard_level()
	clear_ui()
	GameAudio.play_music(&"menu")
	ending_view = preload("res://scripts/ending_view.gd").new()
	ending_view.game = self
	ending_view.index = chapter_index()
	ending_view.kind = "failed"
	ui.add_child(ending_view)

func show_pause() -> void:
	create_overlay()
	if hud.visible:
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
	overlay.add_child(view)

func show_victory_result() -> void:
	level.player.show()
	mode = "finishing"
	toast_time = 0.0
	if is_instance_valid(hud):
		boss_health.hide()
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
	show_notice(Session.run_stats.get("reward_notice", ""))
	victory_portal = level.exit_portal
	if current_level_id == "level_03" and not Session.ending_seen():
		victory_portal.enter_caption = "按 W 观看终章"
	if is_instance_valid(hud):
		hud.show()
	GameAudio.play_sfx(&"wheel_catch",0.85)

func enter_victory_portal() -> void:
	if not is_instance_valid(victory_portal) or not victory_portal.activate():
		level.message("请先靠近金色传送阵")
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
		if current_level_id == "level_03" and not Session.ending_seen() and show_ending_comic():
			return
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
	else: open_basic_panel("character")

func open_skills() -> void:
	if Session.supports_equipment(): open_journal("skills")
	else: open_basic_panel("skills")

func open_awakening() -> void:
	if Session.supports_equipment(): open_journal("awakening")
	else: open_basic_panel("skills")

func open_character() -> void:
	open_bag()

func show_basic_page(page: String) -> void:
	discard_level()
	clear_ui()
	mode = page
	open_basic_panel(page)

func open_basic_panel(page: String) -> void:
	if mode == "camp" or mode == "shop":
		if ui.get_child_count() == 0:
			slot_backdrop()
		if page == "camp" or page == "shop":
			var page_view = preload("res://scripts/basic_character_view.gd").new()
			page_view.game = self
			page_view.page = page
			page_view.back = show_menu
			ui.add_child(page_view)
			return
	create_overlay()
	panel_open = true
	var view = preload("res://scripts/basic_character_view.gd").new()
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
