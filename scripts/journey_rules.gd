extends RefCounted
## Shared, visible grading rules; presentation never invents a result.

static var content: Dictionary = {}

static func data() -> Dictionary:
	if content.is_empty():
		content = JSON.parse_string(FileAccess.get_file_as_string("res://data/journey_progress.json"))
	return content

static func chapter(id: String) -> Dictionary:
	for entry in data().chapters:
		if entry.id == id:
			return entry
	return {}

static func format_time(seconds: float) -> String:
	var total = maxi(0, ceili(seconds))
	return "%02d:%02d" % [total / 60, total % 60]

static func evaluate(id: String, seconds: float, hp: int, max_hp: int, deaths: int, combo: int = 0) -> Dictionary:
	var percent = clampi(floori(float(hp) * 100.0 / maxi(1, max_hp) + 0.00001), 0, 100)
	var result = {"level_id":id,"seconds":maxf(0,seconds),"hp":hp,"max_hp":max_hp,"hp_percent":percent,"deaths":maxi(0,deaths),"max_combo":maxi(0,combo),"grade":"丙","rank":0}
	var entry = chapter(id)
	if entry.is_empty():
		return result
	for i in data().grades.size():
		var grade = data().grades[i]
		if seconds <= entry.times[i] and percent >= grade.min_hp and deaths <= grade.max_deaths:
			result.grade = grade.name
			result.rank = int(grade.rank)
			break
	return result

static func rules_text(id: String) -> String:
	var entry = chapter(id)
	var lines: PackedStringArray = []
	for i in data().grades.size():
		var grade = data().grades[i]
		lines.append("%s  ≤%s · 生命≥%d%% · 倒下≤%d次" % [grade.name,format_time(entry.times[i]),grade.min_hp,grade.max_deaths])
	lines.append("丙  完成通关；各档须同时满足以上条件")
	return "\n".join(lines)
