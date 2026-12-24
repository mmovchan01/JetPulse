class_name SaveManager
extends RefCounted

## Handles JSON persistence for career progress, records, journal, and quality settings.

const DEFAULT_PATH: String = "user://jetpulse_save.json"
const MAX_JOURNAL_ENTRIES: int = 80

var save_path: String = DEFAULT_PATH
var forbid_production_path: bool = false
var log_guard_errors: bool = true
var last_guard_error: String = ""
var journal: Array[Dictionary] = []
var quality_preset: int = 2   # 0=Низкое, 1=Среднее, 2=Высокое
var particle_density: int = 2 # 0=Низкая (180), 1=Средняя (360), 2=Высокая (640)
var sdfgi_enabled: bool = false
var master_volume: float = 0.75
var total_runs: int = 0


func _init(custom_path: String = DEFAULT_PATH, block_prod: bool = false) -> void:
	save_path = custom_path
	forbid_production_path = block_prod


static func create_for_test(custom_path: String) -> SaveManager:
	var mgr: SaveManager = SaveManager.new(custom_path, true)
	if mgr.is_production_path():
		mgr.last_guard_error = "SaveManager.create_for_test refused production save path: " + custom_path
		push_error(mgr.last_guard_error)
	return mgr


func is_production_path() -> bool:
	return save_path == DEFAULT_PATH or save_path.get_file() == DEFAULT_PATH.get_file()


func load_progress(
	evaluator: MissionEvaluator,
	utube_evaluator: UTubeMissionEvaluator = null,
	valved_evaluator: ValvedMissionEvaluator = null,
	turbine_evaluator: TurbineMissionEvaluator = null,
	turbojet_evaluator: TurbojetMissionEvaluator = null
) -> void:
	if forbid_production_path and is_production_path():
		last_guard_error = "SaveManager blocked test load from production save path: " + save_path
		if log_guard_errors:
			push_error(last_guard_error)
		return
	if not FileAccess.file_exists(save_path):
		return
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return
	var raw: String = file.get_as_text()
	file.close()
	if raw.strip_edges() == "":
		return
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
	var q_raw: Variant = data.get("quality_preset", 2)
	quality_preset = clampi(int(q_raw) if (typeof(q_raw) == TYPE_INT or typeof(q_raw) == TYPE_FLOAT) else 2, 0, 2)
	var pd_raw: Variant = data.get("particle_density", quality_preset)
	particle_density = clampi(int(pd_raw) if (typeof(pd_raw) == TYPE_INT or typeof(pd_raw) == TYPE_FLOAT) else quality_preset, 0, 2)
	var sdfgi_raw: Variant = data.get("sdfgi_enabled", false)
	sdfgi_enabled = bool(sdfgi_raw) if typeof(sdfgi_raw) == TYPE_BOOL else false
	var vol_raw: Variant = data.get("master_volume", 0.75)
	master_volume = clampf(float(vol_raw) if (typeof(vol_raw) == TYPE_INT or typeof(vol_raw) == TYPE_FLOAT) else 0.75, 0.0, 1.0)
	var runs_raw: Variant = data.get("total_runs", 0)
	total_runs = maxi(0, int(runs_raw) if (typeof(runs_raw) == TYPE_INT or typeof(runs_raw) == TYPE_FLOAT) else 0)
	journal.clear()
	var raw_journal: Variant = data.get("journal", [])
	if typeof(raw_journal) == TYPE_ARRAY:
		for item: Variant in raw_journal:
			if typeof(item) == TYPE_DICTIONARY:
				journal.append(item)
				if journal.size() >= MAX_JOURNAL_ENTRIES:
					break


func save_progress(
	evaluator: MissionEvaluator,
	utube_evaluator: UTubeMissionEvaluator = null,
	valved_evaluator: ValvedMissionEvaluator = null,
	turbine_evaluator: TurbineMissionEvaluator = null,
	turbojet_evaluator: TurbojetMissionEvaluator = null
) -> bool:
	if forbid_production_path and is_production_path():
		last_guard_error = "SaveManager fail-fast: test attempted to write production save path: " + save_path
		if log_guard_errors:
			push_error(last_guard_error)
		return false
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
