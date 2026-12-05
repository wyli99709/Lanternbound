extends Control
## World is held still; this independent overlay animates the final-hit snapshots.
signal completed
const DURATION = 2.55
const SILHOUETTE = preload("res://scripts/finish_silhouette.gdshader")
const REVEAL = preload("res://scripts/finish_ink_reveal.gdshader")
const Petals = preload("res://scripts/finish_petals.gd")
var arena
var age = 0.0
var sent = false
var impact = Vector2(900,430)
var hero_ghost: Node2D
var boss_ghost: Node2D
var hero_origin = Vector2.ZERO
var boss_origin = Vector2.ZERO
var boss_petals: Node2D
var ink: TextureRect
var glyph: TextureRect

func _ready() -> void:
	name = "BossFinalBlow"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	impact = arena.get_canvas_transform()*arena.victory_boss_position+Vector2(0,-85)
	impact.x = clampf(impact.x,130,1150)
	impact.y = clampf(impact.y,190,580)
	hero_ghost = take_snapshot(arena.player,false)
	hero_origin = hero_ghost.position
	if is_instance_valid(arena.boss):
		boss_ghost = take_snapshot(arena.boss,true)
		boss_origin = boss_ghost.position
		arena.boss.hide()
	ink = painting("art/boss_finish/ink_sweep.png",Rect2(291,181,698,363))
	glyph = painting("art/boss_finish/kill_glyph.png",Rect2(454,147,372,372))
	GameAudio.play_sfx(&"sunfall_cut",0.82)
	GameAudio.play_sfx(&"hit_3",0.85)

func painting(path: String, at: Rect2) -> TextureRect:
	var image = TextureRect.new()
	image.texture = DB.texture(path)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.position = at.position
	image.size = at.size
	image.pivot_offset = at.size*0.5
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat = ShaderMaterial.new()
	mat.shader = REVEAL
	image.material = mat
	add_child(image)
	return image

func take_snapshot(actor, petal_body: bool) -> Node2D:
	var holder = Node2D.new()
	holder.position = actor.get_global_transform_with_canvas().origin
	add_child(holder)
	var source: Sprite2D = actor.sprite
	var texture: Texture2D = source.texture
	var outfit = source.get_node_or_null("EquippedArmor")
	if outfit != null and outfit.skin_texture != null:
		texture = outfit.skin_texture
	var body_ghost := copy_sprite(source,texture,holder,petal_body)
	var outfit_unarmed: bool = outfit != null and outfit.skin_texture != null and bool(outfit.pose_data.get("unarmed", true))
	if body_ghost != null and actor == arena.player and is_instance_valid(actor.held_weapon) and actor.held_weapon.weapon_erase_active and not outfit_unarmed:
		var mask = actor.held_weapon.body_material.get_shader_parameter("pose_mask")
		if mask != null:
			body_ghost.material.set_shader_parameter("erase_active",true)
			body_ghost.material.set_shader_parameter("pose_mask",mask)
	if actor == arena.player and is_instance_valid(actor.held_weapon) and actor.held_weapon.visible:
		copy_sprite(actor.held_weapon.weapon,actor.held_weapon.weapon.texture,holder,false)
	return holder

func copy_sprite(source: Sprite2D, texture: Texture2D, parent: Node2D, petal_body: bool) -> Sprite2D:
	if texture == null:
		return null
	var ghost = Sprite2D.new()
	ghost.texture = texture
	ghost.centered = source.centered
	ghost.offset = source.offset
	ghost.flip_h = source.flip_h
	ghost.flip_v = source.flip_v
	ghost.z_index = source.z_index
	# Retain the exact last-hit pose and on-screen position; the Boss never tips.
	ghost.transform = Transform2D(0,-parent.position)*source.get_global_transform_with_canvas()
	var mat = ShaderMaterial.new()
	mat.shader = SILHOUETTE
	ghost.material = mat
	parent.add_child(ghost)
	if petal_body:
		boss_petals = Petals.new()
		parent.add_child(boss_petals)
		var wind = -1.0 if parent.position.x > size.x*0.5 else 1.0
		boss_petals.setup(ghost,wind)
	return ghost

func _process(delta: float) -> void:
	age += delta
	var ink_p = smoothstep(0.10,0.42,age)
	var glyph_p = smoothstep(0.25,0.48,age)
	var fade = 1.0-smoothstep(1.25,1.72,age)
	ink.material.set_shader_parameter("reveal",ink_p)
	glyph.material.set_shader_parameter("reveal",glyph_p)
	glyph.material.set_shader_parameter("glint",maxf(0.0,1.0-absf(age-0.45)*10.0))
	ink.scale = Vector2.ONE*lerpf(0.80,1.03,ink_p)
	ink.modulate.a = fade
	glyph.scale = Vector2.ONE*lerpf(1.28,1.0,glyph_p)
	glyph.position = Vector2(454,147)+Vector2(sin(age*83),cos(age*67))*exp(-maxf(0,age-0.30)*12)*3
	glyph.modulate.a = fade
	if is_instance_valid(hero_ghost):
		hero_ghost.position = hero_origin+Vector2(float(arena.player.facing)*sin(clampf(age/0.62,0,1)*PI)*25,0)
		hero_ghost.modulate.a = smoothstep(0.02,0.12,age)*(1.0-smoothstep(2.05,2.42,age))
	if is_instance_valid(boss_petals):
		boss_petals.advance(age)
	queue_redraw()
	if age >= DURATION and not sent:
		sent = true
		completed.emit()

func _draw() -> void:
	var black = smoothstep(0.015,0.09,age)*(1.0-smoothstep(2.12,2.53,age))
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.005,0.008,0.011,black))
	var flash = maxf(0,1.0-age/0.075)*0.82
	if flash > 0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,0.98,0.88,flash))
	var burst = 1.0-smoothstep(0.30,0.86,age)
	if age > 0.10 and burst > 0:
		var slash = smoothstep(0.10,0.26,age)
		var axis = Vector2(0.78,-0.62)
		draw_line(impact-axis*140,impact+axis*210*slash,Color(1,0.89,0.57,0.18*burst),25*burst,true)
		draw_line(impact-axis*140,impact+axis*210*slash,Color(1,0.97,0.84,burst),4*burst,true)
	for i in 38:
		var t = clampf((age-0.25)/1.35,0,1)
		var angle = float(i)*2.39996
		var ray = Vector2(cos(angle),sin(angle))
		var travel = (24+float(i%9)*12)*sqrt(t)
		var pos = impact+ray*travel+Vector2(0,t*t*60)
		var alpha = sin(t*PI)*(1.0-t)
		draw_line(pos,pos-ray*(4+i%5)*alpha,Color(1,0.92,0.65,alpha),1.2+i%2,true)
