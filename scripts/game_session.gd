extends Node

const Journey = preload("res://scripts/journey_rules.gd")
const SaveSlots = preload("res://scripts/save_slots.gd")
const FIRST_SLOT := "slot_01"
const SHOP_UNLOCK_CHAPTERS := {"fine": "level_01", "spirit": "level_02"}
const ENHANCEMENT_SLOTS := ["weapon", "armor"]

const SUPPLIES := {
	"dew": {"name":"青露葫", "price":7, "percent":30, "icon":"art/relight/dew.png"},
	"feather": {"name":"回生翎", "price":34, "percent":60, "icon":"art/relight/feather.png"}
}
const HEAL_LIMIT := 2
const REVIVE_SECONDS := 10
const PROTECTION_SECONDS := 3

signal changed
var profile: Dictionary = {}
var checkpoint: Dictionary = {}
var committed: Dictionary = {}
var save_error = ""
var save_path = ""
var recovered_backup = false
var presentation_path = "user://presentation.json"
var presentation: Dictionary = {"opening_seen":false}
var run_stats: Dictionary = {}
var run_result: Dictionary = {}
var active_slot_id := ""
var slot_root := "user://saves"
var legacy_save_path := "user://journey.json"
var legacy_import_error := ""
var legacy_import_recovered := false
var slots_enabled := true
var slots := SaveSlots.new()

func _ready() -> void:
	slots.configure(slot_root, valid_save)
	load_presentation()
	import_legacy_if_needed()

func configure_slots(root: String) -> void:
	slots_enabled = true
	slot_root = root.path_join("saves")
	legacy_save_path = root.path_join("journey.json")
	presentation_path = root.path_join("presentation.json")
	DirAccess.make_dir_recursive_absolute(root)
	slots.configure(slot_root, valid_save)
	clear_active_slot()
	legacy_import_error = ""
	legacy_import_recovered = false
	load_presentation()

func load_presentation() -> void:
	presentation = {"opening_seen":false}
	if FileAccess.file_exists(presentation_path):
		var value = JSON.parse_string(FileAccess.get_file_as_string(presentation_path))
		if value is Dictionary: presentation.opening_seen = value.get("opening_seen",false)==true

func opening_seen() -> bool:
	return presentation.get("opening_seen",false)==true

func mark_opening_seen() -> bool:
	if opening_seen(): return true
	var file = FileAccess.open(presentation_path+".tmp",FileAccess.WRITE)
	if file==null:
		save_error = "无法保存开场观看记录，请重试。"
		return false
	file.store_string(JSON.stringify({"opening_seen":true}))
	file.flush()
	var error = file.get_error()
	file.close()
	if error!=OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(presentation_path+".tmp"),ProjectSettings.globalize_path(presentation_path))!=OK:
		save_error = "无法保存开场观看记录，请重试。"
		return false
	presentation.opening_seen = true
	return true

func character_id() -> String:
	return profile.get("character_id", "ashuo")

func character_name() -> String:
	return DB.character_def(character_id()).get("display_name", "阿烁")

func available_skills() -> Array:
	return DB.character_def(character_id()).get("skills", [])

func supports_equipment() -> bool:
	return DB.character_def(character_id()).get("supports_equipment", false)

func supports_awakening() -> bool:
	return DB.character_def(character_id()).get("supports_awakening", false)

func achievement_available(entry: Dictionary) -> bool:
	match entry.get("condition", ""):
		"skills": return not available_skills().is_empty()
		"awakening": return supports_awakening()
		"armors": return supports_equipment()
	return true

func initial_profile(id: String = "ashuo") -> Dictionary:
	var info := DB.character_def(id)
	var equipment := bool(info.get("supports_equipment", false))
	var data := {"character_id":id, "level":int(DB.growth.initial_level), "xp":int(DB.growth.initial_xp),
		"materials":{"spirit_sand":int(DB.growth.initial_materials)}, "learned_skills":info.get("initial_skills", []).duplicate(),
		"skill_levels":{}, "owned_equipment":DB.initial_owned_for(id) if equipment else [],
		"equipped":DB.initial_equipped_for(id) if equipment else {},
		"enhancement_levels":{"weapon":0,"armor":0} if equipment else {},
		"cleared_levels":[], "first_clear_claims":[], "shop_flags":[]}
	prepare_profile(data)
	return data

func ensure_skill_levels() -> void:
	prepare_skill_levels(profile, available_skills())

func skill_level(skill: String) -> int:
	ensure_skill_levels()
	return int(profile.skill_levels.get(skill,0))

func awakening_points() -> int:
	if not supports_awakening():
		return 0
	ensure_skill_levels()
	var points := 0
	for skill in available_skills():
		if skill in profile.learned_skills:
			points += maxi(0, int(profile.skill_levels[skill]) - 1)
	return points

func awakening_unlocked() -> bool:
	return supports_awakening() and awakening_points() >= int(DB.awakening_def(character_id()).unlock_points)

func skill_cooldown(skill: String) -> float:
	var level := skill_level(skill)
	var base := float(DB.skill_def(character_id(), skill).get("cooldown", 4.0))
	var cooldown := base - float(maxi(0, level - 1)) * float(DB.growth.skill_upgrade.cooldown_reduction_per_level)
	if skill in available_skills():
		var charm_id: String = profile.get("equipped", {}).get("charm", "")
		var charm: Dictionary = DB.items.get(charm_id, {})
		cooldown *= 1.0 - float(charm.get("skill_cooldown_reduction", 0.0))
	return maxf(1.0, cooldown)

func skill_damage_multiplier(skill: String) -> float:
	return 1.0+float(maxi(0,skill_level(skill)-1))*float(DB.growth.skill_upgrade.damage_bonus_per_level)

func skill_upgrade_cost(skill: String) -> int:
	var level = skill_level(skill)
	if level<=0 or level>=mini(rank_cap(),int(DB.growth.skill_upgrade.max_level)):
		return -1
	return int(DB.growth.skill_upgrade.cost_by_next_level.get(str(level+1),-1))

func enhancement_bonus(slot: String) -> int:
	var rank := int(profile.get("enhancement_levels", {}).get(slot, 0))
	match slot:
		"weapon": return rank * int(DB.growth.enhancement.weapon_attack_per_level)
		"armor": return rank * int(DB.growth.enhancement.armor_hp_per_level)
	return 0

func stats() -> Dictionary:
	var info := DB.character_def(character_id())
	var level := int(profile.get("level", DB.growth.initial_level))
	var hp = int(info.get("base_hp", DB.growth.base_hp) + (level - 1) * DB.growth.hp_per_level)
	var attack = int(info.get("base_attack", DB.growth.base_attack) + (level - 1) * DB.growth.attack_per_level)
	for id in profile.get("equipped", {}).values():
		hp += int(DB.items[id].max_hp)
		attack += int(DB.items[id].attack)
	return {"hp": hp + enhancement_bonus("armor"), "attack": attack + enhancement_bonus("weapon")}

func new_game() -> bool:
	if uses_slots():
		return set_save_error("请选择一个空槽创建新档。")
	recovered_backup = false
	var old_profile = profile.duplicate(true)
	var old_checkpoint = checkpoint.duplicate(true)
	profile = initial_profile()
	ensure_skill_levels()
	ensure_journey_progress()
	checkpoint = {}
	if commit():
		run_stats = {}
		run_result = {}
		return true
	profile = old_profile
	checkpoint = old_checkpoint
	return false

func begin_run(id: String = "level_01") -> bool:
	if uses_slots() and active_slot_id.is_empty():
		return set_save_error("请先选择存档。")
	# 每次重新进关从入口开始；海渊和云顶仅在本次运行中保留安全落脚点。
	# 经验/灵砂/装备/技能在获得时已经即时提交，死亡或主动退出都不会丢失。
	checkpoint = {"level_id":id, "checkpoint_id":"run_start", "spawn":[160,620], "cleared_encounter_ids":[], "encounter_reward_claims":[], "boss_defeated":false}
	ensure_journey_progress()
	run_stats = {"level_id":id,"seconds":0.0,"deaths":0,"heals":0,"entry_level":int(profile.level),"max_combo":0,"chain":0,"chain_idle":0.0,"frozen":false}
	run_result = {}
	changed.emit()
	return true

func reward(xp: int, sand: int) -> int:
	var old_hp = stats().hp
	var chapter: Dictionary = DB.growth.chapters[checkpoint.get("level_id","level_01")]
	# Freeze the rate at entry so kill order never changes the total.
	var reduced: bool = run_stats.get("entry_level", profile.level) >= chapter.soft_cap
	grant_growth(ceili(xp * DB.growth.repeat_xp_rate) if reduced else xp, sand)
	if not commit():
		changed.emit()
	return stats().hp - old_hp

func grant_growth(xp: int, sand: int) -> void:
	if profile.level < DB.growth.max_level:
		profile.xp += xp
	profile.materials.spirit_sand += sand
	while profile.level < DB.growth.max_level and profile.xp >= DB.growth.xp_to_next_level[str(int(profile.level))]:
		profile.xp -= int(DB.growth.xp_to_next_level[str(int(profile.level))])
		profile.level += 1
	if DB.character_def(character_id()).get("supports_lamp_mark", false) and profile.level >= 2 and not "lamp_mark" in profile.learned_skills:
		profile.learned_skills.append("lamp_mark")
	ensure_skill_levels()

## 地面灵砂拾取时调用：只增加材料，不重复触发经验/升级。
func add_sand(amount: int) -> void:
	if amount<=0:
		return
	profile.materials.spirit_sand += amount
	if not commit():
		changed.emit()

func complete_level() -> bool:
	if checkpoint.get("boss_defeated", false):
		return true
	var backup_p = profile.duplicate(true)
	var backup_c = checkpoint.duplicate(true)
	# Lamp and quest sand remain separate from the immediate boss payout.
	var id = checkpoint.get("level_id","level_01")
	ensure_journey_progress()
	# Commit rewards and clear in one transaction, including save retries.
	var chapter: Dictionary = DB.growth.chapters[id]
	var first: bool = not id in profile.cleared_levels
	var xp := int(chapter.first_xp) if first else 0
	var sand := int(chapter.first_sand if first else chapter.repeat_sand)
	grant_growth(xp, sand)
	if first:
		profile.cleared_levels.append(id)
	if not run_result.is_empty() and run_result.level_id == id:
		var records: Dictionary = profile.journey_progress.results
		var entry: Dictionary = records.get(id, {"clears":0,"best":{},"no_death":false})
		var best: Dictionary = entry.get("best", {})
		if best.is_empty() or run_result.rank > best.rank or (run_result.rank == best.rank and run_result.seconds < best.seconds):
			entry.best = run_result.duplicate(true)
		entry.last = run_result.duplicate(true)
		entry.clears = int(entry.get("clears",0)) + 1
		entry.no_death = entry.get("no_death",false) or run_result.deaths == 0
		records[id] = entry
	checkpoint.boss_defeated = true
	checkpoint.spawn = DB.read_json(id).restored_shrine.position.duplicate()
	if commit():
		var earned: int = xp if backup_p.level < DB.growth.max_level else 0
		var notice := "首通" if first else "再战"
		if earned > 0:
			notice += " · 经验 +%d" % earned
		notice += " · 灵砂 +%d" % sand
		if supports_equipment() and backup_p.level < 4 and profile.level >= 4:
			notice += " · 按 V 学习 O 技能"
		run_stats["reward_notice"] = notice
		return true
	profile = backup_p
	checkpoint = backup_c
	return false

func has_cleared(level_id: String) -> bool:
	return level_id in profile.cleared_levels

func ending_seen() -> bool:
	return profile.get("journey_progress", {}).get("ending_seen", false) == true

func mark_ending_seen() -> bool:
	if ending_seen():
		return true
	if not has_cleared("level_03"):
		return false
	var previous: Dictionary = profile.journey_progress
	profile.journey_progress = previous.duplicate()
	profile.journey_progress.ending_seen = true
	if commit():
		return true
	profile.journey_progress = previous
	return false

func has_lamp(level_id: String) -> bool:
	ensure_journey_progress()
	return level_id in profile.journey_progress.lamps

func lamp_count() -> int:
	var count := 0
	for level_id in ["level_01","level_02","level_03"]:
		if has_lamp(level_id):
			count += 1
	return count

func all_lamps_lit() -> bool:
	return lamp_count()>=3

func shop_unlocked() -> bool:
	return not profile.is_empty() and (not uses_slots() or not active_slot_id.is_empty())

func shop_items() -> Array[String]:
	return DB.shop_items_for(character_id())

func shop_armors() -> Array[String]:
	return shop_items().filter(func(id: String) -> bool: return DB.items[id].slot == "armor")

func shop_item_unlocked(id: String) -> bool:
	return shop_item_lock_reason(id).is_empty()

func shop_item_lock_reason(id: String) -> String:
	if not shop_unlocked():
		return "请先选择或创建存档"
	if not id in shop_items():
		return "当前角色无法购买"
	var required_chapter: String = SHOP_UNLOCK_CHAPTERS.get(DB.items[id].rarity, "")
	if not required_chapter.is_empty() and (not has_cleared("level_01") or not has_cleared(required_chapter)):
		return "通关%s后解锁" % DB.level_entry(required_chapter).title
	return ""

func supply_count(id: String) -> int:
	return int(profile.materials.get(id, 0))

func recovery_amount(id: String) -> int:
	return ceili(stats().hp * SUPPLIES[id].percent / 100.0)

func purchase_supply(id: String) -> bool:
	if not shop_unlocked() or not supports_equipment() or not SUPPLIES.has(id):
		return false
	var price: int = SUPPLIES[id].price
	if profile.materials.spirit_sand < price:
		return set_save_error("灵砂不足")
	var before: Dictionary = profile.materials.duplicate()
	profile.materials.spirit_sand -= price
	profile.materials[id] = supply_count(id) + 1
	if commit():
		return true
	profile.materials = before
	return false

func heals_left() -> int:
	return maxi(0, HEAL_LIMIT - int(run_stats.get("heals", 0)))

func consume_supply(id: String) -> bool:
	if not SUPPLIES.has(id) or supply_count(id) < 1 or run_stats.is_empty() or run_stats.frozen:
		return false
	if id == "dew" and heals_left() == 0:
		return false
	profile.materials[id] = supply_count(id) - 1
	if not commit():
		profile.materials[id] += 1
		return false
	if id == "dew":
		run_stats.heals = int(run_stats.get("heals", 0)) + 1
	return true

func purchase_equipment(id: String) -> bool:
	if not supports_equipment():
		return set_save_error("当前角色的可更换装备尚待开放。")
	if not DB.items.has(id) or not shop_item_unlocked(id) or id in profile.owned_equipment:
		return false
	var price = int(DB.items[id].get("price",0))
	if price<=0 or profile.materials.spirit_sand<price:
		return false
	var backup = profile.duplicate(true)
	profile.materials.spirit_sand -= price
	profile.owned_equipment.append(id)
	if commit():
		return true
	profile = backup
	return false

## 兼容旧拾取脚本；关卡不再发放护符或重复兑换灵砂。
func collect_bamboo_charm() -> Dictionary:
	return {"duplicate":false,"sand":0,"error":true}

func rank_cap() -> int:
	return 5 if profile.level>=7 else (4 if profile.level>=5 else 3)

func learn_wheel(_safe: bool = true) -> bool:
	return learn_skill("lantern_wheel")

func learn_skill(skill: String) -> bool:
	if not skill in available_skills():
		return set_save_error("当前角色无法学习此技能。")
	var sdef := DB.skill_def(character_id(), skill)
	if sdef.is_empty() or profile.level < int(sdef.learn_level) or skill in profile.learned_skills:
		return false
	profile.learned_skills.append(skill)
	ensure_skill_levels()
	profile.skill_levels[skill] = 1
	if commit():
		return true
	profile.learned_skills.erase(skill)
	profile.skill_levels[skill] = 0
	return false

func upgrade_skill(skill: String, _safe: bool = true) -> bool:
	if not skill in available_skills():
		return set_save_error("当前角色无法升级此技能。")
	if not skill in profile.learned_skills:
		return false
	ensure_skill_levels()
	var level = int(profile.skill_levels.get(skill,0))
	if level<=0 or level>=mini(rank_cap(),int(DB.growth.skill_upgrade.max_level)):
		return false
	var cost = int(DB.growth.skill_upgrade.cost_by_next_level.get(str(level+1),-1))
	if cost<0 or profile.materials.spirit_sand<cost:
		return false
	profile.materials.spirit_sand -= cost
	profile.skill_levels[skill] = level+1
	if commit():
		return true
	profile.materials.spirit_sand += cost
	profile.skill_levels[skill] = level
	return false

func enhance(slot: String, safe: bool) -> bool:
	if not supports_equipment():
		return set_save_error("当前角色的装备强化尚待开放。")
	if not safe or not slot in ENHANCEMENT_SLOTS or not profile.get("enhancement_levels", {}).has(slot):
		return false
	var rank = int(profile.enhancement_levels[slot])
	if rank >= mini(rank_cap(),int(DB.growth.enhancement.max_level)):
		return false
	var cost = int(DB.growth.enhancement.cost_by_next_level[str(rank + 1)])
	if profile.materials.spirit_sand < cost:
		return false
	profile.materials.spirit_sand -= cost
	profile.enhancement_levels[slot] += 1
	if commit():
		return true
	profile.materials.spirit_sand += cost
	profile.enhancement_levels[slot] -= 1
	return false

func equip(id: String, _safe: bool = true) -> bool:
	if not supports_equipment():
		return set_save_error("当前角色的可更换装备尚待开放。")
	if not id in profile.owned_equipment or not DB.item_available_for(id, character_id()):
		return false
	var slot = DB.items[id].slot
	var previous = profile.equipped[slot]
	if previous == id:
		return true
	profile.equipped[slot] = id
	if commit():
		return true
	profile.equipped[slot] = previous
	return false

func whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and absf(value) <= 9007199254740991.0 and floorf(value) == value)

func string_array(value: Variant) -> bool:
	return value is Array and value.all(func(item): return item is String)

func valid_save(value: Variant) -> bool:
	if not value is Dictionary or not value.get("profile") is Dictionary or not value.get("checkpoint") is Dictionary:
		return false
	var p: Dictionary = value.profile
	var version = value.get("schema_version")
	if version == 1:
		return p.get("character_id", "ashuo") == "ashuo" and valid_profile(p, DB.character_def("ashuo"), true)
	if version != 2 or not value.get("slot_id") in SaveSlots.IDS or not whole(value.get("revision")) or value.revision < 0:
		return false
	if not valid_utc(value.get("created_at_utc")) or not valid_utc(value.get("updated_at_utc")):
		return false
	if value.has("legacy_source_sha256") and not valid_hash(value.legacy_source_sha256):
		return false
	var id = p.get("character_id")
	return id is String and valid_profile(p, DB.character_def(id), false)

func valid_profile(p: Dictionary, info: Dictionary, legacy: bool) -> bool:
	if info.is_empty() or not whole(p.get("level")) or p.level < 1 or p.level > DB.growth.max_level:
		return false
	if not whole(p.get("xp")) or p.xp < 0 or not p.get("materials") is Dictionary:
		return false
	for amount in p.materials.values():
		if not whole(amount) or amount < 0:
			return false
	if not p.materials.has("spirit_sand"):
		return false
	for key in ["learned_skills", "owned_equipment", "cleared_levels", "first_clear_claims"]:
		if not string_array(p.get(key)):
			return false
	if (not legacy or p.has("shop_flags")) and not string_array(p.get("shop_flags")):
		return false
	if (not legacy or p.has("journey_progress")) and not valid_journey_progress(p.get("journey_progress"), legacy):
		return false
	return valid_skills(p, info, legacy) and valid_equipment(p, info, legacy)

func valid_skills(p: Dictionary, info: Dictionary, legacy: bool) -> bool:
	var skills: Array = info.get("skills", [])
	for skill in p.learned_skills:
		if not skill in skills and (skill != "lamp_mark" or not info.get("supports_lamp_mark", false)):
			return false
	if legacy and not p.has("skill_levels"):
		return true
	if not p.get("skill_levels") is Dictionary:
		return false
	for skill in p.skill_levels:
		var rank = p.skill_levels[skill]
		if not skill in skills or not whole(rank) or rank < 0 or rank > DB.growth.skill_upgrade.max_level:
			return false
	return true

func valid_equipment(p: Dictionary, info: Dictionary, legacy: bool) -> bool:
	if not p.get("equipped") is Dictionary or not p.get("enhancement_levels") is Dictionary:
		return false
	if not info.get("supports_equipment", false):
		return p.equipped.is_empty() and p.owned_equipment.is_empty() and p.enhancement_levels.is_empty()
	var cid: String = str(p.get("character_id", "ashuo"))
	# Allow seamless migration of pre-v4 Xuanyan saves created before equipment was enabled.
	if cid == "xuanyan" and p.equipped.is_empty() and p.owned_equipment.is_empty() and p.enhancement_levels.is_empty():
		return true
	var owned: Array[String] = []
	for item in p.owned_equipment:
		var canonical: String = DB.canonical_save_item(item, cid)
		if not DB.item_available_for(canonical, cid):
			return false
		owned.append(canonical)
	for slot in DB.equipment.slots:
		if slot == "armor" and legacy and not p.equipped.has(slot):
			continue
		var item = p.equipped.get(slot)
		if not item is String:
			return false
		var canonical: String = DB.canonical_save_item(item, cid)
		if not canonical in owned or DB.items[canonical].slot != slot:
			return false
	var ranks: Dictionary = p.enhancement_levels
	if ranks.size() != ENHANCEMENT_SLOTS.size():
		return false
	for rank in [ranks.get("weapon"), ranks.get("armor", ranks.get("charm"))]:
		if not whole(rank) or rank < 0 or rank > DB.growth.enhancement.max_level:
			return false
	return p.equipped.size() == (2 if legacy and not p.equipped.has("armor") else 3)

func valid_journey_progress(progress: Variant, legacy: bool) -> bool:
	if not progress is Dictionary:
		return false
	for key in ["lamps", "quest_claims", "achievement_claims"]:
		if (not legacy or progress.has(key)) and not string_array(progress.get(key)):
			return false
	if progress.has("milestone_claims") or not legacy:
		var claims = progress.get("milestone_claims")
		if not claims is Array or not claims.all(func(value): return whole(value) or (value is String and value.is_valid_int())):
			return false
	if progress.has("results") or not legacy:
		if not progress.get("results") is Dictionary:
			return false
		for record in progress.results.values():
			if not record is Dictionary or not record.get("best", {}) is Dictionary or not record.get("last", {}) is Dictionary:
				return false
	return not progress.has("ending_seen") or progress.ending_seen is bool

func load_game() -> bool:
	if uses_slots():
		return open_slot(active_slot_id)
	run_stats = {}
	run_result = {}
	var saved := SaveSlots.read_document(save_path, valid_legacy)
	profile = saved.data.profile.duplicate(true) if saved.ok else initial_profile()
	prepare_profile(profile)
	recovered_backup = saved.recovered
	checkpoint = {}
	committed = {"schema_version":1, "profile":profile.duplicate(true), "checkpoint":{}}
	return saved.ok

func rollback() -> void:
	if committed.is_empty():
		return
	profile = committed.profile.duplicate(true)
	checkpoint = committed.checkpoint.duplicate(true)
	changed.emit()

func ensure_journey_progress() -> void:
	prepare_journey_progress(profile)

func prepare_profile(data: Dictionary) -> void:
	data.character_id = data.get("character_id", "ashuo")
	data.level = int(data.level)
	data.xp = int(data.xp)
	data.materials.spirit_sand = int(data.materials.spirit_sand)
	var info := DB.character_def(data.character_id)
	if bool(info.get("supports_equipment", false)):
		if info.has("equipment_aliases"):
			var owned: Array[String] = []
			for item in data.owned_equipment:
				var canonical: String = DB.canonical_save_item(item, data.character_id)
				if not canonical in owned:
					owned.append(canonical)
			data.owned_equipment = owned
			for slot in data.equipped:
				data.equipped[slot] = DB.canonical_save_item(data.equipped[slot], data.character_id)
		if data.equipped.is_empty() and data.owned_equipment.is_empty():
			data.owned_equipment = DB.initial_owned_for(data.character_id)
			data.equipped = DB.initial_equipped_for(data.character_id)
		# 旧存档的护符强化阶数转入防具槽。
		var ranks: Dictionary = data.enhancement_levels
		data.enhancement_levels = {
			"weapon": int(ranks.get("weapon", 0)),
			"armor": int(ranks.get("armor", ranks.get("charm", 0))),
		}
		if not data.equipped.has("armor"):
			var default_armor: String = DB.initial_equipped_for(data.character_id).armor
			data.equipped.armor = default_armor
			if not default_armor in data.owned_equipment:
				data.owned_equipment.append(default_armor)
	for init_skill in info.get("initial_skills", []):
		if not init_skill in data.learned_skills:
			data.learned_skills.append(init_skill)
	if bool(info.get("supports_lamp_mark", false)) and data.level >= 2 and not "lamp_mark" in data.learned_skills:
		data.learned_skills.append("lamp_mark")
	data.shop_flags = data.get("shop_flags", [])
	prepare_skill_levels(data, info.get("skills", []))
	prepare_journey_progress(data)

func prepare_skill_levels(data: Dictionary, skills: Array) -> void:
	if not data.get("skill_levels") is Dictionary:
		data.skill_levels = {}
	for skill in skills:
		var fallback := 1 if skill in data.learned_skills else 0
		data.skill_levels[skill] = clampi(int(data.skill_levels.get(skill, fallback)), 0, int(DB.growth.skill_upgrade.max_level))

func prepare_journey_progress(data: Dictionary) -> void:
	# Old saves already played their lamp ceremonies. Preserve those lamps;
	# new task sand may still be collected once, without replaying the ceremony.
	if not data.get("journey_progress") is Dictionary:
		data.journey_progress = {"lamps":data.get("cleared_levels", []).duplicate(),"quest_claims":[],"achievement_claims":[],"milestone_claims":[],"results":{}}
	var progress: Dictionary = data.journey_progress
	for key in ["lamps","quest_claims","achievement_claims","milestone_claims"]:
		if not progress.get(key) is Array:
			progress[key] = []
	if not progress.get("results") is Dictionary:
		progress.results = {}
	# JSON numbers reload as floats. Stable string keys prevent a saved numeric
	# threshold from becoming claimable again after reloading the profile.
	var milestone_keys: Array = []
	for value in progress.milestone_claims:
		if whole(value) or (value is String and value.is_valid_int()):
			var key = str(int(value))
			if not key in milestone_keys:
				milestone_keys.append(key)
	progress.milestone_claims = milestone_keys

func tick_run(delta: float) -> void:
	if run_stats.is_empty() or run_stats.frozen:
		return
	run_stats.seconds += maxf(0,delta)
	run_stats.chain_idle += maxf(0,delta)
	if run_stats.chain_idle > 2.5:
		run_stats.chain = 0

func note_hit() -> void:
	if run_stats.is_empty() or run_stats.frozen:
		return
	run_stats.chain += 1
	run_stats.chain_idle = 0.0
	run_stats.max_combo = maxi(run_stats.max_combo,run_stats.chain)

func break_chain() -> void:
	if not run_stats.is_empty():
		run_stats.chain = 0

func note_death() -> void:
	if not run_stats.is_empty() and not run_stats.frozen:
		run_stats.deaths += 1
		break_chain()

func freeze_run(hp: int, max_hp: int) -> void:
	if run_stats.is_empty() or run_stats.frozen:
		return
	run_stats.frozen = true
	run_result = Journey.evaluate(run_stats.level_id,run_stats.seconds,hp,max_hp,run_stats.deaths,run_stats.max_combo)

func chapter_record(id: String) -> Dictionary:
	ensure_journey_progress()
	return profile.journey_progress.results.get(id,{})

func quest_claimed(id: String) -> bool:
	ensure_journey_progress()
	return id in profile.journey_progress.quest_claims

func claim_quest(id: String) -> bool:
	ensure_journey_progress()
	var entry = Journey.chapter(id)
	if entry.is_empty() or not has_cleared(id) or quest_claimed(id):
		return false
	var backup = profile.duplicate(true)
	profile.journey_progress.quest_claims.append(id)
	if not has_lamp(id):
		profile.journey_progress.lamps.append(id)
	profile.materials.spirit_sand += int(entry.reward_sand)
	if commit():
		return true
	profile = backup
	return false

func achievement_description(entry: Dictionary) -> String:
	if not achievement_available(entry):
		return entry.description
	var cid := character_id()
	match entry.condition:
		"skills":
			var names := PackedStringArray()
			for skill in available_skills():
				names.append(DB.skill_def(cid, skill).name)
			return "学会%s。" % "、".join(names)
		"awakening":
			var awakening := DB.awakening_def(cid)
			return "累计 %d 点觉醒，解锁%s。" % [int(awakening.unlock_points), awakening.name]
		"armors":
			var names := PackedStringArray()
			for id in shop_armors():
				names.append(DB.items[id].name)
			return "拥有%s。" % "、".join(names)
	return entry.description

func achievement_ready(entry: Dictionary) -> bool:
	if not achievement_available(entry):
		return false
	ensure_journey_progress()
	match entry.condition:
		"clear": return has_cleared(entry.level)
		"lamps": return all_lamps_lit()
		"grade": return int(chapter_record(entry.level).get("best",{}).get("rank",-1)) >= 2
		"supreme", "no_death":
			for record in profile.journey_progress.results.values():
				if entry.condition == "supreme" and int(record.get("best",{}).get("rank",-1)) == 3:
					return true
				if entry.condition == "no_death" and record.get("no_death",false):
					return true
		"skills":
			for skill in available_skills():
				if not skill in profile.learned_skills:
					return false
			return true
		"awakening": return awakening_unlocked()
		"armors":
			var armors := shop_armors()
			return not armors.is_empty() and armors.all(func(id: String) -> bool: return id in profile.owned_equipment)
	return false

func achievement_points() -> int:
	ensure_journey_progress()
	var points = 0
	for entry in Journey.data().achievements:
		if entry.id in profile.journey_progress.achievement_claims:
			points += int(entry.points)
	return points

func claim_achievement(id: String) -> bool:
	ensure_journey_progress()
	for entry in Journey.data().achievements:
		if entry.id != id:
			continue
		if not achievement_ready(entry) or id in profile.journey_progress.achievement_claims:
			return false
		var backup = profile.duplicate(true)
		profile.journey_progress.achievement_claims.append(id)
		if commit():
			return true
		profile = backup
	return false

func claim_milestone(points: int) -> bool:
	ensure_journey_progress()
	for entry in Journey.data().milestones:
		if int(entry.points) != points:
			continue
		if achievement_points() < points or str(points) in profile.journey_progress.milestone_claims:
			return false
		var backup = profile.duplicate(true)
		profile.journey_progress.milestone_claims.append(str(points))
		profile.materials.spirit_sand += int(entry.sand)
		if commit():
			return true
		profile = backup
	return false

func uses_slots() -> bool:
	return slots_enabled

func list_slots() -> Array[Dictionary]:
	return slots.list_slots() if uses_slots() else []

func valid_utc(value: Variant) -> bool:
	return value is String and value.length() == 20 and value[4] == "-" and value[7] == "-" and value[10] == "T" and value[13] == ":" and value[16] == ":" and value[19] == "Z" and value.left(19).remove_chars("-T:").is_valid_int()

func valid_hash(value: Variant) -> bool:
	return value is String and value.length() == 64 and value.is_valid_hex_number()

func valid_legacy(value: Variant) -> bool:
	return value is Dictionary and value.get("schema_version") == 1 and valid_save(value)

func valid_import_marker(value: Variant) -> bool:
	return value is Dictionary and value.get("schema_version") == 1 and value.get("slot_id") == FIRST_SLOT and valid_hash(value.get("legacy_source_sha256")) and value.get("source_is_backup") is bool and valid_utc(value.get("imported_at_utc"))

func utc_now() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"

func slot_value(slot_id: String, data: Dictionary) -> Dictionary:
	var now := utc_now()
	return {"schema_version":2, "slot_id":slot_id, "revision":1,
		"created_at_utc":now, "updated_at_utc":now, "profile":data, "checkpoint":{}}

func set_save_error(message: String) -> bool:
	save_error = message
	return false

func migration_error(message: String) -> bool:
	legacy_import_error = message
	return set_save_error(message)

func import_legacy_if_needed() -> bool:
	if not uses_slots():
		return true
	legacy_import_error = ""
	legacy_import_recovered = false
	var marker_path := slot_root.path_join("legacy_import.json")
	if SaveSlots.document_exists(marker_path):
		var marker := SaveSlots.read_document(marker_path, valid_import_marker)
		if not marker.ok:
			return migration_error("旧档接入标记及备份损坏，无法确认接入状态。")
		return finish_import_marker(marker_path, marker.data, marker.recovered)
	if not SaveSlots.document_exists(legacy_save_path):
		return true
	var source := SaveSlots.read_document(legacy_save_path, valid_legacy)
	if not source.ok:
		return migration_error("无法读取阿烁旧档及备份。可以在空槽开启另一段旅程。")
	var source_path := legacy_save_path + (".bak" if source.recovered else "")
	var source_hash := FileAccess.get_sha256(source_path)
	if not valid_hash(source_hash):
		return migration_error("无法核对阿烁旧档的来源校验值。")
	if SaveSlots.document_exists(slots.path_for(FIRST_SLOT)):
		var existing := slots.read_slot(FIRST_SLOT)
		if not existing.ok or existing.data.get("legacy_source_sha256", "") != source_hash:
			return migration_error("存档 01 已占用，无法接入阿烁旧档。旧档和槽位文件均已保留。")
	else:
		var candidate: Dictionary = source.data.profile.duplicate(true)
		prepare_profile(candidate)
		var value := slot_value(FIRST_SLOT, candidate)
		value.legacy_source_sha256 = source_hash
		var saved := slots.write_slot(FIRST_SLOT, value, true)
		if not saved.ok:
			return migration_error("阿烁旧档接入失败：" + saved.error)
	var stamp := {"schema_version":1, "slot_id":FIRST_SLOT, "legacy_source_sha256":source_hash,
		"imported_at_utc":utc_now(), "source_is_backup":source.recovered}
	return finish_import_marker(marker_path, stamp, true)

func finish_import_marker(path: String, stamp: Dictionary, write_primary: bool) -> bool:
	if write_primary:
		var result := SaveSlots.write_document(path, stamp, valid_import_marker)
		if not result.ok:
			return migration_error("阿烁的槽位已保留，无法保存旧档接入标记：" + result.error)
	var backup := path + ".bak"
	if not valid_import_marker(SaveSlots.parse_document(backup)) and DirAccess.copy_absolute(path, backup) != OK:
		return migration_error("阿烁的槽位已保留，无法备份旧档接入标记。")
	legacy_import_recovered = stamp.source_is_backup
	save_error = ""
	return true

func create_slot(slot_id: String, id: String) -> bool:
	if not uses_slots() or slots.path_for(slot_id).is_empty() or not id in DB.selectable_character_ids():
		return set_save_error("无法创建存档，请检查槽位和角色。")
	if SaveSlots.document_exists(slots.path_for(slot_id)):
		return set_save_error("该存档槽已有文件。")
	if not save_outgoing_growth():
		return false
	var result := slots.write_slot(slot_id, slot_value(slot_id, initial_profile(id)), true)
	if not result.ok:
		return set_save_error(result.error)
	activate_slot(slot_id, result)
	return true

func open_slot(slot_id: String) -> bool:
	if not uses_slots() or slot_id.is_empty():
		return set_save_error("请先选择存档。")
	var result := slots.read_slot(slot_id)
	if not result.ok:
		return set_save_error(result.error)
	var reread := slot_id == active_slot_id and has_unsaved_growth()
	if not save_outgoing_growth():
		return false
	if reread:
		result = slots.read_slot(slot_id)
		if not result.ok:
			return set_save_error(result.error)
	activate_slot(slot_id, result)
	return true

func activate_slot(slot_id: String, result: Dictionary) -> void:
	var snapshot: Dictionary = result.data.duplicate(true)
	prepare_profile(snapshot.profile)
	snapshot.checkpoint = {}
	active_slot_id = slot_id
	save_path = slots.path_for(slot_id)
	profile = snapshot.profile.duplicate(true)
	committed = snapshot
	checkpoint = {}
	run_stats = {}
	run_result = {}
	recovered_backup = result.recovered
	save_error = ""
	changed.emit()

func delete_slot(slot_id: String) -> bool:
	if not uses_slots():
		return set_save_error("当前验证模式没有存档槽。")
	if slot_id == active_slot_id and has_unsaved_growth():
		return set_save_error("成长尚未保存，请先重试保存。")
	var result := slots.remove_slot(slot_id)
	if not result.ok:
		return set_save_error(result.error)
	if slot_id == active_slot_id:
		clear_active_slot()
		changed.emit()
	save_error = ""
	return true

func clear_active_slot() -> void:
	active_slot_id = ""
	save_path = ""
	profile = {}
	committed = {}
	checkpoint = {}
	run_stats = {}
	run_result = {}
	recovered_backup = false
	save_error = ""

func leave_slot() -> bool:
	if not save_outgoing_growth():
		return false
	clear_active_slot()
	changed.emit()
	return true

func has_unsaved_growth() -> bool:
	return not committed.is_empty() and profile != committed.profile

func save_outgoing_growth() -> bool:
	return not has_unsaved_growth() or commit()

func commit() -> bool:
	var value: Dictionary
	var result: Dictionary
	if uses_slots():
		if active_slot_id.is_empty():
			return set_save_error("请先选择存档。")
		if save_path != slots.path_for(active_slot_id):
			return set_save_error("当前存档路径与活动槽不一致。")
		value = committed.duplicate(true)
		value.profile = profile.duplicate(true)
		value.checkpoint = checkpoint.duplicate(true)
		value.revision = int(committed.revision) + 1
		value.updated_at_utc = utc_now()
		result = slots.write_slot(active_slot_id, value)
	else:
		value = {"schema_version":1, "profile":profile.duplicate(true), "checkpoint":checkpoint.duplicate(true)}
		result = SaveSlots.write_document(save_path, value, valid_legacy)
	if not result.ok:
		return set_save_error(result.error)
	committed = result.data
	save_error = ""
	changed.emit()
	return true
