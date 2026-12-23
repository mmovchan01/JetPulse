class_name TurbojetSim
extends RefCounted

## Reduced-order continuous-flow Small Turbojet solver (Level 5 — Career Finale).
## Coupled single-spool Brayton propulsion cycle:
##   1. Intake (optional crouch deflection + damper restriction)
##   2. Centrifugal compressor map + Greitzer-inspired hysteretic surge (12 Hz)
##   3. Inline annular combustor energy balance, ECU fuel governor & flammability window
##   4. Axial turbine work extraction matching compressor + windage + spool accel
##   5. Shared NozzlePhysics converging nozzle thrust (strict Mach-diamond gate — no fake diamonds!)
## Supports authentic hot-start recovery (fuel cutoff -> dry-crank cool < 250 C -> clear -> restart).
## No afterburner and no unsupported/fake failure modes.

const DEFAULT_DT_S: float = 0.002
const SQRT_R_INV: float = 1.0 / 16.942786 # 1 / sqrt(287.058)
const SURGE_FREQ_HZ: float = 12.0
const CSV_SAMPLE_INTERVAL_S: float = 0.05
const MAX_CSV_ROWS: int = 1200

var params: TurbojetParams = TurbojetParams.new()
var state: TurbojetState = TurbojetState.new()

var _trace_accum_s: float = 0.0
var _csv_accum_s: float = 0.0
var _csv_rows: Array[String] = []
var _was_in_surge: bool = false
var _was_shutdown_restart: bool = false
var _was_hot_recovered: bool = false


func _init(initial_preset: int = TurbojetParams.RigPreset.STANDARD_KJ80) -> void:
	params.apply_preset(initial_preset)
	reset(false)


func set_preset(preset_id: int) -> void:
	params.apply_preset(preset_id)
	reset(false)


func reset(keep_controls: bool = false) -> void:
	var prev_thr: float = params.throttle if keep_controls else 0.0
	var prev_cut: bool = params.fuel_cutoff if keep_controls else true
	var prev_in: float = params.intake_throttle if keep_controls else 1.0
	var prev_gov: bool = params.governor_enabled
	state = TurbojetState.new()
	state.fuel_remaining_kg = params.fuel_tank_kg
	state.assembly_complete = params.is_assembled()
	params.starter_active = false
	params.igniter_active = false
	params.manual_fuel_override = -1.0
	params.throttle = prev_thr
	params.fuel_cutoff = prev_cut
	params.intake_throttle = prev_in
	params.governor_enabled = prev_gov
	state.governor_enabled = prev_gov
	_trace_accum_s = 0.0
	_csv_accum_s = 0.0
	_csv_rows.clear()
	_csv_rows.append("t_s,phase,rpm,n_pct,pr,t2_c,tit_c,egt_c,mdot_air_kg_s,mdot_fuel_g_s,thrust_n,exit_mach,surge_margin,is_choked,fail_reason")
	_was_in_surge = false
	_was_shutdown_restart = false
	_was_hot_recovered = false
	_update_profiles_and_traces(0.0)


func clear_hot_start_for_restart() -> bool:
	## Authentic hot-start recovery: allowed ONLY once T4 has cooled below 250 C via dry-crank ventilation.
	if not state.failed or state.failure_reason != TurbojetState.FailureReason.HOT_START:
		return false
	if state.t4_tit_k >= params.hot_start_cool_limit_k:
		return false
	state.failed = false
	state.failure_reason = TurbojetState.FailureReason.NONE
	state.t3_k = minf(state.t3_k, 460.0)
	state.t4_tit_k = minf(state.t4_tit_k, 460.0)
	state.hot_start_cooled = true
	state.overtemp_accum_s = 0.0
	state.light_off_progress = 0.0
	state.flame_lit = false
	_was_hot_recovered = true
	return true


func step(dt_s: float) -> void:
	var dt: float = clampf(dt_s, 0.0, 0.02)
	if dt <= 0.0:
		return
	state.sim_time_s += dt
	state.step_count += 1
	state.assembly_complete = params.is_assembled()

	# Assembly gate blocks ignition/rotation if any of the 5 modules is missing
	if not state.assembly_complete:
		if (params.starter_active or params.igniter_active or not params.fuel_cutoff) and not state.failed:
			state.failed = true
			state.failure_reason = TurbojetState.FailureReason.NOT_ASSEMBLED
			state.fail_events += 1
			state.event_counter += 1
		state.phase = TurbojetState.Phase.FAILED if state.failed else TurbojetState.Phase.OFF
		state.starter_active = false
		state.igniter_active = false
		state.fuel_cutoff = true
		state.fuel_valve = 0.0
		_update_profiles_and_traces(dt)
		return

	# Allow dry-crank starter ventilation even while HOT_START latch is active!
	var allow_starter: bool = (not state.failed) or (state.failure_reason == TurbojetState.FailureReason.HOT_START)
	var starter_cmd: bool = params.starter_active and allow_starter
	var ign_cmd: bool = params.igniter_active and not state.failed
	var cut_cmd: bool = params.fuel_cutoff or state.failed or (state.fuel_remaining_kg <= 0.0001)
	if state.fuel_remaining_kg <= 0.0001 and state.flame_lit and not state.failed:
		state.failed = true
		state.failure_reason = TurbojetState.FailureReason.NO_FUEL
		state.fail_events += 1
		state.event_counter += 1
		cut_cmd = true

	var max_omega: float = params.get_max_omega()
	var n_norm: float = state.omega_rad_s / maxf(max_omega, 1.0)
	var rpm: float = n_norm * params.max_rpm
	var g_cold: float = params.gas_gamma_cold
	var cp_cold: float = SimConstants.R_AIR * g_cold / (g_cold - 1.0)
	var g_hot: float = params.gas_gamma_hot
	var cp_hot: float = SimConstants.R_AIR * g_hot / (g_hot - 1.0)
	var p_amb: float = params.ambient_pressure_pa
	var t_amb: float = params.ambient_temp_k

	# Player crouching near bellmouth gently restricts intake airflow (-14%)
	var crouch_atten: float = 1.0 - 0.14 * clampf(state.intake_crouch_factor, 0.0, 1.0)
	var intake_thr: float = clampf(params.intake_throttle * crouch_atten, 0.30, 1.0)
	var thr_cmd: float = clampf(params.throttle, 0.0, 1.0)

	# Track throttle-transient acceleration & clean shutdown/restart milestones
	if state.flame_lit and not state.failed and rpm >= 36000.0 and rpm <= 62000.0 and thr_cmd >= 0.72:
		state.transient_armed = true
		state.transient_ref_rpm = rpm
	if state.transient_armed and state.flame_lit and not state.failed:
		state.transient_max_delta_rpm = maxf(state.transient_max_delta_rpm, rpm - state.transient_ref_rpm)

	if state.flame_lit and rpm >= 60000.0 and cut_cmd:
		state.saw_shutdown_from_run = true
	if state.saw_shutdown_from_run and not state.flame_lit and rpm < 18000.0:
		state.shutdown_cooled_below_18k = true
		_was_shutdown_restart = true

	# --- 1. ECU fuel metering schedule & optional governor ---
	var gov_limiting: bool = false
	var fv_tgt: float = 0.0
	if not cut_cmd:
		if params.manual_fuel_override >= 0.0:
			fv_tgt = clampf(params.manual_fuel_override, 0.0, 1.0)
		else:
			fv_tgt = 0.15 + 0.50 * thr_cmd
			if params.governor_enabled:
				if n_norm > 0.88:
					fv_tgt *= maxf(0.18, 1.0 - 4.8 * (n_norm - 0.88))
					gov_limiting = true
				if state.t4_tit_k > 1160.0:
					fv_tgt *= maxf(0.28, 1.0 - 2.0 * ((state.t4_tit_k - 1160.0) / 70.0))
					gov_limiting = true
	var tau_f: float = 0.07 if fv_tgt < state.fuel_valve else 0.28
	state.fuel_valve += (fv_tgt - state.fuel_valve) * minf(1.0, dt / tau_f)
	state.governor_limiting = gov_limiting
	state.governor_enabled = params.governor_enabled
	state.fuel_cutoff = cut_cmd
	state.throttle = thr_cmd
	state.intake_throttle = intake_thr
	state.starter_active = starter_cmd
	state.igniter_active = ign_cmd

	# --- 2. Centrifugal compressor map & Greitzer-inspired hysteretic surge (12 Hz) ---
	var eff_pr_coeff: float = params.get_effective_pr_coeff()
	var plenum_pr: float = clampf(state.p2_pa / p_amb, 1.0, 4.5)
	var n_c: float = maxf(0.0, n_norm)
	var pr_max: float = 1.0 + eff_pr_coeff * pow(n_c, 1.60)
	var m_choke: float = params.mdot_ref_kg_s * (0.04 + 0.96 * n_c) * intake_thr
	var m_norm_est: float = clampf(1.0 - maxf(0.0, plenum_pr - 1.0) / maxf(0.05, (pr_max - 1.0) * 1.15), 0.12, 1.0)
	var mdot_air: float = m_choke * (0.28 + 0.72 * m_norm_est)
	var m_ratio: float = mdot_air / maxf(0.002, params.mdot_ref_kg_s * params.surge_ref_frac)
	var pr_surge: float = 1.0 + params.pr_surge_coeff * pow(m_ratio, 1.05)
	var eta_c: float = 0.52 if n_c < 0.08 else clampf(
		0.79 - 0.26 * pow((m_norm_est - 0.68) / 0.45, 2.0) - 0.05 * (1.0 - clampf(n_c, 0.0, 1.0)),
		0.46, 0.80
	)
	var pr_target: float = clampf(1.0 + (pr_max - 1.0) * (1.0 - 0.20 * pow(m_norm_est, 2.2)), 1.0, 4.0)
	var surge_margin: float = (pr_surge - plenum_pr) / maxf(0.15, pr_surge)
	if n_norm > 0.35:
		state.min_surge_margin = minf(state.min_surge_margin, surge_margin)

	if not state.in_surge:
		state.in_surge = (n_c > 0.35) and (surge_margin < -0.005)
	else:
		if n_c < 0.28 or surge_margin > 0.060:
			state.in_surge = false

	if state.in_surge and not state.failed:
		if not _was_in_surge:
			state.surge_events += 1
			state.event_counter += 1
			state.ever_surged = true
		state.surge_intensity = lerpf(state.surge_intensity, 1.0, minf(1.0, dt * 5.5))
		state.surge_phase_rad = fposmod(state.surge_phase_rad + TAU * SURGE_FREQ_HZ * dt, TAU)
		state.surge_time_s += dt
	else:
		state.surge_intensity = lerpf(state.surge_intensity, 0.0, minf(1.0, dt * 2.8))
	_was_in_surge = state.in_surge

	var surge_mod: float = 1.0 - 0.38 * state.surge_intensity * maxf(0.0, sin(state.surge_phase_rad))
	var mdot_c_eff: float = maxf(0.001, mdot_air * surge_mod)

	var mdot_unobstructed: float = params.mdot_ref_kg_s * (0.04 + 0.96 * n_c) * clampf(params.intake_throttle, 0.30, 1.0) * (0.28 + 0.72 * m_norm_est)
	state.intake_crouch_airflow_delta = mdot_c_eff - mdot_unobstructed

	var t2_is: float = t_amb * pow(plenum_pr, (g_cold - 1.0) / g_cold)
	var t2: float = t_amb + (t2_is - t_amb) / maxf(0.32, eta_c)

	# --- 3. Inline annular combustor energy balance & ignition ---
	var mdot_fuel: float = state.fuel_valve * params.fuel_max_kg_s
	if mdot_fuel > 0.0:
		state.fuel_remaining_kg = maxf(0.0, state.fuel_remaining_kg - mdot_fuel * dt)
	var blower_air: float = 0.042 * maxf(0.0, 1.0 - rpm / 42000.0) if starter_cmd else 0.0
	var mdot_comb_air: float = mdot_c_eff + blower_air
	var afr: float = mdot_comb_air / maxf(1.0e-6, mdot_fuel)
	var phi: float = (params.stoich_afr / afr) if mdot_fuel > 1.0e-6 else 0.0
	var ignitable: bool = phi >= 0.05 and phi <= 1.25

	if not state.flame_lit and not state.failed:
		if ign_cmd and mdot_fuel > 0.00022 and ignitable:
			state.light_off_progress = minf(1.0, state.light_off_progress + dt * 3.2)
			if state.light_off_progress >= 1.0:
				state.flame_lit = true
				state.light_off_events += 1
				state.event_counter += 1
		else:
			state.light_off_progress = maxf(0.0, state.light_off_progress - dt * 1.6)
	elif state.flame_lit:
		if cut_cmd or mdot_fuel < 0.00014:
			# Intentional fuel-cutoff shutdown (no failure triggered)
			state.flame_lit = false
			state.light_off_progress = 0.0
		elif phi < 0.045 or phi > 1.48:
			state.flame_lit = false
			state.light_off_progress = 0.0
			if not state.failed:
				state.failed = true
				state.failure_reason = TurbojetState.FailureReason.RICH_FLAMEOUT if phi > 1.48 else TurbojetState.FailureReason.LEAN_FLAMEOUT
				state.fail_events += 1
				state.event_counter += 1

	var eta_b: float = 0.92 if (state.flame_lit and phi >= 0.08 and phi <= 0.85) else 0.78
	var dt_comb: float = (eta_b * mdot_fuel * params.fuel_lhv_j_kg) / maxf(0.025, (mdot_comb_air + mdot_fuel) * cp_hot) if state.flame_lit else 0.0
	# Active dry-crank starter ventilation purges heat slightly faster after HOT_START
	var tau_gas: float = 0.22 if (not state.flame_lit and starter_cmd) else 0.24
	var t3_eq: float = clampf(t2 + dt_comb + 70.0 * state.surge_intensity * maxf(0.0, -sin(state.surge_phase_rad)), t_amb, 2150.0)
	state.t3_k += (t3_eq - state.t3_k) * minf(1.0, dt / tau_gas)
	state.comb_metal_k += (state.t3_k * 0.76 + t_amb * 0.24 - state.comb_metal_k) * (dt / 14.0)

	# --- 4. Plenum & axial turbine work extraction (residual pressure -> converging nozzle!) ---
	var p4: float = state.p2_pa * 0.95
	var eff_nozzle_a: float = params.get_effective_nozzle_area()
	var nozzle_bp_scale: float = clampf(params.nozzle_area_m2 / maxf(0.001, eff_nozzle_a), 0.72, 1.55)
	var c_t_eff: float = (params.c_turb_area * SQRT_R_INV) / (params.backpressure_mult * nozzle_bp_scale)
	var pr_t: float = clampf(p4 / p_amb, 1.0, 3.8)
	var mdot_t: float = c_t_eff * (p4 / sqrt(maxf(280.0, state.t4_tit_k))) * sqrt(maxf(0.0, 1.0 - pow(1.0 / pr_t, 2.0)))
	var dp_mass: float = (SimConstants.R_AIR * state.t3_k / maxf(0.001, params.plenum_volume_m3)) * (mdot_comb_air + mdot_fuel - mdot_t)
	state.p2_pa = clampf(state.p2_pa + (dp_mass * 0.05 + (p_amb * pr_target - state.p2_pa) * 3.2) * dt, p_amb, p_amb * 4.2)
	if state.in_surge:
		state.p2_pa += (p_amb * (1.0 + 0.76 * (pr_target - 1.0)) - state.p2_pa) * minf(1.0, dt * 2.5 * state.surge_intensity)

	var eta_t: float = clampf(0.86 - 0.12 * pow(n_norm - 0.78, 2.0), 0.60, 0.87)
	state.t4_tit_k += (state.t3_k * 0.97 - state.t4_tit_k) * minf(1.0, dt / 0.20)
	state.turb_metal_k += (state.t4_tit_k * 0.84 + t_amb * 0.16 - state.turb_metal_k) * (dt / 7.5)

	var w_comp: float = mdot_c_eff * cp_cold * (t2 - t_amb)
	var mdot_t_eff: float = mdot_comb_air + mdot_fuel
	var t_drop_is_avail: float = state.t4_tit_k * (1.0 - pow(1.0 / pr_t, (g_hot - 1.0) / g_hot))
	var w_avail: float = mdot_t_eff * cp_hot * eta_t * t_drop_is_avail
	var w_needed: float = w_comp * 1.05 + 480.0 * n_norm
	var w_turb: float = minf(w_avail * 0.86, maxf(w_needed * (1.0 + 0.32 * maxf(0.0, (state.t4_tit_k - 550.0) / 500.0)), w_avail * 0.50))
	var t_drop_actual: float = w_turb / maxf(0.025, mdot_t_eff * cp_hot)
	var t5: float = maxf(t_amb, state.t4_tit_k - t_drop_actual)
	var t_ratio_t: float = clampf(1.0 - t_drop_actual / maxf(280.0, eta_t * state.t4_tit_k), 0.55, 1.0)
	var pr_jetpipe: float = clampf(pr_t * pow(t_ratio_t, g_hot / (g_hot - 1.0)), 1.0, 2.8)
	var p5: float = p_amb * pr_jetpipe

	# --- 5. Spool rotational inertia ---
	var denom_w: float = maxf(250.0, state.omega_rad_s)
	var tau_c: float = w_comp / denom_w
	var tau_t: float = w_turb / denom_w
	var tau_fric: float = 0.0020 * (0.01 + 0.38 * n_norm) + 0.010 * pow(n_norm, 2.2) + (0.0004 if state.omega_rad_s > 10.0 else 0.0)
	var tau_s: float = (0.36 * maxf(0.0, 1.0 - rpm / 46000.0)) if starter_cmd else 0.0
	var tau_net: float = tau_s + tau_t - tau_c - tau_fric
	state.omega_rad_s = clampf(state.omega_rad_s + (tau_net / maxf(1.0e-5, params.get_effective_inertia())) * dt, 0.0, max_omega * 1.25)
	state.rotor_angle_rad = fposmod(state.rotor_angle_rad + state.omega_rad_s * dt * 0.014, TAU)
	state.cycle_phase_rad = state.surge_phase_rad if state.in_surge else state.rotor_angle_rad

	# --- 6. Shared NozzlePhysics converging exhaust thrust (strict Mach-diamond gate!) ---
	var ex: Dictionary = NozzlePhysics.compute_exhaust_state(
		p5,
		t5,
		p_amb,
		eff_nozzle_a,
		0.0,
		NozzlePhysics.DEFAULT_DISCHARGE_CD,
		g_hot
	)
	var jet_v: float = float(ex.get("exit_velocity_m_s", 0.0))
	var jet_mach: float = float(ex.get("exit_mach", 0.0))
	var p_exit: float = float(ex.get("static_exit_pa", p_amb))
	var is_choked: bool = bool(ex.get("is_choked", false))
	var thrust_n: float = maxf(0.0, mdot_t_eff * jet_v + eff_nozzle_a * (p_exit - p_amb))

	# --- 7. Track cooldown, idle stability, restarts & modeled failures ONLY ---
	if state.failed and state.failure_reason == TurbojetState.FailureReason.HOT_START and state.t4_tit_k < params.hot_start_cool_limit_k:
		state.hot_start_cooled = true

	if state.t4_tit_k > params.tit_limit_k:
		state.overtemp_accum_s += dt
	else:
		state.overtemp_accum_s = maxf(0.0, state.overtemp_accum_s - dt * 0.5)

	var new_rpm: float = (state.omega_rad_s / maxf(max_omega, 1.0)) * params.max_rpm
	if not state.failed:
		if new_rpm < 34000.0 and state.flame_lit and state.t4_tit_k > params.start_tit_limit_k:
			state.failed = true
			state.failure_reason = TurbojetState.FailureReason.HOT_START
			state.hot_start_occurred = true
			state.fail_events += 1
			state.event_counter += 1
		elif state.surge_time_s > 1.0:
			state.failed = true
			state.failure_reason = TurbojetState.FailureReason.COMPRESSOR_SURGE
			state.fail_events += 1
			state.event_counter += 1
		elif state.turb_metal_k > params.egt_limit_k or state.overtemp_accum_s > 0.95:
			state.failed = true
			state.failure_reason = TurbojetState.FailureReason.OVERTEMP_TURBINE
			state.fail_events += 1
			state.event_counter += 1
		elif new_rpm > params.max_rpm * params.overspeed_ratio:
			state.failed = true
			state.failure_reason = TurbojetState.FailureReason.OVERSPEED
			state.fail_events += 1
			state.event_counter += 1

	# Commit telemetry
	state.n_norm = state.omega_rad_s / maxf(max_omega, 1.0)
	state.rpm = new_rpm
	state.p5_pa = p5
	state.pressure_ratio = plenum_pr
	state.jetpipe_pr = pr_jetpipe
	state.t2_k = t2
	state.t5_egt_k = t5
	state.mdot_air_kg_s = mdot_air
	state.mdot_comp_eff_kg_s = mdot_c_eff
	state.mdot_fuel_kg_s = mdot_fuel
	state.eta_comp = eta_c
	state.eta_turb = eta_t
	state.pr_surge = pr_surge
	state.surge_margin = surge_margin
	state.torque_starter_nm = tau_s
	state.torque_turb_nm = tau_t
	state.torque_comp_nm = tau_c
	state.torque_fric_nm = tau_fric
	state.thrust_n = thrust_n
	state.thrust_kgf = thrust_n / 9.80665
	state.tsfc_g_kn_s = ((mdot_fuel * 1000.0) / maxf(0.002, thrust_n / 1000.0)) if (state.flame_lit and thrust_n > 2.0) else 0.0
	state.exhaust_vel_m_s = jet_v
	state.exhaust_mach = jet_mach
	state.exhaust_choked = is_choked
	state.show_shock_diamonds = bool(ex.get("show_shock_diamonds", false))
	state.equivalence_ratio = phi
	state.combustion_intensity = clampf((state.t3_k - 360.0) / 860.0, 0.0, 1.35) if state.flame_lit else 0.0

	state.peak_rpm = maxf(state.peak_rpm, state.rpm)
	state.peak_pr = maxf(state.peak_pr, state.pressure_ratio)
	state.peak_tit_k = maxf(state.peak_tit_k, state.t4_tit_k)
	state.peak_egt_k = maxf(state.peak_egt_k, state.t5_egt_k)
	state.peak_thrust_n = maxf(state.peak_thrust_n, thrust_n)
	state.peak_mach = maxf(state.peak_mach, jet_mach)

	if state.flame_lit and not state.failed and state.rpm >= 34000.0 and state.rpm <= 64000.0 and state.t4_tit_k < params.start_tit_limit_k:
		state.idle_stable_s += dt
		if state.idle_stable_s >= 2.5:
			state.clean_idle_achieved = true
	if _was_hot_recovered and state.flame_lit and not state.failed and state.rpm >= 36000.0 and state.t4_tit_k <= params.start_tit_limit_k:
		state.hot_start_recovered = true
	if _was_shutdown_restart and state.flame_lit and not state.failed and state.rpm >= 55000.0:
		state.clean_restart_achieved = true

	# Phase state machine
	if state.failed:
		if state.failure_reason == TurbojetState.FailureReason.HOT_START and starter_cmd:
			state.phase = TurbojetState.Phase.COOLDOWN_CRANK
		else:
			state.phase = TurbojetState.Phase.FAILED
	elif state.in_surge:
		state.phase = TurbojetState.Phase.SURGING
	elif state.flame_lit:
		if state.rpm < 34000.0:
			state.phase = TurbojetState.Phase.ACCELERATING
		elif state.rpm <= 60000.0:
			state.phase = TurbojetState.Phase.IDLE
		else:
			state.phase = TurbojetState.Phase.RUNNING
	elif state.light_off_progress > 0.05:
		state.phase = TurbojetState.Phase.LIGHT_OFF
	elif starter_cmd:
		state.phase = TurbojetState.Phase.CRANKING
	elif state.rpm > 1200.0:
		state.phase = TurbojetState.Phase.SHUTTING_DOWN
	else:
		state.phase = TurbojetState.Phase.OFF

	_update_profiles_and_traces(dt)


func _update_profiles_and_traces(dt: float) -> void:
	var n: int = TurbojetState.PROFILE_LEN
	var u_base: float = clampf(state.n_norm * 0.85, 0.0, 1.0)
	var t_norm_2: float = clampf((state.t2_k - 290.0) / 1000.0, 0.0, 1.0)
	var t_norm_3: float = clampf((state.t3_k - 290.0) / 1000.0, 0.0, 1.0)
	var t_norm_5: float = clampf((state.t5_egt_k - 290.0) / 1000.0, 0.0, 1.0)
	var p_norm_2: float = clampf((state.pressure_ratio - 1.0) / 2.2, 0.0, 1.0)
	var p_norm_5: float = clampf((state.jetpipe_pr - 1.0) / 1.4, 0.0, 1.0)
	var surge_rev: float = state.surge_intensity * maxf(0.0, sin(state.surge_phase_rad))

	for i: int in range(n):
		var s_f: float = float(i) / float(n - 1)
		if s_f < 0.16: # Intake bellmouth [0.00..0.16]
			state.axial_u_profile[i] = u_base * 0.72 - surge_rev * 0.85
			state.axial_t_profile[i] = surge_rev * 0.35
			state.axial_p_profile[i] = lerpf(0.04, 0.18 * p_norm_2, s_f / 0.16)
		elif s_f < 0.36: # Compressor [0.16..0.36]
			var k: float = (s_f - 0.16) / 0.20
			state.axial_u_profile[i] = u_base * 0.80 - surge_rev * 0.90
			state.axial_t_profile[i] = lerpf(0.0, t_norm_2, k)
			state.axial_p_profile[i] = lerpf(0.18 * p_norm_2, p_norm_2, k)
		elif s_f < 0.62: # Inline annular combustor [0.36..0.62]
			var k: float = (s_f - 0.36) / 0.26
			state.axial_u_profile[i] = u_base * 0.52
			state.axial_t_profile[i] = lerpf(t_norm_2, t_norm_3, clampf(k * 1.4, 0.0, 1.0))
			state.axial_p_profile[i] = p_norm_2 * lerpf(1.0, 0.95, k)
		elif s_f < 0.80: # Axial turbine [0.62..0.80]
			var k: float = (s_f - 0.62) / 0.18
			state.axial_u_profile[i] = lerpf(u_base * 0.65, u_base * 0.96, k)
			state.axial_t_profile[i] = lerpf(t_norm_3, t_norm_5, k)
			state.axial_p_profile[i] = lerpf(p_norm_2 * 0.95, p_norm_5, k)
		else: # Converging nozzle [0.80..1.00]
			var k: float = (s_f - 0.80) / 0.20
			state.axial_u_profile[i] = lerpf(u_base * 0.96, clampf(state.exhaust_mach * 1.5, 0.0, 1.0), k)
			state.axial_t_profile[i] = lerpf(t_norm_5, t_norm_5 * 0.88, k)
			state.axial_p_profile[i] = lerpf(p_norm_5, 0.0, k)

	_trace_accum_s += dt
	if _trace_accum_s >= 0.05 or dt == 0.0:
		_trace_accum_s = 0.0
		for k: int in range(TurbojetState.TRACE_LEN - 1):
			state.rpm_trace[k] = state.rpm_trace[k + 1]
			state.pr_trace[k] = state.pr_trace[k + 1]
			state.tit_trace[k] = state.tit_trace[k + 1]
			state.thrust_trace[k] = state.thrust_trace[k + 1]
		var last: int = TurbojetState.TRACE_LEN - 1
		state.rpm_trace[last] = state.rpm
		state.pr_trace[last] = state.pressure_ratio
		state.tit_trace[last] = state.t4_tit_k - 273.15
		state.thrust_trace[last] = state.thrust_n

	_csv_accum_s += dt
	if _csv_accum_s >= CSV_SAMPLE_INTERVAL_S and _csv_rows.size() < MAX_CSV_ROWS:
		_csv_accum_s = 0.0
		_csv_rows.append("%.3f,%d,%.0f,%.1f,%.3f,%.1f,%.1f,%.1f,%.4f,%.3f,%.2f,%.3f,%.3f,%d,%d" % [
			state.sim_time_s,
			state.phase,
			state.rpm,
			state.n_norm * 100.0,
			state.pressure_ratio,
			state.t2_k - 273.15,
			state.t4_tit_k - 273.15,
			state.t5_egt_k - 273.15,
			state.mdot_comp_eff_kg_s,
			state.mdot_fuel_kg_s * 1000.0,
			state.thrust_n,
			state.exhaust_mach,
			state.surge_margin,
			1 if state.exhaust_choked else 0,
			state.failure_reason,
		])


func get_csv_text() -> String:
	return "\n".join(_csv_rows) + "\n"


func get_csv_row_count() -> int:
	return maxi(0, _csv_rows.size() - 1)
