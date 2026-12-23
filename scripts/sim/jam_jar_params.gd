class_name JamJarParams
extends RefCounted

## Abstract virtual simulation parameters (SI units) for Level 1 Helmholtz pulsejet.
## All vessel volumes, wall thicknesses, thermal masses, material limits, and hazard notes
## are loaded directly from res://data/vessels.json — zero per-vessel special cases in code.
## Educational model inputs, NOT DIY blueprints.

enum VesselType {
	ALUMINUM_CAN = 0,  # 0.5 L opaque aluminum, ~410 C softening limit
	GLASS_JAR = 1,     # 1.2 L translucent glass, thermal shock shatter
	STEEL_CAN = 2,     # 1.8 L opaque steel, ~900 C limit
	SMALL_TIN_CAN = 3, # 0.25 L thin tinplate, fast heating, higher Hz
	VIRTUAL_20L = 4,   # 20.0 L sandbox-only virtual container, slow thermal mass, overpressure hazard lesson
}

enum LidPreset {
	STANDARD = 0,    # d=18 mm, L=36 mm
	WIDE_THROAT = 1, # d=25 mm, L=30 mm (higher Hz, higher thrust)
	LONG_NECK = 2,   # d=14 mm, L=56 mm (lower Hz)
}

const VESSEL_DATA_PATH: String = "res://data/vessels.json"
static var _vessel_cache: Array[Dictionary] = []

var vessel_type: int = VesselType.ALUMINUM_CAN
var lid_preset: int = LidPreset.STANDARD

var chamber_volume_m3: float = 0.0005
var neck_diameter_m: float = 0.018
var neck_length_m: float = 0.036
var discharge_cd: float = NozzlePhysics.DEFAULT_DISCHARGE_CD

# Data-driven vessel metadata & structural limits (populated from vessels.json)
var vessel_code: String = "ALUMINUM_CAN"
var vessel_label_ru: String = ""
var vessel_short_ru: String = ""
var vessel_hazard_note_ru: String = ""
var vessel_sandbox_only: bool = false
var vessel_color_rgb: Color = Color(0.82, 0.85, 0.89)
var vessel_accent_rgb: Color = Color(0.18, 0.44, 0.72)
var vessel_roughness: float = 0.22
var max_gauge_pressure_pa: float = 85000.0

# Wall thermal/structural properties (loaded per vessel from vessels.json)
var wall_is_brittle_glass: bool = false
var wall_thickness_m: float = 0.00045
var wall_mass_kg: float = 0.032
var wall_cp_j_kg_k: float = 900.0
var wall_k_w_m_k: float = 205.0
var wall_emissivity_out: float = 0.32
var wall_h_out_w_m2_k: float = 18.0
var wall_temp_warn_k: float = 593.15
var wall_temp_limit_k: float = 683.15

# Glass-only biaxial thermal shock constants
var glass_youngs_modulus_pa: float = 70.0e9
var glass_alpha_per_k: float = 8.5e-6
var glass_poisson: float = 0.22
var glass_stress_limit_pa: float = 36.0e6
var glass_geom_stress_factor: float = 1.15

# Initial fuel charge (virtual cartridge mass in kg, 0.0 .. 0.040 kg)
var initial_fuel_reserve_kg: float = 0.015
var ambient_pressure_pa: float = SimConstants.ATM_PRESSURE_PA
var ambient_temp_k: float = SimConstants.AMBIENT_TEMP_K
var rng_seed: int = 1337


func _init() -> void:
	apply_vessel(VesselType.ALUMINUM_CAN)
	apply_lid(LidPreset.STANDARD)


static func get_vessel_catalog() -> Array[Dictionary]:
	if not _vessel_cache.is_empty():
		return _vessel_cache
	if FileAccess.file_exists(VESSEL_DATA_PATH):
		var f: FileAccess = FileAccess.open(VESSEL_DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("vessels"):
				var arr: Variant = (parsed as Dictionary)["vessels"]
				if typeof(arr) == TYPE_ARRAY:
					for item: Variant in arr:
						if typeof(item) == TYPE_DICTIONARY:
							_vessel_cache.append(item)
	return _vessel_cache


static func get_vessel_entry(v_type: int) -> Dictionary:
	var cat: Array[Dictionary] = get_vessel_catalog()
	for entry: Dictionary in cat:
		if int(entry.get("id", -1)) == v_type:
			return entry
	if not cat.is_empty():
		return cat[0]
	return {
		"id": 0, "code": "ALUMINUM_CAN", "label_ru": "Алюминиевая банка (0.5 л)", "short_ru": "Алюминий 0.5 л",
		"sandbox_only": false, "volume_m3": 0.0005, "wall_is_brittle_glass": false,
		"wall_thickness_m": 0.00045, "wall_mass_kg": 0.032, "wall_cp_j_kg_k": 900.0, "wall_k_w_m_k": 205.0,
		"wall_emissivity_out": 0.32, "wall_h_out_w_m2_k": 18.0, "wall_temp_warn_k": 593.15, "wall_temp_limit_k": 683.15,
		"max_gauge_pressure_pa": 85000.0, "color_rgb": [0.82, 0.85, 0.89], "accent_rgb": [0.18, 0.44, 0.72],
		"roughness": 0.22, "hazard_note_ru": "",
	}


func apply_vessel(v_type: int) -> void:
	var entry: Dictionary = get_vessel_entry(v_type)
	vessel_type = int(entry.get("id", VesselType.ALUMINUM_CAN))
	vessel_code = str(entry.get("code", "ALUMINUM_CAN"))
	vessel_label_ru = str(entry.get("label_ru", ""))
	vessel_short_ru = str(entry.get("short_ru", ""))
	vessel_hazard_note_ru = str(entry.get("hazard_note_ru", ""))
	vessel_sandbox_only = bool(entry.get("sandbox_only", false))
	chamber_volume_m3 = float(entry.get("volume_m3", 0.0005))
	wall_is_brittle_glass = bool(entry.get("wall_is_brittle_glass", false))
	wall_thickness_m = float(entry.get("wall_thickness_m", 0.00045))
	wall_mass_kg = float(entry.get("wall_mass_kg", 0.032))
	wall_cp_j_kg_k = float(entry.get("wall_cp_j_kg_k", 900.0))
	wall_k_w_m_k = float(entry.get("wall_k_w_m_k", 205.0))
	wall_emissivity_out = float(entry.get("wall_emissivity_out", 0.32))
	wall_h_out_w_m2_k = float(entry.get("wall_h_out_w_m2_k", 18.0))
	wall_temp_warn_k = float(entry.get("wall_temp_warn_k", 593.15))
	wall_temp_limit_k = float(entry.get("wall_temp_limit_k", 683.15))
	max_gauge_pressure_pa = float(entry.get("max_gauge_pressure_pa", 85000.0))
	vessel_roughness = float(entry.get("roughness", 0.28))

	var cr: Variant = entry.get("color_rgb", [0.8, 0.8, 0.8])
	if typeof(cr) == TYPE_ARRAY and (cr as Array).size() >= 3:
		vessel_color_rgb = Color(float(cr[0]), float(cr[1]), float(cr[2]))
	var ar: Variant = entry.get("accent_rgb", [0.3, 0.5, 0.7])
	if typeof(ar) == TYPE_ARRAY and (ar as Array).size() >= 3:
		vessel_accent_rgb = Color(float(ar[0]), float(ar[1]), float(ar[2]))

	if wall_is_brittle_glass:
		glass_youngs_modulus_pa = float(entry.get("glass_youngs_modulus_pa", 70.0e9))
		glass_alpha_per_k = float(entry.get("glass_alpha_per_k", 8.5e-6))
		glass_poisson = float(entry.get("glass_poisson", 0.22))
		glass_stress_limit_pa = float(entry.get("glass_stress_limit_pa", 36.0e6))
		glass_geom_stress_factor = float(entry.get("glass_geom_stress_factor", 1.15))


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


func get_thermal_mass_j_k() -> float:
	return wall_mass_kg * wall_cp_j_kg_k


func compute_helmholtz_freq_hz(gas_temp_k: float) -> float:
	var speed_of_sound: float = ThermoOptics.acoustic_speed_m_s(maxf(gas_temp_k, 250.0))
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
	copy.discharge_cd = discharge_cd
	copy.vessel_code = vessel_code
	copy.vessel_label_ru = vessel_label_ru
	copy.vessel_short_ru = vessel_short_ru
	copy.vessel_hazard_note_ru = vessel_hazard_note_ru
	copy.vessel_sandbox_only = vessel_sandbox_only
	copy.vessel_color_rgb = vessel_color_rgb
	copy.vessel_accent_rgb = vessel_accent_rgb
	copy.vessel_roughness = vessel_roughness
	copy.max_gauge_pressure_pa = max_gauge_pressure_pa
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
