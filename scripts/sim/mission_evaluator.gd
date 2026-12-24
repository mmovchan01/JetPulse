class_name MissionEvaluator
extends RefCounted

## Evaluates Stage 1 measurable simulation-tied missions (strictly from JamJarState) and achievements.

const M1_FIRST_RUN: String = "M1_FIRST_RUN"         # «Первый запуск» (aluminum > 5 s -> unlocks sandbox)
const M2_GLASS_LESSON: String = "M2_GLASS_LESSON"   # «Стеклянный урок» (glass crack + explanation read)
const M3_THRUST: String = "M3_THRUST"               # «Тяга» (>= 5 gf held for 3 s)

var completed_missions: Dictionary = {}
var achievements: Dictionary = {}
var sandbox_unlocked: bool = false

var saw_glass_crack: bool = false
var glass_explanation_read: bool = false
var saw_lean_failure: bool = false
var saw_rich_failure: bool = false
var saw_overheat: bool = false
var saw_cutaway_running: bool = false
var measured_freqs_by_key: Dictionary = {}
var max_freq_shift_pct: float = 0.0

# Records
var max_avg_thrust_gf: float = 0.0
var max_peak_thrust_gf: float = 0.0
var min_freq_hz: float = 0.0
var max_freq_hz: float = 0.0
var max_wall_temp_c: float = 20.0
var total_failures: int = 0

var _last_failure_sig: String = ""
var _pending_notifications: Array[String] = []
var _pending_journal: Array[Dictionary] = []
var _preset_stable_timer_s: float = 0.0
var _active_key_for_timer: String = ""
var _last_glass_crack_seen_cnt: int = 0
var _last_overheat_seen_cnt: int = 0
var _mission_just_all_complete: bool = false


func load_from_dict(data: Dictionary) -> void:
	var cm: Variant = data.get("completed_missions", {})
	completed_missions = cm.duplicate() if typeof(cm) == TYPE_DICTIONARY else {}
	var ach: Variant = data.get("achievements", {})
	achievements = ach.duplicate() if typeof(ach) == TYPE_DICTIONARY else {}
	sandbox_unlocked = bool(data.get("sandbox_unlocked", false))
	saw_glass_crack = bool(data.get("saw_glass_crack", false))
	glass_explanation_read = bool(data.get("glass_explanation_read", false))
	saw_lean_failure = bool(data.get("saw_lean_failure", false))
	saw_rich_failure = bool(data.get("saw_rich_failure", false))
	saw_overheat = bool(data.get("saw_overheat", false))
	saw_cutaway_running = bool(data.get("saw_cutaway_running", false))
	var mf: Variant = data.get("measured_freqs_by_key", {})
	measured_freqs_by_key = mf.duplicate() if typeof(mf) == TYPE_DICTIONARY else {}
	max_freq_shift_pct = float(data.get("max_freq_shift_pct", 0.0))
	max_avg_thrust_gf = float(data.get("max_avg_thrust_gf", 0.0))
	max_peak_thrust_gf = float(data.get("max_peak_thrust_gf", 0.0))
	min_freq_hz = float(data.get("min_freq_hz", 0.0))
	max_freq_hz = float(data.get("max_freq_hz", 0.0))
	max_wall_temp_c = float(data.get("max_wall_temp_c", 20.0))
	total_failures = int(data.get("total_failures", 0))


func to_dict() -> Dictionary:
	return {
		"completed_missions": completed_missions.duplicate(),
		"achievements": achievements.duplicate(),
		"sandbox_unlocked": sandbox_unlocked,
		"saw_glass_crack": saw_glass_crack,
		"glass_explanation_read": glass_explanation_read,
		"saw_lean_failure": saw_lean_failure,
		"saw_rich_failure": saw_rich_failure,
		"saw_overheat": saw_overheat,
		"saw_cutaway_running": saw_cutaway_running,
		"measured_freqs_by_key": measured_freqs_by_key.duplicate(),
		"max_freq_shift_pct": max_freq_shift_pct,
		"max_avg_thrust_gf": max_avg_thrust_gf,
		"max_peak_thrust_gf": max_peak_thrust_gf,
		"min_freq_hz": min_freq_hz,
		"max_freq_hz": max_freq_hz,
		"max_wall_temp_c": max_wall_temp_c,
		"total_failures": total_failures,
	}


func mark_glass_explanation_read(sim_state: JamJarState = null) -> void:
	if glass_explanation_read:
		return
	glass_explanation_read = true
	if sim_state != null:
		_log_journal("Изучено объяснение термошока стекла", sim_state)
	_check_glass_mission(sim_state)


func consume_all_complete_flag() -> bool:
	if _mission_just_all_complete:
		_mission_just_all_complete = false
		return true
	return false


func evaluate(sim_state: JamJarState, cutaway_active: bool, dt_s: float) -> void:
	# Records
	if sim_state.avg_thrust_gf > max_avg_thrust_gf:
		max_avg_thrust_gf = sim_state.avg_thrust_gf
	if sim_state.peak_thrust_gf > max_peak_thrust_gf:
		max_peak_thrust_gf = sim_state.peak_thrust_gf
	var wall_c: float = sim_state.wall_inner_temp_k - 273.15
	if wall_c > max_wall_temp_c:
		max_wall_temp_c = wall_c
	if sim_state.running and sim_state.pulse_freq_hz > 30.0:
		if min_freq_hz <= 0.0 or sim_state.pulse_freq_hz < min_freq_hz:
			min_freq_hz = sim_state.pulse_freq_hz
		if sim_state.pulse_freq_hz > max_freq_hz:
			max_freq_hz = sim_state.pulse_freq_hz

	# Achievements tied strictly to live state
	if sim_state.cycle_count >= 1 and sim_state.running:
		_unlock_achievement("ach_first_pulse", "Первый импульс")
	if sim_state.avg_thrust_gf >= 5.0:
		_unlock_achievement("ach_grams_count", "Грамм-сила — тоже тяга")
	if cutaway_active and sim_state.running:
		saw_cutaway_running = true
		_unlock_achievement("ach_cutaway_engineer", "Инженер разреза")

	# Track frequency shift across vessel+lid geometries for journal & achievement
	if sim_state.running and sim_state.pulse_freq_hz > 35.0:
		var geo_key: String = "%d_%d" % [sim_state.vessel_type, sim_state.lid_preset]
		if _active_key_for_timer != geo_key:
			_active_key_for_timer = geo_key
			_preset_stable_timer_s = 0.0
		_preset_stable_timer_s += dt_s
		if _preset_stable_timer_s >= 1.0 and not measured_freqs_by_key.has(geo_key):
			measured_freqs_by_key[geo_key] = sim_state.pulse_freq_hz
			_log_journal("Замер частоты (%s / %s): %.1f Гц" % [
				CareerData.get_vessel_short_ru(sim_state.vessel_type),
				CareerData.get_lid_short_ru(sim_state.lid_preset),
				sim_state.pulse_freq_hz,
			], sim_state)
			_recompute_freq_shift()
			if max_freq_shift_pct >= 10.0:
				_unlock_achievement("ach_resonance", "Слышу резонанс")
	else:
		_preset_stable_timer_s = 0.0

	# Edge-triggered crack & overheat event logs
	if sim_state.crack_event_counter > _last_glass_crack_seen_cnt or sim_state.glass_cracked_ever:
		if sim_state.crack_event_counter > _last_glass_crack_seen_cnt:
			_last_glass_crack_seen_cnt = sim_state.crack_event_counter
			_log_journal("Трещина в стеклянном сосуде (термошок %.0f %% предела)" % (sim_state.stress_ratio * 100.0), sim_state)
		saw_glass_crack = true
		_unlock_achievement("ach_thermal_lesson", "Урок термошока")

	if sim_state.overheat_event_counter > _last_overheat_seen_cnt:
		_last_overheat_seen_cnt = sim_state.overheat_event_counter
		saw_overheat = true
		_unlock_achievement("ach_overheat", "Предел металла")
		_log_journal("Перегрев металла (%s: %.0f °C)" % [CareerData.get_vessel_short_ru(sim_state.vessel_type), wall_c], sim_state)

	# Failure tracking (deduplicated per event)
	if sim_state.failed and sim_state.event_code != "":
		var sig: String = "%d_%.2f" % [sim_state.failure_reason, sim_state.time_s]
		if sig != _last_failure_sig:
			_last_failure_sig = sig
			total_failures += 1
			if sim_state.failure_reason == JamJarState.FailureReason.LEAN_MISFIRE:
				saw_lean_failure = true
				_unlock_achievement("ach_lean_mix", "Тонкая смесь")
				_log_journal("Отказ: бедная смесь (φ=%.2f)" % sim_state.equivalence_ratio, sim_state)
			elif sim_state.failure_reason == JamJarState.FailureReason.RICH_FLOOD:
				saw_rich_failure = true
				_unlock_achievement("ach_black_smoke", "Чёрный дым")
				_log_journal("Отказ: богатая смесь / залив (φ=%.2f)" % sim_state.equivalence_ratio, sim_state)
			elif sim_state.failure_reason == JamJarState.FailureReason.THERMAL_SHOCK_SHATTER:
				saw_glass_crack = true
				_unlock_achievement("ach_thermal_lesson", "Урок термошока")
				_log_journal("Разрушение стекла от термошока (%.0f %% предела)" % (sim_state.stress_ratio * 100.0), sim_state)
			elif sim_state.failure_reason == JamJarState.FailureReason.OVERHEAT:
				saw_overheat = true
				_unlock_achievement("ach_overheat", "Предел металла")
			elif sim_state.failure_reason == JamJarState.FailureReason.FLAMEOUT:
				_log_journal("Срыв пламени (φ=%.2f)" % sim_state.equivalence_ratio, sim_state)

	# Mission 1: «Первый запуск» — assemble aluminum can & sustain > 5 s -> unlock sandbox
	if (
		not completed_missions.has(M1_FIRST_RUN)
		and sim_state.assembly_complete
		and sim_state.aluminum_stable_run_s > 5.0
	):
		_complete_mission(M1_FIRST_RUN, "Первый запуск")
		sandbox_unlocked = true
		_pending_notifications.append("Песочница Уровня 1 разблокирована!")
		_log_journal("Миссия «Первый запуск» выполнена: алюминиевая банка > 5 с (%.1f Гц)" % sim_state.pulse_freq_hz, sim_state)

	# Mission 2: «Стеклянный урок» — crack glass & read explanation
	_check_glass_mission(sim_state)

	# Mission 3: «Тяга» — >= 5 gf sustained for 3 s
	if (
		not completed_missions.has(M3_THRUST)
		and sim_state.max_thrust_hold_5gf_s >= 3.0
	):
		_complete_mission(M3_THRUST, "Тяга")
		_log_journal("Миссия «Тяга» выполнена: ≥ 5 гс удержано 3.0 с (текущая %.1f гс)" % sim_state.avg_thrust_gf, sim_state)


func _check_glass_mission(sim_state: JamJarState) -> void:
	if not completed_missions.has(M2_GLASS_LESSON) and saw_glass_crack and glass_explanation_read:
		_complete_mission(M2_GLASS_LESSON, "Стеклянный урок")
		if sim_state != null:
			_log_journal("Миссия «Стеклянный урок» выполнена: трещины стекла и разбор изучены", sim_state)


func is_level1_mastered() -> bool:
	return (
		completed_missions.has(M1_FIRST_RUN)
		and completed_missions.has(M2_GLASS_LESSON)
		and completed_missions.has(M3_THRUST)
	)


func drain_notifications() -> Array[String]:
	var copy: Array[String] = _pending_notifications.duplicate()
	_pending_notifications.clear()
	return copy


func drain_journal_entries() -> Array[Dictionary]:
	var copy: Array[Dictionary] = _pending_journal.duplicate()
	_pending_journal.clear()
	return copy


func _recompute_freq_shift() -> void:
	var values: Array[float] = []
	for k: Variant in measured_freqs_by_key.keys():
		values.append(float(measured_freqs_by_key[k]))
	if values.size() < 2:
		return
	var lo: float = values[0]
	var hi: float = values[0]
	for val: float in values:
		lo = minf(lo, val)
		hi = maxf(hi, val)
	if lo > 1.0:
		max_freq_shift_pct = maxf(max_freq_shift_pct, ((hi - lo) / lo) * 100.0)


func _complete_mission(id: String, title_ru: String) -> void:
	if completed_missions.has(id):
		return
	completed_missions[id] = true
	_pending_notifications.append("Миссия выполнена: «%s»" % title_ru)
	if is_level1_mastered():
		_mission_just_all_complete = true
		_pending_notifications.append("Все миссии Уровня 1 выполнены!")


func _unlock_achievement(id: String, title_ru: String) -> void:
	if achievements.has(id):
		return
	achievements[id] = true
	_pending_notifications.append("Достижение: " + title_ru)


func _log_journal(text: String, sim_state: JamJarState) -> void:
	_pending_journal.append({
		"summary": text,
		"freq_hz": snappedf(sim_state.pulse_freq_hz, 0.1),
		"thrust_gf": snappedf(sim_state.avg_thrust_gf, 0.1),
		"wall_c": snappedf(sim_state.wall_inner_temp_k - 273.15, 1.0),
		"phi": snappedf(sim_state.equivalence_ratio, 0.01),
	})
