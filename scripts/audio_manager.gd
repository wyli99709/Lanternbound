extends Node
## Shared music and independent voice pools keep UI clicks alive during pause.
signal sfx_played(id: StringName)

const SOUNDS := {
	&"ui_click": preload("res://assets/audio/sfx/01.wav"),
	&"tidal_spin": preload("res://assets/audio/sfx2/08.wav"),
	&"dash": preload("res://assets/audio/sfx/03.wav"),
	&"step_left": preload("res://assets/audio/sfx/04.mp3"),
	&"step_right": preload("res://assets/audio/sfx/05.mp3"),
	&"jump": preload("res://assets/audio/sfx/06.wav"),
	&"land": preload("res://assets/audio/sfx/07.wav"),
	&"hit_1": preload("res://assets/audio/sfx/08.wav"),
	&"hit_2": preload("res://assets/audio/sfx/09.wav"),
	&"swing_1": preload("res://assets/audio/sfx/10.wav"),
	&"swing_2": preload("res://assets/audio/sfx/11.wav"),
	&"boss_charge": preload("res://assets/audio/sfx/12.wav"),
	&"hit_3": preload("res://assets/audio/sfx/13.wav"),
	&"swing_3": preload("res://assets/audio/sfx/14.wav"),
	&"wheel_catch": preload("res://assets/audio/sfx/15.wav"),
	&"lantern_wheel": preload("res://assets/audio/sfx/16.wav"),
	&"dragon_column_hit": preload("res://assets/audio/sfx2/01.wav"),
	&"dragon_wave_hit": preload("res://assets/audio/sfx2/02.wav"),
	&"dragon_jet_hit": preload("res://assets/audio/sfx2/03.wav"),
	&"boss_cast": preload("res://assets/audio/sfx2/04.wav"),
	&"boss_hit": preload("res://assets/audio/sfx2/05.wav"),
	&"boss_wisp_cast": preload("res://assets/audio/boss/wisp_summon.wav"),
	&"boss_mortar_fire": preload("res://assets/audio/boss/mortar_fire.wav"),
	&"boss_mortar_impact": preload("res://assets/audio/boss/mortar_impact.wav"),
	&"boss_slam_spikes": preload("res://assets/audio/boss/slam_spikes.wav"),
	&"dragon_column_cast": preload("res://assets/audio/sfx2/06.wav"),
	&"cooldown_ready": preload("res://assets/audio/sfx2/07.wav"),
	&"dragon_pearl_hit": preload("res://assets/audio/sfx2/09.wav"),
	&"dragon_dive_cast": preload("res://assets/audio/sfx2/10.wav"),
	&"dragon_jet_cast": preload("res://assets/audio/sfx2/11.wav"),
	&"dragon_pearl_cast": preload("res://assets/audio/sfx2/12.wav"),
	&"dragon_wave_cast": preload("res://assets/audio/sfx2/13.wav"),
	&"mob_hit": preload("res://assets/audio/sfx2/14.wav"),
	&"sunfall": preload("res://assets/audio/sfx/voice_f.wav"),
	&"golden_avatar": preload("res://assets/audio/sfx/voice_l_f.wav"),
	&"sunfall_cut": preload("res://assets/audio/sfx/sunfall_cut.wav"),
	&"avatar_summon": preload("res://assets/audio/sfx/avatar_summon.wav"),
	&"xy_j_1": preload("res://assets/audio/xuanyan/j_attack_1.wav"),
	&"xy_j_2": preload("res://assets/audio/xuanyan/j_attack_2.wav"),
	&"xy_j_3": preload("res://assets/audio/xuanyan/j_attack_3.wav"),
	&"xy_j_hit_light": preload("res://assets/audio/xuanyan/j_hit_light.wav"),
	&"xy_hit_heavy": preload("res://assets/audio/xuanyan/j_hit_heavy.wav"),
	&"xy_u_charge": preload("res://assets/audio/xuanyan/u_charge.wav"),
	&"xy_u_thrust": preload("res://assets/audio/xuanyan/u_thrust.wav"),
	&"xy_l_sprint": preload("res://assets/audio/xuanyan/l_sprint.wav"),
	&"xy_l_finisher": preload("res://assets/audio/xuanyan/l_finisher.wav"),
	&"xy_o_fall": preload("res://assets/audio/xuanyan/o_fall.wav"),
	&"xy_h_start": preload("res://assets/audio/xuanyan/h_start.wav"),
	&"xy_h_wave": preload("res://assets/audio/xuanyan/h_wave.wav"),
}
const MUSIC := {
	&"menu": preload("res://assets/audio/bgm/menu.mp3"),
	&"level_01": preload("res://assets/audio/bgm/level.mp3"),
	&"level_02": preload("res://assets/audio/bgm/level_02.mp3"),
	&"level_03": preload("res://assets/audio/bgm/level_03.mp3"),
}
var music_player: AudioStreamPlayer
var current_music: StringName = &""
var sfx_players: Array[AudioStreamPlayer] = []
var ui_players: Array[AudioStreamPlayer] = []
var next_sfx: int = 0
var next_ui: int = 0
var shutting_down := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for stream in SOUNDS.values():
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		elif stream is AudioStreamMP3:
			stream.loop = false
	music_player = make_player("Music", Node.PROCESS_MODE_ALWAYS)
	for i in 16:
		sfx_players.append(make_player("SFX", Node.PROCESS_MODE_PAUSABLE))
	for i in 4:
		ui_players.append(make_player("UI", Node.PROCESS_MODE_ALWAYS))
	get_tree().node_added.connect(_on_node_added)
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(quit_game)

func make_player(bus_name: StringName, processing: ProcessMode) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus_name
	player.process_mode = processing
	add_child(player)
	return player

func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(play_ui_click):
		node.pressed.connect(play_ui_click)

func play_ui_click() -> void:
	play_sfx(&"ui_click")

func play_sfx(id: StringName, pitch := 1.0) -> void:
	if shutting_down:
		return
	if not SOUNDS.has(id):
		push_warning("Unknown sound: " + id)
		return
	var is_ui := id == &"ui_click"
	if not is_ui and get_tree().paused:
		return
	var pool: Array[AudioStreamPlayer] = ui_players if is_ui else sfx_players
	var voice: AudioStreamPlayer
	for player in pool:
		if not player.playing:
			voice = player
			break
	if voice == null:
		voice = pool[next_ui if is_ui else next_sfx]
		if is_ui: next_ui = (next_ui + 1) % pool.size()
		else: next_sfx = (next_sfx + 1) % pool.size()
	voice.stream = SOUNDS[id]
	voice.pitch_scale = pitch
	voice.volume_db = -10.0 if id in [&"step_left", &"step_right"] else 0.0
	voice.play()
	sfx_played.emit(id)

func play_music(id: StringName) -> void:
	if shutting_down or (id == current_music and music_player.playing):
		return
	if not MUSIC.has(id):
		push_warning("Unknown music: " + id)
		return
	var stream := MUSIC[id].duplicate() as AudioStreamMP3
	stream.loop = true
	music_player.stream = stream
	current_music = id
	music_player.play()

func stop_sfx(id: StringName) -> void:
	if not SOUNDS.has(id):
		return
	var target: AudioStream = SOUNDS[id]
	for player in sfx_players + ui_players:
		if player.playing and player.stream == target:
			player.stop()

func stop_gameplay_sfx() -> void:
	for player in sfx_players:
		player.stop()

func quit_game(exit_code: int = 0) -> void:
	if shutting_down:
		return
	shutting_down = true
	var tree := get_tree()
	stop_all_playback()
	tree.paused = true
	DB.cancel_queued_resources()
	# The audio thread releases stopped streams after mixing. Use wall time even in fixed-FPS tests.
	var drain_ms := maxi(160, ceili(AudioServer.get_output_latency() * 2000.0))
	var deadline := Time.get_ticks_msec() + drain_ms
	while Time.get_ticks_msec() < deadline or DB.has_active_resource_loads():
		await tree.process_frame
	tree.quit(exit_code)

func stop_all_playback() -> void:
	for player in sfx_players + ui_players + [music_player]:
		player.stop()
		player.stream = null

func _exit_tree() -> void:
	stop_all_playback()
