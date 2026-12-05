extends Button
const Art = preload("res://scripts/front_art.gd")
var kind := "link"
var art_id := ""
var ink := Color("eed8a7")
var font_size := 22
var hover_amount := 0.0
var artwork: Texture2D
var hover_material: ShaderMaterial

func _ready() -> void:
	Art.empty_button_styles(self)
	if not art_id.is_empty():
		artwork = Art.texture(art_id)
	if art_id == "start":
		# The initial keyboard focus must not look like a mouse hover.
		hover_material = Art.shade_material(1.0,0.58)
		material = hover_material

func _process(delta: float) -> void:
	var highlighted := is_hovered() or (art_id != "start" and has_focus())
	hover_amount = move_toward(hover_amount,1.0 if not disabled and highlighted else 0.0,delta*7.0)
	if hover_material != null:
		hover_material.set_shader_parameter("desaturation",1.0-hover_amount)
		var brightness := lerpf(0.58,1.08,hover_amount)
		hover_material.set_shader_parameter("brightness",brightness*0.65 if disabled else brightness)
	queue_redraw()

func _draw() -> void:
	var offset := Vector2(0,2 if button_pressed else -2.0 * hover_amount)
	if artwork != null:
		var tint := Color(1.0+hover_amount*0.1,1.0+hover_amount*0.07,1.0,1.0)
		if disabled:
			tint = Color(0.65,0.65,0.65,0.75)
		draw_texture_rect(artwork,Rect2(offset,size),false,tint)
		return
	var color := ink.lerp(Color("ffe3a1"),hover_amount*0.65)
	if disabled:
		color.a *= 0.36
	if kind == "ink":
		var w := size.x
		var h := size.y
		var outline := PackedVector2Array([Vector2(1,h*0.39),Vector2(12,h*0.20),Vector2(w*0.19,h*0.15),Vector2(w*0.33,h*0.08),Vector2(w*0.52,h*0.15),Vector2(w*0.78,h*0.10),Vector2(w-14,h*0.20),Vector2(w-1,h*0.48),Vector2(w-10,h*0.78),Vector2(w*0.79,h*0.83),Vector2(w*0.65,h*0.91),Vector2(w*0.45,h*0.83),Vector2(w*0.19,h*0.89),Vector2(12,h*0.78)])
		for i in outline.size(): outline[i] += offset
		draw_colored_polygon(outline,Color("d1ac69").lerp(Color("f1ce88"),hover_amount))
		var border := outline.duplicate()
		border.append(outline[0])
		draw_polyline(border,Color("443421"),2.0,true)
		color = Color("3f3324")
	var font: Font = Art.brush_font() if kind == "ink" else Art.heading_font()
	var length := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var point := Vector2((size.x-length)*0.5,(size.y+font.get_ascent(font_size)-font.get_descent(font_size))*0.5)+offset
	if kind == "link" and color.get_luminance() > 0.45:
		draw_string_outline(font,point,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,2,Color("14282d"))
	draw_string(font,point,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
	if hover_amount > 0.01 and not disabled and kind != "ink":
		var half := minf(size.x*0.36,length*0.5)
		var y := size.y-4
		draw_line(Vector2(size.x*0.5-half,y),Vector2(size.x*0.5+half,y),Color(color,hover_amount*0.8),1.5,true)
		draw_circle(Vector2(size.x*0.5-half-7,y),2.1,Color(color,hover_amount*0.8))
