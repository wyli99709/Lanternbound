extends Node2D

signal finished
const Weapon = preload("res://scripts/held_weapon.gd")
var still := false
var body: Sprite2D
var dropped: Node2D
var backdrop: ShaderMaterial
var pose_index := 0
var age := 0.0
var elapsed_breath := 0.0

func _ready() -> void:
	var gear: Dictionary = Session.profile.equipped
	if not still:
		position = Vector2(640, 505)
		var shade := ColorRect.new()
		shade.position = -position
		shade.size = Vector2(1280, 720)
		backdrop = ShaderMaterial.new()
		backdrop.shader = preload("res://scripts/fall_backdrop.gdshader")
		shade.material = backdrop
		add_child(shade)
	var outfit: String = Session.character_id() if gear.armor == "travel_clothes" else gear.armor
	body = Sprite2D.new()
	body.texture = DB.texture("art/relight/fall_" + outfit + ".png")
	body.region_enabled = true
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	body.centered = false
	body.scale = Vector2.ONE * (424.0 / 724.0)
	set_pose(0)
	add_child(body)

	var fallback: Dictionary = Weapon.CANTIE_DAO if gear.weapon == "cantie_dao" else Weapon.REPAIR_STAFF
	var item: Dictionary = Weapon.definitions.items.get(gear.weapon, fallback)
	dropped = Node2D.new()
	var weapon := Sprite2D.new()
	weapon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	weapon.texture = Weapon.weapon_image(gear.weapon)
	weapon.centered = false
	dropped.add_child(weapon)
	# Keep long tassels and the lantern head inside the left page of the result scroll.
	var weapon_scale: float = {
		"returning_light_staff": 0.86, "mist_staff": 0.98, "bamboo_staff": 1.07,
		"songyan_dao": 1.16
	}.get(gear.weapon, 1.29)
	weapon.transform = Weapon.weapon_transform(item, Vector2.ZERO, Vector2.RIGHT.rotated(0.045), false, 1.0, weapon_scale)
	var rest := Vector2(-88, 65)
	dropped.position = rest
	add_child(dropped)
	if still:
		set_pose(2)
		set_process(false)
		return
	var tumble := create_tween()
	tumble.tween_interval(0.24)
	dropped.position = Vector2(58, -141)
	dropped.rotation = -0.64
	tumble.tween_property(dropped, "rotation", 0.0, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tumble.parallel().tween_property(dropped, "position", rest, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tumble.tween_property(dropped, "position:y", rest.y - 21.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tumble.tween_property(dropped, "position:y", rest.y, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var sequence := create_tween()
	sequence.tween_interval(0.43)
	sequence.tween_callback(func(): set_pose(1))
	sequence.tween_interval(0.32)
	sequence.tween_callback(func(): set_pose(2))
	sequence.tween_interval(1.12)
	sequence.tween_callback(finished.emit)

func set_pose(index: int) -> void:
	pose_index = index
	# The prone boots extend into the last gutter on the dawn armor sheet.
	var edges := [0, 724, 1392, 2172]
	var width: int = edges[index + 1] - edges[index]
	body.region_rect = Rect2(edges[index], 0, width, 724)
	body.offset = Vector2(-width * 0.5, -673 if Session.character_id() == "xuanyan" else -658)

func _process(delta: float) -> void:
	age += delta
	backdrop.set_shader_parameter("fade", smoothstep(0.0, 0.21, age))
	body.modulate.a = smoothstep(0.0, 0.14, age)
	dropped.modulate.a = body.modulate.a
	if pose_index == 0:
		body.position.x = 4.0 * sin(age * 33.0)
	elif pose_index == 1:
		body.position.x = 0
	else:
		elapsed_breath += delta
		body.position.y = -9.0 * sin(PI * minf(1.0, elapsed_breath / 0.17))
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.115))
	draw_circle(Vector2.ZERO, 218 if pose_index == 2 else 136, Color("10121a56"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	if still or pose_index != 2:
		return
	var breath := smoothstep(0.05, 1.07, elapsed_breath)
	var puff := Vector2(172 + 58 * breath, -49 - 114 * breath)
	for i in 4:
		var point := puff + Vector2(12 * sin(i * 1.9), i * 8)
		draw_circle(point, (23 - 4 * i) * sin(PI * breath), Color(1, 0.97, 0.91, 0.8 * (1.0 - breath)), true, -1, true)
