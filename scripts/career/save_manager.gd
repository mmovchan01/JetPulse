class_name SaveManager
extends RefCounted

## Handles JSON persistence for career progress, records, journal, and quality settings.

const DEFAULT_PATH: String = "user://jetpulse_save.json"
const MAX_JOURNAL_ENTRIES: int = 80

var save_path: String = DEFAULT_PATH
var journal: Array[Dictionary] = []
var quality_preset: int = 2   # 0=Низкое, 1=Среднее, 2=Высокое
var particle_density: int = 2 # 0=Низкая (180), 1=Средняя (360), 2=Высокая (640)
var sdfgi_enabled: bool = false
var master_volume: float = 0.75
var total_runs: int = 0


func _init(custom_path: String = DEFAULT_PATH) -> void:
	save_path = custom_path


func load_progress(
	evaluator: MissionEvaluator,
	utube_evaluator: UTubeMissionEvaluator = null,
	valved_evaluator: ValvedMissionEvaluator = null,
	turbine_evaluator: TurbineMissionEvaluator = null,
	turbojet_evaluator: TurbojetMissionEvaluator = null
) -> void:
	if not FileAccess.file_exists(save_path):
		return
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	if evaluator != null and data.has("career") and typeof(data["career"]) == TYPE_DICTIONARY:
		evaluator.load_from_dict(data["career"])
	if utube_evaluator != null and data.has("utube_career") and typeof(data["utube_career"]) == TYPE_DICTIONARY:
		utube_evaluator.load_from_dict(data["utube_career"])
	if valved_evaluator != null and data.has("valved_career") and typeof(data["valved_career"]) == TYPE_DICTIONARY:
		valved_evaluator.load_from_dict(data["valved_career"])
	if turbine_evaluator != null and data.has("turbine_career") and typeof(data["turbine_career"]) == TYPE_DICTIONARY:
		turbine_evaluator.load_from_dict(data["turbine_career"])
	if turbojet_evaluator != null and data.has("turbojet_career") and typeof(data["turbojet_career"]) == TYPE_DICTIONARY:
		turbojet_evaluator.load_from_dict(data["turbojet_career"])
	quality_preset = clampi(int(data.get("quality_preset", 2)), 0, 2)
	particle_density = clampi(int(data.get("particle_density", quality_preset)), 0, 2)
	sdfgi_enabled = bool(data.get("sdfgi_enabled", false))
	master_volume = clampf(float(data.get("master_volume", 0.75)), 0.0, 1.0)
	total_runs = int(data.get("total_runs", 0))
	journal.clear()
	var raw_journal: Variant = data.get("journal", [])
	if typeof(raw_journal) == TYPE_ARRAY:
		for item: Variant in raw_journal:
			if typeof(item) == TYPE_DICTIONARY:
				journal.append(item)


func save_progress(
	evaluator: MissionEvaluator,
	utube_evaluator: UTubeMissionEvaluator = null,
	valved_evaluator: ValvedMissionEvaluator = null,
	turbine_evaluator: TurbineMissionEvaluator = null,
	turbojet_evaluator: TurbojetMissionEvaluator = null
) -> bool:
	var payload: Dictionary = {
		"version": 5,
		"quality_preset": quality_preset,
		"particle_density": particle_density,
		"sdfgi_enabled": sdfgi_enabled,
		"master_volume": master_volume,
		"total_runs": total_runs,
		"career": evaluator.to_dict() if evaluator != null else {},
		"utube_career": utube_evaluator.to_dict() if utube_evaluator != null else {},
		"valved_career": valved_evaluator.to_dict() if valved_evaluator != null else {},
		"turbine_career": turbine_evaluator.to_dict() if turbine_evaluator != null else {},
		"turbojet_career": turbojet_evaluator.to_dict() if turbojet_evaluator != null else {},
		"journal": journal,
	}
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


func append_journal(entries: Array[Dictionary]) -> void:
	for entry: Dictionary in entries:
		journal.push_front(entry)
	while journal.size() > MAX_JOURNAL_ENTRIES:
		journal.pop_back()


func export_csv(csv_text: String, custom_dir: String = "user://exports") -> String:
	var abs_dir: String = ProjectSettings.globalize_path(custom_dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var stamp: String = Time.get_datetime_string_from_system(true).replace(":", "-").replace("T", "_")
	var file_path: String = custom_dir.path_join("jetpulse_run_%s.csv" % stamp)
	var file: FileAccess = FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return ""
	# UTF-8 BOM makes Russian/Excel open columns cleanly on Windows
	file.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	file.store_string(csv_text)
	file.close()
	return ProjectSettings.globalize_path(file_path)
