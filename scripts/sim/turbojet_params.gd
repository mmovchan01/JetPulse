class_name TurbojetParams
extends RefCounted

## Physical and stability-tuned parameters for Level 5: Small Single-Spool Turbojet.
## Loads presets from res://data/turbojet_presets.json (schema_version = 1).
## No afterburner, no fake shock diamonds, no unsupported failures.

enum RigPreset {
	STANDARD_KJ80 = 0,
	HIGH_THRUST_CLASS = 1,
	TIGHT_NOZZLE_SURGE = 2,
	GOVERNOR_OFF_TEST = 3,
}

const CATALOG_PATH: String = "res://data/turbojet_presets.json"
const EXPECTED_SCHEMA: int = 1

static var _catalog_cache: Array[Dictionary] = []

var preset: int = RigPreset.STANDARD_KJ80
var preset_id: String = "STANDARD_KJ80"

# Component map & inertia parameters (loaded from JSON)
var mdot_ref_kg_s: float = 0.25
var pr_coeff: float = 2.85
var pr_surge_coeff: float = 2.15
var surge_ref_frac: float = 0.56
var j_spool_kg_m2: float = 0.00018
var c_turb_area: float = 0.00058
var fuel_max_kg_s: float = 0.0044
var backpressure_mult: float = 1.0
var nozzle_area_m2: float = 0.0022

# Sandbox overrides (scaled multipliers / direct override)
var sandbox_nozzle_area_m2: float = 0.0022
var sandbox_pr_mult: float = 1.0
var sandbox_inertia_mult: float = 1.0
var sandbox_active: bool = false

# Limits
var max_rpm: float = 120000.0
var start_tit_limit_k: float = 1053.15 # 780 C during low-RPM start (< 34k RPM)
var tit_limit_k: float = 1233.15       # 960 C sustained TIT limit
var egt_limit_k: float = 1123.15       # 850 C turbine metal thermal-soak limit
var overspeed_ratio: float = 1.10      # 132,000 RPM on 120k rated spool
var hot_start_cool_limit_k: float = 523.15 # 250 C dry-crank cooldown threshold

# 5-part inline turbojet assembly flags
var stand_installed: bool = true
var compressor_installed: bool = true
var combustor_installed: bool = true
var turbine_installed: bool = true
var nozzle_installed: bool = true

# Bench / pilot controls
var starter_active: bool = false
var igniter_active: bool = false
var fuel_cutoff: bool = true           # True shuts fuel solenoid immediately (clean shutdown / dry crank)
var throttle: float = 0.0              # 0..1 ECU throttle lever
var manual_fuel_override: float = -1.0 # < 0 uses ECU schedule; [0..1] overrides directly
var governor_enabled: bool = true
var intake_throttle: float = 1.0       # 0.30..1.0 intake restriction damper
var fuel_tank_kg: float = 0.75

# Ambient & fuel properties
var ambient_pressure_pa: float = SimConstants.ATM_PRESSURE_PA
var ambient_temp_k: float = SimConstants.AMBIENT_TEMP_K
var fuel_lhv_j_kg: float = 43.0e6
var stoich_afr: float = 14.7
var plenum_volume_m3: float = 0.0042
var gas_gamma_cold: float = 1.40
var gas_gamma_hot: float = 1.33


static func ensure_catalog_loaded() -> void:
	if not _catalog_cache.is_empty():
		return
	var file: FileAccess = FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		push_error("TurbojetParams: missing catalog " + CATALOG_PATH)
		return
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("TurbojetParams: invalid JSON in " + CATALOG_PATH)
		return
	var d: Dictionary = parsed
	if int(d.get("schema_version", -1)) != EXPECTED_SCHEMA:
		push_error("TurbojetParams: unexpected schema_version in " + CATALOG_PATH)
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
	preset = int(e.get("enum_id", RigPreset.STANDARD_KJ80))
	preset_id = str(e.get("id", "STANDARD_KJ80"))
	mdot_ref_kg_s = float(e.get("mdot_ref_kg_s", 0.25))
	pr_coeff = float(e.get("pr_coeff", 2.85))
	pr_surge_coeff = float(e.get("pr_surge_coeff", 2.15))
	surge_ref_frac = float(e.get("surge_ref_frac", 0.56))
	j_spool_kg_m2 = float(e.get("j_spool_kg_m2", 0.00018))
	c_turb_area = float(e.get("c_turb_area", 0.00058))
	fuel_max_kg_s = float(e.get("fuel_max_kg_s", 0.0044))
	backpressure_mult = float(e.get("backpressure_mult", 1.0))
	nozzle_area_m2 = float(e.get("nozzle_area_m2", 0.0022))
	sandbox_nozzle_area_m2 = nozzle_area_m2
	sandbox_pr_mult = 1.0
	sandbox_inertia_mult = 1.0
	max_rpm = float(e.get("max_rpm", 120000.0))
	start_tit_limit_k = float(e.get("start_tit_limit_k", 1053.15))
	tit_limit_k = float(e.get("tit_limit_k", 1233.15))
	egt_limit_k = float(e.get("egt_limit_k", 1123.15))
	governor_enabled = bool(e.get("governor_default", true))


func get_effective_nozzle_area() -> float:
	if sandbox_active:
		return clampf(sandbox_nozzle_area_m2, 0.0012, 0.0036)
	return nozzle_area_m2


func get_effective_pr_coeff() -> float:
	if sandbox_active:
		return pr_coeff * clampf(sandbox_pr_mult, 0.72, 1.32)
	return pr_coeff


func get_effective_inertia() -> float:
	if sandbox_active:
		return j_spool_kg_m2 * clampf(sandbox_inertia_mult, 0.60, 2.20)
	return j_spool_kg_m2


func get_max_omega() -> float:
	return max_rpm * TAU / 60.0


func is_assembled() -> bool:
	return stand_installed and compressor_installed and combustor_installed and turbine_installed and nozzle_installed


func set_assembly(stand: bool, comp: bool, comb: bool, turb: bool, noz: bool) -> void:
	stand_installed = stand
	compressor_installed = comp
	combustor_installed = comb
	turbine_installed = turb
	nozzle_installed = noz
