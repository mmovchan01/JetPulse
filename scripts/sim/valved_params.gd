class_name ValvedParams
extends RefCounted

## Physical SI configuration for Level 3: Valved Reed Pulsejet.
## Loads valve material/damage presets from res://data/valved_presets.json (zero hardcoded branches).
## Educational reduced-order coupled FSI + 1D acoustic model — NOT a real-world blueprint.

enum ValvePreset {
	SPRING_STEEL_NEW = 0,
	SPRING_STEEL_WORN = 1,
	TITANIUM_ALLOY = 2,
	THIN_SHIM_FRAGILE = 3,
}

enum LengthPreset {
	SHORT = 0,
	STANDARD = 1,
	LONG = 2,
}

const CELL_COUNT: int = 18
const SUBSTEPS_PER_DT: int = 4
const PRESET_DATA_PATH: String = "res://data/valved_presets.json"

static var _preset_cache: Array[Dictionary] = []

var valve_preset: int = ValvePreset.SPRING_STEEL_NEW
var valve_code: String = "SPRING_STEEL_NEW"
var valve_label_ru: String = ""
var valve_short_ru: String = ""
var valve_desc_ru: String = ""
var valve_color_rgb: Color = Color(0.72, 0.74, 0.78)
var valve_roughness: float = 0.24

# Reed-valve physical 1-DOF parameters (per equivalent bank of 4 petals)
var reed_thickness_mm: float = 0.22
var reed_mass_kg: float = 0.0042
var stiffness_n_m: float = 420.0
var damping_ratio: float = 0.16
var preload_n: float = 0.55
var max_lift_m: float = 0.0085
var open_area_m2: float = 0.00145
var seat_temp_limit_k: float = 763.15
var fatigue_cycles_ref: float = 12000.0
var wear_rate_mult: float = 0.85
var fatigue_rate_mult: float = 0.70
var heat_rate_mult: float = 1.0
var init_wear: float = 0.0
var init_fatigue: float = 0.0
var init_leak_frac: float = 0.0
var init_broken: bool = false

# Sandbox multipliers
var stiffness_mult: float = 1.0
var area_mult: float = 1.0

# Duct & chamber geometry (closed-open quarter-wave λ/4 resonator!)
var length_preset: int = LengthPreset.STANDARD
var total_length_m: float = 0.86
var comb_diameter_m: float = 0.078
var tail_diameter_m: float = 0.044
var wall_temp_limit_k: float = 1153.15
var max_gauge_pressure_pa: float = 95000.0
var discharge_cd: float = NozzlePhysics.DEFAULT_DISCHARGE_CD

# Thermodynamics & mixture window
var ambient_pressure_pa: float = SimConstants.ATM_PRESSURE_PA
var ambient_temp_k: float = SimConstants.AMBIENT_TEMP_K
var initial_fuel_reserve_kg: float = 0.036
var phi_lean_limit: float = 0.58
var phi_rich_limit: float = 2.45
var rng_seed: int = 3071


func _init() -> void:
	apply_valve_preset(ValvePreset.SPRING_STEEL_NEW)
	apply_length_preset(LengthPreset.STANDARD)


static func get_preset_catalog() -> Array[Dictionary]:
	if not _preset_cache.is_empty():
		return _preset_cache
	if FileAccess.file_exists(PRESET_DATA_PATH):
		var f: FileAccess = FileAccess.open(PRESET_DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("presets"):
				var arr: Variant = (parsed as Dictionary)["presets"]
				if typeof(arr) == TYPE_ARRAY:
					for item: Variant in arr:
						if typeof(item) == TYPE_DICTIONARY:
							_preset_cache.append(item)
	return _preset_cache


static func get_preset_entry(preset_id: int) -> Dictionary:
	var cat: Array[Dictionary] = get_preset_catalog()
	for entry: Dictionary in cat:
		if int(entry.get("id", -1)) == preset_id:
			return entry
	if not cat.is_empty():
		return cat[0]
	return {
		"id": 0, "code": "SPRING_STEEL_NEW", "label_ru": "Новая рессорная сталь (исправный)", "short_ru": "Сталь (нов.)",
		"color_rgb": [0.72, 0.74, 0.78], "roughness": 0.24, "reed_thickness_mm": 0.22,
		"reed_mass_kg": 0.0042, "stiffness_n_m": 420.0, "damping_ratio": 0.16, "preload_n": 0.55,
		"max_lift_m": 0.0085, "open_area_m2": 0.00145, "seat_temp_limit_k": 763.15,
		"fatigue_cycles_ref": 12000.0, "wear_rate_mult": 0.85, "fatigue_rate_mult": 0.70, "heat_rate_mult": 1.0,
		"init_wear": 0.0, "init_fatigue": 0.0, "init_leak_frac": 0.0, "init_broken": false,
		"description_ru": "",
	}


func apply_valve_preset(preset_id: int) -> void:
	var entry: Dictionary = get_preset_entry(preset_id)
	valve_preset = int(entry.get("id", ValvePreset.SPRING_STEEL_NEW))
	valve_code = str(entry.get("code", "SPRING_STEEL_NEW"))
	valve_label_ru = str(entry.get("label_ru", ""))
	valve_short_ru = str(entry.get("short_ru", ""))
	valve_desc_ru = str(entry.get("description_ru", ""))
	valve_roughness = float(entry.get("roughness", 0.24))
	var cr: Variant = entry.get("color_rgb", [0.72, 0.74, 0.78])
	if typeof(cr) == TYPE_ARRAY and (cr as Array).size() >= 3:
		valve_color_rgb = Color(float(cr[0]), float(cr[1]), float(cr[2]))
	reed_thickness_mm = float(entry.get("reed_thickness_mm", 0.22))
	reed_mass_kg = float(entry.get("reed_mass_kg", 0.0042))
	stiffness_n_m = float(entry.get("stiffness_n_m", 420.0))
	damping_ratio = float(entry.get("damping_ratio", 0.16))
	preload_n = float(entry.get("preload_n", 0.55))
	max_lift_m = float(entry.get("max_lift_m", 0.0085))
	open_area_m2 = float(entry.get("open_area_m2", 0.00145))
	seat_temp_limit_k = float(entry.get("seat_temp_limit_k", 763.15))
	fatigue_cycles_ref = float(entry.get("fatigue_cycles_ref", 12000.0))
	wear_rate_mult = float(entry.get("wear_rate_mult", 0.85))
	fatigue_rate_mult = float(entry.get("fatigue_rate_mult", 0.70))
	heat_rate_mult = float(entry.get("heat_rate_mult", 1.0))
	init_wear = float(entry.get("init_wear", 0.0))
	init_fatigue = float(entry.get("init_fatigue", 0.0))
	init_leak_frac = float(entry.get("init_leak_frac", 0.0))
	init_broken = bool(entry.get("init_broken", false))


func apply_length_preset(preset: int) -> void:
	length_preset = clampi(preset, 0, 2)
	match length_preset:
		LengthPreset.SHORT:
			total_length_m = 0.68
		LengthPreset.STANDARD:
			total_length_m = 0.86
		LengthPreset.LONG:
			total_length_m = 1.18


func set_custom_geometry(len_m: float, stiff_mult_val: float, a_mult_val: float) -> void:
	total_length_m = clampf(len_m, 0.58, 1.42)
	stiffness_mult = clampf(stiff_mult_val, 0.55, 1.85)
	area_mult = clampf(a_mult_val, 0.55, 1.60)
	if total_length_m < 0.76:
		length_preset = LengthPreset.SHORT
	elif total_length_m > 1.02:
		length_preset = LengthPreset.LONG
	else:
		length_preset = LengthPreset.STANDARD


func get_effective_length_m() -> float:
	# Quarter-wave (closed-open) end correction applies only to the single open tailpipe exit
	return total_length_m + 0.60 * (tail_diameter_m * 0.5)


func compute_quarter_wave_freq_hz(avg_gas_temp_k: float) -> float:
	var c: float = ThermoOptics.acoustic_speed_m_s(clampf(avg_gas_temp_k, 250.0, 1500.0), 1.36)
	return c / (4.0 * maxf(0.2, get_effective_length_m()))


func get_effective_reed_natural_hz(temp_k: float) -> float:
	var t_soft: float = clampf(1.0 - maxf(0.0, temp_k - 320.0) / 1450.0, 0.52, 1.0)
	var k_eff: float = maxf(25.0, stiffness_n_m * stiffness_mult * t_soft)
	return sqrt(k_eff / maxf(0.0005, reed_mass_kg)) / TAU


func duplicate_params() -> ValvedParams:
	var p: ValvedParams = ValvedParams.new()
	p.valve_preset = valve_preset
	p.valve_code = valve_code
	p.valve_label_ru = valve_label_ru
	p.valve_short_ru = valve_short_ru
	p.valve_desc_ru = valve_desc_ru
	p.valve_color_rgb = valve_color_rgb
	p.valve_roughness = valve_roughness
	p.reed_thickness_mm = reed_thickness_mm
	p.reed_mass_kg = reed_mass_kg
	p.stiffness_n_m = stiffness_n_m
	p.damping_ratio = damping_ratio
	p.preload_n = preload_n
	p.max_lift_m = max_lift_m
	p.open_area_m2 = open_area_m2
	p.seat_temp_limit_k = seat_temp_limit_k
	p.fatigue_cycles_ref = fatigue_cycles_ref
	p.wear_rate_mult = wear_rate_mult
	p.fatigue_rate_mult = fatigue_rate_mult
	p.heat_rate_mult = heat_rate_mult
	p.init_wear = init_wear
	p.init_fatigue = init_fatigue
	p.init_leak_frac = init_leak_frac
	p.init_broken = init_broken
	p.stiffness_mult = stiffness_mult
	p.area_mult = area_mult
	p.length_preset = length_preset
	p.total_length_m = total_length_m
	p.comb_diameter_m = comb_diameter_m
	p.tail_diameter_m = tail_diameter_m
	p.wall_temp_limit_k = wall_temp_limit_k
	p.max_gauge_pressure_pa = max_gauge_pressure_pa
	p.discharge_cd = discharge_cd
	p.ambient_pressure_pa = ambient_pressure_pa
	p.ambient_temp_k = ambient_temp_k
	p.initial_fuel_reserve_kg = initial_fuel_reserve_kg
	p.phi_lean_limit = phi_lean_limit
	p.phi_rich_limit = phi_rich_limit
	p.rng_seed = rng_seed
	return p
