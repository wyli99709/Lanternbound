extends RefCounted
## Dedicated raster art and a bold sans-serif face for the journey interfaces.
const ROOT = "art/ui_journey_v2/"
static var ui_font: SystemFont
static var number_font: SystemFont

static func font(numbers: bool = false) -> Font:
	if ui_font == null:
		ui_font = SystemFont.new()
		ui_font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","sans-serif"])
		ui_font.font_weight = 700
		number_font = SystemFont.new()
		number_font.font_names = PackedStringArray(["Arial","Microsoft YaHei UI","sans-serif"])
		number_font.font_weight = 700
	return number_font if numbers else ui_font

static func frame(fill: Color, border: Color = Color("57321b")) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.shadow_color = Color("2f1c1466")
	style.shadow_size = 2
	style.shadow_offset = Vector2(0,2)
	return style

static func medal() -> AtlasTexture:
	var texture = AtlasTexture.new()
	texture.atlas = DB.texture(ROOT+"achievements_button.png")
	texture.region = Rect2(28,5,770,790)
	texture.filter_clip = true
	return texture
