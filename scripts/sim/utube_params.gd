class_name UTubeParams
extends RefCounted

## Physical SI configuration for Level 2: Valveless U-Tube Pulsejet (Lockwood-Hiller style).
## Material/variant limits, wall masses, thermal capacities, and lengths are loaded directly
## from res://data/utube_vessels.json — zero per-variant special cases in code.
## Educational reduced-order 1D acoustic model — NOT a real-world engineering blueprint.

enum MaterialType {
	STAINLESS_STEEL = 0,
	MILD_STEEL = 1,
	THIN_ALUMINUM = 2,
	SMALL_TIN_CAN = 3,
	VIRTUAL_20L = 4,
}

enum LengthPreset {
	SHORT = 0,
	STANDARD = 1,
	LONG = 2,
}

const CELL_COUNT: int = 20
const SUBSTEPS_PER_DT: int = 4
const VARIANT_DATA_PATH: String = "res://data/utube_vessels.json"
const REF_THERMAL_MASS_J_K: float = 360.0 # Normalizes wall heat rate cleanly from data-driven C = m*cp

static var _variant_cache: Array[Dictionary] = []

var material_type: int = MaterialType.STAINLESS_STEEL
var length_preset: int = LengthPreset.STANDARD
var variant_code: String = "STAINLESS_STEEL"
var variant_label_ru: String = ""
var variant_short_ru: String = ""
var variant_hazard_note_ru: String = ""
var variant_sandbox_only: bool = false
var variant_color_rgb: Color = Color(0.38, 0.40, 0.44)
var variant_roughness: float = 0.24

var total_length_m: float = 1.15
var area_ratio: float = 0.62
var tail_diameter_m: float = 0.044
var comb_diameter_m: float = 0.072
var chamber_volume_m3: float = 0.0022
var wall_thickness_m: float = 0.0014
var wall_mass_kg: float = 0.85
var wall_cp_j_kg_k: float = 500.0
var wall_temp_limit_k: float = 1193.15
var max_gauge_pressure_pa: float = 110000.0
var wall_heat_rate_mult: float = 0.85
var discharge_cd: float = NozzlePhysics.DEFAULT_DISCHARGE_CD

var ambient_pressure_pa: float = SimConstants.ATM_PRESSURE_PA
var ambient_temp_k: float = SimConstants.AMBIENT_TEMP_K
var initial_fuel_reserve_kg: float = 0.032
var rng_seed: int = 2042

# Flammability & stability window (distinct & slightly narrower than Level 1 jam jar!)
var phi_lean_limit: float = 0.65
var phi_rich_limit: float = 2.25


func _init() -> void:
	apply_material_preset(MaterialType.STAINLESS_STEEL)
	apply_length_preset(LengthPreset.STANDARD)


static func get_variant_catalog() -> Array[Dictionary]:
	if not _variant_cache.is_empty():
		return _variant_cache
	if FileAccess.file_exists(VARIANT_DATA_PATH):
		var f: FileAccess = FileAccess.open(VARIANT_DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("variants"):
				var arr: Variant = (parsed as Dictionary)["variants"]
				if typeof(arr) == TYPE_ARRAY:
					for item: Variant in arr:
						if typeof(item) == TYPE_DICTIONARY:
							_variant_cache.append(item)
	return _variant_cache


static func get_variant_entry(m_type: int) -> Dictionary:
	var cat: Array[Dictionary] = get_variant_catalog()
	for entry: Dictionary in cat:
		if int(entry.get("id", -1)) == m_type:
			return entry
	if not cat.is_empty():
		return cat[0]
	return {
		"id": 0, "code": "STAINLESS_STEEL", "label_ru": "Нержавеющая сталь (~920 °C)", "short_ru": "Нержавейка",
		"sandbox_only": false, "nominal_length_m": 1.15, "comb_diameter_m": 0.072, "chamber_volume_m3": 0.0022,
		"wall_thickness_m": 0.0014, "wall_mass_kg": 0.85, "wall_cp_j_kg_k": 500.0, "wall_temp_limit_k": 1193.15,
		"max_gauge_pressure_pa": 110000.0, "color_rgb": [0.38, 0.40, 0.44], "roughness": 0.24, "hazard_note_ru": "",
	}


func apply_material_preset(m_type: int) -> void:
	var entry: Dictionary = get_variant_entry(m_type)
	material_type = int(entry.get("id", MaterialType.STAINLESS_STEEL))
	variant_code = str(entry.get("code", "STAINLESS_STEEL"))
	variant_label_ru = str(entry.get("label_ru", ""))
	variant_short_ru = str(entry.get("short_ru", ""))
	variant_hazard_note_ru = str(entry.get("hazard_note_ru", ""))
	variant_sandbox_only = bool(entry.get("sandbox_only", false))
	variant_roughness = float(entry.get("roughness", 0.28))

	var cr: Variant = entry.get("color_rgb", [0.38, 0.40, 0.44])
	if typeof(cr) == TYPE_ARRAY and (cr as Array).size() >= 3:
		variant_color_rgb = Color(float(cr[0]), float(cr[1]), float(cr[2]))

	wall_thickness_m = float(entry.get("wall_thickness_m", 0.0014))
	wall_mass_kg = float(entry.get("wall_mass_kg", 0.85))
	wall_cp_j_kg_k = float(entry.get("wall_cp_j_kg_k", 500.0))
	wall_temp_limit_k = float(entry.get("wall_temp_limit_k", 1193.15))
	max_gauge_pressure_pa = float(entry.get("max_gauge_pressure_pa", 110000.0))
	chamber_volume_m3 = float(entry.get("chamber_volume_m3", 0.0022))
	comb_diameter_m = float(entry.get("comb_diameter_m", 0.072))
	var nom_l: float = float(entry.get("nominal_length_m", 1.15))
	total_length_m = nom_l
	if total_length_m < 0.96:
		length_preset = LengthPreset.SHORT
	elif total_length_m > 1.34:
		length_preset = LengthPreset.LONG
	else:
		length_preset = LengthPreset.STANDARD

	# Thermal response rate derived directly from data-driven thermal mass (m * cp)
	var c_therm: float = maxf(wall_mass_kg * wall_cp_j_kg_k, 15.0)
	wall_heat_rate_mult = clampf(REF_THERMAL_MASS_J_K / c_therm, 0.18, 3.2)


func apply_length_preset(preset: int) -> void:
	length_preset = clampi(preset, 0, 2)
	match length_preset:
		LengthPreset.SHORT:
			total_length_m = 0.85
		LengthPreset.STANDARD:
			total_length_m = 1.15
		LengthPreset.LONG:
			total_length_m = 1.55


func set_custom_geometry(length_m: float, ratio: float, comb_diam_m: float) -> void:
	total_length_m = clampf(length_m, 0.72, 1.80)
	area_ratio = clampf(ratio, 0.36, 1.05)
	comb_diameter_m = clampf(comb_diam_m, 0.052, 0.145)
	if total_length_m < 0.96:
		length_preset = LengthPreset.SHORT
	elif total_length_m > 1.34:
		length_preset = LengthPreset.LONG
	else:
		length_preset = LengthPreset.STANDARD


func get_intake_diameter_m() -> float:
	return tail_diameter_m * sqrt(maxf(0.25, area_ratio))


func get_effective_length_m() -> float:
	var r_in: float = get_intake_diameter_m() * 0.5
	var r_out: float = tail_diameter_m * 0.5
	return total_length_m + 0.60 * (r_in + r_out)


func get_thermal_mass_j_k() -> float:
	return wall_mass_kg * wall_cp_j_kg_k


func compute_theoretical_freq_hz(avg_gas_temp_k: float) -> float:
	# Half-wave (lambda/2) open-open organ-pipe fundamental: f = c / (2 * L_eff)
	var c: float = ThermoOptics.acoustic_speed_m_s(clampf(avg_gas_temp_k, 250.0, 1400.0), 1.36)
	return c / (2.0 * maxf(0.2, get_effective_length_m()))


func duplicate_params() -> UTubeParams:
	var p: UTubeParams = UTubeParams.new()
	p.material_type = material_type
	p.length_preset = length_preset
	p.variant_code = variant_code
	p.variant_label_ru = variant_label_ru
	p.variant_short_ru = variant_short_ru
	p.variant_hazard_note_ru = variant_hazard_note_ru
	p.variant_sandbox_only = variant_sandbox_only
	p.variant_color_rgb = variant_color_rgb
	p.variant_roughness = variant_roughness
	p.total_length_m = total_length_m
	p.area_ratio = area_ratio
	p.tail_diameter_m = tail_diameter_m
	p.comb_diameter_m = comb_diameter_m
	p.chamber_volume_m3 = chamber_volume_m3
	p.wall_thickness_m = wall_thickness_m
	p.wall_mass_kg = wall_mass_kg
	p.wall_cp_j_kg_k = wall_cp_j_kg_k
	p.wall_temp_limit_k = wall_temp_limit_k
	p.max_gauge_pressure_pa = max_gauge_pressure_pa
	p.wall_heat_rate_mult = wall_heat_rate_mult
	p.discharge_cd = discharge_cd
	p.ambient_pressure_pa = ambient_pressure_pa
	p.ambient_temp_k = ambient_temp_k
	p.initial_fuel_reserve_kg = initial_fuel_reserve_kg
	p.rng_seed = rng_seed
	p.phi_lean_limit = phi_lean_limit
	p.phi_rich_limit = phi_rich_limit
	return p
