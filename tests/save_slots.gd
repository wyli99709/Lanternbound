extends Node

const Store = preload("res://scripts/save_slots.gd")
const ROOT := "res://validation/ranged/save_slots"
const POINTER := ROOT + "/latest_run.txt"
var run := ROOT
var results: Array[Dictionary] = []
var failures := 0

func _ready() -> void:
	await get_tree().process_frame
	var restart := "--save-slots-restart" in OS.get_cmdline_user_args()
	var id := FileAccess.get_file_as_string(POINTER).strip_edges() if restart else str(Time.get_ticks_usec() + OS.get_process_id() * 100000 + int(Time.get_unix_time_from_system()) * 100000000)
	if not id.is_valid_int():
		check(false, "previous isolated fixture exists")
	else:
		run = ROOT.path_join(id)
		if restart:
			verify_restart()
		else:
			verify_migration()
			verify_markers()
			verify_failed_writes()
			if failures == 0:
				write(POINTER, id)
	write(run.path_join("restart_report.json" if restart else "report.json"),
		JSON.stringify({"checks":results, "failures":failures}, "  "))
	print("SAVE SLOTS RESULT ", results.size(), " checks; ", failures, " failures; ", run)
	GameAudio.quit_game(int(failures > 0))

func check(ok: bool, label: String) -> void:
	results.append({"passed":ok, "check":label})
	failures += int(not ok)
	print("SAVE SLOTS ", "PASS " if ok else "FAIL ", label)

func write(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "cannot write fixture " + path)
	else:
		file.store_string(content)

func configure(name_: String) -> void:
	Session.configure_slots(run.path_join(name_))

func seed_legacy() -> bool:
	var snapshot := "res://validation/ranged/legacy_snapshot"
	if not FileAccess.file_exists(snapshot + "/journey.json"):
		snapshot = "res://validation/pre_ranged_20261127"
	var ok := true
	for name in ["journey.json", "journey.json.bak", "presentation.json"]:
		ok = DirAccess.copy_absolute(snapshot.path_join(name), Session.legacy_save_path.get_base_dir().path_join(name)) == OK and ok
	Session.load_presentation()
	check(ok, "actual legacy files copied to " + Session.legacy_save_path.get_base_dir())
	return ok

func slot(id: String) -> String:
	return Session.slots.path_for(id)

func marker() -> String:
	return Session.slot_root.path_join("legacy_import.json")

func hash_at(path: String) -> String:
	return FileAccess.get_sha256(path)

func equal_profile(expected: Dictionary, actual: Dictionary) -> bool:
	# Compare JSON values: the activated profile normalizes a few whole numbers to ints.
	var normalized = JSON.parse_string(JSON.stringify(actual, "", true, true))
	return JSON.stringify(expected, "", true, true) == JSON.stringify(normalized, "", true, true)

func verify_migration() -> void:
	configure("normal")
	if not seed_legacy():
		return
	var original: Dictionary = Store.parse_document(Session.legacy_save_path).profile.duplicate(true)
	original.character_id = "ashuo"
	var legacy := hash_at(Session.legacy_save_path)
	var backup := hash_at(Session.legacy_save_path + ".bak")
	check(Session.import_legacy_if_needed() and Session.active_slot_id.is_empty(), "migrate without auto-selection")
	var imported: Dictionary = Session.slots.read_slot("slot_01")
	if not imported.ok:
		check(false, "actual schema 1 save imports as schema 2")
		return
	check(equal_profile(original, imported.data.profile),
		"actual legacy full profile is equal after adding only character_id")
	check(imported.data.legacy_source_sha256 == legacy and original.level == 10 and original.xp == 31100,
		"source hash and existing level-ten XP match")
	var first_hash := hash_at(slot("slot_01"))
	check(Session.import_legacy_if_needed() and hash_at(slot("slot_01")) == first_hash, "repeated import preserves slot bytes")
	check(Session.open_slot("slot_01") and equal_profile(original, Session.profile) and Session.checkpoint.is_empty()
		and Session.run_stats.is_empty() and Session.run_result.is_empty(), "open Ashuo with a clean run")
	check(Session.create_slot("slot_02", "shuangzhi") and Session.stats() == {"hp":100,"attack":12}
		and Session.profile.equipped.is_empty() and Session.profile.learned_skills.is_empty(), "new Shuangzhi starts with baseline stats and empty abilities")
	check(Session.reward(int(DB.growth.xp_to_next_level["1"]) + 4, 22) == 15 and Session.profile.level == 2
		and Session.stats() == {"hp":115,"attack":14} and Session.profile.learned_skills.is_empty(),
		"level two advances shared stats and grants no lamp mark")
	var ranged: Dictionary = Session.profile.duplicate(true)
	check(not Session.learn_skill("dash") and not Session.upgrade_skill("dash") and not Session.equip("mist_staff")
		and not Session.enhance("weapon", true) and not Session.purchase_equipment("mist_staff") and Session.profile == ranged,
		"deferred skill and equipment APIs preserve profile and sand")
	check(not Session.achievement_ready({"condition":"skills"}) and not Session.achievement_ready({"condition":"awakening"})
		and not Session.achievement_ready({"condition":"armors"}), "empty abilities cannot satisfy deferred achievements")
	check(Session.begin_run() and Session.complete_level() and Session.claim_quest("level_01")
		and Session.has_lamp("level_01") and Session.quest_claimed("level_01"), "Shuangzhi clear, task and lamp save")
	check(Session.open_slot("slot_01") and equal_profile(original, Session.profile), "Shuangzhi progression leaves Ashuo's profile intact")
	check(Session.open_slot("slot_02") and Session.profile.xp == 4 and Session.profile.materials.spirit_sand == 42
		and Session.has_lamp("level_01") and Session.quest_claimed("level_01"), "Shuangzhi disk reload restores its own growth")
	check(Session.create_slot("slot_03", "shuangzhi") and Session.profile.level == 1 and not Session.has_lamp("level_01"),
		"second Shuangzhi slot starts independently")
	var active: Dictionary = Session.profile.duplicate(true)
	check(Session.list_slots().all(func(entry): return entry.status == "valid") and Session.profile == active
		and Session.active_slot_id == "slot_03", "full scan leaves the active slot alone")
	check(not Session.create_slot("slot_03", "ashuo") and not Session.create_slot("slot_04", "ashuo"),
		"duplicate create and fourth slot rejected")
	check(Session.mark_opening_seen() and Session.leave_slot() and Session.open_slot("slot_02") and Session.opening_seen(),
		"opening record is global inside this isolated profile root")
	check(hash_at(Session.legacy_save_path) == legacy and hash_at(Session.legacy_save_path + ".bak") == backup, "legacy main and backup preserve bytes")

func verify_restart() -> void:
	configure("normal")
	check(Session.import_legacy_if_needed() and Session.active_slot_id.is_empty(), "new process recognizes completed migration")
	check(Session.open_slot("slot_02") and Session.character_id() == "shuangzhi" and Session.profile.level == 2
		and Session.profile.xp == 4 and Session.profile.materials.spirit_sand == 42 and Session.has_lamp("level_01")
		and Session.checkpoint.is_empty(), "new process resumes Shuangzhi growth and clears transient run")
	check(Session.open_slot("slot_01") and Session.character_id() == "ashuo" and Session.profile.xp == 31100
		and Session.profile.cleared_levels.size() == 3 and Session.opening_seen(), "new process resumes original Ashuo progress")
	var other := hash_at(slot("slot_02"))
	var stamp := hash_at(marker())
	check(Session.leave_slot() and Session.delete_slot("slot_01") and Session.import_legacy_if_needed()
		and Session.list_slots()[0].status == "empty" and hash_at(marker()) == stamp and hash_at(slot("slot_02")) == other,
		"confirmed deletion touches only its slot, marker prevents reimport")

func verify_markers() -> void:
	configure("interrupted_marker")
	if not seed_legacy():
		return
	var stamp := marker()
	DirAccess.make_dir_recursive_absolute(stamp + ".tmp")
	check(not Session.import_legacy_if_needed() and Session.list_slots()[0].status == "valid",
		"marker write failure retains already imported slot")
	DirAccess.remove_absolute(stamp + ".tmp")
	check(Session.open_slot("slot_01"), "imported slot can be opened before retrying marker")
	Session.add_sand(5)
	var current := hash_at(slot("slot_01"))
	check(Session.import_legacy_if_needed() and hash_at(slot("slot_01")) == current,
		"source hash repairs interrupted marker even after continued play")
	write(stamp, "{bad")
	check(Session.import_legacy_if_needed(), "corrupt marker recovers from backup")
	write(stamp, "{bad")
	write(stamp + ".bak", "{bad")
	check(not Session.import_legacy_if_needed(), "two bad marker copies report recovery error")
	configure("occupied")
	check(Session.create_slot("slot_01", "shuangzhi"), "create first slot before copying archive")
	if seed_legacy():
		current = hash_at(slot("slot_01"))
		check(not Session.import_legacy_if_needed() and hash_at(slot("slot_01")) == current,
			"migration preserves unrelated slot 01")
	configure("legacy_backup")
	if seed_legacy():
		write(Session.legacy_save_path, "{bad")
		check(Session.import_legacy_if_needed() and Session.legacy_import_recovered, "valid legacy backup imported and identified")
	configure("legacy_bad")
	write(Session.legacy_save_path, "{bad")
	write(Session.legacy_save_path + ".bak", "{bad")
	check(not Session.import_legacy_if_needed() and Session.create_slot("slot_02", "shuangzhi"),
		"two bad legacy files permit creating a different slot")

func verify_failed_writes() -> void:
	configure("writes")
	check(Session.create_slot("slot_01", "shuangzhi") and Session.create_slot("slot_02", "ashuo")
		and Session.open_slot("slot_01"), "prepare two types of slot for I/O cases")
	Session.add_sand(7)
	var path := slot("slot_01")
	write(path, "{bad")
	check(Session.list_slots()[0].status == "recovered" and Session.open_slot("slot_01") and Session.recovered_backup
		and Session.profile.materials.spirit_sand == 0, "bad main recovers valid backup")
	check(Session.commit() and Session.list_slots()[0].status == "valid", "commit repairs main without losing good backup")
	var other := slot("slot_02")
	var invalid: Dictionary = Store.parse_document(other)
	invalid.profile.character_id = "unknown_hero"
	write(other, JSON.stringify(invalid))
	check(Session.list_slots()[1].status == "corrupt" and not Session.open_slot("slot_02"), "unknown role rejected")
	invalid.profile.character_id = "ashuo"
	invalid.slot_id = "slot_03"
	write(other, JSON.stringify(invalid))
	write(other + ".bak", "{bad")
	check(Session.list_slots()[1].status == "corrupt" and not Session.open_slot("slot_02")
		and Session.active_slot_id == "slot_01", "mismatched slot and bad backup leave activity intact")
	var third := slot("slot_03")
	DirAccess.make_dir_recursive_absolute(third + ".tmp")
	check(not Session.create_slot("slot_03", "ashuo") and Session.active_slot_id == "slot_01", "temporary write failure prevents partial creation")
	DirAccess.remove_absolute(third + ".tmp")
	check(Session.create_slot("slot_03", "ashuo") and Session.open_slot("slot_01"), "creation succeeds on retry")
	var revision: int = Session.committed.revision
	DirAccess.make_dir_recursive_absolute(path + ".tmp")
	Session.add_sand(9)
	check(Session.has_unsaved_growth() and Session.profile.materials.spirit_sand == 9 and Session.committed.revision == revision,
		"failed write preserves in-memory reward and committed revision")
	check(not Session.leave_slot() and not Session.open_slot("slot_03") and not Session.delete_slot("slot_01")
		and Session.save_path == path, "pending growth protects active slot during switch and deletion")
	DirAccess.remove_absolute(path + ".tmp")
	check(Session.open_slot("slot_03") and Session.open_slot("slot_01") and Session.profile.materials.spirit_sand == 9
		and not Session.has_unsaved_growth(), "retry persists growth before switching")
