extends Control
const Rules = preload("res://scripts/journey_rules.gd")
const Art = preload("res://scripts/journey_ui_art.gd")
const INK = Color("492b16")
const MUTED = Color("77502d")
const GOLD = Color("ffe477")
var game
var page = "tasks"
var selected = "level_01"
var category = "行旅"
var rewards_tab = false
var notice = ""
var artifacts: Array = []
var background: TextureRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rebuild()

func label(value: String, at: Vector2, font_size: int = 18, color: Color = INK, width: float = 0, parent: Node = self) -> Label:
	var node = Label.new()
	node.position = at
	node.text = value
	node.add_theme_font_override("font",Art.font())
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",color)
	if color.get_luminance() > 0.55:
		node.add_theme_color_override("font_outline_color",Color("442917"))
		node.add_theme_constant_override("outline_size",2)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		node.custom_minimum_size.x = width
		node.size = Vector2(width,0)
	parent.add_child(node)
	return node

func button(caption: String, at: Vector2, dims: Vector2, callback: Callable, primary: bool = false, disabled: bool = false, parent: Node = self) -> Button:
	var node = game.button(parent,caption,at,dims,callback,disabled)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var fill = Color("e9ad39") if primary else Color("bc8849")
		if state in ["hover","focus"]:
			fill = Color("ffcc52") if primary else Color("d4a05d")
		if state == "pressed":
			fill = Color("b67b24")
		if state == "disabled":
			fill = Color("a89a7e")
		var plate = Art.frame(fill)
		plate.set_border_width(SIDE_BOTTOM,3)
		node.add_theme_stylebox_override(state,plate)
	node.add_theme_font_override("font",Art.font())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		node.add_theme_color_override(state,Color("fff4d4"))
	node.add_theme_color_override("font_disabled_color",Color("ddd0b8"))
	node.add_theme_color_override("font_outline_color",Color("51321d"))
	node.add_theme_constant_override("outline_size",2)
	node.add_theme_font_size_override("font_size",19 if dims.y >= 40 else 16)
	return node

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	artifacts.clear()
	Session.ensure_journey_progress()
	background = TextureRect.new()
	background.name = "DedicatedBackground"
	background.texture = DB.texture(Art.ROOT+("tasks_page.png" if page == "tasks" else "achievements_page.png"))
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var purse = game.box(self,Rect2(1029,83,127,37),Color("694124d9"))
	purse.add_theme_stylebox_override("panel",Art.frame(Color("694124e8"),Color("dab15f")))
	game.icon(purse,"spirit_sand",Vector2(7,5),27)
	label(str(Session.profile.materials.spirit_sand),Vector2(42,4),20,GOLD,0,purse)
	var close = button("×",Vector2(1163,45),Vector2(47,43),game.close_overlay,true)
	close.name = "CloseJourneyPage"
	close.add_theme_font_size_override("font_size",32)
	close.add_theme_color_override("font_color",Color("ff5030"))
	close.add_theme_constant_override("outline_size",3)
	if page == "tasks":
		tasks()
	else:
		achievements()
	if not notice.is_empty():
		var toast = game.box(self,Rect2(360,664,664,37),Color("674023"))
		toast.add_theme_stylebox_override("panel",Art.frame(Color("674023"),Color("deb569")))
		label(notice,Vector2(13,6),15,Color("fff0c6"),635,toast)

func tasks() -> void:
	label("主线任务 · " + Session.character_name(),Vector2(146,165),23)
	label("选择任务，查看目标与奖励",Vector2(147,205),16,MUTED)
	for i in Rules.data().chapters.size():
		var entry = Rules.data().chapters[i]
		var id: String = entry.id
		var state = "已领取" if Session.quest_claimed(id) else ("可领取" if Session.has_cleared(id) else ("进行中" if DB.level_unlocked(id,Session.profile) else "未解锁"))
		var nav = button("第%d章  %s\n%s" % [i+1,entry.title,state],Vector2(146,246+i*88),Vector2(329,73),func():
			selected = id
			notice = ""
			rebuild(),id == selected)
		nav.name = "Task_" + id
	label("三灯归藏  %d / 3" % Session.lamp_count(),Vector2(147,515),15)
	for i in 3:
		var entry = Rules.data().chapters[i]
		var lamp = preload("res://scripts/lantern_art.gd").new()
		lamp.index = i
		lamp.side = 55
		lamp.position = Vector2(205+i*104,577)
		lamp.lit = Session.has_lamp(entry.id)
		add_child(lamp)
		artifacts.append(lamp)
		label(entry.lamp,Vector2(181+i*104,601),12)
	var current = Rules.chapter(selected)
	var unlocked = DB.level_unlocked(selected,Session.profile)
	var cleared = Session.has_cleared(selected)
	var claimed = Session.quest_claimed(selected)
	label("第%d章 · %s" % [int(selected.trim_prefix("level_")),DB.level_entry(selected).title],Vector2(561,165),16,MUTED)
	label(current.title,Vector2(561,202),31)
	label(str(current.intro).replace("{hero}", Session.character_name()),Vector2(562,251),20,INK,550)
	label("任务目标",Vector2(561,354),21)
	label(current.objective + ("  1 / 1" if cleared else "  0 / 1"),Vector2(562,389),19,INK,550)
	label("任务奖励",Vector2(561,448),21)
	game.texture_icon(self,DB.texture(preload("res://scripts/lantern_art.gd").PATHS[int(selected.trim_prefix("level_"))-1]),Vector2(561,482),64)
	label(current.lamp + " ×1",Vector2(639,495),20)
	game.icon(self,"spirit_sand",Vector2(862,495),29)
	label("灵砂 +%d" % int(current.reward_sand),Vector2(903,494),22)
	if cleared and not claimed:
		var claim = button("领取奖励 · 归藏灯火" if not Session.has_lamp(selected) else "补领任务灵砂",Vector2(561,565),Vector2(551,47),claim_task,true)
		claim.name = "ClaimTask"
	elif claimed:
		button("奖励已领取",Vector2(561,565),Vector2(551,47),func():pass,false,true)
	else:
		button("前往 · " + DB.level_entry(selected).title if unlocked else "完成上一章后解锁",Vector2(561,565),Vector2(551,47),func():game.start_run(selected),true,not unlocked)
	if cleared:
		button("再次挑战",Vector2(561,624),Vector2(165,33),func():game.start_run(selected))
		if selected == "level_03":
			var replay = button("观看终章",Vector2(746,624),Vector2(165,33),game.show_ending_comic)
			replay.name = "TaskEndingComic"
	else:
		var tip: String = current.get("tactics", {}).get(Session.character_id(), "通关解锁下一章 · 领取后灯火归藏")
		label(tip,Vector2(562,632),15,MUTED,550)

func claim_task() -> void:
	var had_lamp = Session.has_lamp(selected)
	if Session.claim_quest(selected):
		if not had_lamp:
			game.show_lantern_reward(selected)
		else:
			notice = "任务灵砂已领取，原有归藏灯火保留。"
			rebuild()
	else:
		notice = Session.save_error if not Session.save_error.is_empty() else "任务尚未完成，或奖励已领取。"
		rebuild()

func achievements() -> void:
	button("成就",Vector2(824,148),Vector2(137,37),func():
		rewards_tab = false
		rebuild(),not rewards_tab)
	button("点数奖励",Vector2(976,148),Vector2(151,37),func():
		rewards_tab = true
		rebuild(),rewards_tab)
	for i in 4:
		var value: String = ["行旅","战斗","成长","收藏"][i]
		button(value,Vector2(147,231+i*66),Vector2(207,53),func():
			category = value
			rewards_tab = false
			rebuild(),category == value and not rewards_tab)
	label("%s · 成就记录\n达成后领取成就点" % Session.character_name(),Vector2(149,511),15,MUTED,205)
	var progress = ProgressBar.new()
	progress.position = Vector2(414,596)
	progress.size = Vector2(731,23)
	progress.max_value = 180
	progress.value = Session.achievement_points()
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	var fill = Art.frame(Color("c98a23"),Color("b27416"))
	fill.set_border_width_all(0)
	progress.add_theme_stylebox_override("fill",fill)
	add_child(progress)
	var score = label("已获成就点  %d / 180" % Session.achievement_points(),Vector2(431,592),19,Color.WHITE)
	score.size = Vector2(697,30)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if rewards_tab:
		milestones()
		return
	var scroll = ScrollContainer.new()
	scroll.name = "AchievementList"
	scroll.position = Vector2(420,215)
	scroll.size = Vector2(720,338)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",9)
	scroll.add_child(list)
	for entry in Rules.data().achievements:
		if entry.category != category:
			continue
		var claimed = entry.id in Session.profile.journey_progress.achievement_claims
		var ready = Session.achievement_ready(entry)
		var unavailable: bool = not Session.achievement_available(entry)
		var row = Panel.new()
		row.custom_minimum_size = Vector2(697,98)
		row.add_theme_stylebox_override("panel",Art.frame(Color("a7753ec9"),Color("805127")))
		list.add_child(row)
		label(entry.title,Vector2(16,9),22,GOLD,0,row)
		label(Session.achievement_description(entry),Vector2(17,49),16,Color.WHITE,465,row)
		game.texture_icon(row,Art.medal(),Vector2(512,7),37)
		label(str(int(entry.points)),Vector2(561,10),22,GOLD,0,row)
		var id: String = entry.id
		var caption := "尚待开放" if unavailable else "未达成"
		var claim = button("已领取" if claimed else ("领取" if ready else caption),Vector2(520,55),Vector2(152,32),func():
			if Session.claim_achievement(id):
				notice = "成就点已记入。"
			else:
				notice = Session.save_error
			rebuild(),ready and not claimed,claimed or not ready,row)
		claim.name = "ClaimAchievement_" + id

func milestones() -> void:
	for i in Rules.data().milestones.size():
		var entry = Rules.data().milestones[i]
		var points = int(entry.points)
		var claimed = str(points) in Session.profile.journey_progress.milestone_claims
		var ready = Session.achievement_points() >= points
		var row = game.box(self,Rect2(421,228+i*106,711,93),Color("a7753ec9"))
		row.add_theme_stylebox_override("panel",Art.frame(Color("a7753ec9"),Color("805127")))
		label("累计 %d 成就点" % points,Vector2(19,10),24,GOLD,0,row)
		label("%d / %d 点" % [mini(Session.achievement_points(),points),points],Vector2(20,52),16,Color.WHITE,0,row)
		game.icon(row,"spirit_sand",Vector2(294,29),30)
		label("灵砂 +%d" % int(entry.sand),Vector2(337,30),22,GOLD,0,row)
		var claim = button("已领取" if claimed else ("领取奖励" if ready else "点数不足"),Vector2(521,27),Vector2(166,40),func():
			if Session.claim_milestone(points):
				notice = "阶段灵砂已领取。"
			else:
				notice = Session.save_error
			rebuild(),ready and not claimed,claimed or not ready,row)
		claim.name = "ClaimMilestone_%d" % points
