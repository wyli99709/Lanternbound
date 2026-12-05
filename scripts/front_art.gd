extends RefCounted
## Shared front-end artwork and lettering. No save data is stored in the views.
static var _data: Dictionary = {}
static var _heading: SystemFont
static var _brush: SystemFont

static func release_fonts() -> void:
	_heading = null
	_brush = null
	_data.clear()

static func data() -> Dictionary:
	if _data.is_empty():
		_data = DB.read_json("front_ui")
	return _data

static func heading_font() -> Font:
	if _heading == null:
		_heading = SystemFont.new()
		_heading.font_names = PackedStringArray(["KaiTi","STKaiti","楷体","Noto Serif CJK SC","Microsoft YaHei"])
	return _heading

static func brush_font() -> Font:
	if _brush == null:
		_brush = SystemFont.new()
		_brush.font_names = PackedStringArray(["STXingkai","华文行楷","STXinwei","KaiTi","Microsoft YaHei"])
	return _brush

static func region(source: Texture2D, values: Array) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = source
	atlas.region = Rect2(float(values[0]),float(values[1]),float(values[2]),float(values[3]))
	atlas.filter_clip = true
	return atlas

static func texture(id: String) -> Texture2D:
	var entry: Dictionary = data().assets[id]
	var source: Texture2D = DB.texture(entry.path)
	return region(source,entry.region) if entry.has("region") else source

static func portrait(id: String) -> Texture2D:
	var entries: Dictionary = data().characters
	if entries.has(id):
		return region(texture("travelers"),entries[id].region)
	return DB.pose(DB.character_def(id).art_group,"idle")

static func cloud(state: int) -> Texture2D:
	return region(texture("clouds"),data().cloud_regions[clampi(state,0,2)])

static func image(parent: Node, art: Texture2D, rect: Rect2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = art
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.position = rect.position
	view.size = rect.size
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(view)
	return view

static func shade_material(desaturation: float, brightness: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/front_desaturate.gdshader")
	material.set_shader_parameter("desaturation",desaturation)
	material.set_shader_parameter("brightness",brightness)
	return material

static func backdrop(parent: Node, brightness: float = 0.5, desaturation: float = 0.0) -> TextureRect:
	var view := image(parent,texture("backdrop"),Rect2(0,0,1280,720))
	view.material = shade_material(desaturation,brightness)
	return view

static func label(parent: Node, value: String, rect: Rect2, font_size: int, color: Color, centered: bool = false, brush: bool = false) -> Label:
	var view := Label.new()
	view.text = value
	view.position = rect.position
	view.size = rect.size
	view.clip_text = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_theme_font_override("font",brush_font() if brush else heading_font())
	view.add_theme_font_size_override("font_size",font_size)
	view.add_theme_color_override("font_color",color)
	if centered:
		view.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(view)
	return view

static func button(parent: Node, caption: String, rect: Rect2, callback: Callable, kind: String = "link", color: Color = Color("eed8a7")) -> Button:
	# Runtime load avoids a cyclic preload with the button's shared artwork helper.
	var view = load("res://scripts/front_button.gd").new()
	view.text = caption
	view.kind = kind
	view.ink = color
	view.position = rect.position
	view.size = rect.size
	view.pressed.connect(callback)
	parent.add_child(view)
	return view

static func empty_button_styles(view: Button) -> void:
	view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	view.clip_text = true
	for state in ["normal","hover","pressed","disabled","focus"]:
		view.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color","font_outline_color"]:
		view.add_theme_color_override(state,Color.TRANSPARENT)
	view.add_theme_constant_override("outline_size",0)

static func shadow(view: Label, amount: int = 2) -> void:
	view.add_theme_color_override("font_shadow_color",Color("122426"))
	view.add_theme_constant_override("shadow_offset_x",1)
	view.add_theme_constant_override("shadow_offset_y",2)
	view.add_theme_color_override("font_outline_color",Color("20302b"))
	view.add_theme_constant_override("outline_size",amount)

static func local_timestamp(value: String) -> String:
	var unix := Time.get_unix_time_from_datetime_string(value.trim_suffix("Z"))
	var stamp := Time.get_datetime_dict_from_unix_time(unix + int(Time.get_time_zone_from_system().bias) * 60)
	return "%d/%02d/%02d  %02d:%02d" % [stamp.year,stamp.month,stamp.day,stamp.hour,stamp.minute]
