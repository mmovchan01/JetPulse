class_name UTubeMissionEvaluator
extends RefCounted

## Evaluates Stage 3 (Level 2 — Lockwood-Hiller U-tube) Russian missions tied strictly to UTubeState.
## Completing all 4 missions unlocks Level 3 (valved reed pulsejet — next stage).

const M1_LOCK_IN: String = "L2_M1_LOCK_IN"            # Stable standing-wave run > 5 s
const M2_LENGTH_FREQ: String = "L2_M2_LENGTH_FREQ"      # Short vs Long tube >= 25% freq shift
const M3_DUAL_THRUST: String = "L2_M3_DUAL_THRUST"      # Avg dual-end thrust >= 35 gf for 3 s
const M4_WAVE_AND_LIMIT: String = "L2_M4_WAVE_AND_LIMIT" # Cutaway + overheat/stall + lesson read

var completed_missions: Dictionary = {}
var achievements: Dictionary = {}
var sandbox_unlocked: bool = false
var level3_unlocked: bool = false

var measured_short_hz: float = 0.0
var measured_long_hz: float = 0.0
var max_freq_shift_pct: float = 0.0
var saw_cutaway_running: bool = false
var saw_failure_lesson: bool = false
var lesson_read: bool = false

var max_avg_thrust_gf: float = 0.0
var max_peak_thrust_gf: float = 0.0
var min_freq_hz: float = 0.0
var max_freq_hz: float = 0.0
var max_bend_temp_c: float = 20.0

var _pending_notifications: Array[String] = []
var _pending_journal: Array[Dictionary] = []
var _all_complete_flag: bool = false
var _last_overheat_cnt: int = 0
var _last_stall_cnt: int = 0


func load_from_dict(data: Dictionary) -> void:
	var cm: Variant = data.get("completed_missions", {})
	completed_missions = cm.duplicate() if typeof(cm) == TYPE_DICTIONARY else {}
	var ach: Variant = data.get("achievements", {})
	achievements = ach.duplicate() if typeof(ach) == TYPE_DICTIONARY else {}
	sandbox_unlocked = bool(data.get("sandbox_unlocked", false))
	level3_unlocked = bool(data.get("level3_unlocked", false))
	measured_short_hz = float(data.get("measured_short_hz", 0.0))
	measured_long_hz = float(data.get("measured_long_hz", 0.0))
	max_freq_shift_pct = float(data.get("max_freq_shift_pct", 0.0))
	saw_cutaway_running = bool(data.get("saw_cutaway_running", false))
	saw_failure_lesson = bool(data.get("saw_failure_lesson", false))
	lesson_read = bool(data.get("lesson_read", false))
	max_avg_thrust_gf = float(data.get("max_avg_thrust_gf", 0.0))
	max_peak_thrust_gf = float(data.get("max_peak_thrust_gf", 0.0))
	min_freq_hz = float(data.get("min_freq_hz", 0.0))
	max_freq_hz = float(data.get("max_freq_hz", 0.0))
	max_bend_temp_c = float(data.get("max_bend_temp_c", 20.0))


func to_dict() -> Dictionary:
	return {
		"completed_missions": completed_missions.duplicate(),
		"achievements": achievements.duplicate(),
		"sandbox_unlocked": sandbox_unlocked,
		"level3_unlocked": level3_unlocked,
		"measured_short_hz": measured_short_hz,
		"measured_long_hz": measured_long_hz,
		"max_freq_shift_pct": max_freq_shift_pct,
		"saw_cutaway_running": saw_cutaway_running,
		"saw_failure_lesson": saw_failure_lesson,
		"lesson_read": lesson_read,
		"max_avg_thrust_gf": max_avg_thrust_gf,
		"max_peak_thrust_gf": max_peak_thrust_gf,
		"min_freq_hz": min_freq_hz,
		"max_freq_hz": max_freq_hz,
		"max_bend_temp_c": max_bend_temp_c,
	}


func mark_lesson_read(s: UTubeState = null) -> void:
	if lesson_read:
		return
	lesson_read = true
	if s != null:
		_log_journal("Изучено сравнение U-трубы (λ/2) и банки (Гельмгольц)", s)
	_check_m4()


func consume_all_complete_flag() -> bool:
	if _all_complete_flag:
		_all_complete_flag = false
		return true
	return false


func is_level2_mastered() -> bool:
	return (
		completed_missions.has(M1_LOCK_IN)
		and completed_missions.has(M2_LENGTH_FREQ)
		and completed_missions.has(M3_DUAL_THRUST)
		and completed_missions.has(M4_WAVE_AND_LIMIT)
	)


func evaluate(s: UTubeState, cutaway_active: bool, _dt_s: float) -> void:
	if s.avg_thrust_gf > max_avg_thrust_gf:
		max_avg_thrust_gf = s.avg_thrust_gf
	if s.peak_thrust_gf > max_peak_thrust_gf:
		max_peak_thrust_gf = s.peak_thrust_gf
	var bend_c: float = s.bend_temp_k - 273.15
	if bend_c > max_bend_temp_c:
		max_bend_temp_c = bend_c

	if s.running and s.pulse_freq_hz > 40.0:
		if min_freq_hz <= 0.0 or s.pulse_freq_hz < min_freq_hz:
			min_freq_hz = s.pulse_freq_hz
		if s.pulse_freq_hz > max_freq_hz:
			max_freq_hz = s.pulse_freq_hz
		if cutaway_active:
			if not saw_cutaway_running:
				saw_cutaway_running = true
				_unlock_achievement("ach_l2_standing_wave", "Очевидец стоячей волны")
				_log_journal("Зафиксирована стоячая волна λ/2 в разрезе (изгиб ΔP > концов)", s)
			_check_m4()

	# Track short vs long frequency sensitivity
	if s.short_run_s >= 1.2 and s.pulse_freq_hz > 50.0 and measured_short_hz <= 0.0:
		measured_short_hz = s.pulse_freq_hz
		_log_journal("Замер короткой U-трубы (0.85 м): %.1f Гц" % measured_short_hz, s)
	if s.long_run_s >= 1.2 and s.pulse_freq_hz > 50.0 and measured_long_hz <= 0.0:
		measured_long_hz = s.pulse_freq_hz
		_log_journal("Замер длинной U-трубы (1.55 м): %.1f Гц" % measured_long_hz, s)

	if measured_short_hz > 1.0 and measured_long_hz > 1.0:
		var hi: float = maxf(measured_short_hz, measured_long_hz)
		var lo: float = minf(measured_short_hz, measured_long_hz)
		max_freq_shift_pct = maxf(max_freq_shift_pct, ((hi - lo) / lo) * 100.0)
		if max_freq_shift_pct >= 25.0 and not completed_missions.has(M2_LENGTH_FREQ):
			_complete_mission(M2_LENGTH_FREQ, "Длина задаёт тон")
			_unlock_achievement("ach_l2_length_tuner", "Акустический настройщик")

	# Edge-triggered thermal overheat / acoustic stall
	if s.overheat_event_counter > _last_overheat_cnt:
		_last_overheat_cnt = s.overheat_event_counter
		saw_failure_lesson = true
		_log_journal("Перегрев изгиба U-трубы (%.0f °C)" % bend_c, s)
		_check_m4()
	if s.stall_event_counter > _last_stall_cnt:
		_last_stall_cnt = s.stall_event_counter
		saw_failure_lesson = true
		_log_journal("Акустический срыв стоячей волны", s)
		_check_m4()

	# M1: Lock-in > 5 s
	if not completed_missions.has(M1_LOCK_IN) and s.assembly_complete and s.stable_run_s > 5.0:
		sandbox_unlocked = true
		_complete_mission(M1_LOCK_IN, "Захват стоячей волны")
		_pending_notifications.append("Песочница Уровня 2 разблокирована!")
		_log_journal("Устойчивая пульсация U-трубы > 5 с (%.1f Гц)" % s.pulse_freq_hz, s)

	# M3: Dual-end thrust >= 35 gf sustained for 3 s
	if not completed_missions.has(M3_DUAL_THRUST) and s.thrust_hold_35gf_s >= 3.0:
		_complete_mission(M3_DUAL_THRUST, "Двойная реактивная тяга")
		_unlock_achievement("ach_l2_dual_thrust", "Два реактивных сопла")
		_log_journal("Удержана тяга двух концов ≥ 35 гс в течение 3 с (%.1f гс)" % s.avg_thrust_gf, s)


func _check_m4() -> void:
	if not completed_missions.has(M4_WAVE_AND_LIMIT) and saw_cutaway_running and saw_failure_lesson and lesson_read:
		_complete_mission(M4_WAVE_AND_LIMIT, "Стоячая волна и предел металла")


func _complete_mission(id: String, title_ru: String) -> void:
	if completed_missions.has(id):
		return
	completed_missions[id] = true
	_pending_notifications.append("Миссия Уровня 2 выполнена: «%s»" % title_ru)
	if is_level2_mastered():
		level3_unlocked = true
		_all_complete_flag = true
		_pending_notifications.append("Уровень 2 завершён — Уровень 3 разблокирован!")


func _unlock_achievement(id: String, title_ru: String) -> void:
	if achievements.has(id):
		return
	achievements[id] = true
	_pending_notifications.append("Достижение: " + title_ru)


func _log_journal(text: String, s: UTubeState) -> void:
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
