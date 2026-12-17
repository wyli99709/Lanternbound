extends Node

var combat: Dictionary
var growth: Dictionary
var equipment: Dictionary
var level: Dictionary
var registry: Dictionary
var characters: Dictionary
var ranged_combat: Dictionary
var ranged_animation: Dictionary
var xuanyan_combat: Dictionary
var xuanyan_animation: Dictionary
var art: Dictionary
var enemies: Dictionary = {}
var items: Dictionary = {}
var textures: Dictionary = {}
var level_data: Dictionary = {}
var resources: Dictionary = {}
var resource_queue: Array[String] = []
var code_queue: Array[String] = []
var loading_resources: Dictionary = {}
var failed_resources: Dictionary = {}
var code_thread := Thread.new()
var loading_code := ""
const SIMULTANEOUS_LOADS := 4

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	combat = read_json("combat")
	growth = read_json("progression")
	equipment = read_json("equipment")
	select_level("level_01")
	registry = read_json("level_registry")
	characters = read_json("character_registry").characters
	ranged_combat = read_json("shuangzhi_combat")
	ranged_animation = read_json("shuangzhi_animation")
	xuanyan_combat = read_json("xuanyan_combat")
	xuanyan_animation = read_json("xuanyan_animation")
	art = JSON.parse_string(FileAccess.get_file_as_string("res://assets/asset_manifest.json"))
	for e in read_json("enemies").enemies:
		enemies[e.id] = e
	for item in equipment.items:
		items[item.id] = item
	var keys = {"move_left":[KEY_A, KEY_LEFT], "move_right":[KEY_D, KEY_RIGHT], "jump":[KEY_K], "attack":[KEY_J], "dash":[KEY_U], "lantern_wheel":[KEY_I], "tidal_spin":[KEY_O], "sunfall":[KEY_L], "golden_avatar":[KEY_H], "heal":[KEY_E], "interact":[KEY_F], "character_panel":[KEY_C], "bag":[KEY_B], "skills":[KEY_V], "victory_exit":[KEY_W], "pause":[KEY_ESCAPE]}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for key in keys[action]:
			var event = InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)

func select_level(id: String) -> void:
	level = level_config(id)

func level_config(id: String) -> Dictionary:
	if not level_data.has(id):
		level_data[id] = read_json(id)
	return level_data[id]

func read_json(id: String) -> Dictionary:
	var value = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + id + ".json"))
	assert(value is Dictionary, "Invalid content: " + id)
	return value

func texture(path: String) -> Texture2D:
	var key := resource_path(path)
	if textures.has(key):
		return textures[key]
	return resource(key) as Texture2D

func resource_path(path: String) -> String:
	return path if path.begins_with("res://") else "res://" + path

func resource(path: String) -> Resource:
	var key := resource_path(path)
	if textures.has(key):
		return textures[key]
	if resources.has(key):
		return resources[key]
	var result: Resource
	if key == loading_code:
		return collect_code()
	elif loading_resources.has(key):
		result = ResourceLoader.load_threaded_get(key)
		loading_resources.erase(key)
	else:
		result = ResourceLoader.load(key)
	cache_resource(key, result)
	return result

func cache_resource(path: String, value: Resource) -> void:
	if value == null:
		failed_resources[path] = true
		return
	failed_resources.erase(path)
	if value is Texture2D:
		textures[path] = value
	else:
		resources[path] = value

## A new destination replaces work that has not started. Existing requests are
## collected normally and can be reused if the player returns to that chapter.
func prefetch(paths: Array[String]) -> void:
	cancel_queued_resources()
	var queued: Dictionary = {}
	for path in paths:
		var key := resource_path(path)
		if textures.has(key) or resources.has(key) or loading_resources.has(key) or key == loading_code or queued.has(key):
			continue
		failed_resources.erase(key)
		if key.get_extension() in ["tscn", "scn", "gd", "gdc", "tres", "res"]:
			code_queue.append(key)
		else:
			resource_queue.append(key)
		queued[key] = true
	update_loader_processing()

func resources_pending(paths: Array[String]) -> bool:
	for path in paths:
		var key := resource_path(path)
		if not textures.has(key) and not resources.has(key) and not failed_resources.has(key):
			return true
	return false

func failed_resource(paths: Array[String]) -> String:
	for path in paths:
		if failed_resources.has(resource_path(path)):
			return path
	return ""

func cancel_queued_resources() -> void:
	resource_queue.clear()
	code_queue.clear()

func has_active_resource_loads() -> bool:
	return not loading_resources.is_empty() or not loading_code.is_empty()

func update_loader_processing() -> void:
	set_process(has_active_resource_loads() or not resource_queue.is_empty() or not code_queue.is_empty())

static func load_code(path: String) -> Resource:
	# A plain thread keeps nested GDScript preloads out of the 4.7 worker-pool leak (Godot #120661).
	return ResourceLoader.load(path)

func collect_code() -> Resource:
	var result := code_thread.wait_to_finish() as Resource
	cache_resource(loading_code, result)
	loading_code = ""
	return result

func _process(_delta: float) -> void:
	if not loading_code.is_empty() and not code_thread.is_alive():
		collect_code()
	while loading_code.is_empty() and not code_queue.is_empty():
		var path: String = code_queue.pop_front()
		if resources.has(path):
			continue
		if code_thread.start(load_code.bind(path)) == OK:
			loading_code = path
		else:
			failed_resources[path] = true
	for path in loading_resources.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		loading_resources.erase(path)
		if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			failed_resources[path] = true
		else:
			cache_resource(path, ResourceLoader.load_threaded_get(path))
	while loading_resources.size() < SIMULTANEOUS_LOADS and not resource_queue.is_empty():
		var path: String = resource_queue.pop_front()
		if textures.has(path) or resources.has(path):
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			loading_resources[path] = true
		else:
			failed_resources[path] = true
	update_loader_processing()

func _exit_tree() -> void:
	if code_thread.is_started():
		code_thread.wait_to_finish()

func pose(group: String, frame: String) -> Texture2D:
	return texture(art.actors[group].frames[frame].path)

func character_def(character_id: String) -> Dictionary:
	return characters.get(character_id, {})

func skill_def(character_id: String, skill_id: String) -> Dictionary:
	if character_id == "xuanyan":
		var skills: Dictionary = xuanyan_combat.get("skills", {})
		if skills.has(skill_id):
			return skills[skill_id]
	return combat.skills.get(skill_id, {})

func awakening_def(character_id: String) -> Dictionary:
	if character_id == "xuanyan" and xuanyan_combat.has("awakening"):
		return xuanyan_combat.awakening
	return combat.awakening

func lamp_mark_def(character_id: String) -> Dictionary:
	if character_id == "xuanyan" and xuanyan_combat.has("lamp_mark"):
		return xuanyan_combat.lamp_mark
	return combat.lamp_mark

func item_available_for(item_id: String, character_id: String) -> bool:
	if not items.has(item_id):
		return false
	var owner: String = str(items[item_id].get("character_id", ""))
	return owner.is_empty() or owner == character_id

func canonical_save_item(item_id: String, character_id: String) -> String:
	var aliases: Dictionary = character_def(character_id).get("equipment_aliases", {})
	return aliases.get(item_id, item_id)

func shop_items_for(character_id: String) -> Array[String]:
	var result: Array[String] = []
	for id in equipment.shop_items:
		if item_available_for(id, character_id):
			result.append(id)
	return result

func initial_owned_for(character_id: String) -> Array:
	var info := character_def(character_id)
	return info.get("initial_owned", equipment.initial_owned).duplicate()

func initial_equipped_for(character_id: String) -> Dictionary:
	var info := character_def(character_id)
	return info.get("initial_equipped", equipment.initial_equipped).duplicate()

func selectable_character_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in characters:
		if characters[id].get("selectable", true):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String):
		return int(characters[a].get("selection_order", 0)) < int(characters[b].get("selection_order", 0)))
	return ids

func create_player(character_id: String) -> CharacterBody2D:
	var definition := character_def(character_id)
	var script_path: String = definition.get("player_script", "")
	if not art.actors.has(definition.get("art_group", "")) or not ResourceLoader.exists(script_path, "Script"):
		push_error("角色资源不可用：" + character_id)
		return null
	var controller := resource(script_path) as Script
	if controller == null or not controller.can_instantiate() or controller.get_instance_base_type() != &"CharacterBody2D":
		push_error("角色控制器不可用：" + character_id)
		return null
	return controller.new() as CharacterBody2D

func level_entry(id: String) -> Dictionary:
	for entry in registry.levels:
		if entry.id == id:
			return entry
	return {}

func level_unlocked(id: String, profile: Dictionary) -> bool:
	var entry = level_entry(id)
	if entry.is_empty():
		return false
	var required = entry.get("unlock_after", "")
	return required.is_empty() or required in profile.get("cleared_levels", [])

func level_enterable(id: String, profile: Dictionary) -> bool:
	var entry = level_entry(id)
	return level_unlocked(id,profile) and entry.get("enabled",false) and entry.get("scene_path") is String and ResourceLoader.exists(entry.scene_path)
