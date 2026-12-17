extends Control
## Reference composition: painted scroll, ink rank, three bold live statistics.
const Brush = preload("res://scripts/brush_action.gd")
const Front = preload("res://scripts/front_art.gd")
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
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	if kind == "failed":
		show_failure()
		return
	background.texture = DB.texture(Art.ROOT+"result_background.png")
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
	heading = label("挑战失败" if kind == "failed" else "挑战成功",Vector2.ZERO)
	heading.hide()

func painted_action(caption: String, rect: Rect2, callback: Callable, id: String) -> Button:
	var action = preload("res://scripts/result_text_action.gd").new()
	action.name = id
	action.text = caption
	action.screen_rect = rect
	action.pressed.connect(callback)
	completion.add_child(action)
	return action

func show_failure() -> void:
	var hero := Session.character_id()
	var use_outfit: bool = Session.supports_equipment() and (
			Session.profile.equipped.armor != "travel_clothes" or Session.profile.equipped.weapon != DB.initial_equipped_for(hero).weapon)
	if use_outfit:
		background.texture = DB.texture("art/relight/paper.png")
		var portrait = preload("res://scripts/fall_view.gd").new()
		portrait.still = true
		portrait.position = Vector2(330, 468)
		portrait.scale = Vector2.ONE * 1.39
		background.add_child(portrait)
	elif hero in ["ashuo", "xuanyan"]:
		background.texture = DB.texture("art/relight/" + hero + ".png")
	else:
		background.texture = DB.texture("art/shop/market_background.png")
		background.modulate = Color("646476")
		game.texture_icon(background, DB.pose(DB.character_def(hero).art_group, "idle"), Vector2(56,90), 535)
	reset_content()
	result = Session.run_stats.duplicate(true)
	var quip: String = {
		"ashuo":"“别扶我，我在听地上有没有脚步声。”",
		"xuanyan":"“这场雨……就下我一个人头上？”"
	}.get(hero, "“先歇一会儿，等风小些再走。”")
	if use_outfit:
		quip = "“谁把地面修得这么结实？”" if hero == "ashuo" else "“刀没掉刃。脸倒是丢了。”"
	var legacy := not Session.supports_equipment()
	if legacy:
		Front.image(completion, DB.texture("art/boss_dialogue/paper_cloud.png"), Rect2(540,-102,775,894))
	var title := Front.image(completion, DB.texture("art/relight/defeat.png"), Rect2(708,89,434,145))
	title.name = "DefeatTitle"
	var chapter: String = DB.level_entry(result.level_id).title + "  ·  " + Session.character_name()
	Front.label(completion, chapter, Rect2(691,56,475,42), 26, Color("884025"), true, true)
	Front.label(completion, quip, Rect2(652,230,560,52), 27, Color("34251f"), true, true)
	var values := [Rules.format_time(result.seconds), str(result.max_combo), "%d 次" % result.deaths]
	for i in 3:
		var y := 285 + i * 69
		var strip := Brush.paint(completion, Rect2(659+i*7, y-15, 542-i*14, 85), Color("232026ea"))
		strip.flip_h = i == 1
		strip.rotation = [-0.009,0.009,-0.004][i]
		Front.label(completion, ["本局用时","最高连击","倒下次数"][i], Rect2(748,y-4,163,60), 31, Color("faefd8"), false, true)
		Front.label(completion, values[i], Rect2(933,y-5,172,62), 36, Color("ffda87"), true, true)
	var shop := Brush.new().setup(completion, "前往灯市", Rect2(688,527,224,72), game.show_shop, "FailureShop", true)
	shop.visible = not legacy
	Brush.new().setup(completion, "返回地图", Rect2(821 if legacy else 947,533,224,72), game.show_menu, "FailureMap").grab_focus()
	modulate.a = 0
	create_tween().tween_property(self,"modulate:a",1.0,0.22)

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
	if id == "level_03":
		Brush.new().setup(completion, "重看终章", Rect2(857,639,150,40), game.show_ending_comic, "ResultEndingComic", true)
	Brush.new().setup(completion, "评级规则", Rect2(1031,642,133,39), show_rules, "RatingRules")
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
	label("暂停、面板与对话不计时；续命后继续累计本次用时。",Vector2(282,410),18,Color("ffe2a6"),false,game.overlay)
	label("最高连击只作记录；各档条件需同时满足。",Vector2(282,444),18,Color("ffe2a6"),false,game.overlay)
	Brush.new().setup(game.overlay,"返回结算  Esc",Rect2(504,496,272,52),game.close_overlay,"CloseRules").grab_focus()

func show_save_error(message: String) -> void:
	kind = "save_error"
	reset_content()
	var cover = game.box(completion,Rect2(620,286,560,348),Color("432a17"))
	cover.add_theme_stylebox_override("panel",Art.frame(Color("603a20f5"),Color("d4a34f")))
	label("通关记录尚未保存",Vector2(653,315),30,Color("ffe17a"))
	label(message,Vector2(653,376),18,Color.WHITE)
	label("恢复写入后可重试，原有旅程仍保留。",Vector2(653,416),18,Color("ffe2b5"))
	var retry := Brush.new().setup(completion,"重试保存通关记录",Rect2(706,493,370,58),func():
		if is_instance_valid(game.level):
			game.level.finish_victory_cutscene(), "RetryVictorySave", true)
	retry.grab_focus()
