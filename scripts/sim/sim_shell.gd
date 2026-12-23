class_name SimShell
extends RefCounted

## Stage 0 fixed-timestep simulation STUB.
## Runs completely independently of rendering framerate. Contains NO real engine physics yet.

const FIXED_DT_S: float = 1.0 / 240.0
const MAX_FRAME_DT_S: float = 0.05
const MAX_SUBSTEPS_PER_FRAME: int = 60
const TIME_SCALES: Array[float] = [1.0, 0.1, 0.01]
const STUB_CYCLE_HZ: float = 1.5 # Slow visible synthetic pulse for Stage 0 plumbing check only

var sim_time_s: float = 0.0
var step_count: int = 0
var stub_phase_rad: float = 0.0
var scale_index: int = 0
var paused: bool = false
var strobe_enabled: bool = false
var strobe_phase_deg: float = 90.0
var rng_seed: int = 20260

var _accumulator_s: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _strobe_captured_phase_rad: float = 0.0
var _strobe_captured_time_s: float = 0.0


func _init(seed_val: int = 20260) -> void:
	rng_seed = seed_val
	reset()


func reset() -> void:
	sim_time_s = 0.0
	step_count = 0
	stub_phase_rad = 0.0
	_accumulator_s = 0.0
	_strobe_captured_phase_rad = 0.0
	_strobe_captured_time_s = 0.0
	_rng.seed = rng_seed


func get_time_scale() -> float:
	return TIME_SCALES[scale_index]


func cycle_slow_motion() -> float:
	scale_index = (scale_index + 1) % TIME_SCALES.size()
	return get_time_scale()


func set_scale_index(idx: int) -> void:
	scale_index = clampi(idx, 0, TIME_SCALES.size() - 1)


func set_strobe_enabled(enabled: bool) -> void:
	strobe_enabled = enabled
	if enabled:
		_strobe_captured_phase_rad = deg_to_rad(strobe_phase_deg)
		_strobe_captured_time_s = sim_time_s


func set_strobe_phase_deg(deg: float) -> void:
	strobe_phase_deg = fposmod(deg, 360.0)
	if strobe_enabled:
		_strobe_captured_phase_rad = deg_to_rad(strobe_phase_deg)


func advance(frame_dt_s: float) -> int:
	if paused or frame_dt_s <= 0.0:
		return 0
	var clamped_dt: float = clampf(frame_dt_s, 0.0, MAX_FRAME_DT_S)
	_accumulator_s += clamped_dt * get_time_scale()

	var steps_done: int = 0
	var target_rad: float = deg_to_rad(strobe_phase_deg)
	while _accumulator_s >= FIXED_DT_S and steps_done < MAX_SUBSTEPS_PER_FRAME:
		var prev_phase: float = stub_phase_rad
		_step_fixed(FIXED_DT_S)
		_accumulator_s -= FIXED_DT_S
		steps_done += 1
		if strobe_enabled and _crossed_phase(prev_phase, stub_phase_rad, target_rad):
			_strobe_captured_phase_rad = stub_phase_rad
			_strobe_captured_time_s = sim_time_s

	if steps_done >= MAX_SUBSTEPS_PER_FRAME:
		_accumulator_s = minf(_accumulator_s, FIXED_DT_S)
	return steps_done


func get_display_phase_rad() -> float:
	if strobe_enabled:
		return _strobe_captured_phase_rad
	return stub_phase_rad


func get_snapshot() -> Dictionary:
	return {
		"is_stub": true,
		"engine_active": false,
		"sim_time_s": sim_time_s,
		"display_time_s": _strobe_captured_time_s if strobe_enabled else sim_time_s,
		"step_count": step_count,
		"fixed_hz": int(round(1.0 / FIXED_DT_S)),
		"time_scale": get_time_scale(),
		"stub_phase_rad": get_display_phase_rad(),
		"strobe_enabled": strobe_enabled,
		"strobe_phase_deg": strobe_phase_deg,
		"rng_seed": rng_seed,
	}


func _step_fixed(dt: float) -> void:
	sim_time_s += dt
	step_count += 1
	stub_phase_rad = fposmod(stub_phase_rad + TAU * STUB_CYCLE_HZ * dt, TAU)


func _crossed_phase(prev_rad: float, curr_rad: float, target_rad: float) -> bool:
	if prev_rad <= curr_rad:
		return prev_rad <= target_rad and target_rad <= curr_rad
	return target_rad >= prev_rad or target_rad <= curr_rad
