class_name NozzlePhysics
extends RefCounted

## Reduced-order isentropic nozzle and exhaust model in pure GDScript (SI units).
## Documented equation-by-equation in docs/PHYSICS.md:
##   - Critical pressure ratio:  pr_crit = ((gamma + 1) / 2)^(gamma / (gamma - 1))  (~1.893 for air gamma=1.4)
##   - Exit Mach number:         M = sqrt((2/(gamma-1)) * ((p0/pe)^((gamma-1)/gamma) - 1)), capped at 1.0 if choked
##   - Exit velocity:            v = sqrt(2 * cp * T0 * (1 - (pe_eff/p0)^((gamma-1)/gamma))), capped at sonic c*
##   - Discharge mass flow:      mdot = Cd * A * p0 / sqrt(T0) * Phi(p0/pe, gamma, R) with choked limit
##   - Exit gas temperature:     energy balance subtracting convective/radiative wall heat loss
##   - Shock diamonds gate:      ONLY true if choked AND underexpanded AND supersonic (never for subsonic jam jar / U-tube!)

const DEFAULT_DISCHARGE_CD: float = 0.78


static func critical_pressure_ratio(gamma: float = 1.4) -> float:
	var g: float = maxf(gamma, 1.05)
	return pow((g + 1.0) * 0.5, g / (g - 1.0))


static func compute_exhaust_state(
	p0_pa: float,
	t0_k: float,
	pe_pa: float,
	area_m2: float,
	q_wall_loss_w: float = 0.0,
	cd: float = DEFAULT_DISCHARGE_CD,
	gamma: float = SimConstants.GAMMA_AIR,
	r_gas: float = SimConstants.R_AIR,
	ambient_temp_k: float = SimConstants.AMBIENT_TEMP_K
) -> Dictionary:
	var g: float = maxf(gamma, 1.05)
	var cp: float = r_gas * g / (g - 1.0)
	var pe: float = maxf(pe_pa, 100.0)
	var p0: float = maxf(p0_pa, pe)
	var t0: float = maxf(t0_k, 200.0)
	var a: float = maxf(area_m2, 1.0e-7)
	var pr: float = p0 / pe
	var pr_crit: float = critical_pressure_ratio(g)

	var is_choked: bool = pr >= pr_crit
	var p_static_exit_pa: float = (p0 / pr_crit) if is_choked else pe
	var pr_ratio_eff: float = clampf(p_static_exit_pa / p0, 0.05, 1.0)
	var exp_term: float = (g - 1.0) / g

	var t_star_k: float = t0 * (2.0 / (g + 1.0))
	var sonic_v_m_s: float = sqrt(g * r_gas * t_star_k)

	var v_exit: float = sqrt(maxf(0.0, 2.0 * cp * t0 * (1.0 - pow(pr_ratio_eff, exp_term))))
	var mach: float = 0.0
	if is_choked:
		v_exit = minf(v_exit, sonic_v_m_s)
		mach = 1.0
	else:
		var m_sq: float = (2.0 / (g - 1.0)) * (pow(pr, exp_term) - 1.0)
		mach = sqrt(maxf(0.0, m_sq))

	# Isentropic discharge mass flow (kg/s) with explicit choked ceiling
	var mdot_kg_s: float = 0.0
	if pr > 1.00001:
		if is_choked:
			var choke_fac: float = sqrt(g / r_gas) * pow(2.0 / (g + 1.0), (g + 1.0) / (2.0 * (g - 1.0)))
			mdot_kg_s = cd * a * (p0 / sqrt(t0)) * choke_fac
		else:
			var r_p: float = pe / p0
			var bracket: float = maxf(0.0, pow(r_p, 2.0 / g) - pow(r_p, (g + 1.0) / g))
			mdot_kg_s = cd * a * (p0 / sqrt(t0)) * sqrt((2.0 * g) / (r_gas * (g - 1.0)) * bracket)

	# Exit temperature from isentropic expansion minus wall heat-loss energy balance
	var t_is_k: float = t0 * pow(pr_ratio_eff, exp_term)
	var dt_loss: float = 0.0
	if q_wall_loss_w > 0.0:
		# Use finite convective reference flow so low/idle flow still loses enthalpy smoothly
		var m_ref: float = maxf(mdot_kg_s, 0.0025)
		dt_loss = q_wall_loss_w / (m_ref * cp)
	var t_exit_k: float = clampf(t_is_k - dt_loss, minf(ambient_temp_k, t0), t0)

	var is_underexpanded: bool = is_choked and (p_static_exit_pa > pe * 1.05)
	var is_supersonic: bool = mach > 1.001
	# Strict physical gate: NEVER draw Mach shock diamonds on subsonic flows!
	var show_shock_diamonds: bool = is_choked and is_underexpanded and is_supersonic

	return {
		"stagnation_p0_pa": p0,
		"static_pe_pa": pe,
		"static_exit_pa": p_static_exit_pa,
		"pressure_ratio": pr,
		"critical_ratio": pr_crit,
		"exit_mach": mach,
		"exit_velocity_m_s": v_exit,
		"sonic_velocity_m_s": sonic_v_m_s,
		"mass_flow_kg_s": mdot_kg_s,
		"exit_temp_k": t_exit_k,
		"isentropic_temp_k": t_is_k,
		"is_choked": is_choked,
		"is_supersonic": is_supersonic,
		"is_underexpanded": is_underexpanded,
		"show_shock_diamonds": show_shock_diamonds,
	}
