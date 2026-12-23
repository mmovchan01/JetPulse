class_name TurbineSim
extends RefCounted

## Pure headless reduced-order continuous-flow Brayton-cycle gas turbine simulation (Level 4).
## Intentionally distinct from pulsejet Levels 1-3: no acoustic standing wave resonance,
## instead models shaft spool inertia, compressor map with Greitzer-inspired hysteretic surge,
## combustor heat release & metal soak, turbine nozzle expansion, and simplified lubrication.
## Every approximation and stability-tuned constant is documented in docs/PHYSICS.md.

const SQRT_R_INV: float = 1.0 / 16.94255 # 1 / sqrt(287.05)
const SURGE_FREQ_HZ: float = 11.5        # Greitzer-style plenum-compressor chuff oscillation
const TRACE_SAMPLE_DT: float = 0.025     # 40 Hz oscilloscope sampling for readable trends
const CSV_SAMPLE_INTERVAL_S: float = 0.10
const MAX_CSV_ROWS: int = 1200

var params: TurbineParams = TurbineParams.new()
var state: TurbineState = TurbineState.new()
var _trace_accum: float = 0.0
var _csv_accum_s: float = 0.0
var _csv_rows: Array[String] = []
var _was_in_surge: bool = false
var _prev_load: float = 0.0


func _init(initial_preset: int = TurbineParams.RigPreset.STANDARD_T3_BENCH) -> void:
	params.apply_preset(initial_preset)
	reset()


func reset(refill_fuel: bool = true) -> void:
	var keep_fuel: float = params.fuel_tank_kg if refill_fuel else state.fuel_remaining_kg
	state = TurbineState.new()
	state.preset = params.preset
	state.assembly_complete = params.is_assembled()
	state.p1_pa = params.ambient_pressure_pa
	state.p2_pa = params.ambient_pressure_pa
	state.p4_pa = params.ambient_pressure_pa
	state.p5_pa = params.ambient_pressure_pa
	state.t1_k = params.ambient_temp_k
	state.t2_k = params.ambient_temp_k
	state.t3_k = params.ambient_temp_k
	state.t4_tit_k = params.ambient_temp_k
	state.t5_egt_k = params.ambient_temp_k
	state.comb_metal_k = params.ambient_temp_k
	state.turb_metal_k = params.ambient_temp_k
	state.oil_temp_k = params.oil_temp_init_k
	state.bearing_temp_k = params.ambient_temp_k + 5.0
	state.fuel_remaining_kg = keep_fuel
	state.fuel_valve = params.fuel_valve
	state.intake_throttle = params.intake_throttle
	state.load_demand = params.load_demand
	state.oil_pump_on = params.oil_pump_on
	state.starter_active = params.starter_active
	state.igniter_active = params.igniter_active
	_trace_accum = 0.0
	_csv_accum_s = 0.0
	_csv_rows.clear()
	_csv_rows.append("time_s,preset,phase,rpm,pressure_ratio,pr_surge,surge_margin,t2_c,t4_tit_c,t5_egt_c,comb_metal_c,turb_metal_c,mdot_air_kg_s,mdot_fuel_kg_s,phi,oil_pressure_kpa,bearing_temp_c,shaft_power_kw,thrust_gf,in_surge,failure_reason")
	_trace_accum = 0.0
	_was_in_surge = false
	_prev_load = params.load_demand


func reset_fault_only() -> void:
	params.starter_active = false
	params.igniter_active = false
	params.fuel_valve = 0.0
	params.load_demand = 0.0
	params.intake_throttle = params.intake_restriction_default
	params.oil_pump_on = true
	reset(true)


func set_preset(preset_id: int) -> void:
	params.apply_preset(preset_id)
	params.starter_active = false
	params.igniter_active = false
	params.fuel_valve = 0.0
	params.load_demand = 0.0
	reset(true)


func step(dt_s: float) -> void:
	var dt: float = clampf(dt_s, 0.0, 0.02)
	if dt <= 0.0:
		return

	state.sim_time_s += dt
	state.assembly_complete = params.is_assembled()
	if not state.assembly_complete:
		state.failed = true
		state.failure_reason = TurbineState.FailureReason.NOT_ASSEMBLED
		state.phase = TurbineState.Phase.FAILED
		state.running = false
		state.flame_lit = false
		params.starter_active = false
		params.igniter_active = false
		params.fuel_valve = 0.0
		_update_profiles_and_traces(dt)
		return

	var starter_cmd: bool = params.starter_active and not state.failed
	var ign_cmd: bool = params.igniter_active and not state.failed
	var fuel_v: float = clampf(params.fuel_valve, 0.0, 1.0)
	if state.failed or state.fuel_remaining_kg <= 0.0001:
		starter_cmd = false
		ign_cmd = false
		fuel_v = 0.0
		if state.fuel_remaining_kg <= 0.0001 and state.flame_lit and not state.failed:
			state.failed = true
			state.failure_reason = TurbineState.FailureReason.NO_FUEL
			state.fail_events += 1
			state.event_counter += 1

	var oil_on: bool = params.oil_pump_on
	# Player crouching at the intake slightly obstructs flow (observable on mass flow & tracers)
	var crouch_atten: float = 1.0 - 0.14 * clampf(state.intake_crouch_factor, 0.0, 1.0)
	var intake_thr: float = clampf(params.intake_throttle * crouch_atten, 0.25, 1.0)
	var load_d: float = clampf(params.load_demand, 0.0, 1.0)

	# Track load-demand step response for mission verification
	if state.flame_lit and state.rpm > 62000.0:
		if absf(load_d - _prev_load) >= 0.22:
			state.load_step_armed = true
			state.load_step_ref_rpm = state.rpm
			state.min_rpm_after_load = state.rpm
		if state.load_step_armed:
			state.min_rpm_after_load = minf(state.min_rpm_after_load, state.rpm)
			var drop: float = absf(state.load_step_ref_rpm - state.rpm)
			if drop > state.load_step_max_delta_rpm:
				state.load_step_max_delta_rpm = drop
	_prev_load = load_d

	state.starter_active = starter_cmd
	state.igniter_active = ign_cmd
	state.oil_pump_on = oil_on
	state.fuel_valve = fuel_v
	state.intake_throttle = intake_thr
	state.load_demand = load_d

	var max_omega: float = params.get_max_omega()
	var n_norm: float = state.omega_rad_s / maxf(max_omega, 1.0)
	var rpm: float = n_norm * params.max_rpm
	var g_cold: float = params.gas_gamma_cold
	var cp_cold: float = SimConstants.R_AIR * g_cold / (g_cold - 1.0)
	var g_hot: float = params.gas_gamma_hot
	var cp_hot: float = SimConstants.R_AIR * g_hot / (g_hot - 1.0)
	var p_amb: float = params.ambient_pressure_pa
	var t_amb: float = params.ambient_temp_k

	# --- 1. Simplified lubrication & bearing thermal-wear model ---
	var pump_p_kpa: float = (95.0 + 340.0 * n_norm) if oil_on else (12.0 * n_norm)
	var oil_visc: float = clampf(exp(-(state.oil_temp_k - 313.15) / 85.0), 0.35, 1.4)
	state.oil_pressure_kpa = lerpf(
		state.oil_pressure_kpa,
		clampf(pump_p_kpa * (0.55 + 0.45 * oil_visc), 0.0, 520.0),
		minf(1.0, dt / 0.45)
	)
	state.oil_flow_norm = clampf(state.oil_pressure_kpa / 160.0, 0.0, 1.3)
	state.oil_starved = (rpm > 12000.0) and (state.oil_pressure_kpa < 45.0)
	var oil_t_eq: float = t_amb + 15.0 + 42.0 * n_norm + (35.0 if state.oil_starved else 0.0)
	state.oil_temp_k += (oil_t_eq - state.oil_temp_k) * (dt / 14.0)

	var fric_coeff: float = (0.0008 + 0.015 * (1.0 - clampf(state.oil_flow_norm, 0.0, 1.0))) * params.friction_mult
	if state.bearing_temp_k > 460.0:
		fric_coeff *= 1.0 + 2.0 * ((state.bearing_temp_k - 460.0) / 80.0)
	var tau_fric: float = fric_coeff * (0.008 + 0.40 * n_norm) + (0.0003 if state.omega_rad_s > 10.0 else 0.0)
	if state.oil_starved and rpm > 12000.0:
		state.bearing_wear = clampf(state.bearing_wear + dt * 0.14 * n_norm, 0.0, 1.0)
	var brg_heat_w: float = minf(2400.0, tau_fric * state.omega_rad_s + (1400.0 if state.oil_starved else 0.0) * n_norm)
	var brg_cool_w: float = (state.bearing_temp_k - state.oil_temp_k) * (1.4 + 10.0 * state.oil_flow_norm)
	state.bearing_temp_k = clampf(state.bearing_temp_k + (brg_heat_w - brg_cool_w) * (dt / 12.0), t_amb, 620.0)
	state.peak_bearing_temp_k = maxf(state.peak_bearing_temp_k, state.bearing_temp_k)

	# --- 2. Compressor map & Greitzer-inspired hysteretic surge ---
	var plenum_pr: float = clampf(state.p2_pa / p_amb, 1.0, 3.6)
	var n_c: float = maxf(0.0, n_norm)
	var pr_max: float = 1.0 + params.pr_coeff * pow(n_c, 1.65)
	var m_choke: float = params.mdot_ref_kg_s * (0.04 + 0.96 * n_c) * intake_thr
	var m_norm_est: float = clampf(1.0 - maxf(0.0, plenum_pr - 1.0) / maxf(0.05, (pr_max - 1.0) * 1.15), 0.12, 1.0)
	var mdot_air: float = m_choke * (0.28 + 0.72 * m_norm_est)
	var m_ratio: float = mdot_air / maxf(0.002, params.mdot_ref_kg_s * params.surge_ref_frac)
	var pr_surge: float = 1.0 + params.pr_surge_coeff * pow(m_ratio, 1.05)
	var eta_c: float = 0.50 if n_c < 0.08 else clampf(
		0.77 - 0.28 * pow((m_norm_est - 0.68) / 0.45, 2.0) - 0.06 * (1.0 - clampf(n_c, 0.0, 1.0)),
		0.42, 0.78
	)
	var pr_target: float = clampf(1.0 + (pr_max - 1.0) * (1.0 - 0.20 * pow(m_norm_est, 2.2)), 1.0, 3.0)
	var surge_margin: float = (pr_surge - plenum_pr) / maxf(0.15, pr_surge)
	if n_norm > 0.35:
		state.min_surge_margin = minf(state.min_surge_margin, surge_margin)

	if not state.in_surge:
		state.in_surge = (n_c > 0.32) and (surge_margin < -0.005)
	else:
		if n_c < 0.25 or surge_margin > 0.065:
			state.in_surge = false

	if state.in_surge and not state.failed:
		if not _was_in_surge:
			state.surge_events += 1
			state.event_counter += 1
			state.ever_surged = true
		state.surge_intensity = lerpf(state.surge_intensity, 1.0, minf(1.0, dt * 5.0))
		state.surge_phase_rad = fposmod(state.surge_phase_rad + TAU * SURGE_FREQ_HZ * dt, TAU)
		state.surge_time_s += dt
	else:
		state.surge_intensity = lerpf(state.surge_intensity, 0.0, minf(1.0, dt * 2.8))
	_was_in_surge = state.in_surge

	var surge_mod: float = 1.0 - 0.38 * state.surge_intensity * maxf(0.0, sin(state.surge_phase_rad))
	var mdot_c_eff: float = maxf(0.001, mdot_air * surge_mod)

	# Track airflow delta relative to unobstructed nominal flow for intake-crouch cue
	var mdot_unobstructed: float = params.mdot_ref_kg_s * (0.04 + 0.96 * n_c) * clampf(params.intake_throttle, 0.25, 1.0) * (0.28 + 0.72 * m_norm_est)
	state.intake_crouch_airflow_delta = mdot_c_eff - mdot_unobstructed

	var t2_is: float = t_amb * pow(plenum_pr, (g_cold - 1.0) / g_cold)
	var t2: float = t_amb + (t2_is - t_amb) / maxf(0.32, eta_c)

	# --- 3. Fuel metering, light-off, flameout & combustor heat storage ---
	var mdot_fuel: float = fuel_v * params.fuel_max_kg_s
	if mdot_fuel > 0.0:
		state.fuel_remaining_kg = maxf(0.0, state.fuel_remaining_kg - mdot_fuel * dt)
	var blower_air: float = 0.028 * maxf(0.0, 1.0 - rpm / 38000.0) if starter_cmd else 0.0
	var mdot_comb_air: float = mdot_c_eff + blower_air
	var afr: float = mdot_comb_air / maxf(1.0e-6, mdot_fuel)
	var phi: float = (params.stoich_afr / afr) if mdot_fuel > 1.0e-6 else 0.0
	var ignitable: bool = phi >= 0.05 and phi <= 1.25

	if not state.flame_lit and not state.failed:
		if ign_cmd and mdot_fuel > 0.00018 and ignitable:
			state.light_off_progress = minf(1.0, state.light_off_progress + dt * 3.0)
			if state.light_off_progress >= 1.0:
				state.flame_lit = true
				state.light_off_events += 1
				state.event_counter += 1
		else:
			state.light_off_progress = maxf(0.0, state.light_off_progress - dt * 1.5)
	elif state.flame_lit:
		if mdot_fuel < 0.00012 or phi < 0.045 or phi > 1.50:
			state.flame_lit = false
			state.light_off_progress = 0.0
			if not state.failed and fuel_v > 0.01:
				state.failed = true
				state.failure_reason = TurbineState.FailureReason.RICH_FLAMEOUT if phi > 1.50 else TurbineState.FailureReason.LEAN_FLAMEOUT
				state.fail_events += 1
				state.event_counter += 1

	var eta_b: float = 0.90 if (state.flame_lit and phi >= 0.08 and phi <= 0.85) else 0.76
	var dt_comb: float = (eta_b * mdot_fuel * params.fuel_lhv_j_kg) / maxf(0.022, (mdot_comb_air + mdot_fuel) * cp_hot) if state.flame_lit else 0.0
	var t3_eq: float = clampf(t2 + dt_comb + 65.0 * state.surge_intensity * maxf(0.0, -sin(state.surge_phase_rad)), t_amb, 2100.0)
	state.t3_k = lerpf(state.t3_k, t3_eq, minf(1.0, dt / 0.25))
	state.comb_metal_k += (state.t3_k * 0.78 + t_amb * 0.22 - state.comb_metal_k) * (dt / 18.0)

	# --- 4. Plenum mass balance & turbine expansion (Stations 4 -> 5) ---
	var p4: float = state.p2_pa * 0.96
	var c_turb_eff: float = (params.c_turb_area * SQRT_R_INV) / (params.backpressure_mult * (1.0 + 0.30 * load_d))
	var pr_t_raw: float = clampf(p4 / p_amb, 1.0, 3.2)
	var mdot_turb: float = c_turb_eff * (p4 / sqrt(maxf(280.0, state.t4_tit_k))) * sqrt(maxf(0.0, 1.0 - pow(1.0 / pr_t_raw, 2.0)))
	var dp_mass: float = (SimConstants.R_AIR * state.t3_k / maxf(0.001, params.plenum_volume_m3)) * (mdot_comb_air + mdot_fuel - mdot_turb)
	var p2_tgt: float = p_amb * pr_target
	state.p2_pa = clampf(state.p2_pa + (dp_mass * 0.06 + (p2_tgt - state.p2_pa) * 3.0) * dt, p_amb, p_amb * 3.4)
	if state.in_surge:
		state.p2_pa = lerpf(state.p2_pa, p_amb * (1.0 + 0.78 * (pr_target - 1.0)), minf(1.0, dt * 2.4 * state.surge_intensity))

	var eta_t: float = clampf(0.84 - 0.14 * pow(n_norm - 0.72, 2.0), 0.56, 0.85)
	state.t4_tit_k = lerpf(state.t4_tit_k, state.t3_k * 0.97, minf(1.0, dt / 0.22))
	state.turb_metal_k += (state.t4_tit_k * 0.86 + t_amb * 0.14 - state.turb_metal_k) * (dt / 7.5)
	var t5_is: float = state.t4_tit_k * pow(1.0 / pr_t_raw, (g_hot - 1.0) / g_hot)
	var t5: float = state.t4_tit_k - eta_t * (state.t4_tit_k - t5_is)

	# --- 5. Shaft work balance & spool rotational inertia ---
	var w_comp: float = mdot_c_eff * cp_cold * (t2 - t_amb)
	var mdot_t_eff: float = mdot_comb_air + mdot_fuel
	var w_turb: float = mdot_t_eff * cp_hot * maxf(0.0, state.t4_tit_k - t5)
	var w_load: float = load_d * 8500.0 * pow(n_norm, 2.1)
	var denom_w: float = maxf(250.0, state.omega_rad_s)
	var tau_c: float = w_comp / denom_w
	var tau_t: float = w_turb / denom_w
	var tau_l: float = w_load / denom_w
	var tau_s: float = (0.28 * maxf(0.0, 1.0 - rpm / 42000.0)) if starter_cmd else 0.0
	var tau_net: float = tau_s + tau_t - tau_c - tau_fric - tau_l
	state.omega_rad_s = clampf(state.omega_rad_s + (tau_net / maxf(1.0e-5, params.j_spool_kg_m2)) * dt, 0.0, max_omega * 1.18)
	state.rotor_angle_rad = fposmod(state.rotor_angle_rad + state.omega_rad_s * dt * 0.015, TAU) # visually readable spin angle
	state.cycle_phase_rad = state.surge_phase_rad if state.in_surge else state.rotor_angle_rad

	# --- 6. Nozzle thrust & strict Mach-diamond gate (shared NozzlePhysics) ---
	var p_exhaust_total: float = p_amb * (1.0 + 0.55 * (pr_t_raw - 1.0))
	var ex: Dictionary = NozzlePhysics.compute_exhaust_state(
		p_exhaust_total,
		t5,
		p_amb,
		params.nozzle_area_m2,
		0.0,
		NozzlePhysics.DEFAULT_DISCHARGE_CD,
		g_hot
	)
	var jet_v: float = float(ex.get("exit_velocity_m_s", 0.0))
	var jet_mach: float = float(ex.get("exit_mach", 0.0))
	var p_exit: float = float(ex.get("static_exit_pa", p_amb))
	var thrust_n: float = maxf(0.0, mdot_t_eff * jet_v + params.nozzle_area_m2 * (p_exit - p_amb))

	# --- 7. Causal limits & failure checks ---
	if state.t4_tit_k > params.tit_limit_k:
		state.overtemp_accum_s += dt
	else:
		state.overtemp_accum_s = maxf(0.0, state.overtemp_accum_s - dt * 0.5)

	if not state.failed:
		if rpm < 32000.0 and state.flame_lit and state.t4_tit_k > params.start_tit_limit_k:
			state.failed = true
			state.failure_reason = TurbineState.FailureReason.HOT_START
			state.fail_events += 1
			state.event_counter += 1
		elif state.turb_metal_k > params.egt_limit_k or state.overtemp_accum_s > 0.85:
			state.failed = true
			state.failure_reason = TurbineState.FailureReason.OVERTEMP_TURBINE
			state.fail_events += 1
			state.event_counter += 1
		elif state.bearing_wear >= 0.92 or state.bearing_temp_k > params.bearing_temp_limit_k:
			state.failed = true
			state.failure_reason = TurbineState.FailureReason.BEARING_SEIZURE if state.bearing_wear >= 0.92 else TurbineState.FailureReason.LUBRICATION_FAILURE
			state.fail_events += 1
			state.event_counter += 1
		elif state.surge_time_s > 1.8:
			state.failed = true
			state.failure_reason = TurbineState.FailureReason.COMPRESSOR_SURGE
			state.fail_events += 1
			state.event_counter += 1
		elif rpm > params.max_rpm * params.overspeed_ratio:
			state.failed = true
			state.failure_reason = TurbineState.FailureReason.OVERSPEED
			state.fail_events += 1
			state.event_counter += 1

	# Commit telemetry snapshot
	state.n_norm = state.omega_rad_s / maxf(max_omega, 1.0)
	state.rpm = state.n_norm * params.max_rpm
	state.peak_rpm = maxf(state.peak_rpm, state.rpm)
	state.torque_starter_nm = tau_s
	state.torque_turbine_nm = tau_t
	state.torque_comp_nm = tau_c
	state.torque_friction_nm = tau_fric
	state.torque_load_nm = tau_l
	state.p4_pa = p4
	state.p5_pa = p_exit
	state.pressure_ratio = plenum_pr
	state.pr_target = pr_target
	state.pr_surge = pr_surge
	state.surge_margin = surge_margin
	state.peak_pr = maxf(state.peak_pr, plenum_pr)
	state.t2_k = t2
	state.t5_egt_k = t5
	state.peak_tit_k = maxf(state.peak_tit_k, state.t4_tit_k)
	if state.flame_lit and state.rpm < 38000.0:
		state.start_peak_tit_k = maxf(state.start_peak_tit_k, state.t4_tit_k)
	state.peak_egt_k = maxf(state.peak_egt_k, t5)
	state.mdot_air_kg_s = mdot_air
	state.mdot_comp_eff_kg_s = mdot_c_eff
	state.mdot_comb_air_kg_s = mdot_comb_air
	state.mdot_fuel_kg_s = mdot_fuel
	state.mdot_turb_kg_s = mdot_turb
	state.afr = afr
	state.equivalence_ratio = phi
	state.eta_compressor = eta_c
	state.eta_combustor = eta_b
	state.eta_turbine = eta_t
	state.combustion_intensity = clampf((state.t3_k - t_amb) / 1100.0, 0.0, 1.0) if state.flame_lit else 0.0
	state.w_comp_w = w_comp
	state.w_turb_w = w_turb
	state.w_load_w = w_load
	state.shaft_power_kw = maxf(0.0, w_turb - w_comp) / 1000.0
	state.peak_shaft_power_kw = maxf(state.peak_shaft_power_kw, state.shaft_power_kw)
	state.exhaust_vel_m_s = jet_v
	state.exhaust_mach = jet_mach
	state.thrust_n = thrust_n
	state.thrust_gf = thrust_n * 101.97162
	state.peak_thrust_gf = maxf(state.peak_thrust_gf, state.thrust_gf)
	state.show_shock_diamonds = bool(ex.get("show_shock_diamonds", false))
	state.running = state.flame_lit and not state.failed

	if state.flame_lit and state.rpm >= 40000.0 and state.start_peak_tit_k <= params.start_tit_limit_k and not state.failed:
		state.clean_start_achieved = true
	if state.running:
		state.run_time_s += dt
		if state.rpm >= 72000.0 and state.pressure_ratio >= 1.50 and not state.in_surge:
			state.cruise_time_s += dt

	# Human-readable phase state machine
	if state.failed:
		state.phase = TurbineState.Phase.FAILED
	elif state.in_surge:
		state.phase = TurbineState.Phase.SURGING
	elif state.flame_lit:
		if state.rpm < 34000.0:
			state.phase = TurbineState.Phase.LIGHT_OFF
		elif state.starter_active or state.rpm < 48000.0:
			state.phase = TurbineState.Phase.ACCELERATING
		elif state.rpm < 68000.0:
			state.phase = TurbineState.Phase.IDLE
		else:
			state.phase = TurbineState.Phase.RUNNING
	elif state.starter_active:
		state.phase = TurbineState.Phase.CRANKING
	elif state.rpm > 1500.0:
		state.phase = TurbineState.Phase.SHUTTING_DOWN
	else:
		state.phase = TurbineState.Phase.OFF

	_update_profiles_and_traces(dt)


func _update_profiles_and_traces(dt: float) -> void:
	# 40-cell axial profile: [0..13]=compressor, [14..25]=combustor, [26..39]=turbine+nozzle
	var n: int = TurbineState.PROFILE_CELLS
	var p_norm_comp: float = clampf((state.pressure_ratio - 1.0) / 1.4, 0.0, 1.0)
	var t2_n: float = clampf((state.t2_k - params.ambient_temp_k) / 1100.0, 0.0, 1.0)
	var t3_n: float = clampf((state.t3_k - params.ambient_temp_k) / 1100.0, 0.0, 1.0)
	var t5_n: float = clampf((state.t5_egt_k - params.ambient_temp_k) / 1100.0, 0.0, 1.0)
	var u_base: float = clampf(state.n_norm * (1.0 - 0.55 * state.surge_intensity * maxf(0.0, sin(state.surge_phase_rad))), -0.25, 1.2)
	var surge_rev: float = state.surge_intensity * maxf(0.0, sin(state.surge_phase_rad))

	for i: int in range(n):
		var s: float = float(i) / float(n - 1)
		if s < 0.34:
			var f: float = s / 0.34
			state.axial_p_profile[i] = lerpf(0.0, p_norm_comp, f)
			state.axial_t_profile[i] = lerpf(0.0, t2_n, f)
			state.axial_u_profile[i] = lerpf(u_base, u_base * 0.65, f) - surge_rev * (1.0 - f) * 0.85
		elif s < 0.66:
			var f: float = (s - 0.34) / 0.32
			state.axial_p_profile[i] = p_norm_comp * (1.0 - 0.04 * f)
			state.axial_t_profile[i] = lerpf(t2_n, t3_n, smoothstep(0.0, 0.65, f))
			state.axial_u_profile[i] = u_base * lerpf(0.55, 0.72, f)
		else:
			var f: float = (s - 0.66) / 0.34
			state.axial_p_profile[i] = p_norm_comp * 0.96 * (1.0 - f)
			state.axial_t_profile[i] = lerpf(t3_n * 0.97, t5_n, f)
			state.axial_u_profile[i] = u_base * lerpf(0.75, 1.25, f)

	_trace_accum += dt
	if _trace_accum >= TRACE_SAMPLE_DT:
		_trace_accum = fposmod(_trace_accum, TRACE_SAMPLE_DT)
		var c: int = state.trace_cursor
		state.pr_trace[c] = clampf((state.pressure_ratio - 1.0) / 1.8, 0.0, 1.0)
		state.tit_trace[c] = clampf((state.t4_tit_k - params.ambient_temp_k) / 1100.0, 0.0, 1.0)
		state.rpm_trace[c] = clampf(state.n_norm, 0.0, 1.15)
		state.trace_cursor = (c + 1) % TurbineState.TRACE_LEN
	_csv_accum_s += dt
	if _csv_accum_s >= CSV_SAMPLE_INTERVAL_S and _csv_rows.size() < MAX_CSV_ROWS:
		_csv_accum_s = fposmod(_csv_accum_s, CSV_SAMPLE_INTERVAL_S)
		_csv_rows.append(
			"%.3f,%s,%d,%.1f,%.3f,%.3f,%.3f,%.1f,%.1f,%.1f,%.1f,%.1f,%.5f,%.6f,%.3f,%.1f,%.1f,%.3f,%.2f,%d,%d" % [
				state.sim_time_s, params.preset_id, state.phase, state.rpm, state.pressure_ratio,
				state.pr_surge, state.surge_margin, state.t2_k - 273.15, state.t4_tit_k - 273.15,
				state.t5_egt_k - 273.15, state.comb_metal_k - 273.15, state.turb_metal_k - 273.15,
				state.mdot_comp_eff_kg_s, state.mdot_fuel_kg_s, state.equivalence_ratio,
				state.oil_pressure_kpa, state.bearing_temp_k - 273.15, state.shaft_power_kw,
				state.thrust_gf, 1 if state.in_surge else 0, state.failure_reason
			]
		)


func get_csv_text() -> String:
	return "\n".join(_csv_rows) + "\n"


func get_csv_row_count() -> int:
	return maxi(0, _csv_rows.size() - 1)
