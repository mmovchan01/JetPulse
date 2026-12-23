class_name UTubeSim
extends RefCounted

## Level 2: Valveless U-Tube Pulsejet (Lockwood-Hiller style) — distinct 1D staggered-grid
## finite-volume acoustic wave solver with open-open lambda/2 standing wave, Rayleigh heat
## release centered in the curved U-bend, dual rearward jet thrust, spatially resolved wall
## thermal profile, overheat & acoustic stall failures, and 10 Hz rolling CSV telemetry.
## Pure RefCounted SI model — zero engine/node dependencies, deterministic seeded RNG.

const N: int = UTubeParams.CELL_COUNT
const BEND_CELL: int = 10
const OSC_CAPACITY: int = 160
const TREND_CAPACITY: int = 120
const CSV_CAPACITY: int = 600
const GAMMA_HOT: float = 1.36

var params: UTubeParams = UTubeParams.new()
var state: UTubeState = UTubeState.new()

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _area_cell: PackedFloat32Array = PackedFloat32Array()
var _area_face: PackedFloat32Array = PackedFloat32Array()
var _dx: float = 0.0575
var _r_in: float = 0.017
var _r_out: float = 0.022

var _p: PackedFloat32Array = PackedFloat32Array()      # Pa gauge at cell centers (0..N-1)
var _u: PackedFloat32Array = PackedFloat32Array()      # m/s at faces (0..N)
var _t_gas: PackedFloat32Array = PackedFloat32Array()  # K at cell centers
var _t_wall: PackedFloat32Array = PackedFloat32Array() # K at cell centers
var _heat_w: PackedFloat32Array = PackedFloat32Array() # Gaussian heat-release shape

var _rad: float = 0.0
var _prev_pb: float = 0.0
var _last_cross_t: float = -1.0
var _period_ema_s: float = 0.0
var _thrust_ema_gf: float = 0.0
var _in_thrust_ema_gf: float = 0.0
var _tl_thrust_ema_gf: float = 0.0
var _igniter_hold_s: float = 0.0
var _igniter_failed_fired: bool = false
var _stall_timer_s: float = 0.0

var _osc_pb: PackedFloat32Array = PackedFloat32Array()
var _osc_u_end: PackedFloat32Array = PackedFloat32Array()
var _osc_write_idx: int = 0
var _osc_sample_accum: float = 0.0

var _trend_thrust_gf: PackedFloat32Array = PackedFloat32Array()
var _trend_bend_c: PackedFloat32Array = PackedFloat32Array()
var _trend_write_idx: int = 0
var _trend_sample_accum: float = 0.0

var _csv_rows: Array[String] = []
var _csv_accum: float = 0.0


func _init(initial_params: UTubeParams = null) -> void:
	if initial_params != null:
		params = initial_params.duplicate_params()
	_area_cell.resize(N)
	_area_face.resize(N + 1)
	_p.resize(N)
	_u.resize(N + 1)
	_t_gas.resize(N)
	_t_wall.resize(N)
	_heat_w.resize(N)
	_osc_pb.resize(OSC_CAPACITY)
	_osc_u_end.resize(OSC_CAPACITY)
	_trend_thrust_gf.resize(TREND_CAPACITY)
	_trend_bend_c.resize(TREND_CAPACITY)
	_rebuild_geometry()
	reset(false)


func _rebuild_geometry() -> void:
	_dx = params.total_length_m / float(N)
	var a_tail: float = PI * pow(params.tail_diameter_m * 0.5, 2.0)
	var a_in: float = a_tail * params.area_ratio
	var a_comb: float = PI * pow(params.comb_diameter_m * 0.5, 2.0)
	_r_in = sqrt(a_in / PI)
	_r_out = params.tail_diameter_m * 0.5

	for i: int in range(N):
		var x: float = (float(i) + 0.5) / float(N)
		var a: float = a_tail
		if x < 0.34:
			a = a_in
		elif x < 0.42:
			var t1: float = (x - 0.34) / 0.08
			a = lerpf(a_in, a_comb, t1 * t1 * (3.0 - 2.0 * t1))
		elif x < 0.58:
			a = a_comb
		elif x < 0.66:
			var t2: float = (x - 0.58) / 0.08
			a = lerpf(a_comb, a_tail, t2 * t2 * (3.0 - 2.0 * t2))
		else:
			var t3: float = (x - 0.66) / 0.34
			a = a_tail * (1.0 + 0.16 * t3)
		_area_cell[i] = maxf(a, 1.0e-5)
		_heat_w[i] = exp(-pow((float(i) - float(BEND_CELL)) / 2.4, 2.0))

	_area_face[0] = a_in
	for f: int in range(1, N):
		_area_face[f] = 0.5 * (_area_cell[f - 1] + _area_cell[f])
	_area_face[N] = a_tail * 1.16


func reset(preserve_assembly: bool = false) -> void:
	_rng.seed = params.rng_seed
	var prev_st: bool = state.stand_installed if preserve_assembly else true
	var prev_tb: bool = state.tube_installed if preserve_assembly else true
	var prev_mn: bool = state.manifold_installed if preserve_assembly else true

	_rebuild_geometry()
	for i: int in range(N):
		_p[i] = 0.0
		_t_gas[i] = params.ambient_temp_k
		_t_wall[i] = params.ambient_temp_k
	for f: int in range(N + 1):
		_u[f] = 0.0

	state = UTubeState.new()
	state.material_type = params.material_type
	state.length_preset = params.length_preset
	state.total_length_m = params.total_length_m
	state.area_ratio = params.area_ratio
	state.comb_diameter_m = params.comb_diameter_m
	state.wall_temp_limit_k = params.wall_temp_limit_k
	state.max_gauge_pressure_pa = params.max_gauge_pressure_pa
	state.overpressured = false
	state.stand_installed = prev_st
	state.tube_installed = prev_tb
	state.manifold_installed = prev_mn
	state.assembly_complete = prev_st and prev_tb and prev_mn
	state.fuel_charge_kg = params.initial_fuel_reserve_kg
	state.fuel_reserve_kg = params.initial_fuel_reserve_kg
	state.fuel_level_frac = 1.0 if params.initial_fuel_reserve_kg > 1.0e-7 else 0.0
	state.theoretical_freq_hz = params.compute_theoretical_freq_hz(params.ambient_temp_k)
	state.mixture_state = UTubeState.MixtureState.EMPTY

	_rad = 0.0
	_prev_pb = 0.0
	_last_cross_t = -1.0
	_period_ema_s = 0.0
	_thrust_ema_gf = 0.0
	_in_thrust_ema_gf = 0.0
	_tl_thrust_ema_gf = 0.0
	_igniter_hold_s = 0.0
	_igniter_failed_fired = false
	_stall_timer_s = 0.0

	_osc_pb.fill(0.0)
	_osc_u_end.fill(0.0)
	_trend_thrust_gf.fill(0.0)
	_trend_bend_c.fill(20.0)
	_osc_write_idx = 0
	_osc_sample_accum = 0.0
	_trend_write_idx = 0
	_trend_sample_accum = 0.0
	_csv_rows.clear()
	_csv_accum = 0.0
	_publish_profiles()


func set_assembly(stand_on: bool, tube_on: bool, manifold_on: bool) -> void:
	state.stand_installed = stand_on
	state.tube_installed = tube_on
	state.manifold_installed = manifold_on
	state.assembly_complete = stand_on and tube_on and manifold_on
	if not state.assembly_complete:
		state.running = false
		state.ignited = false
		state.igniter_active = false
		_rad = 0.0


func set_material(mat_type: int, keep_assembly: bool = true) -> void:
	params.apply_material_preset(mat_type)
	reset(keep_assembly)


func set_length_preset(preset: int, keep_assembly: bool = true) -> void:
	params.apply_length_preset(preset)
	_rebuild_geometry()
	state.length_preset = params.length_preset
	state.total_length_m = params.total_length_m
	state.theoretical_freq_hz = params.compute_theoretical_freq_hz(_avg_gas_temp())
	if not keep_assembly:
		reset(false)
	else:
		_last_cross_t = -1.0
		_period_ema_s = 0.0
		state.short_run_s = 0.0 if preset != UTubeParams.LengthPreset.SHORT else state.short_run_s
		state.long_run_s = 0.0 if preset != UTubeParams.LengthPreset.LONG else state.long_run_s


func set_custom_geometry(length_m: float, ratio: float, comb_diam_m: float) -> void:
	params.set_custom_geometry(length_m, ratio, comb_diam_m)
	_rebuild_geometry()
	state.total_length_m = params.total_length_m
	state.length_preset = params.length_preset
	state.area_ratio = params.area_ratio
	state.comb_diameter_m = params.comb_diameter_m
	state.theoretical_freq_hz = params.compute_theoretical_freq_hz(_avg_gas_temp())
	_last_cross_t = -1.0


func set_throttle(val: float) -> void:
	state.throttle = clampf(val, 0.0, 1.0)


func set_igniter_active(on: bool) -> void:
	state.igniter_active = on
	if not on:
		_igniter_hold_s = 0.0
		_igniter_failed_fired = false


func refuel_only() -> void:
	state.fuel_reserve_kg = params.initial_fuel_reserve_kg
	state.fuel_level_frac = 1.0
	if state.failure_reason == UTubeState.FailureReason.NO_FUEL:
		state.failed = false
		state.failure_reason = UTubeState.FailureReason.NONE
		state.event_code = ""


func get_csv_text() -> String:
	var header: String = "time_s,material,length_preset,length_m,area_ratio,freq_hz,thrust_gf,p_bend_pa,u_intake_m_s,u_tail_m_s,bend_temp_c,intake_temp_c,tail_temp_c,phi,fuel_pct,soot_pct\n"
	return header + "\n".join(_csv_rows) + ("\n" if not _csv_rows.is_empty() else "")


func get_csv_row_count() -> int:
	return _csv_rows.size()


func get_osc_dp_history() -> PackedFloat32Array:
	return _ring_to_linear(_osc_pb, _osc_write_idx)


func get_osc_v_history() -> PackedFloat32Array:
	return _ring_to_linear(_osc_u_end, _osc_write_idx)


func get_trend_thrust_history() -> PackedFloat32Array:
	return _ring_to_linear(_trend_thrust_gf, _trend_write_idx)


func get_trend_bend_c_history() -> PackedFloat32Array:
	return _ring_to_linear(_trend_bend_c, _trend_write_idx)


func step(dt_s: float) -> void:
	var dt: float = clampf(dt_s, 1.0e-5, 0.002)
	state.time_s += dt

	# Assembly safety lock
	if not state.assembly_complete:
		if state.igniter_active:
			_trigger_failure(UTubeState.FailureReason.NOT_ASSEMBLED, "NOT_ASSEMBLED")
			state.igniter_active = false
		_cool_and_decay(dt)
		_record_samples(dt)
		return

	# Overheated tube stays softened/inoperable until reset
	if state.overheated or state.overpressured:
		state.running = false
		state.ignited = false
		state.spark_flash = 0.0
		_cool_and_decay(dt)
		_record_samples(dt)
		return

	# Spark pulse visual
	if state.igniter_active:
		state.spark_flash = 0.9 if fmod(state.time_s * 18.0, 1.0) < 0.35 else 0.15
		_igniter_hold_s += dt
	else:
		state.spark_flash = maxf(0.0, state.spark_flash - dt * 6.0)

	# Fuel reserve consumption scaled realistically with throttle
	var has_fuel: bool = state.fuel_reserve_kg > 1.0e-6
	if has_fuel and (state.running or (state.igniter_active and state.throttle > 0.01)):
		var mdot_fuel: float = (0.00055 * state.throttle) * (1.0 if state.running else 0.25)
		state.fuel_reserve_kg = maxf(0.0, state.fuel_reserve_kg - mdot_fuel * dt)
		state.fuel_level_frac = clampf(state.fuel_reserve_kg / maxf(1.0e-5, state.fuel_charge_kg), 0.0, 1.0)
		has_fuel = state.fuel_reserve_kg > 1.0e-6
		if not has_fuel:
			state.running = false
			state.ignited = false
			_trigger_failure(UTubeState.FailureReason.NO_FUEL, "NO_FUEL")

	# Equivalence ratio tied to throttle & open-end breathing velocity
	var flow_mag: float = 0.5 * (absf(_u[0]) + absf(_u[N]))
	var breathe: float = 0.78 + 0.22 * minf(1.0, flow_mag / 30.0)
	var phi_target: float = 0.0 if not has_fuel else (state.throttle * 2.15) / maxf(0.70, breathe)
	state.equivalence_ratio = lerpf(state.equivalence_ratio, phi_target, minf(1.0, dt / 0.055))
	state.mixture_state = _classify_mixture(state.equivalence_ratio, has_fuel)

	var ignitable: bool = has_fuel and state.equivalence_ratio >= params.phi_lean_limit and state.equivalence_ratio <= params.phi_rich_limit
	var asym_ok: bool = params.area_ratio >= 0.40 and params.area_ratio <= 0.96

	# Distinct starting region: requires ignitable phi, throttle >= 0.18, and valid asymmetry
	if state.igniter_active and not state.running:
		if not has_fuel:
			if not _igniter_failed_fired:
				_igniter_failed_fired = true
				_trigger_failure(UTubeState.FailureReason.NO_FUEL, "NO_FUEL")
		elif ignitable and state.throttle >= 0.18:
			_rad = minf(1.0, _rad + dt * 5.2)
			if _rad > 0.28:
				state.ignited = true
				state.running = true
				state.failed = false
				state.acoustic_stalled = false
				state.failure_reason = UTubeState.FailureReason.NONE
				state.event_code = ""
				# Seed initial pressure pulse in the U-bend combustor
				for ci: int in range(N):
					_p[ci] += 2100.0 * _heat_w[ci]
		elif _igniter_hold_s > 0.55 and not _igniter_failed_fired:
			_igniter_failed_fired = true
			state.misfire_event_counter += 1
			if state.equivalence_ratio > params.phi_rich_limit:
				_trigger_failure(UTubeState.FailureReason.RICH_FLOOD, "RICH_FLOOD")
			else:
				_trigger_failure(UTubeState.FailureReason.LEAN_MISFIRE, "LEAN_MISFIRE")
	elif not state.igniter_active and not state.running:
		_rad *= exp(-dt * 2.0)

	# Rayleigh thermo-acoustic heat-release rate (peaks when pressure at bend > 0!)
	var pb_now: float = _p[BEND_CELL]
	var q_gain: float = 0.0
	if state.running:
		if not ignitable or state.throttle < 0.14 or not asym_ok:
			_rad *= exp(-dt * 3.8)
			_stall_timer_s += dt
			if _rad < 0.12 or _stall_timer_s > 1.2:
				state.running = false
				state.ignited = false
				if not asym_ok:
					state.acoustic_stalled = true
					state.stall_event_counter += 1
					_trigger_failure(UTubeState.FailureReason.ACOUSTIC_STALL, "ACOUSTIC_STALL")
				elif state.equivalence_ratio > params.phi_rich_limit:
					state.misfire_event_counter += 1
					_trigger_failure(UTubeState.FailureReason.RICH_FLOOD, "RICH_FLOOD")
				else:
					_trigger_failure(UTubeState.FailureReason.FLAMEOUT, "FLAMEOUT")
		else:
			_stall_timer_s = 0.0
			_rad = minf(1.0, _rad + dt * 1.6)
			var phi_eff: float = exp(-pow((state.equivalence_ratio - 1.08) / 0.78, 2.0))
			var p_gate: float = clampf(0.08 + 0.92 * maxf(0.0, pb_now / 1250.0), 0.0, 1.0)
			var asym_factor: float = 1.0 - 0.55 * clampf(absf(params.area_ratio - 0.62) / 0.45, 0.0, 1.0)
			q_gain = 3.25e6 * (0.35 + 0.65 * state.throttle) * phi_eff * p_gate * _rad * asym_factor
			# Soot builds faster on rich mixture
			if state.equivalence_ratio > 1.25:
				state.soot_level = clampf(state.soot_level + dt * 0.065 * (state.equivalence_ratio - 1.15), 0.0, 1.0)
			else:
				state.soot_level = clampf(state.soot_level + dt * 0.006, 0.0, 1.0)
			state.combustion_intensity = clampf(0.28 + 0.80 * _rad * phi_eff * (0.35 + 0.65 * p_gate), 0.0, 1.15)
	else:
		state.combustion_intensity = lerpf(state.combustion_intensity, 0.0, minf(1.0, dt * 8.0))

	# --- CFL-safe substepped 1D staggered-grid wave PDE ---
	var substeps: int = UTubeParams.SUBSTEPS_PER_DT
	var dt_sub: float = dt / float(substeps)
	for _s: int in range(substeps):
		for f: int in range(1, N):
			var t_f: float = 0.5 * (_t_gas[f - 1] + _t_gas[f])
			var rho_f: float = params.ambient_pressure_pa / (SimConstants.R_AIR * t_f)
			var dpdx: float = (_p[f] - _p[f - 1]) / _dx
			var drag: float = (0.015 * absf(_u[f]) + 2.6) * _u[f]
			_u[f] = clampf(_u[f] + (-dpdx / rho_f - drag) * dt_sub, -190.0, 190.0)

		# Open-end radiation boundaries (p_ext = 0, inertial end corrections!)
		var rho0: float = params.ambient_pressure_pa / (SimConstants.R_AIR * _t_gas[0])
		var rho_n: float = params.ambient_pressure_pa / (SimConstants.R_AIR * _t_gas[N - 1])
		var l_end0: float = maxf(_dx * 0.55, 0.65 * _r_in)
		var l_end_n: float = maxf(_dx * 0.55, 0.65 * _r_out)
		_u[0] = clampf(_u[0] + (-_p[0] / (rho0 * l_end0) - (0.055 * absf(_u[0]) + 9.0) * _u[0]) * dt_sub, -190.0, 190.0)
		_u[N] = clampf(_u[N] + (_p[N - 1] / (rho_n * l_end_n) - (0.048 * absf(_u[N]) + 7.5) * _u[N]) * dt_sub, -190.0, 190.0)

		for i: int in range(N):
			var t_eff: float = minf(_t_gas[i], 1300.0)
			var c_i: float = sqrt(GAMMA_HOT * SimConstants.R_AIR * t_eff)
			# Soft CFL clamp protects stability on extreme short tubes at high gas temperature
			var c_safe: float = minf(c_i, 0.72 * _dx / dt_sub)
			var rho_i: float = params.ambient_pressure_pa / (SimConstants.R_AIR * t_eff)
			var bulk_k: float = rho_i * c_safe * c_safe
			var div_u: float = (_area_face[i + 1] * _u[i + 1] - _area_face[i] * _u[i]) / (_area_cell[i] * _dx)
			var damp: float = 20.0 * _p[i] + 0.0065 * absf(_p[i]) * _p[i]
			var dp: float = (-bulk_k * div_u + q_gain * _heat_w[i] - damp) * dt_sub
			_p[i] = clampf(_p[i] + dp, -26000.0, 26000.0)

	# --- Slow gas/wall thermal distribution (bend hottest -> tailpipe warm -> intake coolest!) ---
	var max_w_k: float = params.ambient_temp_k
	for i: int in range(N):
		var w_hot: float = _heat_w[i] if state.running else 0.0
		var tail_bias: float = (180.0 * state.throttle) if (state.running and i > BEND_CELL) else 0.0
		var t_target_g: float = params.ambient_temp_k + ((760.0 * (0.42 + 0.58 * state.throttle)) if state.running else 0.0) * (0.24 + 0.76 * w_hot) + tail_bias
		_t_gas[i] += (t_target_g - _t_gas[i]) * (dt / 0.42)
		var h_wall: float = 0.085 * (1.0 + 0.012 * absf(_u[i])) * params.wall_heat_rate_mult
		var t_wall_eq: float = _t_gas[i] * 0.80 + params.ambient_temp_k * 0.20
		_t_wall[i] += (t_wall_eq - _t_wall[i]) * h_wall * dt
		if _t_wall[i] > max_w_k:
			max_w_k = _t_wall[i]

	state.bend_temp_k = _t_wall[BEND_CELL]
	state.intake_temp_k = _t_wall[1]
	state.tail_temp_k = _t_wall[N - 2]
	state.max_wall_temp_k = maxf(state.max_wall_temp_k, max_w_k)
	state.wall_heat_norm = clampf((state.bend_temp_k - params.ambient_temp_k) / maxf(180.0, params.wall_temp_limit_k - params.ambient_temp_k), 0.0, 1.25)

	# Overheat check at hottest U-bend section
	if absf(_p[BEND_CELL]) >= params.max_gauge_pressure_pa and not state.overpressured and not state.overheated:
		state.overpressured = true
		state.running = false
		state.ignited = false
		_trigger_failure(UTubeState.FailureReason.OVERPRESSURE, "OVERPRESSURE")

	if state.bend_temp_k >= params.wall_temp_limit_k and not state.overheated:
		state.overheated = true
		state.running = false
		state.ignited = false
		state.overheat_event_counter += 1
		_trigger_failure(UTubeState.FailureReason.OVERHEAT, "OVERHEAT")

	# Frequency measurement via upward zero-crossings of combustor bend pressure
	var pb_curr: float = _p[BEND_CELL]
	if _prev_pb <= 0.0 and pb_curr > 0.0 and absf(pb_curr - _prev_pb) > 10.0:
		if _last_cross_t >= 0.0:
			var period: float = state.time_s - _last_cross_t
			if period > 0.002 and period < 0.04:
				_period_ema_s = period if _period_ema_s <= 0.0 else lerpf(_period_ema_s, period, 0.20)
				state.pulse_freq_hz = 1.0 / _period_ema_s
				state.cycle_count += 1
		_last_cross_t = state.time_s
	_prev_pb = pb_curr

	var f_ref: float = state.pulse_freq_hz if state.pulse_freq_hz > 25.0 else state.theoretical_freq_hz
	state.cycle_phase_rad = fposmod(state.cycle_phase_rad + TAU * f_ref * dt, TAU)
	state.theoretical_freq_hz = params.compute_theoretical_freq_hz(_avg_gas_temp())

	# Amplitude envelopes (demonstrate clear antinode at bend vs nodes at open ends!)
	state.p_bend_pa = pb_curr
	state.p_intake_end_pa = _p[0]
	state.p_tail_end_pa = _p[N - 1]
	state.p_bend_amp_pa = lerpf(state.p_bend_amp_pa, absf(pb_curr) * 1.414, minf(1.0, dt * 6.0))
	state.p_end_amp_pa = lerpf(state.p_end_amp_pa, 0.5 * (absf(_p[0]) + absf(_p[N - 1])) * 1.414, minf(1.0, dt * 6.0))
	state.u_intake_m_s = _u[0]
	state.u_tail_m_s = _u[N]

	# Acoustic loss of lock check after igniter released
	if state.running and not state.igniter_active and state.p_bend_amp_pa < 85.0:
		state.running = false
		state.ignited = false
		state.acoustic_stalled = true
		state.stall_event_counter += 1
		_trigger_failure(UTubeState.FailureReason.ACOUSTIC_STALL, "ACOUSTIC_STALL")

	# Dual open-end rearward thrust (BOTH intake reverse jet u[0]<0 AND tailpipe jet u[N]>0!)
	var rho_i0: float = params.ambient_pressure_pa / (SimConstants.R_AIR * _t_gas[0])
	var rho_in: float = params.ambient_pressure_pa / (SimConstants.R_AIR * _t_gas[N - 1])
	var v_in_jet: float = maxf(0.0, -_u[0])
	var v_tl_jet: float = maxf(0.0, _u[N])
	var f_in_gf: float = (rho_i0 * _area_face[0] * v_in_jet * v_in_jet) / SimConstants.GRAVITY_M_S2 * 1000.0
	var f_tl_gf: float = (rho_in * _area_face[N] * v_tl_jet * v_tl_jet) / SimConstants.GRAVITY_M_S2 * 1000.0
	state.inst_thrust_gf = f_in_gf + f_tl_gf
	_in_thrust_ema_gf = lerpf(_in_thrust_ema_gf, f_in_gf, minf(1.0, dt * 1.8))
	_tl_thrust_ema_gf = lerpf(_tl_thrust_ema_gf, f_tl_gf, minf(1.0, dt * 1.8))
	_thrust_ema_gf = lerpf(_thrust_ema_gf, state.inst_thrust_gf, minf(1.0, dt * 1.8))
	state.intake_thrust_gf = _in_thrust_ema_gf
	state.tail_thrust_gf = _tl_thrust_ema_gf
	state.avg_thrust_gf = _thrust_ema_gf
	state.peak_thrust_gf = maxf(state.peak_thrust_gf, state.inst_thrust_gf)

	# Mission accumulators
	if state.running and state.pulse_freq_hz > 50.0:
		state.stable_run_s += dt
		if params.length_preset == UTubeParams.LengthPreset.SHORT:
			state.short_run_s += dt
		elif params.length_preset == UTubeParams.LengthPreset.LONG:
			state.long_run_s += dt
	else:
		state.pulse_freq_hz = lerpf(state.pulse_freq_hz, 0.0, minf(1.0, dt * 5.0))

	if state.running and state.avg_thrust_gf >= 35.0:
		state.thrust_hold_35gf_s += dt
	else:
		state.thrust_hold_35gf_s = maxf(0.0, state.thrust_hold_35gf_s - dt * 0.5)

	# Stage 3.5: Real acoustic speed, nozzle exhaust & flame optics
	var t_avg_g: float = _avg_gas_temp()
	var c_u: float = ThermoOptics.acoustic_speed_m_s(t_avg_g, GAMMA_HOT)
	state.acoustic_speed_m_s = c_u
	state.wave_travel_phase_rad = fposmod(state.wave_travel_phase_rad + (c_u / maxf(params.total_length_m, 0.25)) * dt * 0.045, TAU)
	var rho_bend: float = params.ambient_pressure_pa / (SimConstants.R_AIR * maxf(_t_gas[BEND_CELL], 220.0))
	state.mass_flow_kg_s = rho_in * _area_face[N] * maxf(0.0, _u[N]) + rho_i0 * _area_face[0] * maxf(0.0, -_u[0])
	var p0_u: float = maxf(params.ambient_pressure_pa + maxf(0.0, _p[BEND_CELL]) + 0.5 * rho_bend * _u[N] * _u[N] * 0.2, params.ambient_pressure_pa)
	var noz_u: Dictionary = NozzlePhysics.compute_exhaust_state(
		p0_u,
		_t_gas[N - 1],
		params.ambient_pressure_pa,
		_area_face[N],
		maxf(0.0, (_t_gas[N - 1] - _t_wall[N - 1]) * 1.4),
		params.discharge_cd,
		GAMMA_HOT,
		SimConstants.R_AIR,
		params.ambient_temp_k
	)
	state.exit_mach = float(noz_u["exit_mach"])
	state.exit_velocity_m_s = float(noz_u["exit_velocity_m_s"])
	state.exit_temp_k = float(noz_u["exit_temp_k"])
	state.nozzle_pressure_ratio = float(noz_u["pressure_ratio"])
	state.nozzle_critical_ratio = float(noz_u["critical_ratio"])
	state.nozzle_is_choked = bool(noz_u["is_choked"])
	state.show_shock_diamonds = bool(noz_u["show_shock_diamonds"])
	var fc_u: Dictionary = ThermoOptics.compute_flame_components(_t_gas[BEND_CELL], state.equivalence_ratio, state.combustion_intensity if state.running else 0.0)
	state.flame_luminance = float(fc_u["total_lum"])
	state.flame_thermal_lum = float(fc_u["thermal_lum"])
	state.flame_chemi_lum = float(fc_u["chemi_lum"])
	var u_col: Color = fc_u["combined_color"]
	state.flame_color_r = u_col.r
	state.flame_color_g = u_col.g
	state.flame_color_b = u_col.b
	state.shimmer_strength = ThermoOptics.compute_shimmer_strength(state.exit_temp_k, params.ambient_temp_k, maxf(absf(_u[0]), absf(_u[N]))) if state.running else 0.0

	_publish_profiles()
	_record_samples(dt)


func _cool_and_decay(dt: float) -> void:
	state.combustion_intensity = maxf(0.0, state.combustion_intensity - dt * 4.0)
	state.pulse_freq_hz = maxf(0.0, state.pulse_freq_hz - dt * 120.0)
	state.inst_thrust_gf = 0.0
	_thrust_ema_gf = maxf(0.0, _thrust_ema_gf - dt * 40.0)
	state.avg_thrust_gf = _thrust_ema_gf
	state.intake_thrust_gf = lerpf(state.intake_thrust_gf, 0.0, minf(1.0, dt * 4.0))
	state.tail_thrust_gf = lerpf(state.tail_thrust_gf, 0.0, minf(1.0, dt * 4.0))
	for i: int in range(N):
		_p[i] *= exp(-dt * 12.0)
		_t_gas[i] = lerpf(_t_gas[i], params.ambient_temp_k, minf(1.0, dt * 0.8))
		_t_wall[i] = lerpf(_t_wall[i], params.ambient_temp_k, minf(1.0, dt * 0.14))
	for f: int in range(N + 1):
		_u[f] *= exp(-dt * 12.0)
	state.p_bend_pa = _p[BEND_CELL]
	state.p_intake_end_pa = _p[0]
	state.p_tail_end_pa = _p[N - 1]
	state.u_intake_m_s = _u[0]
	state.u_tail_m_s = _u[N]
	state.bend_temp_k = _t_wall[BEND_CELL]
	state.intake_temp_k = _t_wall[1]
	state.tail_temp_k = _t_wall[N - 2]
	state.wall_heat_norm = clampf((state.bend_temp_k - params.ambient_temp_k) / maxf(180.0, params.wall_temp_limit_k - params.ambient_temp_k), 0.0, 1.25)
	_publish_profiles()


func _publish_profiles() -> void:
	for i: int in range(N):
		state.p_profile[i] = clampf(_p[i] / 5200.0, -1.0, 1.0)
		state.t_profile[i] = clampf((_t_gas[i] - params.ambient_temp_k) / 860.0, 0.0, 1.0)
		var u_mid: float = 0.5 * (_u[i] + _u[i + 1])
		state.u_profile[i] = clampf(u_mid / 40.0, -1.0, 1.0)


func _avg_gas_temp() -> float:
	var s: float = 0.0
	for i: int in range(N):
		s += _t_gas[i]
	return s / float(N)


func _trigger_failure(reason: int, code: String) -> void:
	state.failed = true
	state.failure_reason = reason
	state.event_code = code


func _classify_mixture(phi: float, has_fuel: bool) -> int:
	if not has_fuel or phi < 0.02:
		return UTubeState.MixtureState.EMPTY
	if phi < params.phi_lean_limit:
		return UTubeState.MixtureState.TOO_LEAN
	if phi <= 0.88:
		return UTubeState.MixtureState.IGNITABLE
	if phi <= 1.38:
		return UTubeState.MixtureState.OPTIMAL
	if phi <= params.phi_rich_limit:
		return UTubeState.MixtureState.TOO_RICH
	return UTubeState.MixtureState.FLOODED


func _record_samples(dt: float) -> void:
	_osc_sample_accum += dt
	if _osc_sample_accum >= 0.00025:
		_osc_sample_accum = 0.0
		_osc_pb[_osc_write_idx] = state.p_bend_pa
		_osc_u_end[_osc_write_idx] = state.u_tail_m_s
		_osc_write_idx = (_osc_write_idx + 1) % OSC_CAPACITY

	_trend_sample_accum += dt
	if _trend_sample_accum >= 0.10:
		_trend_sample_accum = 0.0
		_trend_thrust_gf[_trend_write_idx] = state.avg_thrust_gf
		_trend_bend_c[_trend_write_idx] = state.bend_temp_k - 273.15
		_trend_write_idx = (_trend_write_idx + 1) % TREND_CAPACITY

	_csv_accum += dt
	if _csv_accum >= 0.10:
		_csv_accum = 0.0
		var row: String = "%.2f,%d,%d,%.3f,%.2f,%.1f,%.2f,%.1f,%.2f,%.2f,%.1f,%.1f,%.1f,%.2f,%.1f,%.1f" % [
			state.time_s, state.material_type, state.length_preset, state.total_length_m, state.area_ratio,
			state.pulse_freq_hz, state.avg_thrust_gf, state.p_bend_pa,
			state.u_intake_m_s, state.u_tail_m_s,
			state.bend_temp_k - 273.15, state.intake_temp_k - 273.15, state.tail_temp_k - 273.15,
			state.equivalence_ratio, state.fuel_level_frac * 100.0, state.soot_level * 100.0,
		]
		_csv_rows.append(row)
		if _csv_rows.size() > CSV_CAPACITY:
			_csv_rows.pop_front()


func _ring_to_linear(buf: PackedFloat32Array, head: int) -> PackedFloat32Array:
	var n_buf: int = buf.size()
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n_buf)
	for i: int in range(n_buf):
		out[i] = buf[(head + i) % n_buf]
	return out
