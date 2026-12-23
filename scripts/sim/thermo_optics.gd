class_name ThermoOptics
extends RefCounted

## Single source of truth for acoustic wave speed, calibrated Planck-like blackbody
## RGB lookup table, thermal + blue chemiluminescence flame luminance, and heat-shimmer
## gradient strength. Documented explicitly in docs/PHYSICS.md.
## Pure RefCounted SI module (zero scene/node dependencies).

# Calibrated blackbody chromaticity LUT (linear-ish sRGB, temperature in Kelvin).
# Below ~520 K gas emits virtually zero thermal visible light (cold air near-invisible).
const BB_TEMPS: Array[float] = [
	300.0, 520.0, 750.0, 1000.0, 1300.0, 1600.0, 1950.0, 2400.0, 3000.0, 4000.0,
]
const BB_COLORS: Array[Color] = [
	Color(0.28, 0.38, 0.56), # 300 K — subtle cool ambient tracer tint (alpha ~0.06)
	Color(0.28, 0.08, 0.06), # 520 K — threshold preheat
	Color(0.55, 0.06, 0.01), # 750 K — faint cherry red
	Color(0.92, 0.14, 0.02), # 1000 K — dull red-orange
	Color(1.00, 0.32, 0.05), # 1300 K — glowing orange
	Color(1.00, 0.52, 0.14), # 1600 K — bright orange-amber
	Color(1.00, 0.70, 0.34), # 1950 K — warm amber-yellow
	Color(1.00, 0.85, 0.60), # 2400 K — yellow-white
	Color(1.00, 0.94, 0.84), # 3000 K — incandescent white
	Color(0.98, 0.98, 1.00), # 4000 K — hot white
]

const EXPOSURE_LIGHTS_ON: float = 0.92
const EXPOSURE_LIGHTS_OFF: float = 1.85


static func acoustic_speed_m_s(temp_k: float, gamma: float = SimConstants.GAMMA_AIR, r_gas: float = SimConstants.R_AIR) -> float:
	return sqrt(gamma * r_gas * maxf(temp_k, 200.0))


static func blackbody_rgb(temp_k: float) -> Color:
	var t: float = clampf(temp_k, BB_TEMPS[0], BB_TEMPS[BB_TEMPS.size() - 1])
	for i: int in range(BB_TEMPS.size() - 1):
		var t0: float = BB_TEMPS[i]
		var t1: float = BB_TEMPS[i + 1]
		if t <= t1:
			var frac: float = (t - t0) / maxf(t1 - t0, 1.0)
			return BB_COLORS[i].lerp(BB_COLORS[i + 1], frac)
	return BB_COLORS[BB_COLORS.size() - 1]


static func thermal_opacity(temp_k: float, density_kg_m3: float, mass_frac_burned: float) -> float:
	# Cold ambient air is near-invisible; hot dense combustion products read strongly.
	var rho_norm: float = clampf(density_kg_m3 / maxf(SimConstants.AMBIENT_DENSITY_KG_M3, 0.1), 0.15, 2.2)
	var hot_vis: float = clampf((temp_k - 360.0) / 1050.0, 0.0, 1.0)
	var base_a: float = 0.08 + 0.72 * pow(hot_vis, 0.85) + 0.14 * clampf(mass_frac_burned, 0.0, 1.0)
	return clampf(base_a * (0.48 + 0.52 * rho_norm), 0.05, 0.96)


static func soot_emissivity(phi: float) -> float:
	# Rich mixtures form incandescent soot particles radiating strongly in amber-orange.
	if phi <= 1.05:
		return 0.24
	if phi <= 1.45:
		return lerpf(0.24, 0.65, (phi - 1.05) / 0.40)
	return clampf(lerpf(0.65, 1.25, (phi - 1.45) / 1.15), 0.65, 1.35)


static func compute_flame_components(temp_k: float, phi: float, combustion_intensity: float) -> Dictionary:
	# Separates thermal (Stefan-Boltzmann-like blackbody soot) and weaker blue chemiluminescence (CH*/C2*).
	var intens: float = clampf(combustion_intensity, 0.0, 1.4)
	if intens <= 0.005 or temp_k < 360.0:
		return {
			"thermal_lum": 0.0,
			"chemi_lum": 0.0,
			"total_lum": 0.0,
			"thermal_color": Color(0.0, 0.0, 0.0),
			"chemi_color": Color(0.18, 0.46, 1.0),
			"combined_color": Color(0.0, 0.0, 0.0),
		}

	var t_norm: float = clampf(temp_k / 1650.0, 0.0, 1.55)
	var eps_soot: float = soot_emissivity(phi)
	var thermal_lum: float = clampf(intens * eps_soot * pow(t_norm, 4.0) * 1.45, 0.0, 4.5)

	# Blue premixed chemiluminescence peaks near stoichiometric/slightly lean (phi ~ 0.85)
	var lean_bell: float = exp(-pow((phi - 0.88) / 0.36, 2.0))
	var t_gate: float = clampf((temp_k - 460.0) / 680.0, 0.0, 1.0)
	var chemi_lum: float = clampf(intens * lean_bell * t_gate * 0.58, 0.0, 1.2)

	var total_lum: float = thermal_lum + chemi_lum
	var bb_col: Color = blackbody_rgb(temp_k)
	# Ensure rich soot tint leans warm orange-amber even at moderate mean chamber temperatures
	if phi > 1.30:
		var rich_shift: float = clampf((phi - 1.30) / 1.1, 0.0, 1.0)
		bb_col = bb_col.lerp(Color(1.0, 0.42, 0.08), rich_shift * 0.55)
	var chemi_col: Color = Color(0.16, 0.44, 1.0)

	var w_th: float = thermal_lum / maxf(total_lum, 1.0e-5)
	var w_ch: float = chemi_lum / maxf(total_lum, 1.0e-5)
	var comb: Color = Color(
		clampf(bb_col.r * w_th + chemi_col.r * w_ch, 0.0, 1.0),
		clampf(bb_col.g * w_th + chemi_col.g * w_ch, 0.0, 1.0),
		clampf(bb_col.b * w_th + chemi_col.b * w_ch, 0.0, 1.0)
	)
	return {
		"thermal_lum": thermal_lum,
		"chemi_lum": chemi_lum,
		"total_lum": total_lum,
		"thermal_color": bb_col,
		"chemi_color": chemi_col,
		"combined_color": comb,
	}


static func compute_flame_luminance(temp_k: float, phi: float, combustion_intensity: float) -> float:
	var comp: Dictionary = compute_flame_components(temp_k, phi, combustion_intensity)
	return float(comp["total_lum"])


static func compute_exposed_flame_brightness(temp_k: float, phi: float, combustion_intensity: float, lights_off: bool) -> float:
	# Perceived frame brightness after manual dark-adapted workshop exposure compensation.
	var lum: float = compute_flame_luminance(temp_k, phi, combustion_intensity)
	var exp_gain: float = EXPOSURE_LIGHTS_OFF if lights_off else EXPOSURE_LIGHTS_ON
	return lum * exp_gain


static func compute_shimmer_strength(exit_temp_k: float, ambient_temp_k: float, exit_velocity_m_s: float) -> float:
	# Proportional to local temperature gradient near exit and convective mixing velocity.
	var dt_norm: float = clampf((exit_temp_k - ambient_temp_k) / 720.0, 0.0, 1.4)
	var vel_gate: float = clampf(0.18 + absf(exit_velocity_m_s) / 48.0, 0.0, 1.2)
	return clampf(dt_norm * vel_gate, 0.0, 1.0)
