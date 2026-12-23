class_name UTubeParams
extends RefCounted

## Physical SI configuration for Level 2: Valveless U-Tube Pulsejet (Lockwood-Hiller style).
## Educational reduced-order 1D acoustic model — NOT a real-world engineering blueprint.

enum MaterialType {
	STAINLESS_STEEL = 0,
	MILD_STEEL = 1,
	THIN_ALUMINUM = 2,
}

enum LengthPreset {
	SHORT = 0,
	STANDARD = 1,
	LONG = 2,
}

const CELL_COUNT: int = 20
const SUBSTEPS_PER_DT: int = 4

var material_type: int = MaterialType.STAINLESS_STEEL
var length_preset: int = LengthPreset.STANDARD

var total_length_m: float = 1.15         # unwrapped centerline length L (intake + bend + tail)
var area_ratio: float = 0.62             # A_intake / A_tail (asymmetry drives net bias & breathing)
var tail_diameter_m: float = 0.044       # reference tailpipe inner diameter
var comb_diameter_m: float = 0.072       # widened U-bend combustor bulge diameter

var wall_temp_limit_k: float = 1193.15   # ~920 °C stainless steel
var wall_heat_rate_mult: float = 1.0     # thermal response speed multiplier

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


func apply_material_preset(m_type: int) -> void:
	material_type = clampi(m_type, 0, 2)
	match material_type:
		MaterialType.STAINLESS_STEEL:
			wall_temp_limit_k = 1193.15   # ~920 °C
			wall_heat_rate_mult = 0.85
		MaterialType.MILD_STEEL:
			wall_temp_limit_k = 863.15    # ~590 °C (educational softening limit for faster overheat lesson)
			wall_heat_rate_mult = 1.18
		MaterialType.THIN_ALUMINUM:
			wall_temp_limit_k = 683.15    # ~410 °C (heats and softens quickly under sustained pulsing!)
			wall_heat_rate_mult = 1.85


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
	total_length_m = clampf(length_m, 0.75, 1.70)
	area_ratio = clampf(ratio, 0.36, 1.05)
	comb_diameter_m = clampf(comb_diam_m, 0.052, 0.095)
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


func compute_theoretical_freq_hz(avg_gas_temp_k: float) -> float:
	# Half-wave (lambda/2) open-open organ-pipe fundamental: f = c / (2 * L_eff)
	var c: float = sqrt(1.36 * SimConstants.R_AIR * clampf(avg_gas_temp_k, 250.0, 1400.0))
	return c / (2.0 * maxf(0.2, get_effective_length_m()))


func duplicate_params() -> UTubeParams:
	var p: UTubeParams = UTubeParams.new()
	p.material_type = material_type
	p.length_preset = length_preset
	p.total_length_m = total_length_m
	p.area_ratio = area_ratio
	p.tail_diameter_m = tail_diameter_m
	p.comb_diameter_m = comb_diameter_m
	p.wall_temp_limit_k = wall_temp_limit_k
	p.wall_heat_rate_mult = wall_heat_rate_mult
	p.ambient_pressure_pa = ambient_pressure_pa
	p.ambient_temp_k = ambient_temp_k
	p.initial_fuel_reserve_kg = initial_fuel_reserve_kg
	p.rng_seed = rng_seed
	p.phi_lean_limit = phi_lean_limit
	p.phi_rich_limit = phi_rich_limit
	return p
