class_name ValvedSim
extends RefCounted

## Level 3: Valved Reed Pulsejet — coupled 1-DOF pressure-driven reed-valve FSI +
## 1D staggered-grid finite-volume quarter-wave (lambda/4) acoustic pipe solver.
## Reed position, opening area, reverse blowback, permanent leakage, reed heating,
## impact wear, cyclic bending fatigue, flutter, and fracture all couple directly!
## NO predetermined sine-wave valve animation — valve moves strictly from pressure forces.
## Pure RefCounted SI model — zero Node/engine dependencies, deterministic seeded RNG.

const N: int = ValvedParams.CELL_COUNT
const COMB_CELL: int = 2
const OSC_CAPACITY: int = 160
const TREND_CAPACITY: int = 120
const CSV_CAPACITY: int = 600
const GAMMA_HOT: float = 1.36
const FORCE_AREA_M2: float = 0.00125  # projected petal area acted on by (P_atm - P_0)

var params: ValvedParams = ValvedParams.new()
var state: ValvedState = ValvedState.new()

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _area_cell: PackedFloat32Array = PackedFloat32Array()
var _area_face: PackedFloat32Array = PackedFloat32Array()
var _dx: float = 0.048
var _r_out: float = 0.022

var _p: PackedFloat32Array = PackedFloat32Array()      # Pa gauge at cell centers (0..N-1)
var _u: PackedFloat32Array = PackedFloat32Array()      # m/s at faces (0..N), face 0 = valve flow!
var _t_gas: PackedFloat32Array = PackedFloat32Array()  # K at cell centers
var _t_wall: PackedFloat32Array = PackedFloat32Array() # K at cell centers
var _heat_w: PackedFloat32Array = PackedFloat32Array() # Gaussian heat-release in barrel combustor

var _rad: float = 0.0
var _q_ema: float = 0.0
var _prev_pv: float = 0.0
var _last_cross_t: float = -1.0
var _period_ema_s: float = 0.0
var _thrust_ema_gf: float = 0.0
var _rev_ema: float = 0.0
var _fwd_ema: float = 0.0
var _igniter_hold_s: float = 0.0
var _igniter_failed_fired: bool = false
var _valve_was_open: bool = false
var _peak_lift_in_cycle: float = 0.0
var _crack_logged: bool = false

var _osc_dp: PackedFloat32Array = PackedFloat32Array()
var _osc_valve: PackedFloat32Array = PackedFloat32Array()
var _osc_write_idx: int = 0
var _osc_sample_accum: float = 0.0

var _trend_thrust_gf: PackedFloat32Array = PackedFloat32Array()
var _trend_vt_c: PackedFloat32Array = PackedFloat32Array()
var _trend_write_idx: int = 0
var _trend_sample_accum: float = 0.0

var _csv_rows: Array[String] = []
var _csv_accum: float = 0.0


func _init(initial_params: ValvedParams = null) -> void:
	if initial_params != null:
		params = initial_params.duplicate_params()
	_area_cell.resize(N)
	_area_face.resize(N + 1)
	_p.resize(N)
	_u.resize(N + 1)
	_t_gas.resize(N)
	_t_wall.resize(N)
	_heat_w.resize(N)
	_osc_dp.resize(OSC_CAPACITY)
	_osc_valve.resize(OSC_CAPACITY)
	_trend_thrust_gf.resize(TREND_CAPACITY)
	_trend_vt_c.resize(TREND_CAPACITY)
	_rebuild_geometry()
	reset(false)


func _rebuild_geometry() -> void:
	_dx = params.total_length_m / float(N)
	var a_comb: float = PI * pow(params.comb_diameter_m * 0.5, 2.0)
	var a_tail: float = PI * pow(params.tail_diameter_m * 0.5, 2.0)
	_r_out = params.tail_diameter_m * 0.5

	for i: int in range(N):
		var x: float = (float(i) + 0.5) / float(N)
		var a: float = a_tail
		if x < 0.24:
			a = a_comb
		elif x < 0.40:
			var t1: float = (x - 0.24) / 0.16
			a = lerpf(a_comb, a_tail, t1 * t1 * (3.0 - 2.0 * t1))
		else:
			var t2: float = (x - 0.40) / 0.60
			a = a_tail * (1.0 + 0.14 * t2)
		_area_cell[i] = maxf(a, 1.0e-5)
		_heat_w[i] = exp(-pow((float(i) - float(COMB_CELL)) / 2.2, 2.0))

	_area_face[0] = params.open_area_m2 * params.area_mult
	for f: int in range(1, N):
		_area_face[f] = 0.5 * (_area_cell[f - 1] + _area_cell[f])
	_area_face[N] = a_tail * 1.14


func reset(preserve_assembly: bool = false) -> void:
	_rng.seed = params.rng_seed
	var prev_st: bool = state.stand_installed if preserve_assembly else true
	var prev_vl: bool = state.valve_installed if preserve_assembly else true
	var prev_tb: bool = state.tube_installed if preserve_assembly else true
	var prev_mn: bool = state.manifold_installed if preserve_assembly else true

	_rebuild_geometry()
	for i: int in range(N):
		_p[i] = 0.0
		_t_gas[i] = params.ambient_temp_k
		_t_wall[i] = params.ambient_temp_k
	for f: int in range(N + 1):
		_u[f] = 0.0

	state = ValvedState.new()
	state.valve_preset = params.valve_preset
	state.length_preset = params.length_preset
	state.total_length_m = params.total_length_m
	state.max_gauge_pressure_pa = params.max_gauge_pressure_pa
	state.stand_installed = prev_st
	state.valve_installed = prev_vl
	state.tube_installed = prev_tb
	state.manifold_installed = prev_mn
	state.assembly_complete = prev_st and prev_vl and prev_tb and prev_mn
	state.fuel_charge_kg = params.initial_fuel_reserve_kg
	state.fuel_reserve_kg = params.initial_fuel_reserve_kg
	state.fuel_level_frac = 1.0 if params.initial_fuel_reserve_kg > 1.0e-7 else 0.0
	state.theoretical_freq_hz = params.compute_quarter_wave_freq_hz(params.ambient_temp_k)
	state.mixture_state = ValvedState.MixtureState.EMPTY

	_apply_initial_valve_condition()

	_rad = 0.0
	_q_ema = 0.0
	_prev_pv = 0.0
	_last_cross_t = -1.0
	_period_ema_s = 0.0
	_thrust_ema_gf = 0.0
	_rev_ema = 0.0
	_fwd_ema = 0.0
	_igniter_hold_s = 0.0
	_igniter_failed_fired = false
	_valve_was_open = false
	_peak_lift_in_cycle = 0.0
	_osc_dp.fill(0.0)
	_osc_valve.fill(0.0)
	_trend_thrust_gf.fill(0.0)
	_trend_vt_c.fill(20.0)
	_osc_write_idx = 0
	_osc_sample_accum = 0.0
	_trend_write_idx = 0
	_trend_sample_accum = 0.0
	_csv_rows.clear()
	_csv_accum = 0.0
	_publish_profiles()


func _apply_initial_valve_condition() -> void:
	state.valve_wear = clampf(params.init_wear, 0.0, 1.0)
	state.valve_fatigue = clampf(params.init_fatigue, 0.0, 1.0)
	state.valve_broken = params.init_broken
	state.valve_warped = false
	state.valve_temp_k = params.ambient_temp_k
	state.valve_peak_temp_k = params.ambient_temp_k
	state.valve_heat_norm = 0.0
	state.valve_pos_m = 0.0
	state.valve_vel_m_s = 0.0
	state.valve_open_frac = 0.0
	state.valve_impact_count = 0
	state.valve_impact_norm = 0.0
	state.valve_flutter_norm = 0.0
	state.valve_natural_hz = params.get_effective_reed_natural_hz(params.ambient_temp_k)
	_crack_logged = state.valve_fatigue >= 0.55

	var base_leak_frac: float = clampf(params.init_leak_frac + state.valve_wear * 0.14, 0.0, 0.85)
	state.valve_leak_area_m2 = params.open_area_m2 * params.area_mult * base_leak_frac
	state.valve_leak_gap_mm = base_leak_frac * params.max_lift_m * 1000.0

	state.petal_damage[0] = clampf(state.valve_fatigue * 1.15 if state.valve_fatigue > 0.35 else state.valve_wear * 0.4, 0.0, 1.0)
	state.petal_damage[1] = clampf(state.valve_wear * 0.55 + state.valve_fatigue * 0.35, 0.0, 1.0)
	state.petal_damage[2] = clampf(state.valve_wear * 0.40 + state.valve_fatigue * 0.25, 0.0, 1.0)
	state.petal_damage[3] = clampf(state.valve_wear * 0.60 + state.valve_fatigue * 0.45, 0.0, 1.0)
	if state.valve_broken:
		state.petal_damage[0] = 1.0
	_update_valve_condition_enum()


func set_assembly(stand_on: bool, valve_on: bool, tube_on: bool, manifold_on: bool) -> void:
	state.stand_installed = stand_on
	state.valve_installed = valve_on
	state.tube_installed = tube_on
	state.manifold_installed = manifold_on
	state.assembly_complete = stand_on and valve_on and tube_on and manifold_on
	if not state.assembly_complete:
		state.running = false
		state.ignited = false
		state.igniter_active = false
		_rad = 0.0


func replace_valve(preset_id: int, preserve_running: bool = false) -> void:
	## Hot-swaps the reed-valve cassette cleanly while preserving combustor assembly & mission context!
	params.apply_valve_preset(preset_id)
	state.valve_preset = params.valve_preset
	state.valve_installed = true
	state.assembly_complete = state.stand_installed and state.valve_installed and state.tube_installed and state.manifold_installed
	state.failed = false
	state.failure_reason = ValvedState.FailureReason.NONE
	state.event_code = ""
	state.current_valve_run_s = 0.0
	state.damage_run_s = 0.0
	_apply_initial_valve_condition()
	_rebuild_geometry()
	_rev_ema = 0.0
	_fwd_ema = 0.0
	_igniter_hold_s = 0.0
	_igniter_failed_fired = false
	if not preserve_running:
		state.running = false
		state.ignited = false
		_rad = 0.0
		_q_ema = 0.0
		for i: int in range(N):
			_p[i] = 0.0
		for f: int in range(N + 1):
			_u[f] = 0.0


func set_length_preset(preset: int) -> void:
	params.apply_length_preset(preset)
	_rebuild_geometry()
	state.length_preset = params.length_preset
	state.total_length_m = params.total_length_m
	state.theoretical_freq_hz = params.compute_quarter_wave_freq_hz(_avg_gas_temp())
	_last_cross_t = -1.0
	_period_ema_s = 0.0


func set_custom_geometry(len_m: float, stiff_mult_val: float, a_mult_val: float) -> void:
	params.set_custom_geometry(len_m, stiff_mult_val, a_mult_val)
	_rebuild_geometry()
	state.total_length_m = params.total_length_m
	state.length_preset = params.length_preset
	state.theoretical_freq_hz = params.compute_quarter_wave_freq_hz(_avg_gas_temp())
	state.valve_natural_hz = params.get_effective_reed_natural_hz(state.valve_temp_k)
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
	if state.failure_reason == ValvedState.FailureReason.NO_FUEL:
		state.failed = false
		state.failure_reason = ValvedState.FailureReason.NONE
		state.event_code = ""


func get_csv_text() -> String:
	var header: String = "time_s,valve_preset,length_m,freq_hz,thrust_gf,p_valve_pa,valve_pos_mm,valve_flow_m_s,reverse_leak_pct,valve_temp_c,wear_pct,fatigue_pct,comb_temp_c,exit_mach,phi,fuel_pct\n"
	return header + "\n".join(_csv_rows) + ("\n" if not _csv_rows.is_empty() else "")


func get_csv_row_count() -> int:
	return _csv_rows.size()


func get_osc_dp_history() -> PackedFloat32Array:
	return _ring_to_linear(_osc_dp, _osc_write_idx)


func get_osc_valve_history() -> PackedFloat32Array:
	return _ring_to_linear(_osc_valve, _osc_write_idx)


func get_trend_thrust_history() -> PackedFloat32Array:
	return _ring_to_linear(_trend_thrust_gf, _trend_write_idx)


func get_trend_valve_c_history() -> PackedFloat32Array:
	return _ring_to_linear(_trend_vt_c, _trend_write_idx)


func step(dt_s: float) -> void:
	var dt: float = clampf(dt_s, 1.0e-5, 0.002)
	state.time_s += dt

	# Assembly interlock
	if not state.assembly_complete:
		if state.igniter_active:
			_trigger_failure(ValvedState.FailureReason.NOT_ASSEMBLED, "NOT_ASSEMBLED")
			state.igniter_active = false
		_cool_and_decay(dt)
		_record_samples(dt)
		return

	# Hard structural failures stay halted until replacement / reset
	if state.body_overheated or state.overpressured:
		state.running = false
		state.ignited = false
		state.spark_flash = 0.0
		_cool_and_decay(dt)
		_record_samples(dt)
		return

	# Spark pulse visual
	if state.igniter_active:
		state.spark_flash = 0.92 if fmod(state.time_s * 18.0, 1.0) < 0.35 else 0.14
		_igniter_hold_s += dt
	else:
		state.spark_flash = maxf(0.0, state.spark_flash - dt * 6.0)

	# Fuel consumption
	var has_fuel: bool = state.fuel_reserve_kg > 1.0e-6
	if has_fuel and (state.running or (state.igniter_active and state.throttle > 0.01)):
		var mdot_fuel: float = (0.00062 * state.throttle) * (1.0 if state.running else 0.25)
		state.fuel_reserve_kg = maxf(0.0, state.fuel_reserve_kg - mdot_fuel * dt)
		state.fuel_level_frac = clampf(state.fuel_reserve_kg / maxf(1.0e-5, state.fuel_charge_kg), 0.0, 1.0)
		has_fuel = state.fuel_reserve_kg > 1.0e-6
		if not has_fuel:
			state.running = false
			state.ignited = false
			_trigger_failure(ValvedState.FailureReason.NO_FUEL, "NO_FUEL")

	# Compute current permanent leakage fraction (wear + fatigue crack + thermal warp + snapped petal)
	var a_max: float = maxf(1.0e-5, params.open_area_m2 * params.area_mult)
	var leak_frac: float = clampf(
		params.init_leak_frac
		+ state.valve_wear * 0.14
		+ maxf(0.0, state.valve_fatigue - 0.45) * 0.22
		+ (0.48 if state.valve_broken else 0.0)
		+ (0.30 if state.valve_warped else 0.0),
		0.0,
		0.92
	)
	state.valve_leak_area_m2 = a_max * leak_frac
	state.valve_leak_gap_mm = leak_frac * params.max_lift_m * 1000.0

	# Equivalence ratio responds to throttle and valve breathing health!
	var breathe_ok: float = clampf(0.78 + 0.22 * minf(1.0, maxf(0.0, _u[0]) / 28.0) - leak_frac * 0.08, 0.55, 1.05)
	var phi_target: float = 0.0 if not has_fuel else (state.throttle * 2.05) / breathe_ok
	state.equivalence_ratio = lerpf(state.equivalence_ratio, phi_target, minf(1.0, dt / 0.050))
	state.mixture_state = _classify_mixture(state.equivalence_ratio, has_fuel)

	var ignitable: bool = has_fuel and state.equivalence_ratio >= params.phi_lean_limit and state.equivalence_ratio <= params.phi_rich_limit
	var valve_can_run: bool = (not state.valve_broken) and leak_frac < 0.74

	# Starting region (also honestly fails when valve is broken or severely warped!)
	if state.igniter_active and not state.running:
		if not has_fuel:
			if not _igniter_failed_fired:
				_igniter_failed_fired = true
				_trigger_failure(ValvedState.FailureReason.NO_FUEL, "NO_FUEL")
		elif not valve_can_run:
			if _igniter_hold_s > 0.35 and not _igniter_failed_fired:
				_igniter_failed_fired = true
				state.misfire_event_counter += 1
				_trigger_failure(ValvedState.FailureReason.VALVE_STUCK_OR_BROKEN, "VALVE_STUCK_OR_BROKEN")
		elif ignitable and state.throttle >= 0.16:
			_rad = minf(1.0, _rad + dt * 5.8)
			if _rad > 0.26:
				state.ignited = true
				state.running = true
				state.failed = false
				state.failure_reason = ValvedState.FailureReason.NONE
				state.event_code = ""
				for ci: int in range(N):
					_p[ci] += 5200.0 * _heat_w[ci]
		elif _igniter_hold_s > 0.55 and not _igniter_failed_fired:
			_igniter_failed_fired = true
			state.misfire_event_counter += 1
			if state.equivalence_ratio > params.phi_rich_limit:
				_trigger_failure(ValvedState.FailureReason.RICH_FLOOD, "RICH_FLOOD")
			else:
				_trigger_failure(ValvedState.FailureReason.LEAN_MISFIRE, "LEAN_MISFIRE")
	elif not state.igniter_active and not state.running:
		_rad *= exp(-dt * 2.2)

	# Rayleigh combustion heat release (peaks near reed face when valve seals pressure!)
	var p_comb_now: float = _p[COMB_CELL]
	var seal_eff: float = clampf(1.0 - leak_frac * 0.62, 0.16, 1.0)
	var q_gain_target: float = 0.0
	if state.running:
		if not ignitable or state.throttle < 0.13 or not valve_can_run:
			_rad *= exp(-dt * 4.5)
			if _rad < 0.12 or not valve_can_run:
				state.running = false
				state.ignited = false
				if not valve_can_run and state.failure_reason == ValvedState.FailureReason.NONE:
					_trigger_failure(ValvedState.FailureReason.VALVE_STUCK_OR_BROKEN, "VALVE_STUCK_OR_BROKEN")
				elif state.equivalence_ratio > params.phi_rich_limit:
					state.misfire_event_counter += 1
					_trigger_failure(ValvedState.FailureReason.RICH_FLOOD, "RICH_FLOOD")
				elif state.failure_reason == ValvedState.FailureReason.NONE:
					_trigger_failure(ValvedState.FailureReason.FLAMEOUT, "FLAMEOUT")
		else:
			_rad = minf(1.0, _rad + dt * 1.8)
			var phi_eff: float = exp(-pow((state.equivalence_ratio - 1.06) / 0.80, 2.0))
			var p_gate: float = clampf(0.18 + 0.82 * maxf(0.0, p_comb_now / 1800.0), 0.0, 1.0)
			q_gain_target = 1.22e7 * (0.38 + 0.62 * state.throttle) * phi_eff * p_gate * _rad * (0.38 + 0.62 * seal_eff)
			if state.equivalence_ratio > 1.25:
				state.soot_level = clampf(state.soot_level + dt * 0.055 * (state.equivalence_ratio - 1.15), 0.0, 1.0)
			else:
				state.soot_level = clampf(state.soot_level + dt * 0.005, 0.0, 1.0)
			state.combustion_intensity = clampf(0.28 + 0.84 * _rad * phi_eff * (0.35 + 0.65 * p_gate) * (0.45 + 0.55 * seal_eff), 0.0, 1.18)
	else:
		state.combustion_intensity = lerpf(state.combustion_intensity, 0.0, minf(1.0, dt * 8.0))
	_q_ema = lerpf(_q_ema, q_gain_target, minf(1.0, dt / 0.0009))
	var q_gain: float = _q_ema

	# --- Coupled substeps: 1-DOF Reed-Valve FSI + 1D Quarter-Wave Pipe PDE ---
	var substeps: int = ValvedParams.SUBSTEPS_PER_DT
	var dt_sub: float = dt / float(substeps)
	var m_reed: float = maxf(0.0005, params.reed_mass_kg)
	var t_soft: float = clampf(1.0 - maxf(0.0, state.valve_temp_k - 320.0) / 1450.0, 0.52, 1.0)
	var wear_soft: float = clampf(1.0 - state.valve_wear * 0.28, 0.55, 1.0)
	var k_reed: float = maxf(40.0, params.stiffness_n_m * params.stiffness_mult * t_soft * wear_soft)
	var c_reed: float = 2.0 * params.damping_ratio * sqrt(k_reed * m_reed)
	var preload_eff: float = params.preload_n * clampf(1.0 - state.valve_wear * 0.65, 0.18, 1.0)
	state.valve_natural_hz = sqrt(k_reed / m_reed) / TAU

	var max_impact_v: float = 0.0
	var fwd_flux_sub: float = 0.0
	var rev_flux_sub: float = 0.0
	var x_pos: float = state.valve_pos_m
	var x_vel: float = state.valve_vel_m_s
	var max_lift: float = params.max_lift_m
	var k_contact: float = 6500.0
	var c_contact: float = 2.0 * 0.72 * sqrt(k_contact * m_reed)

	for _s: int in range(substeps):
		var dp_valve: float = -_p[0]
		state.valve_dp_pa = dp_valve
		var x_rest: float = (0.38 * max_lift if state.valve_broken else (0.22 * max_lift if state.valve_warped else 0.0)) + leak_frac * 0.20 * max_lift
		x_rest = minf(x_rest, max_lift * 0.64)

		var f_press: float = FORCE_AREA_M2 * dp_valve
		var f_spring: float = -k_reed * (x_pos - x_rest) - preload_eff * (1.0 if x_pos >= x_rest else 0.25)
		var f_damp: float = -c_reed * x_vel
		var f_contact: float = 0.0
		if x_pos < 0.0:
			f_contact += -k_contact * x_pos - c_contact * x_vel
		elif x_pos > max_lift:
			f_contact += -k_contact * (x_pos - max_lift) - c_contact * x_vel

		var acc: float = (f_press + f_spring + f_damp + f_contact) / m_reed
		var prev_x: float = x_pos
		var prev_v: float = x_vel
		x_vel = clampf(x_vel + acc * dt_sub, -18.0, 18.0)
		x_pos = clampf(x_pos + x_vel * dt_sub, -0.0010, max_lift + 0.0010)

		if prev_x > 0.00020 and x_pos <= 0.00020 and prev_v < -0.22:
			var imp_v: float = absf(prev_v)
			if imp_v > max_impact_v:
				max_impact_v = imp_v
			state.valve_impact_count += 1
			state.valve_wear = clampf(state.valve_wear + imp_v * 0.000010 * params.wear_rate_mult, 0.0, 1.0)

		if x_pos > max_lift * 0.24:
			_valve_was_open = true
			if x_pos > _peak_lift_in_cycle:
				_peak_lift_in_cycle = x_pos
		elif _valve_was_open and x_pos <= max_lift * 0.14:
			_valve_was_open = false
			var amp_n: float = clampf(_peak_lift_in_cycle / max_lift, 0.0, 1.2)
			var t_amp: float = 1.0 + 3.0 * pow(clampf((state.valve_temp_k - 350.0) / maxf(180.0, params.seat_temp_limit_k - 350.0), 0.0, 1.6), 2.0)
			var dmg: float = pow(amp_n, 3.0) * (1.0 / maxf(120.0, params.fatigue_cycles_ref)) * params.fatigue_rate_mult * t_amp
			state.valve_fatigue = clampf(state.valve_fatigue + dmg, 0.0, 1.0)
			_peak_lift_in_cycle = 0.0

		var lift_frac: float = clampf(x_pos / max_lift, 0.0, 1.0)
		var a_open: float = maxf(state.valve_leak_area_m2, a_max * (0.005 + 0.995 * lift_frac))
		state.valve_effective_area_m2 = a_open
		_area_face[0] = a_open

		var rho0: float = params.ambient_pressure_pa / (SimConstants.R_AIR * maxf(_t_gas[0], 220.0))
		var rho_in: float = SimConstants.AMBIENT_DENSITY_KG_M3 if dp_valve >= 0.0 else rho0
		var cd_eff: float = 0.78 if dp_valve >= 0.0 else 0.56
		var v_orifice_eq: float = signf(dp_valve) * cd_eff * sqrt(2.0 * absf(dp_valve) / maxf(0.25, rho_in))
		var area_ratio_v: float = clampf(a_open / a_max, 0.0, 1.0)
		var u0_target: float = v_orifice_eq * clampf(area_ratio_v * 1.10, 0.0, 1.0)
		_u[0] = lerpf(_u[0], clampf(u0_target, -160.0, 160.0), minf(1.0, dt_sub / 0.00018))

		var mdot0: float = rho_in * a_open * _u[0]
		if mdot0 >= 0.0:
			fwd_flux_sub += mdot0
		else:
			rev_flux_sub += -mdot0

		for f: int in range(1, N):
			var t_f: float = 0.5 * (_t_gas[f - 1] + _t_gas[f])
			var rho_f: float = params.ambient_pressure_pa / (SimConstants.R_AIR * t_f)
			var dpdx: float = (_p[f] - _p[f - 1]) / _dx
			var drag: float = (0.013 * absf(_u[f]) + 2.2) * _u[f]
			_u[f] = clampf(_u[f] + (-dpdx / rho_f - drag) * dt_sub, -240.0, 240.0)

		var rho_n: float = params.ambient_pressure_pa / (SimConstants.R_AIR * _t_gas[N - 1])
		var l_end_n: float = maxf(_dx * 0.55, 0.65 * _r_out)
		_u[N] = clampf(_u[N] + (_p[N - 1] / (rho_n * l_end_n) - (0.044 * absf(_u[N]) + 6.8) * _u[N]) * dt_sub, -240.0, 240.0)

		for i: int in range(N):
			var t_eff: float = minf(_t_gas[i], 1400.0)
			var c_i: float = sqrt(GAMMA_HOT * SimConstants.R_AIR * t_eff)
			var c_safe: float = minf(c_i, 0.72 * _dx / dt_sub)
			var rho_i: float = params.ambient_pressure_pa / (SimConstants.R_AIR * t_eff)
			var bulk_k: float = rho_i * c_safe * c_safe
			var div_u: float = (_area_face[i + 1] * _u[i + 1] - _area_face[i] * _u[i]) / (_area_cell[i] * _dx)
			var damp: float = 16.0 * _p[i] + 0.0042 * absf(_p[i]) * _p[i]
			var dp: float = (-bulk_k * div_u + q_gain * _heat_w[i] - damp) * dt_sub
			_p[i] = clampf(_p[i] + dp, -32000.0, 32000.0)

	state.valve_pos_m = x_pos
	state.valve_vel_m_s = x_vel
	state.valve_open_frac = clampf(x_pos / max_lift, 0.0, 1.0)
	state.valve_flow_m_s = _u[0]
	var rho_v0: float = params.ambient_pressure_pa / (SimConstants.R_AIR * maxf(_t_gas[0], 220.0))
	state.valve_mdot_kg_s = (SimConstants.AMBIENT_DENSITY_KG_M3 if _u[0] >= 0.0 else rho_v0) * _area_face[0] * _u[0]
	state.reverse_flow_m_s = maxf(0.0, -_u[0])

	if max_impact_v > 0.0:
		state.valve_impact_norm = maxf(state.valve_impact_norm, clampf(max_impact_v / 4.5, 0.0, 1.0))
	else:
		state.valve_impact_norm = maxf(0.0, state.valve_impact_norm - dt * 6.5)

	# Reverse blowback flux EMA & live intake puff intensity
	var fwd_avg: float = fwd_flux_sub / float(substeps)
	var rev_avg: float = rev_flux_sub / float(substeps)
	_fwd_ema = lerpf(_fwd_ema, fwd_avg, minf(1.0, dt * 3.0))
	_rev_ema = lerpf(_rev_ema, rev_avg, minf(1.0, dt * 3.0))
	state.reverse_leak_frac = clampf(_rev_ema / maxf(1.0e-5, _fwd_ema + _rev_ema), 0.0, 1.0)
	var raw_puff: float = clampf(rev_avg / 0.012, 0.0, 1.2) if state.running or state.reverse_flow_m_s > 6.0 else 0.0
	state.reverse_puff_intensity = lerpf(state.reverse_puff_intensity, clampf(raw_puff, 0.0, 1.0), minf(1.0, dt * 24.0))

	# Flutter proxy: excess velocity chatter relative to nominal acoustic motion + low damping
	var flutter_raw: float = clampf((absf(x_vel) / 4.5) * (0.35 + 1.15 * state.reverse_leak_frac + (0.6 if params.damping_ratio < 0.12 else 0.0)) - 0.15, 0.0, 1.0) if state.running else 0.0
	state.valve_flutter_norm = lerpf(state.valve_flutter_norm, flutter_raw, minf(1.0, dt * 10.0))

	# --- Reed-valve thermal balance (cooled by fresh intake, rapidly heated by reverse flow!) ---
	var cool_intake: float = 0.25 * maxf(0.0, _u[0]) / 30.0
	var heat_backflow: float = (0.18 + 2.10 * state.reverse_leak_frac) * (0.35 + 0.65 * state.throttle) * params.heat_rate_mult
	var tv_target: float = params.ambient_temp_k
	if state.running:
		tv_target = params.ambient_temp_k + (140.0 + 420.0 * clampf(heat_backflow, 0.0, 1.5)) / (1.0 + cool_intake * 0.45)
	state.valve_temp_k += (tv_target - state.valve_temp_k) * (dt / (5.2 / maxf(0.5, params.heat_rate_mult)))
	state.valve_peak_temp_k = maxf(state.valve_peak_temp_k, state.valve_temp_k)
	state.valve_heat_norm = clampf((state.valve_temp_k - params.ambient_temp_k) / maxf(180.0, params.seat_temp_limit_k - params.ambient_temp_k), 0.0, 1.35)

	# Continuous high-temp oxidation wear
	if state.valve_temp_k > params.seat_temp_limit_k * 0.74:
		state.valve_wear = clampf(state.valve_wear + dt * 0.010 * params.wear_rate_mult, 0.0, 1.0)

	# Update per-petal visual damage (petal 0 concentrates hairline crack -> fracture)
	state.petal_damage[0] = clampf(maxf(state.petal_damage[0], state.valve_fatigue * 1.15 if state.valve_fatigue > 0.35 else state.valve_wear * 0.4), 0.0, 1.0)
	state.petal_damage[1] = clampf(maxf(state.petal_damage[1], state.valve_wear * 0.55 + state.valve_fatigue * 0.35), 0.0, 1.0)
	state.petal_damage[2] = clampf(maxf(state.petal_damage[2], state.valve_wear * 0.40 + state.valve_fatigue * 0.25), 0.0, 1.0)
	state.petal_damage[3] = clampf(maxf(state.petal_damage[3], state.valve_wear * 0.60 + state.valve_fatigue * 0.45), 0.0, 1.0)

	# Hairline crack edge event
	if state.valve_fatigue >= 0.55 and not _crack_logged:
		_crack_logged = true
		state.valve_crack_event_counter += 1

	# Plausible valve failures!
	if not state.valve_broken and state.valve_fatigue >= 1.0:
		state.valve_broken = true
		state.petal_damage[0] = 1.0
		state.valve_fail_event_counter += 1
		state.running = false
		state.ignited = false
		_trigger_failure(ValvedState.FailureReason.VALVE_FATIGUE_FRACTURE, "VALVE_FATIGUE_FRACTURE")
	elif not state.valve_warped and state.valve_temp_k >= params.seat_temp_limit_k:
		state.valve_warped = true
		state.valve_wear = clampf(state.valve_wear + 0.32, 0.0, 1.0)
		state.valve_fail_event_counter += 1
		state.overheat_event_counter += 1
		state.running = false
		state.ignited = false
		_trigger_failure(ValvedState.FailureReason.VALVE_OVERHEAT_WARP, "VALVE_OVERHEAT_WARP")
	_update_valve_condition_enum()

	# --- Slow combustor & tailpipe wall thermal distribution ---
	var max_w_k: float = params.ambient_temp_k
	for i: int in range(N):
		var w_hot: float = _heat_w[i] if state.running else 0.0
		var tail_bias: float = (170.0 * state.throttle) if (state.running and i > COMB_CELL) else 0.0
		var t_target_g: float = params.ambient_temp_k + ((820.0 * (0.42 + 0.58 * state.throttle)) if state.running else 0.0) * (0.28 + 0.72 * w_hot) + tail_bias
		_t_gas[i] += (t_target_g - _t_gas[i]) * (dt / 0.40)
		var h_wall: float = 0.075 * (1.0 + 0.011 * absf(_u[i]))
		var t_wall_eq: float = _t_gas[i] * 0.80 + params.ambient_temp_k * 0.20
		_t_wall[i] += (t_wall_eq - _t_wall[i]) * h_wall * dt
		if _t_wall[i] > max_w_k:
			max_w_k = _t_wall[i]

	state.comb_temp_k = _t_wall[COMB_CELL]
	state.tail_temp_k = _t_wall[N - 2]
	state.max_wall_temp_k = maxf(state.max_wall_temp_k, max_w_k)
	state.wall_heat_norm = clampf((state.comb_temp_k - params.ambient_temp_k) / maxf(180.0, params.wall_temp_limit_k - params.ambient_temp_k), 0.0, 1.25)

	if absf(_p[COMB_CELL]) >= params.max_gauge_pressure_pa and not state.overpressured:
		state.overpressured = true
		state.running = false
		state.ignited = false
		_trigger_failure(ValvedState.FailureReason.OVERPRESSURE, "OVERPRESSURE")

	if state.comb_temp_k >= params.wall_temp_limit_k and not state.body_overheated:
		state.body_overheated = true
		state.running = false
		state.ignited = false
		state.overheat_event_counter += 1
		_trigger_failure(ValvedState.FailureReason.BODY_OVERHEAT, "BODY_OVERHEAT")

	# Frequency measurement via upward zero-crossings of combustor pressure near valve
	var pv_curr: float = _p[COMB_CELL]
	if _prev_pv <= 0.0 and pv_curr > 0.0 and absf(pv_curr - _prev_pv) > 12.0:
		if _last_cross_t >= 0.0:
			var period: float = state.time_s - _last_cross_t
			if period > 0.002 and period < 0.045:
				_period_ema_s = period if _period_ema_s <= 0.0 else lerpf(_period_ema_s, period, 0.20)
				state.pulse_freq_hz = 1.0 / _period_ema_s
				state.cycle_count += 1
		_last_cross_t = state.time_s
	_prev_pv = pv_curr

	var f_ref: float = state.pulse_freq_hz if state.pulse_freq_hz > 25.0 else state.theoretical_freq_hz
	state.cycle_phase_rad = fposmod(state.cycle_phase_rad + TAU * f_ref * dt, TAU)
	state.theoretical_freq_hz = params.compute_quarter_wave_freq_hz(_avg_gas_temp())

	state.p_valve_pa = _p[0]
	state.p_tail_end_pa = _p[N - 1]
	state.p_valve_amp_pa = lerpf(state.p_valve_amp_pa, absf(_p[0]) * 1.414, minf(1.0, dt * 6.0))
	state.p_tail_amp_pa = lerpf(state.p_tail_amp_pa, absf(_p[N - 1]) * 1.414, minf(1.0, dt * 6.0))
	state.u_tail_m_s = _u[N]

	# Acoustic loss of lock guard (prevents dead flat combustion sticking open!)
	if state.running and not state.igniter_active and state.p_valve_amp_pa < 95.0:
		state.running = false
		state.ignited = false
		if state.failure_reason == ValvedState.FailureReason.NONE:
			_trigger_failure(ValvedState.FailureReason.FLAMEOUT, "FLAMEOUT")

	# Net forward thrust: tailpipe momentum jet MINUS lost momentum of reverse valve blowback!
	var rho_exit: float = params.ambient_pressure_pa / (SimConstants.R_AIR * maxf(_t_gas[N - 1], 220.0))
	var v_tail_jet: float = maxf(0.0, _u[N])
	var v_rev_jet: float = maxf(0.0, -_u[0])
	var f_tail_n: float = rho_exit * _area_face[N] * v_tail_jet * v_tail_jet
	var f_rev_loss_n: float = rho_v0 * _area_face[0] * v_rev_jet * v_rev_jet
	state.inst_thrust_gf = maxf(0.0, (f_tail_n - f_rev_loss_n) / SimConstants.GRAVITY_M_S2 * 1000.0)
	_thrust_ema_gf = lerpf(_thrust_ema_gf, state.inst_thrust_gf, minf(1.0, dt * 2.0))
	state.avg_thrust_gf = _thrust_ema_gf
	state.peak_thrust_gf = maxf(state.peak_thrust_gf, state.inst_thrust_gf)

	# Mission accumulators
	if state.running and state.pulse_freq_hz > 40.0:
		state.stable_run_s += dt
		state.current_valve_run_s += dt
		if state.is_valve_damaged():
			state.damage_run_s += dt
	else:
		state.pulse_freq_hz = lerpf(state.pulse_freq_hz, 0.0, minf(1.0, dt * 5.0))

	# Optics & nozzle outputs (shared with Stage 3.5 stack; honest subsonic gate -> zero Mach diamonds!)
	var t_avg_g: float = _avg_gas_temp()
	var c_val: float = ThermoOptics.acoustic_speed_m_s(t_avg_g, GAMMA_HOT)
	state.acoustic_speed_m_s = c_val
	state.wave_travel_phase_rad = fposmod(state.wave_travel_phase_rad + (c_val / maxf(params.total_length_m, 0.25)) * dt * 0.045, TAU)
	state.mass_flow_kg_s = rho_exit * _area_face[N] * v_tail_jet
	var p0_v: float = maxf(params.ambient_pressure_pa + maxf(0.0, _p[COMB_CELL]), params.ambient_pressure_pa)
	var noz: Dictionary = NozzlePhysics.compute_exhaust_state(
		p0_v, _t_gas[N - 1], params.ambient_pressure_pa, _area_face[N],
		maxf(0.0, (_t_gas[N - 1] - _t_wall[N - 1]) * 1.4),
		params.discharge_cd, GAMMA_HOT, SimConstants.R_AIR, params.ambient_temp_k
	)
	state.exit_mach = float(noz["exit_mach"])
	state.exit_velocity_m_s = float(noz["exit_velocity_m_s"])
	state.exit_temp_k = float(noz["exit_temp_k"])
	state.nozzle_pressure_ratio = float(noz["pressure_ratio"])
	state.nozzle_critical_ratio = float(noz["critical_ratio"])
	state.nozzle_is_choked = bool(noz["is_choked"])
	state.show_shock_diamonds = bool(noz["show_shock_diamonds"])
	var fc: Dictionary = ThermoOptics.compute_flame_components(_t_gas[COMB_CELL], state.equivalence_ratio, state.combustion_intensity if state.running else 0.0)
	state.flame_luminance = float(fc["total_lum"])
	state.flame_thermal_lum = float(fc["thermal_lum"])
	state.flame_chemi_lum = float(fc["chemi_lum"])
	var vc: Color = fc["combined_color"]
	state.flame_color_r = vc.r
	state.flame_color_g = vc.g
	state.flame_color_b = vc.b
	state.shimmer_strength = ThermoOptics.compute_shimmer_strength(state.exit_temp_k, params.ambient_temp_k, maxf(absf(_u[N]), state.reverse_flow_m_s)) if state.running else 0.0

	_publish_profiles()
	_record_samples(dt)


func _update_valve_condition_enum() -> void:
	if state.valve_broken:
		state.valve_condition = ValvedState.ValveCondition.FRACTURED
	elif state.valve_warped:
		state.valve_condition = ValvedState.ValveCondition.WARPED
	elif state.valve_fatigue >= 0.55:
		state.valve_condition = ValvedState.ValveCondition.CRACKED
	elif state.valve_wear >= 0.30 or state.valve_fatigue >= 0.25:
		state.valve_condition = ValvedState.ValveCondition.WORN
	else:
		state.valve_condition = ValvedState.ValveCondition.INTACT


func _cool_and_decay(dt: float) -> void:
	state.combustion_intensity = maxf(0.0, state.combustion_intensity - dt * 4.0)
	state.pulse_freq_hz = maxf(0.0, state.pulse_freq_hz - dt * 120.0)
	state.inst_thrust_gf = 0.0
	_thrust_ema_gf = maxf(0.0, _thrust_ema_gf - dt * 40.0)
	state.avg_thrust_gf = _thrust_ema_gf
	state.reverse_puff_intensity = maxf(0.0, state.reverse_puff_intensity - dt * 6.0)
	state.valve_impact_norm = maxf(0.0, state.valve_impact_norm - dt * 6.0)
	state.valve_flutter_norm = maxf(0.0, state.valve_flutter_norm - dt * 6.0)
	state.valve_temp_k = lerpf(state.valve_temp_k, params.ambient_temp_k, minf(1.0, dt * 0.25))
	state.valve_heat_norm = clampf((state.valve_temp_k - params.ambient_temp_k) / maxf(180.0, params.seat_temp_limit_k - params.ambient_temp_k), 0.0, 1.35)
	for i: int in range(N):
		_p[i] *= exp(-dt * 12.0)
		_t_gas[i] = lerpf(_t_gas[i], params.ambient_temp_k, minf(1.0, dt * 0.8))
		_t_wall[i] = lerpf(_t_wall[i], params.ambient_temp_k, minf(1.0, dt * 0.14))
	for f: int in range(N + 1):
		_u[f] *= exp(-dt * 12.0)
	state.valve_pos_m = lerpf(state.valve_pos_m, 0.0, minf(1.0, dt * 10.0))
	state.valve_vel_m_s = 0.0
	state.valve_open_frac = clampf(state.valve_pos_m / maxf(0.001, params.max_lift_m), 0.0, 1.0)
	state.p_valve_pa = _p[0]
	state.p_tail_end_pa = _p[N - 1]
	state.u_tail_m_s = _u[N]
	state.comb_temp_k = _t_wall[COMB_CELL]
	state.tail_temp_k = _t_wall[N - 2]
	_publish_profiles()


func _publish_profiles() -> void:
	for i: int in range(N):
		state.p_profile[i] = clampf(_p[i] / 6200.0, -1.0, 1.0)
		state.t_profile[i] = clampf((_t_gas[i] - params.ambient_temp_k) / 900.0, 0.0, 1.0)
		var u_mid: float = 0.5 * (_u[i] + _u[i + 1])
		state.u_profile[i] = clampf(u_mid / 45.0, -1.0, 1.0)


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
		return ValvedState.MixtureState.EMPTY
	if phi < params.phi_lean_limit:
		return ValvedState.MixtureState.TOO_LEAN
	if phi <= 0.88:
		return ValvedState.MixtureState.IGNITABLE
	if phi <= 1.38:
		return ValvedState.MixtureState.OPTIMAL
	if phi <= params.phi_rich_limit:
		return ValvedState.MixtureState.TOO_RICH
	return ValvedState.MixtureState.FLOODED


func _record_samples(dt: float) -> void:
	_osc_sample_accum += dt
	if _osc_sample_accum >= 0.00025:
		_osc_sample_accum = 0.0
		_osc_dp[_osc_write_idx] = state.p_valve_pa
		_osc_valve[_osc_write_idx] = state.valve_open_frac
		_osc_write_idx = (_osc_write_idx + 1) % OSC_CAPACITY

	_trend_sample_accum += dt
	if _trend_sample_accum >= 0.10:
		_trend_sample_accum = 0.0
		_trend_thrust_gf[_trend_write_idx] = state.avg_thrust_gf
		_trend_vt_c[_trend_write_idx] = state.valve_temp_k - 273.15
		_trend_write_idx = (_trend_write_idx + 1) % TREND_CAPACITY

	_csv_accum += dt
	if _csv_accum >= 0.10:
		_csv_accum = 0.0
		var row: String = "%.2f,%d,%.3f,%.1f,%.2f,%.1f,%.2f,%.2f,%.1f,%.1f,%.1f,%.1f,%.1f,%.2f,%.2f,%.1f" % [
			state.time_s, state.valve_preset, state.total_length_m,
			state.pulse_freq_hz, state.avg_thrust_gf, state.p_valve_pa,
			state.valve_pos_m * 1000.0, state.valve_flow_m_s, state.reverse_leak_frac * 100.0,
			state.valve_temp_k - 273.15, state.valve_wear * 100.0, state.valve_fatigue * 100.0,
			state.comb_temp_k - 273.15, state.exit_mach, state.equivalence_ratio, state.fuel_level_frac * 100.0,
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
