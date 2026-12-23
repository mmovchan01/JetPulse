class_name TurbojetState
extends RefCounted

## Telemetry snapshot for Level 5: Small Single-Spool Turbojet (Stations 1-5-8).
## Strictly reflects modeled physics only — no afterburner, no fake shock diamonds,
## no unsupported failures.

enum Phase {
	OFF = 0,
	CRANKING = 1,
	LIGHT_OFF = 2,
	ACCELERATING = 3,
	IDLE = 4,
	RUNNING = 5,
	SURGING = 6,
	COOLDOWN_CRANK = 7,
	SHUTTING_DOWN = 8,
	FAILED = 9,
}

enum FailureReason {
	NONE = 0,
	NOT_ASSEMBLED = 1,
	NO_FUEL = 2,
	HOT_START = 3,
	LEAN_FLAMEOUT = 4,
	RICH_FLAMEOUT = 5,
	OVERTEMP_TURBINE = 6,
	OVERSPEED = 7,
	COMPRESSOR_SURGE = 8,
}

const TRACE_LEN: int = 240
const PROFILE_LEN: int = 44

var sim_time_s: float = 0.0
var step_count: int = 0
var phase: int = Phase.OFF
var failed: bool = false
var failure_reason: int = FailureReason.NONE
var assembly_complete: bool = true

# Spool & cycle phase
var omega_rad_s: float = 0.0
var rpm: float = 0.0
var n_norm: float = 0.0
var rotor_angle_rad: float = 0.0
var cycle_phase_rad: float = 0.0

# Station thermodynamics (1=intake, 2=comp exit, 3=comb exit, 4=TIT, 5=EGT/jetpipe)
var p2_pa: float = SimConstants.ATM_PRESSURE_PA
var p5_pa: float = SimConstants.ATM_PRESSURE_PA
var pressure_ratio: float = 1.0
var jetpipe_pr: float = 1.0
var t2_k: float = SimConstants.AMBIENT_TEMP_K
var t3_k: float = SimConstants.AMBIENT_TEMP_K
var t4_tit_k: float = SimConstants.AMBIENT_TEMP_K
var t5_egt_k: float = SimConstants.AMBIENT_TEMP_K
var comb_metal_k: float = SimConstants.AMBIENT_TEMP_K
var turb_metal_k: float = SimConstants.AMBIENT_TEMP_K

# Compressor map & Greitzer-inspired surge
var mdot_air_kg_s: float = 0.0
var mdot_comp_eff_kg_s: float = 0.0
var mdot_fuel_kg_s: float = 0.0
var eta_comp: float = 0.52
var eta_turb: float = 0.65
var pr_surge: float = 1.0
var surge_margin: float = 1.0
var min_surge_margin: float = 1.0
var in_surge: bool = false
var surge_intensity: float = 0.0
var surge_phase_rad: float = 0.0
var surge_time_s: float = 0.0
var ever_surged: bool = false

# Combustor & fuel control
var flame_lit: bool = false
var light_off_progress: float = 0.0
var combustion_intensity: float = 0.0
var equivalence_ratio: float = 0.0
var fuel_valve: float = 0.0
var fuel_cutoff: bool = true
var fuel_remaining_kg: float = 0.75
var throttle: float = 0.0
var governor_enabled: bool = true
var governor_limiting: bool = false
var intake_throttle: float = 1.0
var starter_active: bool = false
var igniter_active: bool = false
var overtemp_accum_s: float = 0.0

# Shaft torques
var torque_starter_nm: float = 0.0
var torque_turb_nm: float = 0.0
var torque_comp_nm: float = 0.0
var torque_fric_nm: float = 0.0

# Converging nozzle output (shared NozzlePhysics — strict Mach-diamond gate)
var thrust_n: float = 0.0
var thrust_kgf: float = 0.0
var tsfc_g_kn_s: float = 0.0
var exhaust_vel_m_s: float = 0.0
var exhaust_mach: float = 0.0
var exhaust_choked: bool = false
var show_shock_diamonds: bool = false

# Intake crouch obstruction cue
var intake_crouch_factor: float = 0.0
var intake_crouch_airflow_delta: float = 0.0

# Mission / operating-cycle trackers
var peak_rpm: float = 0.0
var peak_pr: float = 1.0
var peak_tit_k: float = SimConstants.AMBIENT_TEMP_K
var peak_egt_k: float = SimConstants.AMBIENT_TEMP_K
var peak_thrust_n: float = 0.0
var peak_mach: float = 0.0
var idle_stable_s: float = 0.0
var clean_idle_achieved: bool = false
var transient_armed: bool = false
var transient_ref_rpm: float = 0.0
var transient_max_delta_rpm: float = 0.0
var hot_start_occurred: bool = false
var hot_start_cooled: bool = false
var hot_start_recovered: bool = false
var saw_shutdown_from_run: bool = false
var shutdown_cooled_below_18k: bool = false
var clean_restart_achieved: bool = false
var light_off_events: int = 0
var surge_events: int = 0
var fail_events: int = 0
var event_counter: int = 0

# Oscilloscope traces & axial cutaway profiles
var rpm_trace: PackedFloat32Array = PackedFloat32Array()
var pr_trace: PackedFloat32Array = PackedFloat32Array()
var tit_trace: PackedFloat32Array = PackedFloat32Array()
var thrust_trace: PackedFloat32Array = PackedFloat32Array()
var axial_u_profile: PackedFloat32Array = PackedFloat32Array()
var axial_t_profile: PackedFloat32Array = PackedFloat32Array()
var axial_p_profile: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	rpm_trace.resize(TRACE_LEN)
	pr_trace.resize(TRACE_LEN)
	tit_trace.resize(TRACE_LEN)
	thrust_trace.resize(TRACE_LEN)
	axial_u_profile.resize(PROFILE_LEN)
	axial_t_profile.resize(PROFILE_LEN)
	axial_p_profile.resize(PROFILE_LEN)


func duplicate_state() -> TurbojetState:
	var c: TurbojetState = TurbojetState.new()
	c.sim_time_s = sim_time_s
	c.step_count = step_count
	c.phase = phase
	c.failed = failed
	c.failure_reason = failure_reason
	c.assembly_complete = assembly_complete
	c.omega_rad_s = omega_rad_s
	c.rpm = rpm
	c.n_norm = n_norm
	c.rotor_angle_rad = rotor_angle_rad
	c.cycle_phase_rad = cycle_phase_rad
	c.p2_pa = p2_pa
	c.p5_pa = p5_pa
	c.pressure_ratio = pressure_ratio
	c.jetpipe_pr = jetpipe_pr
	c.t2_k = t2_k
	c.t3_k = t3_k
	c.t4_tit_k = t4_tit_k
	c.t5_egt_k = t5_egt_k
	c.comb_metal_k = comb_metal_k
	c.turb_metal_k = turb_metal_k
	c.mdot_air_kg_s = mdot_air_kg_s
	c.mdot_comp_eff_kg_s = mdot_comp_eff_kg_s
	c.mdot_fuel_kg_s = mdot_fuel_kg_s
	c.eta_comp = eta_comp
	c.eta_turb = eta_turb
	c.pr_surge = pr_surge
	c.surge_margin = surge_margin
	c.min_surge_margin = min_surge_margin
	c.in_surge = in_surge
	c.surge_intensity = surge_intensity
	c.surge_phase_rad = surge_phase_rad
	c.surge_time_s = surge_time_s
	c.ever_surged = ever_surged
	c.flame_lit = flame_lit
	c.light_off_progress = light_off_progress
	c.combustion_intensity = combustion_intensity
	c.equivalence_ratio = equivalence_ratio
	c.fuel_valve = fuel_valve
	c.fuel_cutoff = fuel_cutoff
	c.fuel_remaining_kg = fuel_remaining_kg
	c.throttle = throttle
	c.governor_enabled = governor_enabled
	c.governor_limiting = governor_limiting
	c.intake_throttle = intake_throttle
	c.starter_active = starter_active
	c.igniter_active = igniter_active
	c.overtemp_accum_s = overtemp_accum_s
	c.torque_starter_nm = torque_starter_nm
	c.torque_turb_nm = torque_turb_nm
	c.torque_comp_nm = torque_comp_nm
	c.torque_fric_nm = torque_fric_nm
	c.thrust_n = thrust_n
	c.thrust_kgf = thrust_kgf
	c.tsfc_g_kn_s = tsfc_g_kn_s
	c.exhaust_vel_m_s = exhaust_vel_m_s
	c.exhaust_mach = exhaust_mach
	c.exhaust_choked = exhaust_choked
	c.show_shock_diamonds = show_shock_diamonds
	c.intake_crouch_factor = intake_crouch_factor
	c.intake_crouch_airflow_delta = intake_crouch_airflow_delta
	c.peak_rpm = peak_rpm
	c.peak_pr = peak_pr
	c.peak_tit_k = peak_tit_k
	c.peak_egt_k = peak_egt_k
	c.peak_thrust_n = peak_thrust_n
	c.peak_mach = peak_mach
	c.idle_stable_s = idle_stable_s
	c.clean_idle_achieved = clean_idle_achieved
	c.transient_armed = transient_armed
	c.transient_ref_rpm = transient_ref_rpm
	c.transient_max_delta_rpm = transient_max_delta_rpm
	c.hot_start_occurred = hot_start_occurred
	c.hot_start_cooled = hot_start_cooled
	c.hot_start_recovered = hot_start_recovered
	c.saw_shutdown_from_run = saw_shutdown_from_run
	c.shutdown_cooled_below_18k = shutdown_cooled_below_18k
	c.clean_restart_achieved = clean_restart_achieved
	c.light_off_events = light_off_events
	c.surge_events = surge_events
	c.fail_events = fail_events
	c.event_counter = event_counter
	c.rpm_trace = rpm_trace.duplicate()
	c.pr_trace = pr_trace.duplicate()
	c.tit_trace = tit_trace.duplicate()
	c.thrust_trace = thrust_trace.duplicate()
	c.axial_u_profile = axial_u_profile.duplicate()
	c.axial_t_profile = axial_t_profile.duplicate()
	c.axial_p_profile = axial_p_profile.duplicate()
	return c
