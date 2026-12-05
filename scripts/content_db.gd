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

func _ready() -> void:
	combat = read_json("combat")
	growth = read_json("progression")
	equipment = read_json("equipment")
	level = read_json("level_01")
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
	var keys = {"move_left":[KEY_A, KEY_LEFT], "move_right":[KEY_D, KEY_RIGHT], "jump":[KEY_K], "attack":[KEY_J], "dash":[KEY_U], "lantern_wheel":[KEY_I], "tidal_spin":[KEY_O], "sunfall":[KEY_L], "golden_avatar":[KEY_H], "interact":[KEY_E], "character_panel":[KEY_C], "bag":[KEY_B], "skills":[KEY_V], "victory_exit":[KEY_W], "pause":[KEY_ESCAPE]}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for key in keys[action]:
			var event = InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)

func select_level(id: String) -> void:
	level = read_json(id)

func read_json(id: String) -> Dictionary:
	var value = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + id + ".json"))
	assert(value is Dictionary, "Invalid content: " + id)
	return value

func texture(path: String) -> Texture2D:
	if not path.begins_with("res://"):
		path = "res://" + path
	if not textures.has(path):
		textures[path] = load(path)
	return textures[path]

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
	var controller := load(script_path) as Script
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
