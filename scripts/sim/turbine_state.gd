class_name TurbineState
extends RefCounted

## Complete telemetry and physical state snapshot for Level 4: Turbocharger-Based Gas Turbine.
## Continuous-flow Brayton Stations:
##   1 = intake ambient, 2 = compressor exit / plenum, 3 = combustor exit,
##   4 = turbine inlet (TIT), 5 = turbine exhaust / nozzle (EGT).

enum Phase {
	OFF = 0,
	CRANKING = 1,
	LIGHT_OFF = 2,
	ACCELERATING = 3,
	IDLE = 4,
	RUNNING = 5,
	SURGING = 6,
	SHUTTING_DOWN = 7,
	FAILED = 8,
}

enum FailureReason {
	NONE = 0,
	NOT_ASSEMBLED = 1,
	NO_FUEL = 2,
	LEAN_FLAMEOUT = 3,
	RICH_FLAMEOUT = 4,
	HOT_START = 5,
	OVERTEMP_TURBINE = 6,
	COMPRESSOR_SURGE = 7,
	LUBRICATION_FAILURE = 8,
	BEARING_SEIZURE = 9,
	OVERSPEED = 10,
}

var sim_time_s: float = 0.0
var cycle_phase_rad: float = 0.0 # used for strobe-compatible rotor / surge visualization
var preset: int = TurbineParams.RigPreset.STANDARD_T3_BENCH
var assembly_complete: bool = true

var phase: int = Phase.OFF
var running: bool = false
var flame_lit: bool = false
var light_off_progress: float = 0.0
var starter_active: bool = false
var igniter_active: bool = false
var oil_pump_on: bool = true
var failed: bool = false
var failure_reason: int = FailureReason.NONE

# Rotor / spool dynamics
var omega_rad_s: float = 0.0
var rpm: float = 0.0
var n_norm: float = 0.0
var rotor_angle_rad: float = 0.0
var peak_rpm: float = 0.0
var torque_starter_nm: float = 0.0
var torque_turbine_nm: float = 0.0
var torque_comp_nm: float = 0.0
var torque_friction_nm: float = 0.0
var torque_load_nm: float = 0.0

# Station pressures (Pa) & temperatures (K)
var p1_pa: float = SimConstants.ATM_PRESSURE_PA
var p2_pa: float = SimConstants.ATM_PRESSURE_PA
var p4_pa: float = SimConstants.ATM_PRESSURE_PA
var p5_pa: float = SimConstants.ATM_PRESSURE_PA
var pressure_ratio: float = 1.0
var pr_target: float = 1.0
var pr_surge: float = 1.05
var surge_margin: float = 0.25
var peak_pr: float = 1.0

var t1_k: float = SimConstants.AMBIENT_TEMP_K
var t2_k: float = SimConstants.AMBIENT_TEMP_K
var t3_k: float = SimConstants.AMBIENT_TEMP_K
var t4_tit_k: float = SimConstants.AMBIENT_TEMP_K
var t5_egt_k: float = SimConstants.AMBIENT_TEMP_K
var comb_metal_k: float = SimConstants.AMBIENT_TEMP_K
var turb_metal_k: float = SimConstants.AMBIENT_TEMP_K
var peak_tit_k: float = SimConstants.AMBIENT_TEMP_K
var start_peak_tit_k: float = SimConstants.AMBIENT_TEMP_K
var peak_egt_k: float = SimConstants.AMBIENT_TEMP_K

# Mass flow & combustion
var mdot_air_kg_s: float = 0.0
var mdot_comp_eff_kg_s: float = 0.0
var mdot_comb_air_kg_s: float = 0.0
var mdot_fuel_kg_s: float = 0.0
var mdot_turb_kg_s: float = 0.0
var fuel_remaining_kg: float = 0.45
var fuel_valve: float = 0.0
var intake_throttle: float = 1.0
var load_demand: float = 0.0
var afr: float = 999.0
var equivalence_ratio: float = 0.0
var eta_compressor: float = 0.50
var eta_combustor: float = 0.90
var eta_turbine: float = 0.72
var combustion_intensity: float = 0.0

# Compressor instability (Greitzer-inspired surge latch)
var in_surge: bool = false
var surge_intensity: float = 0.0
var surge_phase_rad: float = 0.0
var surge_time_s: float = 0.0
var ever_surged: bool = false
var min_surge_margin: float = 1.0
var overtemp_accum_s: float = 0.0

# Simplified lubrication & bearing representation
var oil_temp_k: float = 301.15
var oil_pressure_kpa: float = 0.0
var oil_flow_norm: float = 0.0
var oil_starved: bool = false
var bearing_temp_k: float = 298.15
var peak_bearing_temp_k: float = 298.15
var bearing_wear: float = 0.0

# Measured output (shaft power + nozzle jet thrust via NozzlePhysics)
var w_comp_w: float = 0.0
var w_turb_w: float = 0.0
var w_load_w: float = 0.0
var shaft_power_kw: float = 0.0
var peak_shaft_power_kw: float = 0.0
var exhaust_vel_m_s: float = 0.0
var exhaust_mach: float = 0.0
var thrust_n: float = 0.0
var thrust_gf: float = 0.0
var peak_thrust_gf: float = 0.0
var show_shock_diamonds: bool = false

# Timers & mission telemetry counters
var run_time_s: float = 0.0
var clean_start_achieved: bool = false
var cruise_time_s: float = 0.0
var load_step_max_delta_rpm: float = 0.0
var load_step_armed: bool = false
var load_step_ref_rpm: float = 0.0
var min_rpm_after_load: float = 0.0
var event_counter: int = 0
var light_off_events: int = 0
var surge_events: int = 0
var fail_events: int = 0

# Oscilloscope traces (PR and TIT normalized + RPM normalized)
const TRACE_LEN: int = 240
var pr_trace: PackedFloat32Array = PackedFloat32Array()
var tit_trace: PackedFloat32Array = PackedFloat32Array()
var rpm_trace: PackedFloat32Array = PackedFloat32Array()
var trace_cursor: int = 0

# Normalized 1D axial gas profiles for cutaway & tracer particles (Stations 1..5)
const PROFILE_CELLS: int = 40
var axial_u_profile: PackedFloat32Array = PackedFloat32Array()
var axial_t_profile: PackedFloat32Array = PackedFloat32Array()
var axial_p_profile: PackedFloat32Array = PackedFloat32Array()

# Cached intake proximity check from player crouch interaction (0 = clear, 1 = close crouch at intake)
var intake_crouch_factor: float = 0.0
var intake_crouch_airflow_delta: float = 0.0


func _init() -> void:
	pr_trace.resize(TRACE_LEN)
	tit_trace.resize(TRACE_LEN)
	rpm_trace.resize(TRACE_LEN)
	axial_u_profile.resize(PROFILE_CELLS)
	axial_t_profile.resize(PROFILE_CELLS)
	axial_p_profile.resize(PROFILE_CELLS)


func duplicate_state() -> TurbineState:
	var c: TurbineState = TurbineState.new()
	c.sim_time_s = sim_time_s
	c.cycle_phase_rad = cycle_phase_rad
	c.preset = preset
	c.assembly_complete = assembly_complete
	c.phase = phase
	c.running = running
	c.flame_lit = flame_lit
	c.light_off_progress = light_off_progress
	c.starter_active = starter_active
	c.igniter_active = igniter_active
	c.oil_pump_on = oil_pump_on
	c.failed = failed
	c.failure_reason = failure_reason
	c.omega_rad_s = omega_rad_s
	c.rpm = rpm
	c.n_norm = n_norm
	c.rotor_angle_rad = rotor_angle_rad
	c.peak_rpm = peak_rpm
	c.torque_starter_nm = torque_starter_nm
	c.torque_turbine_nm = torque_turbine_nm
	c.torque_comp_nm = torque_comp_nm
	c.torque_friction_nm = torque_friction_nm
	c.torque_load_nm = torque_load_nm
	c.p1_pa = p1_pa
	c.p2_pa = p2_pa
	c.p4_pa = p4_pa
	c.p5_pa = p5_pa
	c.pressure_ratio = pressure_ratio
	c.pr_target = pr_target
	c.pr_surge = pr_surge
	c.surge_margin = surge_margin
	c.peak_pr = peak_pr
	c.t1_k = t1_k
	c.t2_k = t2_k
	c.t3_k = t3_k
	c.t4_tit_k = t4_tit_k
	c.t5_egt_k = t5_egt_k
	c.comb_metal_k = comb_metal_k
	c.turb_metal_k = turb_metal_k
	c.peak_tit_k = peak_tit_k
	c.start_peak_tit_k = start_peak_tit_k
	c.peak_egt_k = peak_egt_k
	c.mdot_air_kg_s = mdot_air_kg_s
	c.mdot_comp_eff_kg_s = mdot_comp_eff_kg_s
	c.mdot_comb_air_kg_s = mdot_comb_air_kg_s
	c.mdot_fuel_kg_s = mdot_fuel_kg_s
	c.mdot_turb_kg_s = mdot_turb_kg_s
	c.fuel_remaining_kg = fuel_remaining_kg
	c.fuel_valve = fuel_valve
	c.intake_throttle = intake_throttle
	c.load_demand = load_demand
	c.afr = afr
	c.equivalence_ratio = equivalence_ratio
	c.eta_compressor = eta_compressor
	c.eta_combustor = eta_combustor
	c.eta_turbine = eta_turbine
	c.combustion_intensity = combustion_intensity
	c.in_surge = in_surge
	c.surge_intensity = surge_intensity
	c.surge_phase_rad = surge_phase_rad
	c.surge_time_s = surge_time_s
	c.ever_surged = ever_surged
	c.min_surge_margin = min_surge_margin
	c.overtemp_accum_s = overtemp_accum_s
	c.oil_temp_k = oil_temp_k
	c.oil_pressure_kpa = oil_pressure_kpa
	c.oil_flow_norm = oil_flow_norm
	c.oil_starved = oil_starved
	c.bearing_temp_k = bearing_temp_k
	c.peak_bearing_temp_k = peak_bearing_temp_k
	c.bearing_wear = bearing_wear
	c.w_comp_w = w_comp_w
	c.w_turb_w = w_turb_w
	c.w_load_w = w_load_w
	c.shaft_power_kw = shaft_power_kw
	c.peak_shaft_power_kw = peak_shaft_power_kw
	c.exhaust_vel_m_s = exhaust_vel_m_s
	c.exhaust_mach = exhaust_mach
	c.thrust_n = thrust_n
	c.thrust_gf = thrust_gf
	c.peak_thrust_gf = peak_thrust_gf
	c.show_shock_diamonds = show_shock_diamonds
	c.run_time_s = run_time_s
	c.clean_start_achieved = clean_start_achieved
	c.cruise_time_s = cruise_time_s
	c.load_step_max_delta_rpm = load_step_max_delta_rpm
	c.load_step_armed = load_step_armed
	c.load_step_ref_rpm = load_step_ref_rpm
	c.min_rpm_after_load = min_rpm_after_load
	c.event_counter = event_counter
	c.light_off_events = light_off_events
	c.surge_events = surge_events
	c.fail_events = fail_events
	c.pr_trace = pr_trace.duplicate()
	c.tit_trace = tit_trace.duplicate()
	c.rpm_trace = rpm_trace.duplicate()
	c.trace_cursor = trace_cursor
	c.axial_u_profile = axial_u_profile.duplicate()
	c.axial_t_profile = axial_t_profile.duplicate()
	c.axial_p_profile = axial_p_profile.duplicate()
	c.intake_crouch_factor = intake_crouch_factor
	c.intake_crouch_airflow_delta = intake_crouch_airflow_delta
	return c
