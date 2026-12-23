class_name JamJarParams
extends RefCounted

## Abstract virtual simulation parameters (SI units) for Level 1 Helmholtz pulsejet.
## Supports 3 distinct vessels (2 opaque metals with different volumes/heat limits + 1 brittle glass)
## and 3 interchangeable neck/lid geometries. Educational model inputs, NOT DIY blueprints.

enum VesselType {
	ALUMINUM_CAN = 0, # Small opaque metal (0.5 L), higher Hz, thermal softening limit ~410 C
	GLASS_JAR = 1,    # Medium translucent glass (1.2 L), visible pulses, thermal shock shatter
	STEEL_CAN = 2,    # Large opaque metal (1.8 L), lower Hz, high heat limit ~900 C
}

enum LidPreset {
	STANDARD = 0,    # d=18 mm, L=36 mm
	WIDE_THROAT = 1, # d=25 mm, L=30 mm (higher Hz, higher thrust)
	LONG_NECK = 2,   # d=14 mm, L=56 mm (lower Hz)
}

var vessel_type: int = VesselType.ALUMINUM_CAN
var lid_preset: int = LidPreset.STANDARD

var chamber_volume_m3: float = 0.0005
var neck_diameter_m: float = 0.018
var neck_length_m: float = 0.036

# Wall thermal/structural properties (updated per vessel type)
var wall_is_brittle_glass: bool = false
var wall_thickness_m: float = 0.00045
var wall_mass_kg: float = 0.032
var wall_cp_j_kg_k: float = 900.0
var wall_k_w_m_k: float = 205.0
var wall_emissivity_out: float = 0.32
var wall_h_out_w_m2_k: float = 18.0
var wall_temp_warn_k: float = 593.15   # ~320 C warning for aluminum
var wall_temp_limit_k: float = 683.15  # ~410 C structural softening limit for thin aluminum

# Glass-only biaxial thermal shock constants
var glass_youngs_modulus_pa: float = 70.0e9
var glass_alpha_per_k: float = 8.5e-6
var glass_poisson: float = 0.22
var glass_stress_limit_pa: float = 36.0e6
var glass_geom_stress_factor: float = 1.15

# Initial fuel charge (virtual cartridge mass in kg, 0.002 .. 0.025 kg)
var initial_fuel_reserve_kg: float = 0.015
var ambient_pressure_pa: float = SimConstants.ATM_PRESSURE_PA
var ambient_temp_k: float = SimConstants.AMBIENT_TEMP_K
var rng_seed: int = 1337


func _init() -> void:
	apply_vessel(VesselType.ALUMINUM_CAN)
	apply_lid(LidPreset.STANDARD)


func apply_vessel(v_type: int) -> void:
	vessel_type = v_type
	match v_type:
		VesselType.ALUMINUM_CAN:
			chamber_volume_m3 = 0.0005
			wall_is_brittle_glass = false
			wall_thickness_m = 0.00045
			wall_mass_kg = 0.032
			wall_cp_j_kg_k = 900.0
			wall_k_w_m_k = 205.0
			wall_emissivity_out = 0.32
			wall_h_out_w_m2_k = 18.0
			wall_temp_warn_k = 593.15  # 320 C
			wall_temp_limit_k = 683.15 # 410 C (thin aluminum softening/deformation)
		VesselType.GLASS_JAR:
			chamber_volume_m3 = 0.0012
			wall_is_brittle_glass = true
			wall_thickness_m = 0.0040
			wall_mass_kg = 0.24
			wall_cp_j_kg_k = 840.0
			wall_k_w_m_k = 0.92
			wall_emissivity_out = 0.90
			wall_h_out_w_m2_k = 10.0
			wall_temp_warn_k = 423.15
			wall_temp_limit_k = 1400.0 # Fails by thermal shock long before softening
		VesselType.STEEL_CAN:
			chamber_volume_m3 = 0.0018
			wall_is_brittle_glass = false
			wall_thickness_m = 0.00090
			wall_mass_kg = 0.14
			wall_cp_j_kg_k = 500.0
			wall_k_w_m_k = 45.0
			wall_emissivity_out = 0.62
			wall_h_out_w_m2_k = 14.0
			wall_temp_warn_k = 923.15  # 650 C
			wall_temp_limit_k = 1173.15 # 900 C (warp/oxidation overheat limit)
		_:
			apply_vessel(VesselType.GLASS_JAR)


func apply_lid(l_preset: int) -> void:
	lid_preset = l_preset
	match l_preset:
		LidPreset.STANDARD:
			neck_diameter_m = 0.018
			neck_length_m = 0.036
		LidPreset.WIDE_THROAT:
			neck_diameter_m = 0.025
			neck_length_m = 0.030
		LidPreset.LONG_NECK:
			neck_diameter_m = 0.014
			neck_length_m = 0.056
		_:
			neck_diameter_m = 0.018
			neck_length_m = 0.036


func get_neck_area_m2() -> float:
	var radius: float = neck_diameter_m * 0.5
	return PI * radius * radius


func get_effective_neck_length_m() -> float:
	return neck_length_m + 0.85 * neck_diameter_m


func get_wall_area_m2() -> float:
	return 4.8 * pow(maxf(chamber_volume_m3, 1.0e-5), 2.0 / 3.0)


func compute_helmholtz_freq_hz(gas_temp_k: float) -> float:
	var temp: float = maxf(gas_temp_k, 250.0)
	var speed_of_sound: float = sqrt(SimConstants.GAMMA_AIR * SimConstants.R_AIR * temp)
	var area: float = get_neck_area_m2()
	var l_eff: float = maxf(get_effective_neck_length_m(), 0.005)
	return (speed_of_sound / TAU) * sqrt(area / maxf(chamber_volume_m3 * l_eff, 1.0e-12))


func duplicate_params() -> JamJarParams:
	var copy: JamJarParams = JamJarParams.new()
	copy.vessel_type = vessel_type
	copy.lid_preset = lid_preset
	copy.chamber_volume_m3 = chamber_volume_m3
	copy.neck_diameter_m = neck_diameter_m
	copy.neck_length_m = neck_length_m
	copy.wall_is_brittle_glass = wall_is_brittle_glass
	copy.wall_thickness_m = wall_thickness_m
	copy.wall_mass_kg = wall_mass_kg
	copy.wall_cp_j_kg_k = wall_cp_j_kg_k
	copy.wall_k_w_m_k = wall_k_w_m_k
	copy.wall_emissivity_out = wall_emissivity_out
	copy.wall_h_out_w_m2_k = wall_h_out_w_m2_k
	copy.wall_temp_warn_k = wall_temp_warn_k
	copy.wall_temp_limit_k = wall_temp_limit_k
	copy.glass_youngs_modulus_pa = glass_youngs_modulus_pa
	copy.glass_alpha_per_k = glass_alpha_per_k
	copy.glass_poisson = glass_poisson
	copy.glass_stress_limit_pa = glass_stress_limit_pa
	copy.glass_geom_stress_factor = glass_geom_stress_factor
	copy.initial_fuel_reserve_kg = initial_fuel_reserve_kg
	copy.ambient_pressure_pa = ambient_pressure_pa
	copy.ambient_temp_k = ambient_temp_k
	copy.rng_seed = rng_seed
	return copy
