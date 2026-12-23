class_name UTubeState
extends RefCounted

## Single-source-of-truth snapshot for Level 2 Lockwood-Hiller valveless U-tube pulsejet.
## Exposes live 1D standing-wave arrays (p_profile, t_profile, u_profile) for cutaway shader
## and HUD telemetry — strictly derived from UTubeSim PDE cells.

enum FailureReason {
	NONE = 0,
	NOT_ASSEMBLED = 1,
	NO_FUEL = 2,
	LEAN_MISFIRE = 3,
	RICH_FLOOD = 4,
	FLAMEOUT = 5,
	OVERHEAT = 6,
	ACOUSTIC_STALL = 7,
	OVERPRESSURE = 8,
}

enum MixtureState {
	EMPTY = 0,
	TOO_LEAN = 1,
	IGNITABLE = 2,
	OPTIMAL = 3,
	TOO_RICH = 4,
	FLOODED = 5,
}

var time_s: float = 0.0
var material_type: int = UTubeParams.MaterialType.STAINLESS_STEEL
var length_preset: int = UTubeParams.LengthPreset.STANDARD
var total_length_m: float = 1.15
var area_ratio: float = 0.62
var comb_diameter_m: float = 0.072
var wall_temp_limit_k: float = 1193.15

# 3-part physical assembly: cradle stand, U-tube duct, fuel/spark manifold
var stand_installed: bool = true
var tube_installed: bool = true
var manifold_installed: bool = true
var assembly_complete: bool = true

var throttle: float = 0.0
var igniter_active: bool = false
var ignited: bool = false
var running: bool = false
var failed: bool = false
var overheated: bool = false
var acoustic_stalled: bool = false
var failure_reason: int = FailureReason.NONE
var event_code: String = ""

var equivalence_ratio: float = 0.0
var mixture_state: int = MixtureState.EMPTY
var fuel_charge_kg: float = 0.032
var fuel_reserve_kg: float = 0.032
var fuel_level_frac: float = 1.0
var soot_level: float = 0.0

var pulse_freq_hz: float = 0.0
var theoretical_freq_hz: float = 144.0
var cycle_count: int = 0
var cycle_phase_rad: float = 0.0
var combustion_intensity: float = 0.0
var spark_flash: float = 0.0

# Key acoustic & flow probes (bend antinode vs open-end nodes!)
var p_bend_pa: float = 0.0
var p_intake_end_pa: float = 0.0
var p_tail_end_pa: float = 0.0
var p_bend_amp_pa: float = 0.0
var p_end_amp_pa: float = 0.0
var u_intake_m_s: float = 0.0       # negative = reverse jet discharging thrust!
var u_tail_m_s: float = 0.0         # positive = forward-directed rearward exhaust jet!

# Dual open-end thrust (both open ends face rearward -> additive thrust!)
var inst_thrust_gf: float = 0.0
var avg_thrust_gf: float = 0.0
var peak_thrust_gf: float = 0.0
var intake_thrust_gf: float = 0.0
var tail_thrust_gf: float = 0.0

# Axial wall thermal profile
var bend_temp_k: float = SimConstants.AMBIENT_TEMP_K
var intake_temp_k: float = SimConstants.AMBIENT_TEMP_K
var tail_temp_k: float = SimConstants.AMBIENT_TEMP_K
var max_wall_temp_k: float = SimConstants.AMBIENT_TEMP_K
var wall_heat_norm: float = 0.0

# Mission/progress accumulators
var stable_run_s: float = 0.0
var thrust_hold_35gf_s: float = 0.0
var short_run_s: float = 0.0
var long_run_s: float = 0.0

# Edge event counters for audio & evaluator
var misfire_event_counter: int = 0
var overheat_event_counter: int = 0
var stall_event_counter: int = 0

# Normalized 1D fields along U-tube centerline (size = UTubeParams.CELL_COUNT)
var p_profile: PackedFloat32Array = PackedFloat32Array()
var t_profile: PackedFloat32Array = PackedFloat32Array()
var u_profile: PackedFloat32Array = PackedFloat32Array()

# Stage 3.5: Acoustic wave speed, nozzle exhaust model & flame optics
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
var overpressured: bool = false
var max_gauge_pressure_pa: float = 110000.0


func _init() -> void:
	p_profile.resize(UTubeParams.CELL_COUNT)
	t_profile.resize(UTubeParams.CELL_COUNT)
	u_profile.resize(UTubeParams.CELL_COUNT)


func duplicate_state() -> UTubeState:
	var c: UTubeState = UTubeState.new()
	c.time_s = time_s
	c.material_type = material_type
	c.length_preset = length_preset
	c.total_length_m = total_length_m
	c.area_ratio = area_ratio
	c.comb_diameter_m = comb_diameter_m
	c.wall_temp_limit_k = wall_temp_limit_k
	c.stand_installed = stand_installed
	c.tube_installed = tube_installed
	c.manifold_installed = manifold_installed
	c.assembly_complete = assembly_complete
	c.throttle = throttle
	c.igniter_active = igniter_active
	c.ignited = ignited
	c.running = running
	c.failed = failed
	c.overheated = overheated
	c.acoustic_stalled = acoustic_stalled
	c.failure_reason = failure_reason
	c.event_code = event_code
	c.equivalence_ratio = equivalence_ratio
	c.mixture_state = mixture_state
	c.fuel_charge_kg = fuel_charge_kg
	c.fuel_reserve_kg = fuel_reserve_kg
	c.fuel_level_frac = fuel_level_frac
	c.soot_level = soot_level
	c.pulse_freq_hz = pulse_freq_hz
	c.theoretical_freq_hz = theoretical_freq_hz
	c.cycle_count = cycle_count
	c.cycle_phase_rad = cycle_phase_rad
	c.combustion_intensity = combustion_intensity
	c.spark_flash = spark_flash
	c.p_bend_pa = p_bend_pa
	c.p_intake_end_pa = p_intake_end_pa
	c.p_tail_end_pa = p_tail_end_pa
	c.p_bend_amp_pa = p_bend_amp_pa
	c.p_end_amp_pa = p_end_amp_pa
	c.u_intake_m_s = u_intake_m_s
	c.u_tail_m_s = u_tail_m_s
	c.inst_thrust_gf = inst_thrust_gf
	c.avg_thrust_gf = avg_thrust_gf
	c.peak_thrust_gf = peak_thrust_gf
	c.intake_thrust_gf = intake_thrust_gf
	c.tail_thrust_gf = tail_thrust_gf
	c.bend_temp_k = bend_temp_k
	c.intake_temp_k = intake_temp_k
	c.tail_temp_k = tail_temp_k
	c.max_wall_temp_k = max_wall_temp_k
	c.wall_heat_norm = wall_heat_norm
	c.stable_run_s = stable_run_s
	c.thrust_hold_35gf_s = thrust_hold_35gf_s
	c.short_run_s = short_run_s
	c.long_run_s = long_run_s
	c.misfire_event_counter = misfire_event_counter
	c.overheat_event_counter = overheat_event_counter
	c.stall_event_counter = stall_event_counter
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
	c.overpressured = overpressured
	c.max_gauge_pressure_pa = max_gauge_pressure_pa
	return c
