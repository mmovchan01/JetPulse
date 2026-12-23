class_name TurbineMissionEvaluator
extends RefCounted

## Tracks Level 4 (Turbocharger-Based Gas Turbine) missions, achievements, and records.
## Serializable to SaveManager JSON v4.

const M1_CLEAN_START: String = "l4_clean_start"
const M2_CRUISE_OUTPUT: String = "l4_cruise_output"
const M3_LOAD_STEP: String = "l4_load_step"
const M4_SURGE_DIAG: String = "l4_surge_diag"
const M5_SAFETY_LESSON: String = "l4_safety_lesson"

var completed_missions: Dictionary = {}
var unlocked_achievements: Dictionary = {}
var best_rpm: float = 0.0
var best_pr: float = 1.0
var best_shaft_power_kw: float = 0.0
var best_thrust_gf: float = 0.0
var pending_journal: Array[Dictionary] = []
var saw_surge_explained: bool = false
var saw_safety_failure_explained: bool = false
var _last_fail_events: int = 0
var _last_surge_events: int = 0


func reset_run_trackers(s: TurbineState) -> void:
	_last_fail_events = s.fail_events
	_last_surge_events = s.surge_events


func evaluate(s: TurbineState, cutaway_on: bool = false) -> Array[String]:
	var newly_unlocked: Array[String] = []

	if s.peak_rpm > best_rpm: best_rpm = s.peak_rpm
	if s.peak_pr > best_pr: best_pr = s.peak_pr
	if s.peak_shaft_power_kw > best_shaft_power_kw: best_shaft_power_kw = s.peak_shaft_power_kw
	if s.peak_thrust_gf > best_thrust_gf: best_thrust_gf = s.peak_thrust_gf

	# Mission 1: Clean start without exceeding 800 C TIT limit before 32k RPM
	if s.clean_start_achieved and not completed_missions.has(M1_CLEAN_START):
		completed_missions[M1_CLEAN_START] = true
		newly_unlocked.append("Миссия L4-1: Чистый пуск (< 800 °C)")
		_unlock_ach("ach_l4_clean_lightoff", "Чистый розжиг турбины", newly_unlocked)
		_log_event("Пуск", "Выполнен чистый запуск: пик TIT %.0f °C ≤ 800 °C" % (s.start_peak_tit_k - 273.15), s.sim_time_s)

	# Mission 2: Steady cruise output (RPM >= 72k, PR >= 1.50, cruise_time >= 4 s, shaft >= 1.5 kW or thrust >= 100 gf)
	if s.cruise_time_s >= 4.0 and (s.peak_shaft_power_kw >= 1.5 or s.peak_thrust_gf >= 100.0) and not completed_missions.has(M2_CRUISE_OUTPUT):
		completed_missions[M2_CRUISE_OUTPUT] = true
		newly_unlocked.append("Миссия L4-2: Крейсерский режим Брайтона")
		_unlock_ach("ach_l4_cruise_master", "Поток без клапанов", newly_unlocked)
		_log_event("Режим", "Устойчивый крейсер: %.0f об/мин, PR %.2f, %.1f кВт / %.0f гс" % [s.rpm, s.pressure_ratio, s.shaft_power_kw, s.thrust_gf], s.sim_time_s)

	# Mission 3: Change demand under load and observe inertial spool response
	if s.load_step_armed and s.load_step_max_delta_rpm >= 2500.0 and not completed_missions.has(M3_LOAD_STEP):
		completed_missions[M3_LOAD_STEP] = true
		newly_unlocked.append("Миссия L4-3: Нагрузка и инерция ротора")
		_log_event("Нагрузка", "Зафиксирован отклик вала на ступень нагрузки: ΔRPM = %.0f" % s.load_step_max_delta_rpm, s.sim_time_s)

	# Detect new surge event
	if s.surge_events > _last_surge_events:
		_last_surge_events = s.surge_events
		_log_event("Помпаж", "Неустойчивость компрессора: PR=%.2f > PR_surge=%.2f (запас %.1f %%)" % [s.pressure_ratio, s.pr_surge, s.surge_margin * 100.0], s.sim_time_s)
		if cutaway_on:
			_unlock_ach("ach_l4_surge_diag", "Диагност помпажа", newly_unlocked)

	# Detect new causal failure event
	if s.fail_events > _last_fail_events:
		_last_fail_events = s.fail_events
		var ft: Dictionary = CareerData.get_turbine_failure_text(s.failure_reason)
		_log_event("Отказ", "%s (TIT %.0f °C, масло %.0f кПа)" % [str(ft.get("title", "Отказ")), s.t4_tit_k - 273.15, s.oil_pressure_kpa], s.sim_time_s)

	return newly_unlocked


func acknowledge_failure(reason: int) -> Array[String]:
	var newly_unlocked: Array[String] = []
	if reason == TurbineState.FailureReason.COMPRESSOR_SURGE:
		saw_surge_explained = true
		if not completed_missions.has(M4_SURGE_DIAG):
			completed_missions[M4_SURGE_DIAG] = true
			newly_unlocked.append("Миссия L4-4: Диагностика помпажа")
			_unlock_ach("ach_l4_surge_diag", "Диагност помпажа", newly_unlocked)
	elif reason in [
		TurbineState.FailureReason.HOT_START,
		TurbineState.FailureReason.OVERTEMP_TURBINE,
		TurbineState.FailureReason.LUBRICATION_FAILURE,
		TurbineState.FailureReason.BEARING_SEIZURE,
		TurbineState.FailureReason.LEAN_FLAMEOUT,
		TurbineState.FailureReason.RICH_FLAMEOUT,
	]:
		saw_safety_failure_explained = true
		if not completed_missions.has(M5_SAFETY_LESSON):
			completed_missions[M5_SAFETY_LESSON] = true
			newly_unlocked.append("Миссия L4-5: Урок температур/смазки")
			_unlock_ach("ach_l4_oil_guard", "Защита турбины и масла", newly_unlocked)
	return newly_unlocked


func acknowledge_surge_observation() -> Array[String]:
	var newly_unlocked: Array[String] = []
	saw_surge_explained = true
	if not completed_missions.has(M4_SURGE_DIAG):
		completed_missions[M4_SURGE_DIAG] = true
		newly_unlocked.append("Миссия L4-4: Диагностика помпажа")
		_unlock_ach("ach_l4_surge_diag", "Диагност помпажа", newly_unlocked)
	return newly_unlocked


func is_level4_mastered() -> bool:
	return (
		completed_missions.has(M1_CLEAN_START)
		and completed_missions.has(M2_CRUISE_OUTPUT)
		and completed_missions.has(M3_LOAD_STEP)
		and completed_missions.has(M4_SURGE_DIAG)
		and completed_missions.has(M5_SAFETY_LESSON)
	)


func pop_journal() -> Array[Dictionary]:
	var out: Array[Dictionary] = pending_journal.duplicate()
	pending_journal.clear()
	return out


func to_dict() -> Dictionary:
	return {
		"completed_missions": completed_missions,
		"unlocked_achievements": unlocked_achievements,
		"best_rpm": best_rpm,
		"best_pr": best_pr,
		"best_shaft_power_kw": best_shaft_power_kw,
		"best_thrust_gf": best_thrust_gf,
		"saw_surge_explained": saw_surge_explained,
		"saw_safety_failure_explained": saw_safety_failure_explained,
	}


func load_from_dict(d: Dictionary) -> void:
	var cm: Variant = d.get("completed_missions", {})
	if typeof(cm) == TYPE_DICTIONARY:
		completed_missions = cm.duplicate()
	var ua: Variant = d.get("unlocked_achievements", {})
	if typeof(ua) == TYPE_DICTIONARY:
		unlocked_achievements = ua.duplicate()
	best_rpm = float(d.get("best_rpm", 0.0))
	best_pr = float(d.get("best_pr", 1.0))
	best_shaft_power_kw = float(d.get("best_shaft_power_kw", 0.0))
	best_thrust_gf = float(d.get("best_thrust_gf", 0.0))
	saw_surge_explained = bool(d.get("saw_surge_explained", false))
	saw_safety_failure_explained = bool(d.get("saw_safety_failure_explained", false))


func _unlock_ach(id: String, title: String, out: Array[String]) -> void:
	if not unlocked_achievements.has(id):
		unlocked_achievements[id] = true
		out.append("Достижение: " + title)


func _log_event(tag: String, text: String, sim_t: float = 0.0) -> void:
	pending_journal.append({
		"t": snappedf(sim_t, 0.1),
		"time": Time.get_time_string_from_system(),
		"tag": "L4 · " + tag,
		"text": text,
	})
