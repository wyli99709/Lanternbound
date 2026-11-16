extends SceneTree
var game
var session
var checks = 0
var failures: Array = []

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/maze_opening"))
	call_deferred("run")

func check(ok: bool,label_: String) -> void:
	checks+=1
	print("OPENING ","PASS " if ok else "FAIL ",label_)
	if not ok: failures.append(label_)

func key(code: int) -> void:
	for pressed in [true,false]:
		var event = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame

func run() -> void:
	session = root.get_node("Session")
	session.presentation_path = "res://validation/maze_opening/test_presentation.json"
	var fresh = FileAccess.open(session.presentation_path,FileAccess.WRITE)
	fresh.store_string('{"opening_seen":false}')
	fresh.close()
	session.load_presentation()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.mode=="opening" and not session.opening_seen(),"first launch automatically enters unwatched opening")
	var view = game.opening_view
	view.set_process(false)
	check(not view.can_skip and not view.skip_button.visible,"first viewing exposes no skip control")
	view.request_skip()
	view.request_departure()
	await key(KEY_ESCAPE)
	await key(KEY_ENTER)
	await key(KEY_SPACE)
	check(game.mode=="opening" and not session.opening_seen(),"click-like skip requests, Escape, Enter and Space cannot bypass first viewing")
	view.advance(20)
	session.load_presentation()
	check(not session.opening_seen() and not view.completed,"partial viewing does not persist completion")
	# Simulate closing and launching again without touching the journey.
	game.queue_free()
	await process_frame
	await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.mode=="opening" and game.opening_view.elapsed<1,"interrupted first viewing restarts from the beginning")
	view = game.opening_view
	view.set_process(false)
	view.advance(view.duration-0.2)
	check(not session.opening_seen() and not view.begin_button.visible,"last title must also finish before departure")
	view.advance(0.3)
	check(session.opening_seen() and view.completed and view.departure_enabled,"complete playback records completion and enables departure")
	session.load_presentation()
	check(session.opening_seen(),"viewed state survives reloading its independent file")
	view.request_departure()
	await process_frame
	check(game.mode=="menu","completed first opening reaches the journey map")
	game.new_game()
	await process_frame
	check(game.mode=="opening" and game.opening_view.can_skip and game.opening_view.skip_button.visible,"a later new journey offers skip")
	check(session.opening_seen() and session.profile.level==1,"new journey resets progress but preserves viewed status")
	await key(KEY_ESCAPE)
	check(game.mode=="menu","later opening can be skipped with Escape")
	# A save error cannot silently unlock the first-view departure.
	session.presentation.opening_seen = false
	var correct_path = session.presentation_path
	session.presentation_path = "res://validation/maze_opening/missing_parent/presentation.json"
	game.show_opening(false)
	view = game.opening_view
	view.set_process(false)
	view.advance(view.duration)
	check(not view.departure_enabled and view.retry_button.visible and not session.opening_seen(),"failed viewed-state save leaves a clear retry and locked departure")
	session.presentation_path = correct_path
	view.watched.emit()
	check(view.departure_enabled and session.opening_seen(),"retry persists viewed state before departure")
	view.request_departure()
	await process_frame
	game.queue_free()
	await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.mode=="menu","subsequent launch goes directly to the menu")
	print("OPENING RESULT ",checks," checks; failures=",failures)
	root.get_node("GameAudio").quit_game(0 if failures.is_empty() else 1)
