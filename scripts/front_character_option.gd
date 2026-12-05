extends Button
const Art = preload("res://scripts/front_art.gd")
signal chosen(character_id: String)
var character_id := "ashuo"
var selected := false
var mouse_press_started_here := false
var mouse_selected := false
var glow := 0.0
var portrait: TextureRect
var tint: ShaderMaterial
var selected_label: Label

func _ready() -> void:
	name = "Choose_" + character_id
	size = Vector2(468,432)
	Art.empty_button_styles(self)
	var entry: Dictionary = DB.character_def(character_id)
	text = "选择" + str(entry.display_name)
	portrait = Art.image(self,Art.portrait(character_id),Rect2(76,-9,360,360))
	portrait.flip_h = bool(Art.data().characters.get(character_id,{}).get("flip",false))
	tint = Art.shade_material(1.0,0.78)
	portrait.material = tint
	var who := str(entry.display_name)
	Art.label(self,"\n".join(who.split("",false)),Rect2(12,22,68,165),59,Color("f2dbac"),true,true)
	Art.label(self,str(entry.selection_label),Rect2(10,185,100,53),16,Color("c5ba9e"),true)
	var title: String = Art.data().characters.get(character_id,{}).get("title",entry.selection_label)
	Art.label(self,title,Rect2(91,380,282,36),26,Color("e4d3b0"),true)
	selected_label = Art.label(self,"已选",Rect2(380,383,68,30),17,Color("f5cd79"),true)
	gui_input.connect(_track_mouse_click)
	pressed.connect(func(): chosen.emit(character_id))
	focus_entered.connect(func(): chosen.emit(character_id))
	set_selected(selected)

func set_selected(value: bool) -> void:
	selected = value
	if not selected:
		mouse_selected = false
	if selected_label != null:
		selected_label.visible = selected
	queue_redraw()

func _track_mouse_click(event: InputEvent) -> void:
	var mouse_event := event as InputEventMouseButton
	if mouse_event == null or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	var inside := Rect2(Vector2.ZERO, size).has_point(mouse_event.position)
	if mouse_event.pressed:
		mouse_press_started_here = inside
		return
	if mouse_press_started_here and inside:
		mouse_selected = true
	mouse_press_started_here = false

func _process(delta: float) -> void:
	var lit := is_hovered() or (selected and mouse_selected)
	glow = move_toward(glow,1.0 if lit else 0.0,delta*6.0)
	tint.set_shader_parameter("desaturation",1.0-glow)
	tint.set_shader_parameter("brightness",lerpf(0.73,1.0,glow))
	queue_redraw()

func _draw() -> void:
	var state := 0
	if selected and (mouse_selected or is_hovered()):
		state = 2
	elif is_hovered():
		state = 1
	draw_texture_rect(Art.cloud(state),Rect2(24,290,420,94),false)
