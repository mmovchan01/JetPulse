class_name TurbineParams
extends RefCounted

## Physical and stability-tuned parameters for Level 4: Turbocharger-Based Gas Turbine.
## Loads preset definitions from res://data/turbine_presets.json (schema_version = 1).
## Approximations are explicitly documented in docs/PHYSICS.md.

enum RigPreset {
	STANDARD_T3_BENCH = 0,
	HIGH_FLOW_COMPRESSOR = 1,
	WORN_BEARINGS_DEMO = 2,
	RESTRICTED_SURGE_RIG = 3,
}

const CATALOG_PATH: String = "res://data/turbine_presets.json"
const EXPECTED_SCHEMA: int = 1

static var _catalog_cache: Array[Dictionary] = []

var preset: int = RigPreset.STANDARD_T3_BENCH
var preset_id: String = "STANDARD_T3_BENCH"

# Component map & inertial parameters (loaded from JSON)
var mdot_ref_kg_s: float = 0.165
var pr_coeff: float = 1.95
var pr_surge_coeff: float = 1.50
var surge_ref_frac: float = 0.56
var j_spool_kg_m2: float = 0.00020
var c_turb_area: float = 0.00048
var fuel_max_kg_s: float = 0.0030
var friction_mult: float = 1.0
var backpressure_mult: float = 1.0
var intake_restriction_default: float = 1.0
var nozzle_area_m2: float = 0.00195

# Operating limits & thermal thresholds
var max_rpm: float = 115000.0
var start_tit_limit_k: float = 1073.15  # 800 C during start (< 32,000 RPM)
var tit_limit_k: float = 1223.15        # 950 C sustained TIT limit
var egt_limit_k: float = 1093.15        # 820 C turbine metal / EGT limit
var bearing_temp_limit_k: float = 495.15 # 222 C simplified oil-film breakdown threshold
var overspeed_ratio: float = 1.10

# Assembly flags (5-part gas turbine rig)
var stand_installed: bool = true
var compressor_installed: bool = true
var combustor_installed: bool = true
var turbine_installed: bool = true
var oil_system_installed: bool = true

# Pilot / bench controls
var starter_active: bool = false
var igniter_active: bool = false
var oil_pump_on: bool = true
var fuel_valve: float = 0.0           # 0..1 continuous fuel metering valve
var intake_throttle: float = 1.0      # 0.25..1.0 intake airflow damper
var load_demand: float = 0.0          # 0..1 shaft generator / dyno load demand
var fuel_tank_kg: float = 0.45

# Ambient / fuel constants
var ambient_pressure_pa: float = SimConstants.ATM_PRESSURE_PA
var ambient_temp_k: float = SimConstants.AMBIENT_TEMP_K
var fuel_lhv_j_kg: float = 43.0e6
var stoich_afr: float = 14.7
var plenum_volume_m3: float = 0.0045
var gas_gamma_cold: float = 1.40
var gas_gamma_hot: float = 1.33
var oil_temp_init_k: float = 301.15


static func ensure_catalog_loaded() -> void:
	if not _catalog_cache.is_empty():
		return
	var file: FileAccess = FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		push_error("TurbineParams: missing catalog " + CATALOG_PATH)
		return
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("TurbineParams: invalid JSON in " + CATALOG_PATH)
		return
	var d: Dictionary = parsed
	if int(d.get("schema_version", -1)) != EXPECTED_SCHEMA:
		push_error("TurbineParams: unexpected schema_version in " + CATALOG_PATH)
		return
	var items: Variant = d.get("presets", [])
	if typeof(items) != TYPE_ARRAY:
		return
	for item: Variant in items:
		if typeof(item) == TYPE_DICTIONARY:
			_catalog_cache.append(item)


static func get_preset_count() -> int:
	ensure_catalog_loaded()
	return _catalog_cache.size()


static func get_preset_entry(enum_id: int) -> Dictionary:
	ensure_catalog_loaded()
	for entry: Dictionary in _catalog_cache:
		if int(entry.get("enum_id", -1)) == enum_id:
			return entry
	if not _catalog_cache.is_empty():
		return _catalog_cache[0]
	return {}


func apply_preset(enum_id: int) -> void:
	var e: Dictionary = get_preset_entry(enum_id)
	if e.is_empty():
		return
	preset = int(e.get("enum_id", RigPreset.STANDARD_T3_BENCH))
	preset_id = str(e.get("id", "STANDARD_T3_BENCH"))
	mdot_ref_kg_s = float(e.get("mdot_ref_kg_s", 0.165))
	pr_coeff = float(e.get("pr_coeff", 1.95))
	pr_surge_coeff = float(e.get("pr_surge_coeff", 1.50))
	surge_ref_frac = float(e.get("surge_ref_frac", 0.56))
	j_spool_kg_m2 = float(e.get("j_spool_kg_m2", 0.00020))
	c_turb_area = float(e.get("c_turb_area", 0.00048))
	fuel_max_kg_s = float(e.get("fuel_max_kg_s", 0.0030))
	friction_mult = float(e.get("friction_mult", 1.0))
	backpressure_mult = float(e.get("backpressure_mult", 1.0))
	intake_restriction_default = float(e.get("intake_restriction_default", 1.0))
	nozzle_area_m2 = float(e.get("nozzle_area_m2", 0.00195))
	max_rpm = float(e.get("max_rpm", 115000.0))
	start_tit_limit_k = float(e.get("start_tit_limit_k", 1073.15))
	tit_limit_k = float(e.get("tit_limit_k", 1223.15))
	egt_limit_k = float(e.get("egt_limit_k", 1093.15))
	intake_throttle = intake_restriction_default


func get_max_omega() -> float:
	return max_rpm * TAU / 60.0


func is_assembled() -> bool:
	return (
		stand_installed
		and compressor_installed
		and combustor_installed
		and turbine_installed
		and oil_system_installed
	)


func get_installed_count() -> int:
	var n: int = 0
	if stand_installed: n += 1
	if compressor_installed: n += 1
	if combustor_installed: n += 1
	if turbine_installed: n += 1
	if oil_system_installed: n += 1
	return n
