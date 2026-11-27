extends Node

const Journey = preload("res://scripts/journey_rules.gd")

signal changed
var profile: Dictionary = {}
var checkpoint: Dictionary = {}
var committed: Dictionary = {}
var save_error = ""
var save_path = "user://journey.json"
var recovered_backup = false
var presentation_path = "user://presentation.json"
var presentation: Dictionary = {"opening_seen":false}
var run_stats: Dictionary = {}
var run_result: Dictionary = {}

func _ready() -> void:
	if "--opening-boot-test" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/maze_opening"))
		save_path = "res://validation/maze_opening/opening_save.json"
	elif "--maze-routes" in OS.get_cmdline_user_args() or "--maze-test" in OS.get_cmdline_user_args() or "--update-preview" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/maze_opening"))
		save_path = "res://validation/maze_opening/maze_save.json"
	elif "--performance-probe" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/performance"))
		save_path = "res://validation/performance/save.json"
	elif "--vfx-test" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/vfx"))
		save_path = "res://validation/vfx/save.json"
	elif "--sunfall-test" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/sunfall"))
		save_path = "res://validation/sunfall/save.json"
	elif "--awakening-test" in OS.get_cmdline_user_args():
		save_path = "user://awakening_verification.json"
	elif "--armor-test" in OS.get_cmdline_user_args():
		save_path = "user://armor_verification.json"
	elif "--sea-test" in OS.get_cmdline_user_args() or "--sea-preview" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/sea"))
		save_path = "res://validation/sea/verification.json"
	elif "--journal-test" in OS.get_cmdline_user_args():
		save_path = "user://journal_verification.json"
	elif "--weapon-test" in OS.get_cmdline_user_args():
		save_path = "user://weapon_verification.json"
	elif "--ending-test" in OS.get_cmdline_user_args() or "--progress-test" in OS.get_cmdline_user_args():
		save_path = "user://ending_verification.json"
	elif "--feedback-test" in OS.get_cmdline_user_args():
		save_path = "user://feedback_verification.json"
	elif "--shop-test" in OS.get_cmdline_user_args():
		save_path = "user://shop_verification.json"
	elif "--test-drive" in OS.get_cmdline_user_args() or "--rules" in OS.get_cmdline_user_args() or "--ui-smoke" in OS.get_cmdline_user_args() or "--anim-preview" in OS.get_cmdline_user_args():
		save_path = "user://verification.json"
	if "--audio-test" in OS.get_cmdline_user_args():
		save_path = "res://validation/audio/save.json"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://validation/audio"))
	load_game()
	if save_path!="user://journey.json": presentation_path = save_path.get_basename()+"_presentation.json"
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

func initial_profile() -> Dictionary:
	return {"level":1, "xp":0, "materials":{"spirit_sand":0}, "learned_skills":["dash"], "owned_equipment":DB.equipment.initial_owned.duplicate(), "equipped":DB.equipment.initial_equipped.duplicate(), "enhancement_levels":{"weapon":0,"charm":0}, "cleared_levels":[], "first_clear_claims":[]}

func ensure_skill_levels() -> void:
	if not profile.has("skill_levels") or not profile.skill_levels is Dictionary:
		profile.skill_levels = {}
	for skill in DB.combat.skills:
		if not profile.skill_levels.has(skill):
			profile.skill_levels[skill] = 1 if skill in profile.learned_skills else 0
		profile.skill_levels[skill] = clampi(int(profile.skill_levels[skill]),0,int(DB.growth.skill_upgrade.max_level))

func skill_level(skill: String) -> int:
	ensure_skill_levels()
	return int(profile.skill_levels.get(skill,0))

func awakening_points() -> int:
	ensure_skill_levels()
	var points := 0
	for skill in DB.combat.skills:
		if skill in profile.learned_skills:
			points += maxi(0, int(profile.skill_levels[skill]) - 1)
	return points

func awakening_unlocked() -> bool:
	return awakening_points() >= int(DB.combat.awakening.unlock_points)

func skill_cooldown(skill: String) -> float:
	var level = skill_level(skill)
	var base = float(DB.combat.skills[skill].cooldown)
	return maxf(1.0,base-float(maxi(0,level-1))*float(DB.growth.skill_upgrade.cooldown_reduction_per_level))

func skill_damage_multiplier(skill: String) -> float:
	return 1.0+float(maxi(0,skill_level(skill)-1))*float(DB.growth.skill_upgrade.damage_bonus_per_level)

func skill_upgrade_cost(skill: String) -> int:
	var level = skill_level(skill)
	if level<=0 or level>=mini(rank_cap(),int(DB.growth.skill_upgrade.max_level)):
		return -1
	return int(DB.growth.skill_upgrade.cost_by_next_level.get(str(level+1),-1))

func stats() -> Dictionary:
	var hp = int(DB.growth.base_hp + (profile.level - 1) * DB.growth.hp_per_level)
	var attack = int(DB.growth.base_attack + (profile.level - 1) * DB.growth.attack_per_level)
	for id in profile.equipped.values():
		hp += int(DB.items[id].max_hp)
		attack += int(DB.items[id].attack)
	hp += int(profile.enhancement_levels.charm * DB.growth.enhancement.charm_hp_per_level)
	attack += int(profile.enhancement_levels.weapon * DB.growth.enhancement.weapon_attack_per_level)
	return {"hp":hp, "attack":attack}

func new_game() -> bool:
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
	# 每次重新进关从入口开始；海渊和云顶仅在本次运行中保留安全落脚点。
	# 经验/灵砂/装备/技能在获得时已经即时提交，死亡或主动退出都不会丢失。
	checkpoint = {"level_id":id, "checkpoint_id":"run_start", "spawn":[160,620], "cleared_encounter_ids":[], "encounter_reward_claims":[], "boss_defeated":false}
	ensure_journey_progress()
	run_stats = {"level_id":id,"seconds":0.0,"deaths":0,"max_combo":0,"chain":0,"chain_idle":0.0,"frozen":false}
	run_result = {}
	changed.emit()
	return true

func reward(xp: int, sand: int) -> int:
	var old_hp = stats().hp
	profile.xp += xp
	profile.materials.spirit_sand += sand
	while profile.level < DB.growth.max_level and profile.xp >= DB.growth.xp_to_next_level[str(int(profile.level))]:
		profile.xp -= int(DB.growth.xp_to_next_level[str(int(profile.level))])
		profile.level += 1
	if profile.level >= 2 and not "lamp_mark" in profile.learned_skills:
		profile.learned_skills.append("lamp_mark")
	ensure_skill_levels()
	commit()
	return stats().hp - old_hp

## 地面灵砂拾取时调用：只增加材料，不重复触发经验/升级。
func add_sand(amount: int) -> void:
	if amount<=0:
		return
	profile.materials.spirit_sand += amount
	commit()

func complete_level() -> bool:
	if checkpoint.get("boss_defeated", false):
		return true
	var backup_p = profile.duplicate(true)
	var backup_c = checkpoint.duplicate(true)
	# Clear unlocks the next chapter; its lamp and sand are claimed in Tasks.
	var id = checkpoint.get("level_id","level_01")
	ensure_journey_progress()
	if not id in profile.cleared_levels:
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
		return true
	profile = backup_p
	checkpoint = backup_c
	return false

func has_cleared(level_id: String) -> bool:
	return level_id in profile.cleared_levels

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
	return has_cleared("level_01")

func shop_item_unlocked(id: String) -> bool:
	if not shop_unlocked() or not id in DB.equipment.shop_items:
		return false
	return DB.items[id].get("rarity","") != "spirit" or "level_03_rest" in profile.get("shop_flags",[])

## 由云顶崖口休整点调用。
func unlock_spirit_at_rest() -> bool:
	if checkpoint.get("level_id","") != "level_03" or not has_cleared("level_02"):
		return false
	if "level_03_rest" in profile.get("shop_flags",[]):
		return true
	var backup = profile.duplicate(true)
	profile["shop_flags"] = profile.get("shop_flags",[]).duplicate()
	profile.shop_flags.append("level_03_rest")
	if commit():
		return true
	profile = backup
	return false

func purchase_equipment(id: String) -> bool:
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
	if not DB.combat.skills.has(skill) or profile.level<int(DB.combat.skills[skill].learn_level) or skill in profile.learned_skills:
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
	if not safe or not profile.enhancement_levels.has(slot):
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
	if not id in profile.owned_equipment:
		return false
	var slot = DB.items[id].slot
	var previous = profile.equipped[slot]
	profile.equipped[slot] = id
	if commit():
		return true
	profile.equipped[slot] = previous
	return false

func valid_save(value: Variant) -> bool:
	if not value is Dictionary or value.get("schema_version") != 1:
		return false
	var p = value.get("profile", {})
	if not p is Dictionary or not value.get("checkpoint") is Dictionary:
		return false
	for key in initial_profile():
		if not p.has(key):
			return false
	if not p.level is float and not p.level is int:
		return false
	if p.level < 1 or p.level > DB.growth.max_level or p.xp < 0 or p.materials.get("spirit_sand", -1) < 0:
		return false
	for slot in ["weapon", "charm"]:
		if not DB.items.has(p.equipped.get(slot,"")) or DB.items[p.equipped[slot]].slot != slot:
			return false
		if p.enhancement_levels.get(slot,-1) < 0 or p.enhancement_levels[slot] > DB.growth.enhancement.max_level:
			return false
	if p.equipped.has("armor"):
		var armor_id = p.equipped.armor
		if not armor_id is String or not DB.items.has(armor_id):
			return false
		if DB.items[armor_id].slot != "armor" or not armor_id in p.owned_equipment:
			return false
	return true

func load_game() -> bool:
	run_stats = {}
	run_result = {}
	for path in [save_path, save_path + ".bak"]:
		if FileAccess.file_exists(path):
			var parser = JSON.new()
			if parser.parse(FileAccess.get_file_as_string(path)) != OK:
				continue
			var value = parser.data
			if valid_save(value):
				profile = value.profile.duplicate(true)
				profile.level = int(profile.level)
				profile.xp = int(profile.xp)
				profile.materials.spirit_sand = int(profile.materials.spirit_sand)
				# Older saves acquire the original clothing slot without changing their gear.
				if not profile.equipped.has("armor"):
					profile.equipped.armor = DB.equipment.initial_equipped.armor
				if not "travel_clothes" in profile.owned_equipment:
					profile.owned_equipment.append("travel_clothes")
				for slot in profile.enhancement_levels:
					profile.enhancement_levels[slot] = int(profile.enhancement_levels[slot])
				ensure_skill_levels()
				ensure_journey_progress()
				# 不从存档恢复关内位置；每次重新进关从该关入口开始。
				checkpoint = {}
				committed = {"schema_version":1,"profile":profile.duplicate(true),"checkpoint":{}}
				recovered_backup = path.ends_with(".bak")
				return true
	profile = initial_profile()
	ensure_skill_levels()
	ensure_journey_progress()
	checkpoint = {}
	committed = {"schema_version":1, "profile":profile.duplicate(true), "checkpoint":{}}
	return false

func rollback() -> void:
	profile = committed.profile.duplicate(true)
	checkpoint = committed.checkpoint.duplicate(true)
	changed.emit()

func ensure_journey_progress() -> void:
	# Old saves already played their lamp ceremonies. Preserve those lamps;
	# new task sand may still be collected once, without replaying the ceremony.
	if not profile.get("journey_progress") is Dictionary:
		profile.journey_progress = {"lamps":profile.cleared_levels.duplicate(),"quest_claims":[],"achievement_claims":[],"milestone_claims":[],"results":{}}
	var progress: Dictionary = profile.journey_progress
	for key in ["lamps","quest_claims","achievement_claims","milestone_claims"]:
		if not progress.get(key) is Array:
			progress[key] = []
	if not progress.get("results") is Dictionary:
		progress.results = {}
	# JSON numbers reload as floats. Stable string keys prevent a saved numeric
	# threshold from becoming claimable again after reloading the profile.
	var milestone_keys: Array = []
	for value in progress.milestone_claims:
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

func achievement_ready(entry: Dictionary) -> bool:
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
			for skill in DB.combat.skills:
				if not skill in profile.learned_skills:
					return false
			return true
		"awakening": return awakening_unlocked()
		"armors": return ["copper_armor","silver_armor","gold_armor"].all(func(id):return id in profile.owned_equipment)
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

func commit() -> bool:
	var value = {"schema_version":1, "profile":profile.duplicate(true), "checkpoint":checkpoint.duplicate(true)}
	var temp = save_path + ".tmp"
	var file = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		save_error = "无法写入存档，原存档已保留。"
		return false
	file.store_string(JSON.stringify(value, "\t"))
	file.flush()
	var write_error = file.get_error()
	file.close()
	if write_error != OK or not valid_save(JSON.parse_string(FileAccess.get_file_as_string(temp))):
		save_error = "存档校验失败，原存档已保留。"
		return false
	var absolute = ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(save_path):
		var parser = JSON.new()
		if parser.parse(FileAccess.get_file_as_string(save_path)) == OK and valid_save(parser.data):
			if DirAccess.copy_absolute(absolute, absolute + ".bak") != OK:
				save_error = "无法备份存档，未覆盖原存档。"
				return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), absolute) != OK:
		save_error = "无法提交存档，原存档已保留。"
		return false
	committed = value.duplicate(true)
	save_error = ""
	changed.emit()
	return true
