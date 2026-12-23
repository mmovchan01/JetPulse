class_name TurbojetMissionEvaluator
extends RefCounted

## Tracks Level 5 (Small Turbojet — Career Finale) missions, achievements, and records.
## Serializable to SaveManager JSON v5.

const M1_CLEAN_CYCLE: String = "l5_clean_cycle"
const M2_TRANSIENT_THRUST: String = "l5_transient_thrust"
const M3_HOT_START_RECOVERY: String = "l5_hot_start_recovery"
const M4_LIMITS_DIAG: String = "l5_limits_diag"
const M5_SHUTDOWN_RESTART: String = "l5_shutdown_restart"

var completed_missions: Dictionary = {}
var unlocked_achievements: Dictionary = {}
var best_rpm: float = 0.0
var best_pr: float = 1.0
var best_thrust_n: float = 0.0
var best_mach: float = 0.0
var best_tit_c: float = 0.0
var total_light_offs: int = 0
var pending_journal: Array[Dictionary] = []
var saw_limit_explained: bool = false
var _last_fail_events: int = 0
var _last_surge_events: int = 0
var _last_light_offs: int = 0


func reset_run_trackers(s: TurbojetState) -> void:
	_last_fail_events = s.fail_events
	_last_surge_events = s.surge_events
	_last_light_offs = s.light_off_events


func is_sandbox_unlocked() -> bool:
	return completed_missions.has(M1_CLEAN_CYCLE)


func evaluate(s: TurbojetState, cutaway_on: bool = false) -> Array[String]:
	var newly_unlocked: Array[String] = []

	if s.peak_rpm > best_rpm: best_rpm = s.peak_rpm
	if s.peak_pr > best_pr: best_pr = s.peak_pr
	if s.peak_thrust_n > best_thrust_n: best_thrust_n = s.peak_thrust_n
	if s.peak_mach > best_mach: best_mach = s.peak_mach
	var peak_c: float = s.peak_tit_k - 273.15
	if peak_c > best_tit_c: best_tit_c = peak_c

	if s.light_off_events > _last_light_offs:
		total_light_offs += (s.light_off_events - _last_light_offs)
		_last_light_offs = s.light_off_events

	# M1: Clean assembly -> start -> stable idle (unlocks L5 Sandbox!)
	if s.clean_idle_achieved and not completed_missions.has(M1_CLEAN_CYCLE):
		completed_missions[M1_CLEAN_CYCLE] = true
		newly_unlocked.append("Миссия L5-1: Сборка, запуск и малый газ (Песочница ТРД открыта!)")
		_unlock_ach("ach_l5_first_idle", "Чистый запуск ТРД", newly_unlocked)
		_log_event("Пуск ТРД", "Устойчивый малый газ: %.0f об/мин, PR %.2f, TIT %.0f °C" % [s.rpm, s.pressure_ratio, s.t4_tit_k - 273.15], s.sim_time_s)

	# M2: Throttle transient from idle to high thrust (measure thrust >= 35 N & spool delta >= 40k)
	if s.transient_max_delta_rpm >= 40000.0 and s.peak_thrust_n >= 35.0 and not completed_missions.has(M2_TRANSIENT_THRUST):
		completed_missions[M2_TRANSIENT_THRUST] = true
		newly_unlocked.append("Миссия L5-2: Приёмистость и измерение тяги")
		_unlock_ach("ach_l5_full_thrust", "Мастер приёмистости", newly_unlocked)
		_log_event("Тяга ТРД", "Отклик ротора +%.0f об/мин, тяга %.1f Н (M=%.2f)" % [s.transient_max_delta_rpm, s.peak_thrust_n, s.peak_mach], s.sim_time_s)

	# M3: Real hot start -> fuel cutoff -> dry-crank cool -> clean restart
	if s.hot_start_recovered and not completed_missions.has(M3_HOT_START_RECOVERY):
		completed_missions[M3_HOT_START_RECOVERY] = true
		newly_unlocked.append("Миссия L5-3: Восстановление после горячего пуска")
		_unlock_ach("ach_l5_hot_recover", "Хладнокровная продувка", newly_unlocked)
		_log_event("Восстановление", "Горячий пуск снят продувкой (< 250 °C) и выполнен чистый повторный запуск", s.sim_time_s)

	# M5: Clean shutdown from running -> coast-down < 18k -> clean restart >= 55k
	if s.clean_restart_achieved and not completed_missions.has(M5_SHUTDOWN_RESTART):
		completed_missions[M5_SHUTDOWN_RESTART] = true
		newly_unlocked.append("Миссия L5-5: Штатный останов и повторный пуск")
		_unlock_ach("ach_l5_full_cycle", "Полный цикл ТРД", newly_unlocked)
		_log_event("Цикл ТРД", "Выполнен штатный останов (выбег < 18 000 об/мин) и повторный выход на режим", s.sim_time_s)

	if s.surge_events > _last_surge_events:
		_last_surge_events = s.surge_events
		_log_event("Помпаж ТРД", "Неустойчивость компрессора: PR=%.2f > PR_surge=%.2f (запас %.1f %%)" % [s.pressure_ratio, s.pr_surge, s.surge_margin * 100.0], s.sim_time_s)
		if cutaway_on:
			_unlock_ach("ach_l5_limit_analyst", "Аналитик пределов", newly_unlocked)

	if s.fail_events > _last_fail_events:
		_last_fail_events = s.fail_events
		var ft: Dictionary = CareerData.get_turbojet_failure_text(s.failure_reason)
		_log_event("Отказ ТРД", "%s (RPM %.0f, TIT %.0f °C)" % [str(ft.get("title", "Отказ")), s.rpm, s.t4_tit_k - 273.15], s.sim_time_s)

	return newly_unlocked


func acknowledge_failure(reason: int) -> Array[String]:
	var newly_unlocked: Array[String] = []
	if reason in [
		TurbojetState.FailureReason.COMPRESSOR_SURGE,
		TurbojetState.FailureReason.OVERTEMP_TURBINE,
		TurbojetState.FailureReason.OVERSPEED,
	]:
		saw_limit_explained = true
		if not completed_missions.has(M4_LIMITS_DIAG):
			completed_missions[M4_LIMITS_DIAG] = true
			newly_unlocked.append("Миссия L5-4: Диагностика пределов ТРД")
			_unlock_ach("ach_l5_limit_analyst", "Аналитик пределов", newly_unlocked)
	return newly_unlocked


func is_level5_mastered() -> bool:
	return (
		completed_missions.has(M1_CLEAN_CYCLE)
		and completed_missions.has(M2_TRANSIENT_THRUST)
		and completed_missions.has(M3_HOT_START_RECOVERY)
		and completed_missions.has(M4_LIMITS_DIAG)
		and completed_missions.has(M5_SHUTDOWN_RESTART)
	)


func pop_journal() -> Array[Dictionary]:
	var out: Array[Dictionary] = pending_journal.duplicate()
	pending_journal.clear()
	return out


func _unlock_ach(id: String, title: String, out: Array[String]) -> void:
	if not unlocked_achievements.has(id):
		unlocked_achievements[id] = true
		out.append("Достижение: «%s»" % title)


func _log_event(tag: String, text: String, sim_t: float = 0.0) -> void:
	pending_journal.append({"t": snappedf(sim_t, 0.1), "tag": "L5 · " + tag, "text": text})


func to_dict() -> Dictionary:
	return {
		"completed_missions": completed_missions,
		"unlocked_achievements": unlocked_achievements,
		"best_rpm": best_rpm,
		"best_pr": best_pr,
		"best_thrust_n": best_thrust_n,
		"best_mach": best_mach,
		"best_tit_c": best_tit_c,
		"total_light_offs": total_light_offs,
		"saw_limit_explained": saw_limit_explained,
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
	best_thrust_n = float(d.get("best_thrust_n", 0.0))
	best_mach = float(d.get("best_mach", 0.0))
	best_tit_c = float(d.get("best_tit_c", 0.0))
	total_light_offs = int(d.get("total_light_offs", 0))
	saw_limit_explained = bool(d.get("saw_limit_explained", false))
