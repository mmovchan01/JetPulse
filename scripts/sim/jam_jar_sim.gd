class_name JamJarSim
extends RefCounted

## Plain RefCounted fixed-timestep SI simulation of Level 1 Helmholtz pulsejet.
## Supports 3 vessels (Aluminum can, Glass jar, Steel can), 3 lids/necks, continuous sandbox
## geometry inputs, fuel charge dosing, brittle thermal shock, and metal overheating.
## Safe to execute headless with deterministic seeded randomness.

const OSC_CAPACITY: int = 160
const TREND_CAPACITY: int = 120
const CSV_CAPACITY: int = 600

var params: JamJarParams = JamJarParams.new()
var state: JamJarState = JamJarState.new()

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _burn_prog: float = 0.0
var _radical_pool: float = 0.0
var _prev_dp: float = 0.0
var _last_crossing_t: float = -1.0
var _period_ema_s: float = 0.0
var _thrust_ema_gf: float = 0.0
var _igniter_hold_s: float = 0.0
var _igniter_failed_fired: bool = false
var _last_crack_step: int = 0
var _rich_sputter_timer_s: float = 0.0

var _osc_samples_dp: PackedFloat32Array = PackedFloat32Array()
var _osc_samples_v: PackedFloat32Array = PackedFloat32Array()
var _osc_write_idx: int = 0
var _osc_sample_accum: float = 0.0

var _trend_thrust_gf: PackedFloat32Array = PackedFloat32Array()
var _trend_wall_c: PackedFloat32Array = PackedFloat32Array()
var _trend_write_idx: int = 0
var _trend_sample_accum: float = 0.0
var _csv_rows: Array[String] = []


func _init(initial_params: JamJarParams = null) -> void:
	if initial_params != null:
		params = initial_params.duplicate_params()
	_osc_samples_dp.resize(OSC_CAPACITY)
	_osc_samples_v.resize(OSC_CAPACITY)
	_trend_thrust_gf.resize(TREND_CAPACITY)
	_trend_wall_c.resize(TREND_CAPACITY)
	reset(false)


func reset(preserve_assembly: bool = false) -> void:
	_rng.seed = params.rng_seed
	var prev_stand: bool = state.stand_installed if preserve_assembly else true
	var prev_vessel: bool = state.vessel_installed if preserve_assembly else true
	var prev_lid: bool = state.lid_installed if preserve_assembly else true

	state = JamJarState.new()
	state.vessel_type = params.vessel_type
	state.lid_preset = params.lid_preset
	state.chamber_volume_m3 = params.chamber_volume_m3
	state.neck_diameter_m = params.neck_diameter_m
	state.neck_length_m = params.neck_length_m
	state.wall_temp_limit_k = params.wall_temp_limit_k
	state.wall_is_brittle_glass = params.wall_is_brittle_glass
	state.max_gauge_pressure_pa = params.max_gauge_pressure_pa
	state.overpressured = false

	state.stand_installed = prev_stand
	state.vessel_installed = prev_vessel
	state.lid_installed = prev_lid
	state.assembly_complete = prev_stand and prev_vessel and prev_lid
	state.throttle = 0.0

	var rho_amb: float = _ambient_density()
	state.air_mass_kg = rho_amb * params.chamber_volume_m3
	state.fuel_mass_kg = 0.0
	state.prod_mass_kg = 0.0
	state.fuel_charge_kg = params.initial_fuel_reserve_kg
	state.fuel_reserve_kg = params.initial_fuel_reserve_kg
	state.fuel_level_frac = 1.0 if params.initial_fuel_reserve_kg > 1.0e-7 else 0.0
	state.pressure_pa = params.ambient_pressure_pa
	state.gauge_pressure_pa = 0.0
	state.gas_temp_k = params.ambient_temp_k
	state.wall_inner_temp_k = params.ambient_temp_k
	state.wall_outer_temp_k = params.ambient_temp_k
	state.max_wall_temp_k = params.ambient_temp_k
	state.theoretical_freq_hz = params.compute_helmholtz_freq_hz(state.gas_temp_k)
	state.oxygen_fraction = SimConstants.O2_MASS_FRAC_AIR
	state.mixture_state = JamJarState.MixtureState.EMPTY

	_burn_prog = 0.0
	_radical_pool = 0.0
	_prev_dp = 0.0
	_last_crossing_t = -1.0
	_period_ema_s = 0.0
	_thrust_ema_gf = 0.0
	_igniter_hold_s = 0.0
	_igniter_failed_fired = false
	_last_crack_step = 0
	_rich_sputter_timer_s = 0.0

	_osc_write_idx = 0
	_osc_sample_accum = 0.0
	_osc_samples_dp.fill(0.0)
	_osc_samples_v.fill(0.0)

	_trend_write_idx = 0
	_trend_sample_accum = 0.0
	_trend_thrust_gf.fill(0.0)
	_trend_wall_c.fill(params.ambient_temp_k - 273.15)
	_csv_rows.clear()


func set_assembly(stand_ok: bool, vessel_ok: bool, lid_ok: bool) -> void:
	state.stand_installed = stand_ok
	state.vessel_installed = vessel_ok
	state.lid_installed = lid_ok
	state.assembly_complete = stand_ok and vessel_ok and lid_ok
	if not state.assembly_complete and state.ignited:
		state.ignited = false
		state.running = false
		_burn_prog = 0.0
		_radical_pool = 0.0
		_record_failure(JamJarState.FailureReason.NOT_ASSEMBLED, "not_assembled")


func set_vessel_type(v_type: int, install_vessel: bool = true) -> void:
	params.apply_vessel(v_type)
	state.vessel_type = params.vessel_type
	state.chamber_volume_m3 = params.chamber_volume_m3
	state.wall_temp_limit_k = params.wall_temp_limit_k
	state.wall_is_brittle_glass = params.wall_is_brittle_glass
	state.max_gauge_pressure_pa = params.max_gauge_pressure_pa
	state.overpressured = false
	if install_vessel:
		state.vessel_installed = true
	state.assembly_complete = state.stand_installed and state.vessel_installed and state.lid_installed
	# Fresh vessel replaces damaged/overheated wall
	state.shattered = false
	state.overheated = false
	state.crack_damage = 0.0
	state.crack_count = 0
	state.thermal_stress_pa = 0.0
	state.stress_ratio = 0.0
	state.glass_state = JamJarState.GlassState.INTACT
	state.wall_inner_temp_k = params.ambient_temp_k
	state.wall_outer_temp_k = params.ambient_temp_k
	state.soot_level = 0.0
	state.failed = false
	state.failure_reason = JamJarState.FailureReason.NONE
	state.ignited = false
	state.running = false
	state.igniter_active = false
	_burn_prog = 0.0
	_radical_pool = 0.0
	_last_crack_step = 0
	_thrust_ema_gf = 0.0
	_last_crossing_t = -1.0
	_period_ema_s = 0.0
	_prev_dp = 0.0
	state.pulse_freq_hz = 0.0
	state.avg_thrust_gf = 0.0
	state.peak_thrust_gf = 0.0
	state.thrust_gf = 0.0
	state.thrust_n = 0.0
	state.peak_gauge_pressure_pa = 0.0
	state.cycle_count = 0
	state.pressure_pa = params.ambient_pressure_pa
	state.gauge_pressure_pa = 0.0
	state.air_mass_kg = _ambient_density() * params.chamber_volume_m3
	state.fuel_mass_kg = 0.0
	state.prod_mass_kg = 0.0
	state.gas_temp_k = params.ambient_temp_k
	state.theoretical_freq_hz = params.compute_helmholtz_freq_hz(state.gas_temp_k)
	state.event_code = "vessel_changed"


func set_lid_preset(l_preset: int, install_lid: bool = true) -> void:
	params.apply_lid(l_preset)
	state.lid_preset = params.lid_preset
	state.neck_diameter_m = params.neck_diameter_m
	state.neck_length_m = params.neck_length_m
	if install_lid:
		state.lid_installed = true
	state.assembly_complete = state.stand_installed and state.vessel_installed and state.lid_installed
	state.theoretical_freq_hz = params.compute_helmholtz_freq_hz(state.gas_temp_k)
	state.event_code = "geometry_changed"


func set_custom_geometry(volume_m3: float, neck_diam_m: float, neck_len_m: float) -> void:
	params.chamber_volume_m3 = clampf(volume_m3, 0.0002, 0.025)
	params.neck_diameter_m = clampf(neck_diam_m, 0.012, 0.030)
	params.neck_length_m = clampf(neck_len_m, 0.020, 0.070)
	state.chamber_volume_m3 = params.chamber_volume_m3
	state.neck_diameter_m = params.neck_diameter_m
	state.neck_length_m = params.neck_length_m
	if not state.ignited:
		state.air_mass_kg = _ambient_density() * params.chamber_volume_m3
	state.theoretical_freq_hz = params.compute_helmholtz_freq_hz(state.gas_temp_k)


func set_fuel_charge_kg(mass_kg: float) -> void:
	params.initial_fuel_reserve_kg = clampf(mass_kg, 0.0, 0.025)
	state.fuel_charge_kg = params.initial_fuel_reserve_kg
	state.fuel_reserve_kg = params.initial_fuel_reserve_kg
	state.fuel_level_frac = 1.0 if params.initial_fuel_reserve_kg > 1.0e-7 else 0.0


func set_throttle(value: float) -> void:
	state.throttle = clampf(value, 0.0, 1.0)


func set_igniter_active(active: bool) -> void:
	if active and not state.igniter_active:
		_igniter_failed_fired = false
		_igniter_hold_s = 0.0
		if not state.assembly_complete:
			_record_failure(JamJarState.FailureReason.NOT_ASSEMBLED, "not_assembled")
		elif state.shattered:
			_record_failure(JamJarState.FailureReason.THERMAL_SHOCK_SHATTER, "glass_shatter")
		elif state.overheated:
			_record_failure(JamJarState.FailureReason.OVERHEAT, "overheat")
		elif state.overpressured:
			_record_failure(JamJarState.FailureReason.OVERPRESSURE, "overpressure")
		elif state.fuel_reserve_kg <= 1.0e-7 and state.fuel_mass_kg <= 1.0e-7:
			_record_failure(JamJarState.FailureReason.NO_FUEL, "no_fuel")
	state.igniter_active = active


func refuel_only() -> void:
	state.fuel_reserve_kg = params.initial_fuel_reserve_kg
	state.fuel_level_frac = 1.0 if params.initial_fuel_reserve_kg > 1.0e-7 else 0.0


func get_osc_dp_history() -> PackedFloat32Array:
	return _read_ring(_osc_samples_dp, _osc_write_idx, OSC_CAPACITY)


func get_osc_v_history() -> PackedFloat32Array:
	return _read_ring(_osc_samples_v, _osc_write_idx, OSC_CAPACITY)


func get_trend_thrust_history() -> PackedFloat32Array:
	return _read_ring(_trend_thrust_gf, _trend_write_idx, TREND_CAPACITY)


func get_trend_wall_c_history() -> PackedFloat32Array:
	return _read_ring(_trend_wall_c, _trend_write_idx, TREND_CAPACITY)


func step(dt: float = SimConstants.DEFAULT_FIXED_DT_S) -> void:
	if dt <= 0.0 or is_nan(dt) or is_inf(dt):
		return

	state.time_s += dt
	state.event_code = ""
	if _rich_sputter_timer_s > 0.0:
		_rich_sputter_timer_s = maxf(0.0, _rich_sputter_timer_s - dt)

	var vol: float = maxf(params.chamber_volume_m3, 1.0e-5)
	var area: float = maxf(params.get_neck_area_m2(), 1.0e-6)
	var l_eff: float = maxf(params.get_effective_neck_length_m(), 0.005)
	var rho_amb: float = _ambient_density()
	var t_amb: float = params.ambient_temp_k
	var p_amb: float = params.ambient_pressure_pa
	var broken: bool = state.shattered or state.overheated or state.overpressured

	var m_g: float = maxf(state.air_mass_kg + state.fuel_mass_kg + state.prod_mass_kg, 1.0e-9)
	var rho_g: float = m_g / vol
	var pressure: float = rho_g * SimConstants.R_AIR * state.gas_temp_k
	var dp: float = pressure - p_amb

	# Spark visual pulse
	if state.igniter_active and not broken and state.assembly_complete:
		_igniter_hold_s += dt
		state.spark_flash = 0.6 + 0.4 * sin(state.time_s * 180.0 + _rng.randf_range(-0.3, 0.3))
	else:
		state.spark_flash = maxf(0.0, state.spark_flash - dt * 14.0)

	# Fuel vapor feed (scales causally with geometry, throttle, intake suction, and fuel reserve)
	var ref_area: float = PI * 0.009 * 0.009
	var vent_base: float = 0.95 * (area / ref_area) * (0.0012 / vol)
	var dm_f_in: float = 0.0
	var v: float = state.neck_velocity_m_s

	if not broken and state.assembly_complete and state.fuel_reserve_kg > 1.0e-8:
		var eq_phi: float = state.throttle * 3.60
		var m_air_ref: float = 0.60 * state.air_mass_kg + 0.40 * rho_amb * vol
		var m_fuel_eq: float = (m_air_ref / SimConstants.STOICH_AFR) * eq_phi
		var mdot_f_evap: float = m_fuel_eq * vent_base
		var dm_f_vent: float = vent_base * state.fuel_mass_kg * dt * 0.95
		if v < -2.0:
			var dm_f_asp: float = rho_amb * area * (-v) * dt * (state.throttle * 2.15 / SimConstants.STOICH_AFR)
			dm_f_in = 0.62 * dm_f_asp + 0.38 * mdot_f_evap * dt
		else:
			dm_f_in = mdot_f_evap * dt
		dm_f_in = minf(dm_f_in, state.fuel_reserve_kg)
		state.fuel_reserve_kg = maxf(0.0, state.fuel_reserve_kg - dm_f_in)
		state.fuel_mass_kg = maxf(0.0, state.fuel_mass_kg + dm_f_in - dm_f_vent)
	elif not broken and state.assembly_complete:
		var dm_f_vent_empty: float = vent_base * state.fuel_mass_kg * dt * 0.95
		state.fuel_mass_kg = maxf(0.0, state.fuel_mass_kg - dm_f_vent_empty)
	elif broken:
		state.fuel_mass_kg = maxf(0.0, state.fuel_mass_kg - dt * 0.01)

	state.fuel_level_frac = clampf(
		state.fuel_reserve_kg / maxf(params.initial_fuel_reserve_kg, 1.0e-7),
		0.0,
		1.0
	) if params.initial_fuel_reserve_kg > 1.0e-7 else 0.0

	var u_gas: float = m_g * SimConstants.CV_AIR * state.gas_temp_k + dm_f_in * SimConstants.CV_AIR * t_amb

	# Species and equivalence ratio
	var m_o2: float = state.air_mass_kg * SimConstants.O2_MASS_FRAC_AIR
	var m_air_eq: float = m_o2 / SimConstants.O2_MASS_FRAC_AIR
	var phi: float = (state.fuel_mass_kg / maxf(m_air_eq, 1.0e-9)) * SimConstants.STOICH_AFR
	state.equivalence_ratio = phi
	state.oxygen_fraction = m_o2 / maxf(m_g, 1.0e-9)
	state.mixture_state = _classify_mixture(phi, state.fuel_mass_kg)

	# Neck gas-column momentum ODE
	var rho_eff: float = 0.5 * (rho_g + rho_amb) if v < 0.0 else rho_g
	var m_plug: float = maxf(rho_eff * area * l_eff, 1.0e-7)
	var k_loss: float = 1.05 if v >= 0.0 else 1.45
	var c_visc: float = 16.0 * PI * 2.5e-5 * l_eff

	if state.assembly_complete and not broken:
		var dv: float = (dp * area - 0.5 * rho_eff * k_loss * area * absf(v) * v - c_visc * v) / m_plug
		v = clampf(v + dv * dt, -110.0, 140.0)
	else:
		v = lerpf(v, 0.0, minf(1.0, dt * 12.0))
	state.neck_velocity_m_s = v

	# Mass & enthalpy flow through neck
	var mdot: float = rho_eff * area * v
	state.mass_flow_kg_s = mdot
	if state.assembly_complete and not broken:
		if v >= 0.0:
			var dm_out: float = minf(mdot * dt, m_g * 0.25)
			var frac: float = dm_out / m_g
			state.air_mass_kg = maxf(0.0, state.air_mass_kg - state.air_mass_kg * frac)
			state.fuel_mass_kg = maxf(0.0, state.fuel_mass_kg - state.fuel_mass_kg * frac)
			state.prod_mass_kg = maxf(0.0, state.prod_mass_kg - state.prod_mass_kg * frac)
			u_gas -= dm_out * SimConstants.CP_AIR * state.gas_temp_k
		else:
			var dm_in: float = minf(-mdot * dt, 0.25 * rho_amb * vol)
			state.air_mass_kg += dm_in
			u_gas += dm_in * SimConstants.CP_AIR * t_amb
	else:
		state.air_mass_kg = maxf(0.0, lerpf(state.air_mass_kg, rho_amb * vol, minf(1.0, dt * 6.0)))
		state.prod_mass_kg = maxf(0.0, state.prod_mass_kg - dt * 0.05)

	# Combustion limits and ignition logic
	var has_fuel: bool = state.fuel_mass_kg > 1.0e-8
	var has_o2: bool = m_o2 > 1.0e-6
	var flammable: bool = (
		phi >= SimConstants.PHI_LEAN_LIMIT
		and phi <= SimConstants.PHI_RICH_LIMIT
		and has_o2
		and has_fuel
		and state.assembly_complete
		and not broken
	)

	var reactivity: float = 0.0
	if flammable:
		if phi <= 1.12:
			reactivity = pow(maxf(0.0, (phi - 0.50) / 0.62), 1.10)
		else:
			reactivity = pow(maxf(0.0, (2.75 - phi) / 1.63), 1.15)

	var ign_spark: bool = state.igniter_active and state.assembly_complete and not broken
	if ign_spark and flammable:
		_radical_pool = minf(1.0, _radical_pool + dt * 20.0)
		if not state.ignited:
			state.ignited = true
			state.ever_ignited = true
			state.failed = false
			state.failure_reason = JamJarState.FailureReason.NONE
			state.event_code = "ignited"
	elif state.ignited and state.gas_temp_k > 430.0 and phi >= 0.48 and phi <= 2.75 and has_o2 and has_fuel and _radical_pool > 0.04 and not broken and state.assembly_complete:
		_radical_pool = minf(1.0, _radical_pool + dt * 3.5)
	else:
		_radical_pool = maxf(0.0, _radical_pool - dt * 1.4)

	# Explicit failure if spark fails on out-of-range mixture
	if ign_spark and not state.ignited and _igniter_hold_s > 0.35 and not _igniter_failed_fired:
		_igniter_failed_fired = true
		if state.fuel_reserve_kg <= 1.0e-7 and not has_fuel:
			_record_failure(JamJarState.FailureReason.NO_FUEL, "no_fuel")
		elif not has_o2:
			_record_failure(JamJarState.FailureReason.NO_OXYGEN, "no_oxygen")
		elif phi < SimConstants.PHI_LEAN_LIMIT:
			_record_failure(JamJarState.FailureReason.LEAN_MISFIRE, "lean_misfire")
			state.misfire_event_counter += 1
		elif phi > SimConstants.PHI_RICH_LIMIT:
			_record_failure(JamJarState.FailureReason.RICH_FLOOD, "rich_flood")
			state.soot_level = minf(1.0, state.soot_level + 0.12)
			state.misfire_event_counter += 1
			_rich_sputter_timer_s = 0.25

	# Extinguish if radical pool decays (never overwrite shatter or overheat!)
	if state.ignited and _radical_pool <= 0.01 and not ign_spark and not broken:
		state.ignited = false
		_burn_prog = 0.0
		if state.fuel_reserve_kg <= 1.0e-7 and not has_fuel:
			_record_failure(JamJarState.FailureReason.NO_FUEL, "no_fuel")
		elif not has_o2:
			_record_failure(JamJarState.FailureReason.NO_OXYGEN, "no_oxygen")
		elif phi < SimConstants.PHI_LEAN_LIMIT:
			_record_failure(JamJarState.FailureReason.LEAN_MISFIRE, "lean_misfire")
			state.misfire_event_counter += 1
		elif phi > SimConstants.PHI_RICH_LIMIT:
			_record_failure(JamJarState.FailureReason.RICH_FLOOD, "rich_flood")
			state.misfire_event_counter += 1
		else:
			_record_failure(JamJarState.FailureReason.FLAMEOUT, "flameout")

	# Helmholtz-coupled delayed heat release
	var f_est: float = params.compute_helmholtz_freq_hz(state.gas_temp_k)
	state.theoretical_freq_hz = f_est
	var tau_mix: float = clampf(0.20 / maxf(f_est, 40.0), 0.0008, 0.0045)
	var intake_boost: float = 0.50 + 1.45 * maxf(0.0, -v) / 16.0
	var phase_gate: float = 0.14 + 1.55 * pow(clampf((dp + 900.0) / 4800.0, 0.0, 1.4), 1.4)
	var noise_jitter: float = 1.0 + _rng.randf_range(-0.04, 0.04)

	var target_burn: float = 0.0
	if state.ignited and flammable and not broken:
		target_burn = reactivity * (0.50 + 0.90 * minf(1.0, _radical_pool)) * intake_boost * phase_gate * noise_jitter
	_burn_prog += (target_burn - _burn_prog) * minf(1.0, dt / tau_mix)

	var burn_rate_fuel: float = 0.0
	if state.ignited and not broken and _burn_prog > 0.01 and has_fuel and state.air_mass_kg > 1.0e-7:
		var avail_fuel: float = minf(state.fuel_mass_kg, state.air_mass_kg / SimConstants.STOICH_AFR)
		var raw_rate: float = 62.0 * (f_est / 110.0) * _burn_prog * avail_fuel
		var max_rate: float = 0.00024 * (vol / 0.0012)
		burn_rate_fuel = minf((avail_fuel / dt) * 0.14, minf(raw_rate, max_rate))
		var dm_f: float = burn_rate_fuel * dt
		var dm_a: float = minf(state.air_mass_kg, dm_f * SimConstants.STOICH_AFR)
		dm_f = dm_a / SimConstants.STOICH_AFR
		state.fuel_mass_kg = maxf(0.0, state.fuel_mass_kg - dm_f)
		state.air_mass_kg = maxf(0.0, state.air_mass_kg - dm_a)
		state.prod_mass_kg += dm_f + dm_a

	var eta_c: float = 0.88 if phi <= 1.20 else maxf(0.30, 0.88 - 0.36 * (phi - 1.20))
	var q_chem: float = burn_rate_fuel * SimConstants.FUEL_LHV_J_KG * eta_c
	if ign_spark and phi > SimConstants.PHI_RICH_LIMIT and _rich_sputter_timer_s > 0.0:
		q_chem += 45.0 * (0.5 + 0.5 * sin(state.time_s * 60.0))
	state.heat_release_w = q_chem

	# Soot accumulation driven by rich combustion
	if phi > 1.35 and (burn_rate_fuel > 0.0 or (ign_spark and phi > 2.2)):
		state.soot_level = minf(1.0, state.soot_level + dt * 0.18 * (phi - 1.20))
	else:
		state.soot_level = maxf(0.0, state.soot_level - dt * 0.005)

	# Two-node vessel wall heat transfer
	var a_wall: float = params.get_wall_area_m2()
	var h_in: float = 70.0 + 30.0 * sqrt(absf(v) + 0.5)
	var t_in4: float = pow(state.wall_inner_temp_k, 4.0)
	var t_g4: float = pow(state.gas_temp_k, 4.0)
	var q_rad_in: float = 0.55 * SimConstants.STEFAN_BOLTZMANN * a_wall * maxf(0.0, t_g4 - t_in4)
	var q_wall: float = h_in * a_wall * (state.gas_temp_k - state.wall_inner_temp_k) + q_rad_in
	var q_cond: float = (params.wall_k_w_m_k * a_wall / maxf(params.wall_thickness_m, 0.0002)) * (state.wall_inner_temp_k - state.wall_outer_temp_k)
	var t_out4: float = pow(state.wall_outer_temp_k, 4.0)
	var t_amb4: float = pow(t_amb, 4.0)
	var q_out: float = params.wall_h_out_w_m2_k * a_wall * (state.wall_outer_temp_k - t_amb) + params.wall_emissivity_out * SimConstants.STEFAN_BOLTZMANN * a_wall * (t_out4 - t_amb4)

	var c_node: float = maxf(0.5 * params.wall_mass_kg * params.wall_cp_j_kg_k, 1.0)
	state.wall_inner_temp_k = clampf(state.wall_inner_temp_k + ((q_wall - q_cond) / c_node) * dt, 250.0, 1600.0)
	state.wall_outer_temp_k = clampf(state.wall_outer_temp_k + ((q_cond - q_out) / c_node) * dt, 250.0, 1600.0)
	state.heat_loss_wall_w = q_wall
	if state.wall_inner_temp_k > state.max_wall_temp_k:
		state.max_wall_temp_k = state.wall_inner_temp_k

	# Gas internal energy update
	var m_g_new: float = maxf(state.air_mass_kg + state.fuel_mass_kg + state.prod_mass_kg, 1.0e-9)
	u_gas += (q_chem - q_wall * 0.72) * dt
	state.gas_temp_k = clampf(u_gas / (m_g_new * SimConstants.CV_AIR), 250.0, 2400.0)

	# Pressure update (equalize cleanly to ambient when vessel is broken/open!)
	var p_new: float = (m_g_new / vol) * SimConstants.R_AIR * state.gas_temp_k
	var dp_new: float = p_new - p_amb
	if broken:
		state.gas_temp_k = lerpf(state.gas_temp_k, t_amb, minf(1.0, dt * 8.0))
		p_new = p_amb
		dp_new = 0.0
	state.pressure_pa = p_new
	state.gauge_pressure_pa = dp_new
	if absf(dp_new) > absf(state.peak_gauge_pressure_pa):
		state.peak_gauge_pressure_pa = dp_new

	# Material-specific failure mode: brittle glass thermal shock vs metal overheat
	if params.wall_is_brittle_glass:
		var dt_wall: float = absf(state.wall_inner_temp_k - state.wall_outer_temp_k)
		var sig_th: float = (
			params.glass_youngs_modulus_pa * params.glass_alpha_per_k * dt_wall
			/ (2.0 * (1.0 - params.glass_poisson))
		) * params.glass_geom_stress_factor
		state.thermal_stress_pa = sig_th
		state.stress_ratio = sig_th / maxf(params.glass_stress_limit_pa, 1.0)
		if not state.shattered:
			if state.stress_ratio > 0.72:
				var excess: float = (state.stress_ratio - 0.72) / 0.28
				state.crack_damage = minf(1.0, state.crack_damage + pow(excess, 1.4) * dt * 0.10)
				var crack_step: int = int(floor(state.crack_damage * 8.0))
				if crack_step > _last_crack_step and state.crack_damage >= 0.125:
					_last_crack_step = crack_step
					state.crack_count = crack_step
					state.glass_cracked_ever = true
					state.crack_event_counter += 1
					state.event_code = "glass_crack"
			if state.crack_damage >= 1.0 or state.stress_ratio > 1.38:
				state.shattered = true
				state.glass_cracked_ever = true
				state.glass_state = JamJarState.GlassState.SHATTERED
				state.ignited = false
				state.running = false
				_burn_prog = 0.0
				_radical_pool = 0.0
				state.shatter_event_counter += 1
				_record_failure(JamJarState.FailureReason.THERMAL_SHOCK_SHATTER, "glass_shatter")
			elif state.crack_damage >= 0.125:
				state.glass_state = JamJarState.GlassState.CRACKED
			elif state.stress_ratio >= 0.55:
				state.glass_state = JamJarState.GlassState.STRESSED
			else:
				state.glass_state = JamJarState.GlassState.INTACT
	else:
		state.thermal_stress_pa = 0.0
		state.stress_ratio = clampf((state.wall_inner_temp_k - t_amb) / maxf(params.wall_temp_limit_k - t_amb, 1.0), 0.0, 2.0)
		state.glass_state = JamJarState.GlassState.INTACT
		if not state.overheated and state.wall_inner_temp_k >= params.wall_temp_limit_k:
			state.overheated = true
			state.ignited = false
			state.running = false
			_burn_prog = 0.0
			_radical_pool = 0.0
			state.overheat_event_counter += 1
			_record_failure(JamJarState.FailureReason.OVERHEAT, "overheat")

	# Data-driven structural overpressure check (e.g., 20 L virtual vessel under excess fuel/pressure)
	if not state.shattered and not state.overheated and not state.overpressured and dp_new >= params.max_gauge_pressure_pa:
		state.overpressured = true
		state.ignited = false
		state.running = false
		_burn_prog = 0.0
		_radical_pool = 0.0
		_record_failure(JamJarState.FailureReason.OVERPRESSURE, "overpressure")

	broken = state.shattered or state.overheated or state.overpressured

	# Unsteady momentum thrust (SI Newtons -> grams-force)
	var f_n: float = 0.0
	if state.assembly_complete and not broken:
		if v >= 0.0:
			f_n = (rho_g * area * v * v) + maxf(0.0, dp_new) * area
		else:
			f_n = -0.20 * (rho_amb * area * v * v) + dp_new * area * 0.35
	state.thrust_n = f_n
	state.thrust_gf = (f_n / SimConstants.GRAVITY_M_S2) * 1000.0
	_thrust_ema_gf = lerpf(_thrust_ema_gf, state.thrust_gf, minf(1.0, dt * 4.0))
	state.avg_thrust_gf = _thrust_ema_gf
	if state.thrust_gf > state.peak_thrust_gf:
		state.peak_thrust_gf = state.thrust_gf

	# Cycle zero-crossing detector & mission timers (60 Pa hysteresis + debounce > 3.3 ms)
	if state.ignited and not broken:
		if _prev_dp <= 60.0 and dp_new > 60.0:
			state.cycle_count += 1
			if _last_crossing_t >= 0.0:
				var period: float = state.time_s - _last_crossing_t
				if period > 0.0028 and period < 0.12:
					_period_ema_s = period if _period_ema_s <= 0.0 else lerpf(_period_ema_s, period, 0.22)
					state.pulse_freq_hz = 1.0 / _period_ema_s
			_last_crossing_t = state.time_s
		var est_f: float = state.pulse_freq_hz if state.pulse_freq_hz > 10.0 else state.theoretical_freq_hz
		state.cycle_phase_rad = fposmod(state.cycle_phase_rad + TAU * est_f * dt, TAU)
		state.running = true
		state.total_run_time_s += dt
		if state.pulse_freq_hz > 30.0:
			state.stable_run_time_s += dt
			if state.vessel_type == JamJarParams.VesselType.ALUMINUM_CAN:
				state.aluminum_stable_run_s += dt
			if phi >= SimConstants.PHI_OPTIMAL_LOW and phi <= SimConstants.PHI_OPTIMAL_HIGH:
				state.optimal_run_time_s += dt
			if state.avg_thrust_gf >= 5.0:
				state.thrust_hold_5gf_s += dt
				if state.thrust_hold_5gf_s > state.max_thrust_hold_5gf_s:
					state.max_thrust_hold_5gf_s = state.thrust_hold_5gf_s
			else:
				state.thrust_hold_5gf_s = 0.0
	else:
		state.running = false
		state.thrust_hold_5gf_s = 0.0
		if not state.ignited:
			state.pulse_freq_hz = lerpf(state.pulse_freq_hz, 0.0, minf(1.0, dt * 6.0))
			_last_crossing_t = -1.0
			_period_ema_s = 0.0

	_prev_dp = dp_new

	# Normalized fields for shaders
	state.cutaway_pressure_norm = clampf(dp_new / 2200.0, -1.0, 1.0)
	state.cutaway_temp_norm = clampf((state.gas_temp_k - t_amb) / 950.0, 0.0, 1.0)
	state.cutaway_mixture_norm = clampf(phi / 3.0, 0.0, 1.0)
	state.cutaway_flow_norm = clampf(v / 60.0, -1.0, 1.0)
	state.wall_heat_norm = clampf((state.wall_inner_temp_k - t_amb) / maxf(params.wall_temp_limit_k - t_amb, 120.0), 0.0, 1.2)
	state.combustion_intensity = clampf(q_chem / 4800.0, 0.0, 1.0)

	# Stage 3.5: Real acoustic wave speed, reduced-order nozzle exhaust & flame optics
	var c_snd: float = ThermoOptics.acoustic_speed_m_s(state.gas_temp_k)
	state.acoustic_speed_m_s = c_snd
	var char_len: float = maxf(pow(vol, 1.0 / 3.0) + params.neck_length_m, 0.08)
	state.wave_travel_phase_rad = fposmod(state.wave_travel_phase_rad + (c_snd / char_len) * dt * 0.035, TAU)

	var p0_stag: float = maxf(p_new + 0.5 * rho_g * v * v, p_amb)
	var noz: Dictionary = NozzlePhysics.compute_exhaust_state(
		p0_stag,
		state.gas_temp_k,
		p_amb,
		area,
		maxf(0.0, q_wall * 0.25),
		params.discharge_cd,
		SimConstants.GAMMA_AIR,
		SimConstants.R_AIR,
		t_amb
	)
	state.exit_mach = float(noz["exit_mach"])
	state.exit_velocity_m_s = float(noz["exit_velocity_m_s"])
	state.exit_temp_k = float(noz["exit_temp_k"])
	state.nozzle_pressure_ratio = float(noz["pressure_ratio"])
	state.nozzle_critical_ratio = float(noz["critical_ratio"])
	state.nozzle_mass_flow_kg_s = float(noz["mass_flow_kg_s"])
	state.nozzle_is_choked = bool(noz["is_choked"])
	state.nozzle_is_supersonic = bool(noz["is_supersonic"])
	state.nozzle_is_underexpanded = bool(noz["is_underexpanded"])
	state.show_shock_diamonds = bool(noz["show_shock_diamonds"])

	var flame_c: Dictionary = ThermoOptics.compute_flame_components(
		state.gas_temp_k,
		phi,
		state.combustion_intensity if (state.ignited and not broken) else 0.0
	)
	state.flame_luminance = float(flame_c["total_lum"])
	state.flame_thermal_lum = float(flame_c["thermal_lum"])
	state.flame_chemi_lum = float(flame_c["chemi_lum"])
	var fc_col: Color = flame_c["combined_color"]
	state.flame_color_r = fc_col.r
	state.flame_color_g = fc_col.g
	state.flame_color_b = fc_col.b
	state.shimmer_strength = ThermoOptics.compute_shimmer_strength(state.exit_temp_k, t_amb, state.neck_velocity_m_s) if (state.ignited and not broken) else 0.0

	# Oscilloscope ring buffer sampling (~2 kHz)
	_osc_sample_accum += dt
	if _osc_sample_accum >= 0.0005:
		_osc_sample_accum = 0.0
		_osc_samples_dp[_osc_write_idx] = dp_new
		_osc_samples_v[_osc_write_idx] = v
		_osc_write_idx = (_osc_write_idx + 1) % OSC_CAPACITY

	# Slow trend graph buffer (~10 Hz -> 12 s window)
	_trend_sample_accum += dt
	if _trend_sample_accum >= 0.10:
		_trend_sample_accum = 0.0
		_trend_thrust_gf[_trend_write_idx] = state.avg_thrust_gf
		_trend_wall_c[_trend_write_idx] = state.wall_inner_temp_k - 273.15
		_trend_write_idx = (_trend_write_idx + 1) % TREND_CAPACITY
		var row: String = "%.2f,%d,%d,%.1f,%.2f,%.1f,%.2f,%.1f,%.3f,%.1f,%.1f,%.3f,%.2f,%.1f,%.1f,%d" % [
			state.time_s,
			state.vessel_type,
			state.lid_preset,
			state.pulse_freq_hz,
			state.avg_thrust_gf,
			state.gauge_pressure_pa,
			state.neck_velocity_m_s,
			state.wall_inner_temp_k - 273.15,
			state.equivalence_ratio,
			state.fuel_level_frac * 100.0,
			state.soot_level * 100.0,
			state.exit_mach,
			state.exit_velocity_m_s,
			state.exit_temp_k - 273.15,
			state.acoustic_speed_m_s,
			1 if state.nozzle_is_choked else 0,
		]
		_csv_rows.append(row)
		if _csv_rows.size() > CSV_CAPACITY:
			_csv_rows.pop_front()


func get_csv_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("time_s,vessel_type,lid_preset,freq_hz,thrust_gf,dp_pa,velocity_m_s,wall_temp_c,phi,fuel_pct,soot_pct,exit_mach,exit_vel_m_s,exit_temp_c,c_sound_m_s,is_choked")
	for r: String in _csv_rows:
		lines.append(r)
	return "\n".join(lines) + "\n"


func get_csv_row_count() -> int:
	return _csv_rows.size()


func _read_ring(buf: PackedFloat32Array, write_idx: int, cap: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(cap)
	for i: int in range(cap):
		out[i] = buf[(write_idx + i) % cap]
	return out


func _ambient_density() -> float:
	return params.ambient_pressure_pa / (SimConstants.R_AIR * params.ambient_temp_k)


func _classify_mixture(phi: float, fuel_mass: float) -> int:
	if fuel_mass <= 1.0e-8:
		return JamJarState.MixtureState.EMPTY
	if phi < SimConstants.PHI_LEAN_LIMIT:
		return JamJarState.MixtureState.TOO_LEAN
	if phi > 3.20:
		return JamJarState.MixtureState.FLOODED
	if phi > SimConstants.PHI_RICH_LIMIT:
		return JamJarState.MixtureState.TOO_RICH
	if phi >= SimConstants.PHI_OPTIMAL_LOW and phi <= SimConstants.PHI_OPTIMAL_HIGH:
		return JamJarState.MixtureState.OPTIMAL
	return JamJarState.MixtureState.IGNITABLE


func _record_failure(reason: int, code: String) -> void:
	state.failed = true
	state.failure_reason = reason
	state.event_code = code
