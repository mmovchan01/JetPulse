class_name ValvedMissionEvaluator
extends RefCounted

## Evaluates Stage 4 (Level 3 — Valved Reed Pulsejet) 4 Russian missions tied strictly to ValvedState.
## Includes Before/After comparison of a damaged vs replaced reed valve.
## Completing all 4 missions unlocks Level 4 (turbocharger gas turbine — next stage).

const M1_VALVED_RUN: String = "L3_M1_VALVED_RUN"           # Stable run > 5 s
const M2_COMPARE_VALVE: String = "L3_M2_COMPARE_VALVE"     # Before (damaged) vs After (replaced)
const M3_SLOWMO_INSPECT: String = "L3_M3_SLOWMO_INSPECT"   # Cutaway + slow-mo + valve inspection
const M4_FAILURE_THEORY: String = "L3_M4_FAILURE_THEORY"   # Valve failure + comparison lesson read

var completed_missions: Dictionary = {}
var achievements: Dictionary = {}
var sandbox_unlocked: bool = false
var level4_unlocked: bool = false

# Before/After damaged valve comparison records (measured live from ValvedState!)
var before_measured: bool = false
var before_thrust_gf: float = 0.0
var before_leak_pct: float = 0.0
var before_freq_hz: float = 0.0
var after_measured: bool = false
var after_thrust_gf: float = 0.0
var after_leak_pct: float = 0.0
var after_freq_hz: float = 0.0
var valve_replaced_after_damage: bool = false

var saw_slowmo_cutaway: bool = false
var saw_valve_inspection: bool = false
var saw_valve_failure: bool = false
var lesson_read: bool = false

var max_avg_thrust_gf: float = 0.0
var max_peak_thrust_gf: float = 0.0
var min_freq_hz: float = 0.0
var max_freq_hz: float = 0.0
var max_valve_temp_c: float = 20.0

var _pending_notifications: Array[String] = []
var _pending_journal: Array[Dictionary] = []
var _all_complete_flag: bool = false
var _last_crack_cnt: int = 0
var _last_fail_cnt: int = 0


func load_from_dict(data: Dictionary) -> void:
	var cm: Variant = data.get("completed_missions", {})
	completed_missions = cm.duplicate() if typeof(cm) == TYPE_DICTIONARY else {}
	var ach: Variant = data.get("achievements", {})
	achievements = ach.duplicate() if typeof(ach) == TYPE_DICTIONARY else {}
	sandbox_unlocked = bool(data.get("sandbox_unlocked", false))
	level4_unlocked = bool(data.get("level4_unlocked", false))
	before_measured = bool(data.get("before_measured", false))
	before_thrust_gf = float(data.get("before_thrust_gf", 0.0))
	before_leak_pct = float(data.get("before_leak_pct", 0.0))
	before_freq_hz = float(data.get("before_freq_hz", 0.0))
	after_measured = bool(data.get("after_measured", false))
	after_thrust_gf = float(data.get("after_thrust_gf", 0.0))
	after_leak_pct = float(data.get("after_leak_pct", 0.0))
	after_freq_hz = float(data.get("after_freq_hz", 0.0))
	valve_replaced_after_damage = bool(data.get("valve_replaced_after_damage", false))
	saw_slowmo_cutaway = bool(data.get("saw_slowmo_cutaway", false))
	saw_valve_inspection = bool(data.get("saw_valve_inspection", false))
	saw_valve_failure = bool(data.get("saw_valve_failure", false))
	lesson_read = bool(data.get("lesson_read", false))
	max_avg_thrust_gf = float(data.get("max_avg_thrust_gf", 0.0))
	max_peak_thrust_gf = float(data.get("max_peak_thrust_gf", 0.0))
	min_freq_hz = float(data.get("min_freq_hz", 0.0))
	max_freq_hz = float(data.get("max_freq_hz", 0.0))
	max_valve_temp_c = float(data.get("max_valve_temp_c", 20.0))


func to_dict() -> Dictionary:
	return {
		"completed_missions": completed_missions.duplicate(),
		"achievements": achievements.duplicate(),
		"sandbox_unlocked": sandbox_unlocked,
		"level4_unlocked": level4_unlocked,
		"before_measured": before_measured,
		"before_thrust_gf": before_thrust_gf,
		"before_leak_pct": before_leak_pct,
		"before_freq_hz": before_freq_hz,
		"after_measured": after_measured,
		"after_thrust_gf": after_thrust_gf,
		"after_leak_pct": after_leak_pct,
		"after_freq_hz": after_freq_hz,
		"valve_replaced_after_damage": valve_replaced_after_damage,
		"saw_slowmo_cutaway": saw_slowmo_cutaway,
		"saw_valve_inspection": saw_valve_inspection,
		"saw_valve_failure": saw_valve_failure,
		"lesson_read": lesson_read,
		"max_avg_thrust_gf": max_avg_thrust_gf,
		"max_peak_thrust_gf": max_peak_thrust_gf,
		"min_freq_hz": min_freq_hz,
		"max_freq_hz": max_freq_hz,
		"max_valve_temp_c": max_valve_temp_c,
	}


func notify_valve_replaced(old_damaged: bool, new_damaged: bool, s: ValvedState) -> void:
	if old_damaged and not new_damaged:
		valve_replaced_after_damage = true
		_unlock_achievement("ach_l3_mechanic", "Механик клапанов")
		_log_journal("Заменён повреждённый лепестковый клапан на исправный", s)


func mark_valve_inspected(s: ValvedState = null) -> void:
	if not saw_valve_inspection:
		saw_valve_inspection = true
		if s != null:
			_log_journal("Проведён осмотр лепесткового клапана (зазор %.2f мм, усталость %.0f%%)" % [s.valve_leak_gap_mm, s.valve_fatigue * 100.0], s)
	_check_m3()


func mark_lesson_read(s: ValvedState = null) -> void:
	if lesson_read:
		return
	lesson_read = true
	if s != null:
		_log_journal("Изучено сравнение клапанного ПуВРД (λ/4) с банкой и U-трубой", s)
	_check_m4()


func consume_all_complete_flag() -> bool:
	if _all_complete_flag:
		_all_complete_flag = false
		return true
	return false


func is_level3_mastered() -> bool:
	return (
		completed_missions.has(M1_VALVED_RUN)
		and completed_missions.has(M2_COMPARE_VALVE)
		and completed_missions.has(M3_SLOWMO_INSPECT)
		and completed_missions.has(M4_FAILURE_THEORY)
	)


func evaluate(s: ValvedState, cutaway_active: bool, time_scale: float, _dt_s: float) -> void:
	if s.avg_thrust_gf > max_avg_thrust_gf:
		max_avg_thrust_gf = s.avg_thrust_gf
	if s.peak_thrust_gf > max_peak_thrust_gf:
		max_peak_thrust_gf = s.peak_thrust_gf
	var vt_c: float = s.valve_temp_k - 273.15
	if vt_c > max_valve_temp_c:
		max_valve_temp_c = vt_c

	if s.running and s.pulse_freq_hz > 35.0:
		if min_freq_hz <= 0.0 or s.pulse_freq_hz < min_freq_hz:
			min_freq_hz = s.pulse_freq_hz
		if s.pulse_freq_hz > max_freq_hz:
			max_freq_hz = s.pulse_freq_hz

		if cutaway_active and time_scale <= 0.15:
			if not saw_slowmo_cutaway:
				saw_slowmo_cutaway = true
				_unlock_achievement("ach_l3_slowmo_reed", "Рентген лепестка")
				_log_journal("Наблюдение движения лепестков и обратной утечки в разрезе при замедлении", s)
			_check_m3()

	# M1: Stable valved run > 5.0 s
	if not completed_missions.has(M1_VALVED_RUN) and s.assembly_complete and s.stable_run_s > 5.0:
		sandbox_unlocked = true
		_complete_mission(M1_VALVED_RUN, "Пуск клапанного ПуВРД")
		_pending_notifications.append("Песочница Уровня 3 разблокирована!")
		_log_journal("Устойчивая работа клапанного ПуВРД > 5 с (%.1f Гц, %.1f гс)" % [s.pulse_freq_hz, s.avg_thrust_gf], s)

	# M2: Measure Before (damaged valve) -> Replace -> Measure After (healthy valve)
	if s.running and s.is_valve_damaged() and s.damage_run_s >= 1.5 and not before_measured:
		before_measured = true
		before_thrust_gf = s.avg_thrust_gf
		before_leak_pct = s.reverse_leak_frac * 100.0
		before_freq_hz = s.pulse_freq_hz
		_log_journal("Замер ДО замены клапана: %.1f гс, утечка %.0f%%" % [before_thrust_gf, before_leak_pct], s)

	if before_measured and valve_replaced_after_damage and s.running and (not s.is_valve_damaged()) and s.current_valve_run_s >= 1.5:
		if not after_measured:
			after_measured = true
			after_thrust_gf = s.avg_thrust_gf
			after_leak_pct = s.reverse_leak_frac * 100.0
			after_freq_hz = s.pulse_freq_hz
			_log_journal("Замер ПОСЛЕ замены клапана: %.1f гс, утечка %.0f%%" % [after_thrust_gf, after_leak_pct], s)
		if after_thrust_gf > before_thrust_gf * 1.18 and after_leak_pct < before_leak_pct * 0.72:
			_complete_mission(M2_COMPARE_VALVE, "До и после замены клапана")
			_unlock_achievement("ach_l3_ab_test", "Чистый замер «До/После»")

	# Edge events: crack & plausible failure
	if s.valve_crack_event_counter > _last_crack_cnt:
		_last_crack_cnt = s.valve_crack_event_counter
		_log_journal("Усталостная микротрещина в лепестке (%.0f%%)" % (s.valve_fatigue * 100.0), s)

	if s.valve_fail_event_counter > _last_fail_cnt:
		_last_fail_cnt = s.valve_fail_event_counter
		saw_valve_failure = true
		_unlock_achievement("ach_l3_fatigue", "Предел усталости")
		_log_journal("Отказ лепесткового клапана (T=%.0f °C, усталость=%.0f%%)" % [vt_c, s.valve_fatigue * 100.0], s)
		_check_m4()

	if not saw_valve_failure and (s.failure_reason == ValvedState.FailureReason.VALVE_FATIGUE_FRACTURE or s.failure_reason == ValvedState.FailureReason.VALVE_OVERHEAT_WARP or s.failure_reason == ValvedState.FailureReason.VALVE_STUCK_OR_BROKEN):
		saw_valve_failure = true
		_check_m4()


func _check_m3() -> void:
	if not completed_missions.has(M3_SLOWMO_INSPECT) and saw_slowmo_cutaway and saw_valve_inspection:
		_complete_mission(M3_SLOWMO_INSPECT, "Обратный проброс и осмотр")


func _check_m4() -> void:
	if not completed_missions.has(M4_FAILURE_THEORY) and saw_valve_failure and lesson_read:
		_complete_mission(M4_FAILURE_THEORY, "Отказ клапана и сравнение")


func _complete_mission(id: String, title_ru: String) -> void:
	if completed_missions.has(id):
		return
	completed_missions[id] = true
	_pending_notifications.append("Миссия Уровня 3 выполнена: «%s»" % title_ru)
	if is_level3_mastered():
		level4_unlocked = true
		_all_complete_flag = true
		_pending_notifications.append("Уровень 3 завершён — Уровень 4 разблокирован!")


func _unlock_achievement(id: String, title_ru: String) -> void:
	if achievements.has(id):
		return
	achievements[id] = true
	_pending_notifications.append("Достижение: " + title_ru)


func _log_journal(text: String, s: ValvedState) -> void:
	_pending_journal.append({
		"t": snappedf(s.time_s, 0.1),
		"text": text,
		"freq_hz": snappedf(s.pulse_freq_hz, 0.1),
		"thrust_gf": snappedf(s.avg_thrust_gf, 0.1),
	})


func drain_notifications() -> Array[String]:
	var out: Array[String] = _pending_notifications.duplicate()
	_pending_notifications.clear()
	return out


func drain_journal_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = _pending_journal.duplicate()
	_pending_journal.clear()
	return out
