extends Node
var game

func shot(file: String) -> void:
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://validation/sea/"+file+".png")

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var level = game.level
	level.player.position = Vector2(320,620)
	await get_tree().create_timer(0.3).timeout
	for enemy in level.living: enemy.set_physics_process(false)
	await shot("battle")
	level.player.try_skill("tidal_spin")
	await get_tree().create_timer(0.24).timeout
	level.player.set_physics_process(false)
	await shot("spin")
	level.player.set_physics_process(true)
	game.open_skills()
	await shot("skills")
	game.close_overlay()
	level.player.clear_action()
	level.player.pose("idle")
	level.player.position = Vector2(3500,580)
	level.player.set_physics_process(false)
	level.active = {"id":"capture"}
	await get_tree().create_timer(0.8).timeout
	await shot("cliffs")
	for enemy in level.living: enemy.queue_free()
	level.living.clear()
	level.clear_gates()
	level.player.position = Vector2(14780,620)
	level.camera.position = Vector2(14900,360)
	level.boss = level.spawn_sea_enemy("dragon",Vector2(15180,620))
	level.boss.set_physics_process(false)
	level.boss.begin_move("columns",1.5)
	await shot("boss")
	level.set_physics_process(false)
	level.camera.position = Vector2(14900,360)
	level.boss.take_damage(100000)
	await get_tree().create_timer(3.1).timeout
	await shot("gold_portal")
	level.player.position = level.exit_portal.position+Vector2(-30,-2)
	await get_tree().create_timer(0.2).timeout
	var enter = InputEventKey.new()
	enter.keycode = KEY_W
	enter.physical_keycode = KEY_W
	enter.pressed = true
	Input.parse_input_event(enter)
	await get_tree().process_frame
	var released = enter.duplicate()
	released.pressed = false
	Input.parse_input_event(released)
	await get_tree().create_timer(0.4).timeout
	await shot("clear")
	game.show_menu()
	await shot("map")
	GameAudio.quit_game()
