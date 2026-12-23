class_name TimeControl
extends RefCounted

## Fixed-timestep accumulator with slow-motion presets (1x, 1/10, 1/100)
## and phase-locked strobe snapshot capture.

const SCALES: Array[float] = [1.0, 0.1, 0.01]

var scale_index: int = 0
var paused: bool = false
var strobe_enabled: bool = false
var strobe_phase_deg: float = 90.0

var _accumulator_s: float = 0.0
var _fixed_dt_s: float = SimConstants.DEFAULT_FIXED_DT_S
var _strobe_snapshot: JamJarState = null
var _strobe_utube_snapshot: UTubeState = null
var _strobe_valved_snapshot: ValvedState = null
var _strobe_turbine_snapshot: TurbineState = null
var _strobe_turbojet_snapshot: TurbojetState = null
var _prev_phase_rad: float = 0.0


func _init(fixed_dt_s: float = SimConstants.DEFAULT_FIXED_DT_S) -> void:
	_fixed_dt_s = maxf(fixed_dt_s, 1.0e-5)


func get_time_scale() -> float:
	return SCALES[scale_index]


func cycle_slow_motion() -> float:
	scale_index = (scale_index + 1) % SCALES.size()
	return get_time_scale()


func set_scale_index(idx: int) -> void:
	scale_index = clampi(idx, 0, SCALES.size() - 1)


func set_strobe_enabled(enabled: bool) -> void:
	strobe_enabled = enabled
	if not enabled:
		_strobe_snapshot = null
		_strobe_utube_snapshot = null
		_strobe_valved_snapshot = null
		_strobe_turbine_snapshot = null
		_strobe_turbojet_snapshot = null


func set_strobe_phase_deg(deg: float) -> void:
	strobe_phase_deg = fposmod(deg, 360.0)


func reset() -> void:
	_accumulator_s = 0.0
	_strobe_snapshot = null
	_strobe_utube_snapshot = null
	_strobe_valved_snapshot = null
	_strobe_turbine_snapshot = null
	_strobe_turbojet_snapshot = null
	_prev_phase_rad = 0.0


func advance(sim: JamJarSim, frame_dt_s: float) -> int:
	if paused or sim == null:
		return 0
	var clamped_dt: float = clampf(frame_dt_s, 0.0, SimConstants.MAX_FRAME_DT_S)
	var scaled_dt: float = clamped_dt * get_time_scale()
	_accumulator_s += scaled_dt

	var steps_done: int = 0
	var target_rad: float = deg_to_rad(strobe_phase_deg)
	while _accumulator_s >= _fixed_dt_s and steps_done < SimConstants.MAX_SUBSTEPS_PER_FRAME:
		_prev_phase_rad = sim.state.cycle_phase_rad
		sim.step(_fixed_dt_s)
		_accumulator_s -= _fixed_dt_s
		steps_done += 1
		if strobe_enabled and sim.state.running:
			if _crossed_phase(_prev_phase_rad, sim.state.cycle_phase_rad, target_rad):
				_strobe_snapshot = sim.state.duplicate_state()

	# Prevent runaway accumulation if frame rate drops
	if steps_done >= SimConstants.MAX_SUBSTEPS_PER_FRAME:
		_accumulator_s = minf(_accumulator_s, _fixed_dt_s)

	if strobe_enabled and _strobe_snapshot == null:
		_strobe_snapshot = sim.state.duplicate_state()

	return steps_done


func get_display_state(sim: JamJarSim) -> JamJarState:
	if strobe_enabled and _strobe_snapshot != null and sim.state.running:
		return _strobe_snapshot
	return sim.state


func advance_utube(sim: UTubeSim, frame_dt_s: float) -> int:
	if paused or sim == null:
		return 0
	var clamped_dt: float = clampf(frame_dt_s, 0.0, SimConstants.MAX_FRAME_DT_S)
	var scaled_dt: float = clamped_dt * get_time_scale()
	_accumulator_s += scaled_dt

	var steps_done: int = 0
	var target_rad: float = deg_to_rad(strobe_phase_deg)
	while _accumulator_s >= _fixed_dt_s and steps_done < SimConstants.MAX_SUBSTEPS_PER_FRAME:
		_prev_phase_rad = sim.state.cycle_phase_rad
		sim.step(_fixed_dt_s)
		_accumulator_s -= _fixed_dt_s
		steps_done += 1
		if strobe_enabled and sim.state.running:
			if _crossed_phase(_prev_phase_rad, sim.state.cycle_phase_rad, target_rad):
				_strobe_utube_snapshot = sim.state.duplicate_state()

	if steps_done >= SimConstants.MAX_SUBSTEPS_PER_FRAME:
		_accumulator_s = minf(_accumulator_s, _fixed_dt_s)

	if strobe_enabled and _strobe_utube_snapshot == null:
		_strobe_utube_snapshot = sim.state.duplicate_state()

	return steps_done


func get_display_utube_state(sim: UTubeSim) -> UTubeState:
	if strobe_enabled and _strobe_utube_snapshot != null and sim.state.running:
		return _strobe_utube_snapshot
	return sim.state


func advance_valved(sim: ValvedSim, frame_dt_s: float) -> int:
	if paused or sim == null:
		return 0
	var clamped_dt: float = clampf(frame_dt_s, 0.0, SimConstants.MAX_FRAME_DT_S)
	var scaled_dt: float = clamped_dt * get_time_scale()
	_accumulator_s += scaled_dt

	var steps_done: int = 0
	var target_rad: float = deg_to_rad(strobe_phase_deg)
	while _accumulator_s >= _fixed_dt_s and steps_done < SimConstants.MAX_SUBSTEPS_PER_FRAME:
		_prev_phase_rad = sim.state.cycle_phase_rad
		sim.step(_fixed_dt_s)
		_accumulator_s -= _fixed_dt_s
		steps_done += 1
		if strobe_enabled and sim.state.running:
			if _crossed_phase(_prev_phase_rad, sim.state.cycle_phase_rad, target_rad):
				_strobe_valved_snapshot = sim.state.duplicate_state()

	if steps_done >= SimConstants.MAX_SUBSTEPS_PER_FRAME:
		_accumulator_s = minf(_accumulator_s, _fixed_dt_s)

	if strobe_enabled and _strobe_valved_snapshot == null:
		_strobe_valved_snapshot = sim.state.duplicate_state()

	return steps_done


func get_display_valved_state(sim: ValvedSim) -> ValvedState:
	if strobe_enabled and _strobe_valved_snapshot != null and sim.state.running:
		return _strobe_valved_snapshot
	return sim.state


func advance_turbine(sim: TurbineSim, frame_dt_s: float) -> int:
	if paused or sim == null:
		return 0
	var clamped_dt: float = clampf(frame_dt_s, 0.0, SimConstants.MAX_FRAME_DT_S)
	var scaled_dt: float = clamped_dt * get_time_scale()
	_accumulator_s += scaled_dt
	# Turbine dynamics live on ~0.002 s macro timescale (8x coarser than 150 Hz acoustics)
	var t_dt: float = 0.002
	var steps_done: int = 0
	var target_rad: float = deg_to_rad(strobe_phase_deg)
	while _accumulator_s >= t_dt and steps_done < 80:
		_prev_phase_rad = sim.state.cycle_phase_rad
		sim.step(t_dt)
		_accumulator_s -= t_dt
		steps_done += 1
		if strobe_enabled and sim.state.running:
			if _crossed_phase(_prev_phase_rad, sim.state.cycle_phase_rad, target_rad):
				_strobe_turbine_snapshot = sim.state.duplicate_state()
	if steps_done >= 80:
		_accumulator_s = minf(_accumulator_s, t_dt)
	if strobe_enabled and _strobe_turbine_snapshot == null:
		_strobe_turbine_snapshot = sim.state.duplicate_state()
	return steps_done


func get_display_turbine_state(sim: TurbineSim) -> TurbineState:
	if strobe_enabled and _strobe_turbine_snapshot != null and sim.state.running:
		return _strobe_turbine_snapshot
	return sim.state


func advance_turbojet(sim: TurbojetSim, frame_dt_s: float) -> int:
	if paused or sim == null:
		return 0
	var clamped_dt: float = clampf(frame_dt_s, 0.0, SimConstants.MAX_FRAME_DT_S)
	var scaled_dt: float = clamped_dt * get_time_scale()
	_accumulator_s += scaled_dt
	var t_dt: float = 0.002
	var steps_done: int = 0
	var target_rad: float = deg_to_rad(strobe_phase_deg)
	while _accumulator_s >= t_dt and steps_done < 80:
		_prev_phase_rad = sim.state.cycle_phase_rad
		sim.step(t_dt)
		_accumulator_s -= t_dt
		steps_done += 1
		if strobe_enabled and sim.state.flame_lit:
			if _crossed_phase(_prev_phase_rad, sim.state.cycle_phase_rad, target_rad):
				_strobe_turbojet_snapshot = sim.state.duplicate_state()
	if steps_done >= 80:
		_accumulator_s = minf(_accumulator_s, t_dt)
	if strobe_enabled and _strobe_turbojet_snapshot == null:
		_strobe_turbojet_snapshot = sim.state.duplicate_state()
	return steps_done


func get_display_turbojet_state(sim: TurbojetSim) -> TurbojetState:
	if strobe_enabled and _strobe_turbojet_snapshot != null and sim.state.flame_lit:
		return _strobe_turbojet_snapshot
	return sim.state


func _crossed_phase(prev_rad: float, curr_rad: float, target_rad: float) -> bool:
	if prev_rad <= curr_rad:
		return prev_rad <= target_rad and target_rad <= curr_rad
	# Wrapped past TAU
	return target_rad >= prev_rad or target_rad <= curr_rad
