extends Control
signal watched
signal departed
var game
var can_skip = false
var elapsed = 0.0
var page_index = -1
var completed = false
var departure_enabled = false
var data: Dictionary
var duration = 0.0
var painting: TextureRect
var hero: Sprite2D
var veil: Control
var heading: Label
var body: Label
var title: Label
var motto: Label
var status: Label
var skip_button: Button
var begin_button: Button
var retry_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	data = DB.read_json("opening")
	var group: String = DB.character_def(Session.character_id()).get("art_group", "hero")
	for page in data.pages: duration+=float(page.seconds)
	duration+=float(data.ending_seconds)
	painting = TextureRect.new()
	painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(painting)
	hero = Sprite2D.new()
	hero.texture = DB.pose(group,"idle")
	hero.centered = false
	var anchor = DB.art.actors[group].anchor_px
	hero.offset = -Vector2(anchor[0],anchor[1])
	hero.scale = Vector2.ONE*0.68
	hero.position = Vector2(365,510)
	hero.modulate = Color(1,0.96,0.87)
	add_child(hero)
	veil = Control.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.draw.connect(draw_foreground)
	add_child(veil)
	heading = game.text(self,"",Vector2(82,508),27,Color("f0cf8d"))
	var story_font = SystemFont.new()
	story_font.font_names = PackedStringArray(["KaiTi","STKaiti","楷体","Noto Serif CJK SC","Microsoft YaHei"])
	heading.add_theme_font_override("font",story_font)
	body = game.text(self,"",Vector2(82,557),22,Color("f4efdf"))
	body.size = Vector2(1110,104)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing",8)
	heading.add_theme_color_override("font_outline_color",Color("142a2a"))
	heading.add_theme_constant_override("outline_size",2)
	title = game.text(self,data.title,Vector2(0,236),70,Color("f3dfac"))
	title.add_theme_font_override("font",story_font)
	title.size = Vector2(1280,100)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color",Color("142c30"))
	title.add_theme_constant_override("outline_size",4)
	motto = game.text(self,data.motto,Vector2(0,341),22,Color("f1e9d2"))
	motto.size = Vector2(1280,44)
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motto.add_theme_color_override("font_outline_color",Color("153236"))
	motto.add_theme_constant_override("outline_size",3)
	status = game.text(self,"首次相遇，请随灯火走完这段故事。" if not can_skip else "归灯序章",Vector2(82,674),13,Color("bbc6b4"))
	skip_button = game.action_button(self,"跳过序章 · Esc",Vector2(1040,36),Vector2(180,42),request_skip,"quiet")
	skip_button.visible = can_skip
	skip_button.disabled = not can_skip
	begin_button = game.action_button(self,"执灯启程",Vector2(500,574),Vector2(280,54),request_departure,"primary")
	begin_button.visible = false
	retry_button = game.action_button(self,"重试保存观看记录",Vector2(460,640),Vector2(360,44),func():watched.emit(),"quiet")
	retry_button.visible = false
	refresh()

func _process(delta: float) -> void:
	if get_window().has_focus() or DisplayServer.get_name()=="headless": advance(delta)

func advance(delta: float) -> void:
	if not completed:
		elapsed = minf(duration,elapsed+maxf(0,delta))
		if elapsed>=duration:
			completed = true
			watched.emit()
	refresh()

func refresh() -> void:
	if data.is_empty(): return
	var local_time = elapsed
	var index = 0
	while index<data.pages.size()-1 and local_time>=float(data.pages[index].seconds):
		local_time-=float(data.pages[index].seconds)
		index+=1
	var ending = elapsed>=duration-float(data.ending_seconds)
	var page = data.pages[index]
	if index!=page_index:
		page_index = index
		painting.texture = DB.texture(page.art)
		var title_text: String = page.title
		var body_text: String = page.body
		if Session.character_id() == "shuangzhi":
			title_text = page.get("shuangzhi_title", title_text)
			body_text = page.get("shuangzhi_body", body_text)
		heading.text = ["一","二","三","四"][index]+"  /  "+title_text
		body.text = body_text.replace("{hero}", Session.character_name())
	var progress = clampf(local_time/float(page.seconds),0,1)
	painting.size = Vector2(1332,750)
	painting.position = Vector2(-26+sin(index*1.8)*progress*12,-15+progress*9)
	var fade = minf(1,local_time/0.85)
	if not ending: fade = minf(fade,(float(page.seconds)-local_time)/0.7)
	painting.modulate = Color(1,1,1,clampf(fade,0,1))
	hero.visible = index==2 and not ending
	hero.modulate.a = clampf((local_time-0.8)/1.0,0,1)
	hero.position.y = 510+sin(local_time*2)*1.2
	heading.visible = not ending
	body.visible = not ending
	body.visible_characters = maxi(0,int((local_time-1.1)*19))
	heading.modulate.a = clampf(local_time-0.4,0,1)
	body.modulate.a = clampf(local_time-0.8,0,1)
	title.visible = ending
	motto.visible = ending
	title.modulate.a = clampf((elapsed-(duration-data.ending_seconds))/1.1,0,1)
	motto.modulate.a = title.modulate.a
	begin_button.visible = completed
	begin_button.disabled = not departure_enabled
	skip_button.visible = can_skip and not completed
	veil.queue_redraw()

func authorize_departure() -> void:
	departure_enabled = true
	retry_button.visible = false
	status.text = "灯已在手，前路可行。"
	begin_button.disabled = false

func save_failed(message: String) -> void:
	status.text = message
	retry_button.visible = true

func request_skip() -> void:
	if can_skip: departed.emit()

func request_departure() -> void:
	if completed and departure_enabled: departed.emit()

func handle_key(event: InputEventKey) -> void:
	if not event.pressed or event.is_echo(): return
	if event.keycode==KEY_ESCAPE: request_skip()
	elif event.keycode in [KEY_ENTER,KEY_SPACE]: request_departure()

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("0a151c"))

func draw_foreground() -> void:
	veil.draw_polygon(PackedVector2Array([Vector2(0,410),Vector2(1280,410),Vector2(1280,720),Vector2(0,720)]),PackedColorArray([Color(0.015,0.035,0.04,0),Color(0.015,0.035,0.04,0),Color(0.015,0.035,0.04,0.96),Color(0.015,0.035,0.04,0.96)]))
	veil.draw_rect(Rect2(0,0,1280,22),Color(0.01,0.02,0.025,0.85))
	veil.draw_rect(Rect2(0,704,1280,16),Color(0.01,0.02,0.025,0.85))
	for i in 24:
		var p = Vector2(fposmod(i*157+sin(elapsed*0.3+i)*16,1280),fposmod(i*79-elapsed*(7+i%4),510))
		veil.draw_circle(p,1.2+i%3*0.5,Color(1,0.79,0.36,0.2+0.12*sin(elapsed+i)))
	for i in 4:
		veil.draw_circle(Vector2(1095+i*22,682),2.5,Color("e6bd70") if i<=page_index else Color("59695f"))
