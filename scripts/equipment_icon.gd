extends TextureRect
## 原图保持不变：品质色只在轮廓外描边和扩散，不给整个矩形加光。
var item_id := ""
var display_side := 80.0
const GLOW = preload("res://scripts/equipment_glow.gdshader")

static func slot_name(slot: String) -> String:
	return {"weapon":"武器", "charm":"护符", "armor":"防具"}.get(slot, slot)

static func rarity_color(rarity: String) -> Color:
	match rarity:
		"common": return Color("67e884")
		"fine": return Color("ce83ff")
		"spirit": return Color("ffd45e")
	return Color("b8c7b6")

static func rarity_name(rarity: String) -> String:
	match rarity:
		"common": return "凡品"
		"fine": return "良品"
		"spirit": return "灵品"
	return "初始"

func _ready() -> void:
	var item: Dictionary = DB.items[item_id]
	var character_icons: Dictionary = item.get("character_icons", {})
	texture = DB.texture(character_icons.get(Session.character_id(), item.icon))
	flip_h = bool(item.get("icon_flip_h", false))
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	size = Vector2.ONE * display_side
	custom_minimum_size = size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rarity: String = item.get("rarity", "")
	if not rarity.is_empty():
		var mat = ShaderMaterial.new()
		mat.shader = GLOW
		mat.set_shader_parameter("rarity_color",rarity_color(rarity))
		mat.set_shader_parameter("line_width",1.8/display_side)
		mat.set_shader_parameter("glow_width",7.0/display_side)
		material = mat
