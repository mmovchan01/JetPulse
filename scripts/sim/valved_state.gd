class_name ValvedState
extends RefCounted

## Single-source-of-truth snapshot for Level 3: Valved Reed Pulsejet.
## Holds live reed-valve FSI dynamics (position, velocity, leakage, heating, wear, fatigue,
## flutter, reverse flow), 1D quarter-wave tube arrays, nozzle optics, and failure flags.

enum FailureReason {
	NONE = 0,
	NOT_ASSEMBLED = 1,
	NO_FUEL = 2,
	LEAN_MISFIRE = 3,
	RICH_FLOOD = 4,
	FLAMEOUT = 5,
	VALVE_FATIGUE_FRACTURE = 6,
	VALVE_OVERHEAT_WARP = 7,
	VALVE_STUCK_OR_BROKEN = 8,
	BODY_OVERHEAT = 9,
	OVERPRESSURE = 10,
}

enum MixtureState {
	EMPTY = 0,
	TOO_LEAN = 1,
	IGNITABLE = 2,
	OPTIMAL = 3,
	TOO_RICH = 4,
	FLOODED = 5,
}

enum ValveCondition {
	INTACT = 0,
	WORN = 1,
	CRACKED = 2,
	WARPED = 3,
	FRACTURED = 4,
}

var time_s: float = 0.0
var valve_preset: int = ValvedParams.ValvePreset.SPRING_STEEL_NEW
var length_preset: int = ValvedParams.LengthPreset.STANDARD
var total_length_m: float = 0.86

# 4-part physical assembly: frame stand, reed valve cassette, combustor/tailpipe body, manifold
var stand_installed: bool = true
var valve_installed: bool = true
var tube_installed: bool = true
var manifold_installed: bool = true
var assembly_complete: bool = true

var throttle: float = 0.0
var igniter_active: bool = false
var ignited: bool = false
var running: bool = false
var failed: bool = false
var valve_broken: bool = false
var valve_warped: bool = false
var body_overheated: bool = false
var overpressured: bool = false
var failure_reason: int = FailureReason.NONE
var event_code: String = ""

var equivalence_ratio: float = 0.0
var mixture_state: int = MixtureState.EMPTY
var fuel_charge_kg: float = 0.036
var fuel_reserve_kg: float = 0.036
var fuel_level_frac: float = 1.0
var soot_level: float = 0.0

# --- Dynamic pressure-coupled reed-valve state (NO predetermined sine frequency!) ---
var valve_pos_m: float = 0.0
var valve_vel_m_s: float = 0.0
var valve_open_frac: float = 0.0        # [0..1] live lift / max_lift
var valve_dp_pa: float = 0.0            # P_atm - P_chamber (+ opens valve, - slams shut!)
var valve_effective_area_m2: float = 0.0
var valve_leak_area_m2: float = 0.0
var valve_leak_gap_mm: float = 0.0
var valve_flow_m_s: float = 0.0         # + forward intake air, - REVERSE combustion blowback!
var valve_mdot_kg_s: float = 0.0        # signed mass flow through valve cage
var reverse_flow_m_s: float = 0.0       # magnitude >= 0 when gas flows backward
var reverse_leak_frac: float = 0.0      # EMA share of total mass flux leaking backward [0..1]
var reverse_puff_intensity: float = 0.0 # live instantaneous backflow plume [0..1]

var valve_temp_k: float = SimConstants.AMBIENT_TEMP_K
var valve_peak_temp_k: float = SimConstants.AMBIENT_TEMP_K
var valve_heat_norm: float = 0.0
var valve_wear: float = 0.0             # [0..1] permanent seat/preload degradation
var valve_fatigue: float = 0.0          # [0..1] cumulative cyclic bending damage (1.0 -> snap!)
var valve_condition: int = ValveCondition.INTACT
var valve_impact_count: int = 0
var valve_impact_norm: float = 0.0      # [0..1] recent closing slam energy for audio clatter
var valve_flutter_norm: float = 0.0     # [0..1] high-frequency chatter/bounce energy
var valve_natural_hz: float = 50.0
var petal_damage: PackedFloat32Array = PackedFloat32Array() # 4 petals [0=ok .. 1=snapped]

# Acoustic & combustion telemetry
var pulse_freq_hz: float = 0.0
var theoretical_freq_hz: float = 100.0
var cycle_count: int = 0
var cycle_phase_rad: float = 0.0
var combustion_intensity: float = 0.0
var spark_flash: float = 0.0

var p_valve_pa: float = 0.0             # antinode at reed valve face!
var p_tail_end_pa: float = 0.0          # node at open tailpipe exit
var p_valve_amp_pa: float = 0.0
var p_tail_amp_pa: float = 0.0
var u_tail_m_s: float = 0.0

var inst_thrust_gf: float = 0.0
var avg_thrust_gf: float = 0.0
var peak_thrust_gf: float = 0.0

var comb_temp_k: float = SimConstants.AMBIENT_TEMP_K
var tail_temp_k: float = SimConstants.AMBIENT_TEMP_K
var max_wall_temp_k: float = SimConstants.AMBIENT_TEMP_K
var wall_heat_norm: float = 0.0

# Mission accumulators
var stable_run_s: float = 0.0
var current_valve_run_s: float = 0.0
var damage_run_s: float = 0.0

# Edge event counters for audio & mission evaluator
var misfire_event_counter: int = 0
var valve_crack_event_counter: int = 0
var valve_fail_event_counter: int = 0
var overheat_event_counter: int = 0

# Normalized 1D centerline profiles (size = ValvedParams.CELL_COUNT)
var p_profile: PackedFloat32Array = PackedFloat32Array()
var t_profile: PackedFloat32Array = PackedFloat32Array()
var u_profile: PackedFloat32Array = PackedFloat32Array()

# Optics & nozzle outputs (shared with Stage 3.5 visual stack)
var acoustic_speed_m_s: float = 343.0
var wave_travel_phase_rad: float = 0.0
var mass_flow_kg_s: float = 0.0
var exit_mach: float = 0.0
var exit_velocity_m_s: float = 0.0
var exit_temp_k: float = SimConstants.AMBIENT_TEMP_K
var nozzle_pressure_ratio: float = 1.0
var nozzle_critical_ratio: float = 1.869
var nozzle_is_choked: bool = false
var show_shock_diamonds: bool = false
var flame_luminance: float = 0.0
var flame_thermal_lum: float = 0.0
var flame_chemi_lum: float = 0.0
var flame_color_r: float = 0.0
var flame_color_g: float = 0.0
var flame_color_b: float = 0.0
var shimmer_strength: float = 0.0
var max_gauge_pressure_pa: float = 95000.0


func _init() -> void:
	petal_damage.resize(4)
	p_profile.resize(ValvedParams.CELL_COUNT)
	t_profile.resize(ValvedParams.CELL_COUNT)
	u_profile.resize(ValvedParams.CELL_COUNT)


func is_valve_damaged() -> bool:
	return valve_wear >= 0.35 or valve_fatigue >= 0.45 or valve_broken or valve_warped or valve_leak_gap_mm >= 0.45


func duplicate_state() -> ValvedState:
	var c: ValvedState = ValvedState.new()
	c.time_s = time_s
	c.valve_preset = valve_preset
	c.length_preset = length_preset
	c.total_length_m = total_length_m
	c.stand_installed = stand_installed
	c.valve_installed = valve_installed
	c.tube_installed = tube_installed
	c.manifold_installed = manifold_installed
	c.assembly_complete = assembly_complete
	c.throttle = throttle
	c.igniter_active = igniter_active
	c.ignited = ignited
	c.running = running
	c.failed = failed
	c.valve_broken = valve_broken
	c.valve_warped = valve_warped
	c.body_overheated = body_overheated
	c.overpressured = overpressured
	c.failure_reason = failure_reason
	c.event_code = event_code
	c.equivalence_ratio = equivalence_ratio
	c.mixture_state = mixture_state
	c.fuel_charge_kg = fuel_charge_kg
	c.fuel_reserve_kg = fuel_reserve_kg
	c.fuel_level_frac = fuel_level_frac
	c.soot_level = soot_level
	c.valve_pos_m = valve_pos_m
	c.valve_vel_m_s = valve_vel_m_s
	c.valve_open_frac = valve_open_frac
	c.valve_dp_pa = valve_dp_pa
	c.valve_effective_area_m2 = valve_effective_area_m2
	c.valve_leak_area_m2 = valve_leak_area_m2
	c.valve_leak_gap_mm = valve_leak_gap_mm
	c.valve_flow_m_s = valve_flow_m_s
	c.valve_mdot_kg_s = valve_mdot_kg_s
	c.reverse_flow_m_s = reverse_flow_m_s
	c.reverse_leak_frac = reverse_leak_frac
	c.reverse_puff_intensity = reverse_puff_intensity
	c.valve_temp_k = valve_temp_k
	c.valve_peak_temp_k = valve_peak_temp_k
	c.valve_heat_norm = valve_heat_norm
	c.valve_wear = valve_wear
	c.valve_fatigue = valve_fatigue
	c.valve_condition = valve_condition
	c.valve_impact_count = valve_impact_count
	c.valve_impact_norm = valve_impact_norm
	c.valve_flutter_norm = valve_flutter_norm
	c.valve_natural_hz = valve_natural_hz
	c.petal_damage = petal_damage.duplicate()
	c.pulse_freq_hz = pulse_freq_hz
	c.theoretical_freq_hz = theoretical_freq_hz
	c.cycle_count = cycle_count
	c.cycle_phase_rad = cycle_phase_rad
	c.combustion_intensity = combustion_intensity
	c.spark_flash = spark_flash
	c.p_valve_pa = p_valve_pa
	c.p_tail_end_pa = p_tail_end_pa
	c.p_valve_amp_pa = p_valve_amp_pa
	c.p_tail_amp_pa = p_tail_amp_pa
	c.u_tail_m_s = u_tail_m_s
	c.inst_thrust_gf = inst_thrust_gf
	c.avg_thrust_gf = avg_thrust_gf
	c.peak_thrust_gf = peak_thrust_gf
	c.comb_temp_k = comb_temp_k
	c.tail_temp_k = tail_temp_k
	c.max_wall_temp_k = max_wall_temp_k
	c.wall_heat_norm = wall_heat_norm
	c.stable_run_s = stable_run_s
	c.current_valve_run_s = current_valve_run_s
	c.damage_run_s = damage_run_s
	c.misfire_event_counter = misfire_event_counter
	c.valve_crack_event_counter = valve_crack_event_counter
	c.valve_fail_event_counter = valve_fail_event_counter
	c.overheat_event_counter = overheat_event_counter
	c.p_profile = p_profile.duplicate()
	c.t_profile = t_profile.duplicate()
	c.u_profile = u_profile.duplicate()
	c.acoustic_speed_m_s = acoustic_speed_m_s
	c.wave_travel_phase_rad = wave_travel_phase_rad
	c.mass_flow_kg_s = mass_flow_kg_s
	c.exit_mach = exit_mach
	c.exit_velocity_m_s = exit_velocity_m_s
	c.exit_temp_k = exit_temp_k
	c.nozzle_pressure_ratio = nozzle_pressure_ratio
	c.nozzle_critical_ratio = nozzle_critical_ratio
	c.nozzle_is_choked = nozzle_is_choked
	c.show_shock_diamonds = show_shock_diamonds
	c.flame_luminance = flame_luminance
	c.flame_thermal_lum = flame_thermal_lum
	c.flame_chemi_lum = flame_chemi_lum
	c.flame_color_r = flame_color_r
	c.flame_color_g = flame_color_g
	c.flame_color_b = flame_color_b
	c.shimmer_strength = shimmer_strength
	c.max_gauge_pressure_pa = max_gauge_pressure_pa
	return c
