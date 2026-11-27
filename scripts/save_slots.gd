extends RefCounted

const IDS = ["slot_01", "slot_02", "slot_03"]

var root: String
var validator: Callable

func configure(root_path: String, save_validator: Callable) -> void:
	root = root_path
	validator = save_validator

func path_for(slot_id: String) -> String:
	return root.path_join(slot_id + ".json") if slot_id in IDS else ""

func list_slots() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for slot_id in IDS:
		var path := path_for(slot_id)
		var entry := {"slot_id":slot_id, "status":"empty", "character_id":"", "level":0, "cleared_count":0, "updated_at_utc":"", "error":""}
		if document_exists(path):
			var result := read_slot(slot_id)
			entry.status = "corrupt"
			entry.error = result.error
			if result.ok:
				entry.status = "recovered" if result.recovered else "valid"
				entry.character_id = result.data.profile.character_id
				entry.level = int(result.data.profile.level)
				entry.cleared_count = result.data.profile.cleared_levels.size()
				entry.updated_at_utc = result.data.updated_at_utc
		entries.append(entry)
	return entries

func valid_slot(value: Variant, slot_id: String) -> bool:
	return value is Dictionary and value.get("schema_version") == 2 and value.get("slot_id") == slot_id and validator.call(value)

func read_slot(slot_id: String) -> Dictionary:
	var path := path_for(slot_id)
	if path.is_empty():
		return failure("没有这个存档槽。")
	var result := read_document(path, valid_slot.bind(slot_id))
	if not result.ok:
		result.error = "存档与备份均无法读取或校验失败。" if document_exists(path) else "该存档槽为空。"
	return result

func write_slot(slot_id: String, value: Dictionary, create_only: bool = false) -> Dictionary:
	var path := path_for(slot_id)
	if path.is_empty():
		return failure("没有这个存档槽。")
	if create_only and document_exists(path):
		return failure("该存档槽已有文件。")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root)) != OK:
		return failure("无法创建存档目录。")
	return write_document(path, value, valid_slot.bind(slot_id))

func remove_slot(slot_id: String) -> Dictionary:
	var path := path_for(slot_id)
	if path.is_empty():
		return failure("没有这个存档槽。")
	var remaining: Array[String] = []
	for candidate in [path, path + ".bak", path + ".tmp"]:
		if DirAccess.dir_exists_absolute(candidate) or (FileAccess.file_exists(candidate) and DirAccess.remove_absolute(candidate) != OK):
			remaining.append(candidate.get_file())
	if not remaining.is_empty():
		return failure("无法移除文件：%s" % "、".join(remaining))
	return success({})

static func document_exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") or DirAccess.dir_exists_absolute(path) or DirAccess.dir_exists_absolute(path + ".bak")

static func parse_document(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return parser.data

static func read_document(path: String, check: Callable) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		var value = parse_document(candidate)
		if check.call(value):
			return success(value, candidate != path)
	return failure("文件与备份均无法读取或校验失败。")

static func write_document(path: String, value: Dictionary, check: Callable) -> Dictionary:
	if not check.call(value):
		return failure("存档校验失败，原存档已保留。")
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return failure("无法写入存档临时文件。")
	file.store_string(JSON.stringify(value, "\t", true, true))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or not check.call(parse_document(temp)):
		return failure("存档临时文件校验失败，原存档已保留。")
	if check.call(parse_document(path)):
		if DirAccess.copy_absolute(path, path + ".bak") != OK:
			return failure("无法备份存档，原存档已保留。")
	# With a corrupt primary, keep the already validated backup until a new primary is committed.
	if DirAccess.rename_absolute(temp, path) != OK:
		return failure("无法提交存档，原存档已保留。")
	return success(value)

static func failure(message: String) -> Dictionary:
	return {"ok":false, "data":{}, "recovered":false, "error":message}

static func success(value: Dictionary, recovered: bool = false) -> Dictionary:
	return {"ok":true, "data":value, "recovered":recovered, "error":""}
