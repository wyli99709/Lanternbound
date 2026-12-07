extends Control
## Reference composition: painted scroll, ink rank, three bold live statistics.
const Rules = preload("res://scripts/journey_rules.gd")
const Art = preload("res://scripts/journey_ui_art.gd")
var game
var index = 0
var kind = "clear"
var completion: Control
var heading: Label
var result: Dictionary = {}
var background: TextureRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background = TextureRect.new()
	background.name = "ResultBackground"
	background.texture = DB.texture(Art.ROOT+"result_background.png")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	if Session.character_id() == "xuanyan":
		var portrait := TextureRect.new()
		portrait.name = "ResultPortrait"
		portrait.texture = DB.texture(Art.ROOT + "result_xuanyan.png")
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ink_blend := ShaderMaterial.new()
		ink_blend.shader = preload("res://scripts/result_portrait.gdshader")
		portrait.material = ink_blend
		background.add_child(portrait)
	if kind == "save_error":
		show_save_error(Session.save_error)
	else:
		show_completion()

func label(value: String, pos: Vector2, font_size: int = 20, color: Color = Color.WHITE, numbers: bool = false, parent: Node = null) -> Label:
	var node = game.text(completion if parent == null else parent,value,pos,font_size,color)
	node.add_theme_font_override("font",Art.font(numbers))
	node.add_theme_color_override("font_outline_color",Color("171411"))
	node.add_theme_constant_override("outline_size",4 if font_size >= 30 else 2)
	return node

func reset_content() -> void:
	if is_instance_valid(completion):
		remove_child(completion)
		completion.queue_free()
	completion = Control.new()
	completion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	completion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(completion)
	# Accessible title; its visible lettering is painted into the backdrop.
	heading = label("挑战成功",Vector2.ZERO)
	heading.hide()

func painted_action(caption: String, rect: Rect2, callback: Callable, id: String) -> Button:
	var action = preload("res://scripts/result_text_action.gd").new()
	action.name = id
	action.text = caption
	action.screen_rect = rect
	action.pressed.connect(callback)
	completion.add_child(action)
	return action

func show_completion() -> void:
	kind = "clear"
	reset_content()
	var id = "level_0%d" % (index+1)
	result = Session.run_result.duplicate(true)
	if result.is_empty():
		result = Session.chapter_record(id).get("last",{})
	var seal = preload("res://scripts/result_seal.gd").new()
	seal.name = "PaintedGrade"
	seal.position = Vector2(104,183)
	seal.size = Vector2(500,500)
	seal.grade = result.get("grade","丙")
	seal.rank = int(result.get("rank",0))
	completion.add_child(seal)
	var values = [Rules.format_time(result.get("seconds",0.0)),"%d%%" % int(result.get("hp_percent",0)),str(int(result.get("max_combo",0)))]
	for i in 3:
		var value = label(values[i],Vector2(891,303+i*72.7),38,Color.WHITE,true)
		value.name = ["ClearTime","ClearHealth","ClearCombo"][i]
	painted_action("再次挑战",Rect2(631,537,232,76),func():game.start_run(id),"ResultAgain")
	painted_action("返回地图",Rect2(899,537,248,76),game.show_menu,"ResultMap").grab_focus()
	label(DB.level_entry(id).title+"  ·  倒下 %d 次" % int(result.get("deaths",0)),Vector2(53,652),17,Color("ffdfa0"))
	var best = Session.chapter_record(id).get("best",{})
	if not best.is_empty():
		label("最佳 %s · %s" % [best.grade,Rules.format_time(best.seconds)],Vector2(53,679),15,Color("ead19a"))
	var pending = not Session.quest_claimed(id)
	label("主线奖励可到任务页领取" if pending else "主线奖励已领取",Vector2(636,647),16,Color("ffdfa0"))
	var rules = game.button(completion,"评级规则",Vector2(1041,645),Vector2(112,32),show_rules)
	rules.name = "RatingRules"
	for state in ["normal","hover","pressed","focus"]:
		rules.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	rules.add_theme_font_override("font",Art.font())
	rules.add_theme_font_size_override("font_size",16)
	rules.add_theme_color_override("font_color",Color("5b2d10"))
	rules.add_theme_color_override("font_hover_color",Color("b02e0d"))
	modulate.a = 0
	create_tween().tween_property(self,"modulate:a",1.0,0.22)

func show_rules() -> void:
	game.create_overlay()
	var shade = ColorRect.new()
	shade.color = Color("160f0bd9")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.overlay.add_child(shade)
	var panel = game.box(game.overlay,Rect2(238,151,804,421),Color("9e622d"))
	panel.add_theme_stylebox_override("panel",Art.frame(Color("a66e39"),Color("f1bd56")))
	label("本关评级规则",Vector2(281,178),30,Color("ffe17a"),false,game.overlay)
	label(Rules.rules_text("level_0%d" % (index+1)),Vector2(282,243),23,Color.WHITE,false,game.overlay)
	label("暂停、面板与对话不计时；死亡重试累计本次用时。",Vector2(282,410),18,Color("ffe2a6"),false,game.overlay)
	label("最高连击只作记录；各档条件需同时满足。",Vector2(282,444),18,Color("ffe2a6"),false,game.overlay)
	var close = game.action_button(game.overlay,"返回结算  Esc",Vector2(471,501),Vector2(338,46),game.close_overlay)
	close.add_theme_font_override("font",Art.font())
	close.grab_focus()

func show_save_error(message: String) -> void:
	kind = "save_error"
	reset_content()
	var cover = game.box(completion,Rect2(620,286,560,348),Color("432a17"))
	cover.add_theme_stylebox_override("panel",Art.frame(Color("603a20f5"),Color("d4a34f")))
	label("通关记录尚未保存",Vector2(653,315),30,Color("ffe17a"))
	label(message,Vector2(653,376),18,Color.WHITE)
	label("恢复写入后可重试，原有旅程仍保留。",Vector2(653,416),18,Color("ffe2b5"))
	var retry = game.action_button(completion,"重试保存通关记录",Vector2(666,497),Vector2(445,51),func():
		if is_instance_valid(game.level):
			game.level.finish_victory_cutscene())
	retry.name = "RetryVictorySave"
	retry.add_theme_font_override("font",Art.font())
	retry.grab_focus()
