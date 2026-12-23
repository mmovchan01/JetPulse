class_name JamJarState
extends RefCounted

## Single-source-of-truth snapshot read by visuals, cutaway shader, audio, HUD, graphs, and missions.

enum FailureReason {
	NONE = 0,
	NOT_ASSEMBLED = 1,
	NO_FUEL = 2,
	NO_OXYGEN = 3,
	LEAN_MISFIRE = 4,
	RICH_FLOOD = 5,
	FLAMEOUT = 6,
	THERMAL_SHOCK_SHATTER = 7,
	OVERHEAT = 8,
	OVERPRESSURE = 9,
}

enum MixtureState {
	EMPTY = 0,
	TOO_LEAN = 1,
	IGNITABLE = 2,
	OPTIMAL = 3,
	TOO_RICH = 4,
	FLOODED = 5,
}

enum GlassState {
	INTACT = 0,
	STRESSED = 1,
	CRACKED = 2,
	SHATTERED = 3,
}

var time_s: float = 0.0
var cycle_phase_rad: float = 0.0
var cycle_count: int = 0

var vessel_type: int = JamJarParams.VesselType.ALUMINUM_CAN
var lid_preset: int = JamJarParams.LidPreset.STANDARD
var chamber_volume_m3: float = 0.0005
var neck_diameter_m: float = 0.018
var neck_length_m: float = 0.036

var stand_installed: bool = false
var vessel_installed: bool = false
var lid_installed: bool = false
var assembly_complete: bool = false

var throttle: float = 0.0
var igniter_active: bool = false
var spark_flash: float = 0.0

var running: bool = false
var ignited: bool = false
var ever_ignited: bool = false
var failed: bool = false
var failure_reason: int = FailureReason.NONE
var event_code: String = ""

var pressure_pa: float = SimConstants.ATM_PRESSURE_PA
var gauge_pressure_pa: float = 0.0
var gas_temp_k: float = SimConstants.AMBIENT_TEMP_K
var wall_inner_temp_k: float = SimConstants.AMBIENT_TEMP_K
var wall_outer_temp_k: float = SimConstants.AMBIENT_TEMP_K
var wall_temp_limit_k: float = 683.15
var wall_is_brittle_glass: bool = false

var air_mass_kg: float = 0.0
var fuel_mass_kg: float = 0.0
var prod_mass_kg: float = 0.0
var fuel_reserve_kg: float = 0.0
var fuel_charge_kg: float = 0.015
var fuel_level_frac: float = 1.0
var oxygen_fraction: float = SimConstants.O2_MASS_FRAC_AIR
var equivalence_ratio: float = 0.0
var mixture_state: int = MixtureState.EMPTY

var neck_velocity_m_s: float = 0.0
var mass_flow_kg_s: float = 0.0
var thrust_n: float = 0.0
var thrust_gf: float = 0.0
var avg_thrust_gf: float = 0.0
var peak_thrust_gf: float = 0.0

var heat_release_w: float = 0.0
var heat_loss_wall_w: float = 0.0
var soot_level: float = 0.0
var pulse_freq_hz: float = 0.0
var theoretical_freq_hz: float = 0.0
var peak_gauge_pressure_pa: float = 0.0
var max_wall_temp_k: float = SimConstants.AMBIENT_TEMP_K

var stable_run_time_s: float = 0.0
var aluminum_stable_run_s: float = 0.0
var optimal_run_time_s: float = 0.0
var total_run_time_s: float = 0.0
var thrust_hold_5gf_s: float = 0.0
var max_thrust_hold_5gf_s: float = 0.0

var thermal_stress_pa: float = 0.0
var stress_ratio: float = 0.0
var crack_damage: float = 0.0
var crack_count: int = 0
var glass_cracked_ever: bool = false
var shattered: bool = false
var overheated: bool = false
var glass_state: int = GlassState.INTACT

# Normalized [0..1] or [-1..1] fields driven straight into shaders
var cutaway_pressure_norm: float = 0.0
var cutaway_temp_norm: float = 0.0
var cutaway_mixture_norm: float = 0.0
var cutaway_flow_norm: float = 0.0
var wall_heat_norm: float = 0.0
var combustion_intensity: float = 0.0

# Stage 3.5: Acoustic speed, reduced-order nozzle exhaust & flame optics
var acoustic_speed_m_s: float = 343.0
var wave_travel_phase_rad: float = 0.0
var exit_mach: float = 0.0
var exit_velocity_m_s: float = 0.0
var exit_temp_k: float = SimConstants.AMBIENT_TEMP_K
var nozzle_pressure_ratio: float = 1.0
var nozzle_critical_ratio: float = 1.881
var nozzle_mass_flow_kg_s: float = 0.0
var nozzle_is_choked: bool = false
var nozzle_is_supersonic: bool = false
var nozzle_is_underexpanded: bool = false
var show_shock_diamonds: bool = false
var flame_luminance: float = 0.0
var flame_thermal_lum: float = 0.0
var flame_chemi_lum: float = 0.0
var flame_color_r: float = 0.0
var flame_color_g: float = 0.0
var flame_color_b: float = 0.0
var shimmer_strength: float = 0.0
var overpressured: bool = false
var max_gauge_pressure_pa: float = 85000.0

# Audio event edge counters
var crack_event_counter: int = 0
var misfire_event_counter: int = 0
var shatter_event_counter: int = 0
var overheat_event_counter: int = 0


func copy_from(other: JamJarState) -> void:
	time_s = other.time_s
	cycle_phase_rad = other.cycle_phase_rad
	cycle_count = other.cycle_count
	vessel_type = other.vessel_type
	lid_preset = other.lid_preset
	chamber_volume_m3 = other.chamber_volume_m3
	neck_diameter_m = other.neck_diameter_m
	neck_length_m = other.neck_length_m
	stand_installed = other.stand_installed
	vessel_installed = other.vessel_installed
	lid_installed = other.lid_installed
	assembly_complete = other.assembly_complete
	throttle = other.throttle
	igniter_active = other.igniter_active
	spark_flash = other.spark_flash
	running = other.running
	ignited = other.ignited
	ever_ignited = other.ever_ignited
	failed = other.failed
	failure_reason = other.failure_reason
	event_code = other.event_code
	pressure_pa = other.pressure_pa
	gauge_pressure_pa = other.gauge_pressure_pa
	gas_temp_k = other.gas_temp_k
	wall_inner_temp_k = other.wall_inner_temp_k
	wall_outer_temp_k = other.wall_outer_temp_k
	wall_temp_limit_k = other.wall_temp_limit_k
	wall_is_brittle_glass = other.wall_is_brittle_glass
	air_mass_kg = other.air_mass_kg
	fuel_mass_kg = other.fuel_mass_kg
	prod_mass_kg = other.prod_mass_kg
	fuel_reserve_kg = other.fuel_reserve_kg
	fuel_charge_kg = other.fuel_charge_kg
	fuel_level_frac = other.fuel_level_frac
	oxygen_fraction = other.oxygen_fraction
	equivalence_ratio = other.equivalence_ratio
	mixture_state = other.mixture_state
	neck_velocity_m_s = other.neck_velocity_m_s
	mass_flow_kg_s = other.mass_flow_kg_s
	thrust_n = other.thrust_n
	thrust_gf = other.thrust_gf
	avg_thrust_gf = other.avg_thrust_gf
	peak_thrust_gf = other.peak_thrust_gf
	heat_release_w = other.heat_release_w
	heat_loss_wall_w = other.heat_loss_wall_w
	soot_level = other.soot_level
	pulse_freq_hz = other.pulse_freq_hz
	theoretical_freq_hz = other.theoretical_freq_hz
	peak_gauge_pressure_pa = other.peak_gauge_pressure_pa
	max_wall_temp_k = other.max_wall_temp_k
	stable_run_time_s = other.stable_run_time_s
	aluminum_stable_run_s = other.aluminum_stable_run_s
	optimal_run_time_s = other.optimal_run_time_s
	total_run_time_s = other.total_run_time_s
	thrust_hold_5gf_s = other.thrust_hold_5gf_s
	max_thrust_hold_5gf_s = other.max_thrust_hold_5gf_s
	thermal_stress_pa = other.thermal_stress_pa
	stress_ratio = other.stress_ratio
	crack_damage = other.crack_damage
	crack_count = other.crack_count
	glass_cracked_ever = other.glass_cracked_ever
	shattered = other.shattered
	overheated = other.overheated
	glass_state = other.glass_state
	cutaway_pressure_norm = other.cutaway_pressure_norm
	cutaway_temp_norm = other.cutaway_temp_norm
	cutaway_mixture_norm = other.cutaway_mixture_norm
	cutaway_flow_norm = other.cutaway_flow_norm
	wall_heat_norm = other.wall_heat_norm
	combustion_intensity = other.combustion_intensity
	acoustic_speed_m_s = other.acoustic_speed_m_s
	wave_travel_phase_rad = other.wave_travel_phase_rad
	exit_mach = other.exit_mach
	exit_velocity_m_s = other.exit_velocity_m_s
	exit_temp_k = other.exit_temp_k
	nozzle_pressure_ratio = other.nozzle_pressure_ratio
	nozzle_critical_ratio = other.nozzle_critical_ratio
	nozzle_mass_flow_kg_s = other.nozzle_mass_flow_kg_s
	nozzle_is_choked = other.nozzle_is_choked
	nozzle_is_supersonic = other.nozzle_is_supersonic
	nozzle_is_underexpanded = other.nozzle_is_underexpanded
	show_shock_diamonds = other.show_shock_diamonds
	flame_luminance = other.flame_luminance
	flame_thermal_lum = other.flame_thermal_lum
	flame_chemi_lum = other.flame_chemi_lum
	flame_color_r = other.flame_color_r
	flame_color_g = other.flame_color_g
	flame_color_b = other.flame_color_b
	shimmer_strength = other.shimmer_strength
	overpressured = other.overpressured
	max_gauge_pressure_pa = other.max_gauge_pressure_pa
	crack_event_counter = other.crack_event_counter
	misfire_event_counter = other.misfire_event_counter
	shatter_event_counter = other.shatter_event_counter
	overheat_event_counter = other.overheat_event_counter


func duplicate_state() -> JamJarState:
	var copy: JamJarState = JamJarState.new()
	copy.copy_from(self)
	return copy
