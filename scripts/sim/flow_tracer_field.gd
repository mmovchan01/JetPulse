class_name FlowTracerField
extends RefCounted

## Pure headless-testable physical particle tracer advection engine (zero Node/GPU deps).
## Drives the X-ray cutaway MultiMesh shader with deterministic seeded tracers carrying:
##   position, velocity (from simulation flow field), temperature (K), burned mass fraction [0..1],
##   and local gas density (kg/m3).
## Emission rate scales strictly with simulated |mass_flow_kg_s|.

const BUDGET_LOW: int = 180
const BUDGET_MEDIUM: int = 360
const BUDGET_HIGH: int = 640

var max_particles: int = BUDGET_HIGH
var rng_seed: int = 9001
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Struct-of-arrays for zero GC allocations during 60-144 Hz visual updates
var pos_x: PackedFloat32Array = PackedFloat32Array()
var pos_y: PackedFloat32Array = PackedFloat32Array()
var pos_z: PackedFloat32Array = PackedFloat32Array()
var vel_x: PackedFloat32Array = PackedFloat32Array()
var vel_y: PackedFloat32Array = PackedFloat32Array()
var vel_z: PackedFloat32Array = PackedFloat32Array()
var temp_k: PackedFloat32Array = PackedFloat32Array()
var mass_frac: PackedFloat32Array = PackedFloat32Array()  # 0 = unburned air/fuel, 1 = hot products
var density: PackedFloat32Array = PackedFloat32Array()    # kg/m3
var age_s: PackedFloat32Array = PackedFloat32Array()
var max_age_s: PackedFloat32Array = PackedFloat32Array()
var alive: PackedByteArray = PackedByteArray()

var active_count: int = 0
var total_emitted: int = 0
var _emit_accum: float = 0.0
var _cursor: int = 0


func _init(budget: int = BUDGET_HIGH, seed_val: int = 9001) -> void:
	rng_seed = seed_val
	set_budget(budget)


func set_budget_for_quality(quality_preset: int) -> void:
	match clampi(quality_preset, 0, 2):
		0: set_budget(BUDGET_LOW)
		1: set_budget(BUDGET_MEDIUM)
		_: set_budget(BUDGET_HIGH)


func set_budget(budget: int) -> void:
	max_particles = clampi(budget, 32, 1024)
	pos_x.resize(max_particles)
	pos_y.resize(max_particles)
	pos_z.resize(max_particles)
	vel_x.resize(max_particles)
	vel_y.resize(max_particles)
	vel_z.resize(max_particles)
	temp_k.resize(max_particles)
	mass_frac.resize(max_particles)
	density.resize(max_particles)
	age_s.resize(max_particles)
	max_age_s.resize(max_particles)
	alive.resize(max_particles)
	reset()


func reset() -> void:
	_rng.seed = rng_seed
	_emit_accum = 0.0
	_cursor = 0
	active_count = 0
	total_emitted = 0
	for i: int in range(max_particles):
		pos_x[i] = 0.0
		pos_y[i] = 0.0
		pos_z[i] = 0.0
		vel_x[i] = 0.0
		vel_y[i] = 0.0
		vel_z[i] = 0.0
		temp_k[i] = SimConstants.AMBIENT_TEMP_K
		mass_frac[i] = 0.0
		density[i] = SimConstants.AMBIENT_DENSITY_KG_M3
		age_s[i] = 0.0
		max_age_s[i] = 0.25
		alive[i] = 0


func step_level1(
	dt_s: float,
	neck_velocity_m_s: float,
	mass_flow_kg_s: float,
	gas_temp_k: float,
	pressure_pa: float,
	burned_frac: float,
	ignited: bool,
	chamber_r_m: float,
	chamber_h_m: float,
	throat_y_m: float
) -> void:
	var dt: float = clampf(dt_s, 0.0, 0.05)
	if dt <= 0.0:
		return

	# Emission rate strictly proportional to simulated |mass_flow_kg_s|
	var abs_mdot: float = absf(mass_flow_kg_s)
	var emit_rate: float = clampf(abs_mdot * 32000.0, 0.0, float(max_particles) * 4.0)
	if ignited and emit_rate < 40.0:
		emit_rate = 40.0
	_emit_accum += emit_rate * dt

	var local_rho: float = pressure_pa / (SimConstants.R_AIR * maxf(gas_temp_k, 220.0))
	var v_scale_vis: float = 0.012 # maps physical m/s into compact bench-scale visual m/s

	while _emit_accum >= 1.0:
		_emit_accum -= 1.0
		var idx: int = _alloc_slot()
		var inflow: bool = neck_velocity_m_s < 0.0
		if inflow:
			# Seed incoming cool ambient air at open neck throat
			pos_x[idx] = _rng.randf_range(-chamber_r_m * 0.24, chamber_r_m * 0.24)
			pos_y[idx] = throat_y_m - _rng.randf_range(0.0, 0.014)
			pos_z[idx] = 0.004 + _rng.randf_range(-0.006, 0.006)
			temp_k[idx] = SimConstants.AMBIENT_TEMP_K
			mass_frac[idx] = 0.0
			density[idx] = SimConstants.AMBIENT_DENSITY_KG_M3
			vel_x[idx] = -pos_x[idx] * 0.4
			vel_y[idx] = neck_velocity_m_s * v_scale_vis
		else:
			# Seed hot chamber gas rising toward open neck
			pos_x[idx] = _rng.randf_range(-chamber_r_m * 0.72, chamber_r_m * 0.72)
			pos_y[idx] = _rng.randf_range(-chamber_h_m * 0.36, chamber_h_m * 0.14)
			pos_z[idx] = 0.004 + _rng.randf_range(-0.008, 0.008)
			temp_k[idx] = lerpf(SimConstants.AMBIENT_TEMP_K, gas_temp_k, _rng.randf_range(0.55, 1.0) if ignited else 0.25)
			mass_frac[idx] = clampf(burned_frac * _rng.randf_range(0.7, 1.0), 0.0, 1.0)
			density[idx] = local_rho
			vel_x[idx] = -pos_x[idx] * maxf(0.2, neck_velocity_m_s * 0.04)
			vel_y[idx] = maxf(0.06, neck_velocity_m_s * v_scale_vis)
		vel_z[idx] = 0.0
		age_s[idx] = 0.0
		max_age_s[idx] = _rng.randf_range(0.18, 0.46)
		alive[idx] = 1
		total_emitted += 1

	# Advect live particles using simulated axial velocity & Helmholtz radial convergence
	var cnt: int = 0
	for i: int in range(max_particles):
		if alive[i] == 0:
			continue
		age_s[i] += dt
		if age_s[i] >= max_age_s[i]:
			alive[i] = 0
			continue

		var y_norm: float = clampf((pos_y[i] + chamber_h_m * 0.45) / maxf(chamber_h_m, 0.05), 0.0, 1.4)
		# Continuity-consistent axial velocity: slower inside wide chamber, accelerates into narrow neck
		var neck_factor: float = lerpf(0.28, 1.05, smoothstep(0.52, 1.0, y_norm))
		var u_ax: float = neck_velocity_m_s * v_scale_vis * neck_factor
		var u_rad: float = 0.0
		if neck_velocity_m_s >= 0.0:
			u_rad = -pos_x[i] * lerpf(0.4, 3.8, smoothstep(0.42, 0.96, y_norm)) * maxf(0.25, absf(neck_velocity_m_s) / 20.0)
		else:
			u_rad = pos_x[i] * lerpf(3.2, 0.3, smoothstep(0.1, 0.8, y_norm)) * maxf(0.25, absf(neck_velocity_m_s) / 20.0)

		vel_x[i] = u_rad
		vel_y[i] = u_ax
		pos_x[i] += u_rad * dt
		pos_y[i] += u_ax * dt

		# Thermal advection: cold intake heats up inside combustion core; escaping gas cools outside
		if pos_y[i] < throat_y_m:
			if ignited:
				temp_k[i] = lerpf(temp_k[i], gas_temp_k, minf(1.0, dt * 8.5))
				mass_frac[i] = lerpf(mass_frac[i], burned_frac, minf(1.0, dt * 5.0))
			else:
				temp_k[i] = lerpf(temp_k[i], SimConstants.AMBIENT_TEMP_K, minf(1.0, dt * 3.0))
			density[i] = lerpf(density[i], local_rho, minf(1.0, dt * 6.0))
			# Keep tracer inside cavity bounds horizontally
			var max_rx: float = lerpf(chamber_r_m * 0.80, chamber_r_m * 0.36, smoothstep(0.72, 1.02, y_norm))
			if absf(pos_x[i]) > max_rx:
				pos_x[i] = signf(pos_x[i]) * max_rx
		else:
			temp_k[i] = lerpf(temp_k[i], SimConstants.AMBIENT_TEMP_K, minf(1.0, dt * 2.8))
			density[i] = lerpf(density[i], SimConstants.AMBIENT_DENSITY_KG_M3, minf(1.0, dt * 4.0))

		if pos_y[i] < -chamber_h_m * 0.48 or pos_y[i] > throat_y_m + 0.16:
			alive[i] = 0
			continue
		cnt += 1
	active_count = cnt


func step_level2(
	dt_s: float,
	u_profile: PackedFloat32Array,
	t_profile: PackedFloat32Array,
	p_profile: PackedFloat32Array,
	mass_flow_kg_s: float,
	running: bool,
	pts: Array[Vector3],
	radii: Array[float]
) -> void:
	# Reuses particle slot arrays in normalized centerline space: pos_x = s [0..1], pos_y = radial [-1..1]
	var dt: float = clampf(dt_s, 0.0, 0.05)
	if dt <= 0.0 or pts.size() < 2:
		return

	var abs_mdot: float = absf(mass_flow_kg_s)
	var emit_rate: float = clampf(abs_mdot * 18000.0, 0.0, float(max_particles) * 4.0)
	if running and emit_rate < 65.0:
		emit_rate = 65.0
	_emit_accum += emit_rate * dt

	var n_cells: int = u_profile.size()
	while _emit_accum >= 1.0 and n_cells > 0:
		_emit_accum -= 1.0
		var idx: int = _alloc_slot()
		var pick: int = _rng.randi_range(0, 2)
		var s0: float = 0.02 if pick == 0 else (0.98 if pick == 1 else _rng.randf_range(0.32, 0.62))
		var ci: int = clampi(int(s0 * float(n_cells)), 0, n_cells - 1)
		pos_x[idx] = s0
		pos_y[idx] = _rng.randf_range(-0.68, 0.68)
		pos_z[idx] = 0.004 + _rng.randf_range(-0.006, 0.006)
		vel_x[idx] = u_profile[ci] * 40.0
		vel_y[idx] = 0.0
		vel_z[idx] = 0.0
		var t_k: float = SimConstants.AMBIENT_TEMP_K + t_profile[ci] * 900.0
		temp_k[idx] = t_k
		mass_frac[idx] = clampf(t_profile[ci], 0.0, 1.0)
		var p_pa: float = SimConstants.ATM_PRESSURE_PA + p_profile[ci] * 5200.0
		density[idx] = p_pa / (SimConstants.R_AIR * maxf(t_k, 220.0))
		age_s[idx] = 0.0
		max_age_s[idx] = _rng.randf_range(0.22, 0.55)
		alive[idx] = 1
		total_emitted += 1

	var cnt: int = 0
	for i: int in range(max_particles):
		if alive[i] == 0:
			continue
		age_s[i] += dt
		if age_s[i] >= max_age_s[i]:
			alive[i] = 0
			continue
		var s_val: float = pos_x[i]
		var ci: int = clampi(int(s_val * float(n_cells)), 0, n_cells - 1)
		var u_phys: float = u_profile[ci] * 40.0
		vel_x[i] = u_phys
		# Convert m/s to centerline s/s (~1.15 m length scale, scaled cleanly for legibility)
		pos_x[i] += (u_phys * 0.016) * dt
		if pos_x[i] < -0.08 or pos_x[i] > 1.08:
			alive[i] = 0
			continue
		var ci2: int = clampi(int(clampf(pos_x[i], 0.0, 0.999) * float(n_cells)), 0, n_cells - 1)
		var t_target: float = SimConstants.AMBIENT_TEMP_K + t_profile[ci2] * 900.0
		if pos_x[i] < 0.0 or pos_x[i] > 1.0:
			t_target = SimConstants.AMBIENT_TEMP_K
		temp_k[i] = lerpf(temp_k[i], t_target, minf(1.0, dt * 6.5))
		mass_frac[i] = lerpf(mass_frac[i], clampf(t_profile[ci2], 0.0, 1.0), minf(1.0, dt * 5.0))
		var p_local: float = SimConstants.ATM_PRESSURE_PA + p_profile[ci2] * 5200.0
		density[i] = p_local / (SimConstants.R_AIR * maxf(temp_k[i], 220.0))
		cnt += 1
	active_count = cnt


func sample_world_pos_level2(idx: int, pts: Array[Vector3], radii: Array[float]) -> Vector3:
	var n_pts: int = pts.size()
	if n_pts < 2:
		return Vector3.ZERO
	var s_raw: float = pos_x[idx]
	var r_norm: float = pos_y[idx]
	if s_raw < 0.0:
		var t_in: Vector3 = (pts[0] - pts[1]).normalized()
		return pts[0] + t_in * (-s_raw * 0.65) + Vector3(0.0, r_norm * radii[0] * 0.72, pos_z[idx])
	if s_raw > 1.0:
		var t_tl: Vector3 = (pts[n_pts - 1] - pts[n_pts - 2]).normalized()
		return pts[n_pts - 1] + t_tl * ((s_raw - 1.0) * 0.75) + Vector3(0.0, r_norm * radii[n_pts - 1] * 0.72, pos_z[idx])
	var f_idx: float = clampf(s_raw, 0.0, 0.9999) * float(n_pts - 1)
	var i0: int = int(floor(f_idx))
	var i1: int = mini(i0 + 1, n_pts - 1)
	var frac: float = f_idx - float(i0)
	var p: Vector3 = pts[i0].lerp(pts[i1], frac)
	var tang: Vector3 = (pts[i1] - pts[i0]).normalized()
	var side: Vector3 = Vector3(-tang.y, tang.x, 0.0).normalized()
	var rad: float = lerpf(radii[i0], radii[i1], frac)
	return p + side * (r_norm * maxf(0.005, rad - 0.0055)) + Vector3(0.0, 0.0, pos_z[idx])


func step_level3(
	dt_s: float,
	u_profile: PackedFloat32Array,
	t_profile: PackedFloat32Array,
	p_profile: PackedFloat32Array,
	valve_flow_m_s: float,
	valve_open_frac: float,
	reverse_puff: float,
	mass_flow_kg_s: float,
	running: bool
) -> void:
	# Centerline space: s in [-0.22..0.0] is the open intake cage in front of the reed valve;
	# s in [0.0..1.0] is combustor barrel + tailpipe. Cold air enters s < 0 -> +X when valve opens;
	# hot reverse leakage puffs shoot BACKWARD (+X -> s < 0) when combustion leaks past the reed!
	var dt: float = clampf(dt_s, 0.0, 0.05)
	if dt <= 0.0:
		return

	var abs_mdot: float = absf(mass_flow_kg_s)
	var emit_rate: float = clampf(abs_mdot * 16000.0 + reverse_puff * 180.0, 0.0, float(max_particles) * 4.0)
	if running and emit_rate < 65.0:
		emit_rate = 65.0
	_emit_accum += emit_rate * dt

	var n_cells: int = u_profile.size()
	while _emit_accum >= 1.0 and n_cells > 0:
		_emit_accum -= 1.0
		var idx: int = _alloc_slot()
		var roll: float = _rng.randf()
		if reverse_puff > 0.08 and roll < clampf(0.18 + 0.34 * reverse_puff, 0.0, 0.52):
			# Hot reverse-leakage tracer escaping BACKWARD through reed valve into intake cage!
			pos_x[idx] = _rng.randf_range(-0.02, 0.06)
			pos_y[idx] = _rng.randf_range(-0.65, 0.65)
			pos_z[idx] = 0.004 + _rng.randf_range(-0.006, 0.006)
			vel_x[idx] = -maxf(12.0, absf(valve_flow_m_s) * 0.85)
			temp_k[idx] = lerpf(850.0, 1500.0, clampf(reverse_puff, 0.0, 1.0))
			mass_frac[idx] = 0.88
			density[idx] = SimConstants.ATM_PRESSURE_PA / (SimConstants.R_AIR * temp_k[idx])
		elif roll < 0.48 or valve_open_frac > 0.25:
			# Cold intake air drawn through open reed petals into combustor
			pos_x[idx] = _rng.randf_range(-0.18, 0.01)
			pos_y[idx] = _rng.randf_range(-0.62, 0.62)
			pos_z[idx] = 0.004 + _rng.randf_range(-0.006, 0.006)
			vel_x[idx] = maxf(6.0, valve_flow_m_s * 0.85)
			temp_k[idx] = SimConstants.AMBIENT_TEMP_K
			mass_frac[idx] = 0.0
			density[idx] = SimConstants.AMBIENT_DENSITY_KG_M3
		else:
			var s0: float = _rng.randf_range(0.08, 0.72)
			var ci: int = clampi(int(s0 * float(n_cells)), 0, n_cells - 1)
			pos_x[idx] = s0
			pos_y[idx] = _rng.randf_range(-0.66, 0.66)
			pos_z[idx] = 0.004 + _rng.randf_range(-0.006, 0.006)
			vel_x[idx] = u_profile[ci] * 45.0
			var tk0: float = SimConstants.AMBIENT_TEMP_K + t_profile[ci] * 920.0
			temp_k[idx] = tk0
			mass_frac[idx] = clampf(t_profile[ci], 0.0, 1.0)
			density[idx] = (SimConstants.ATM_PRESSURE_PA + p_profile[ci] * 6200.0) / (SimConstants.R_AIR * maxf(tk0, 220.0))
		vel_y[idx] = 0.0
		vel_z[idx] = 0.0
		age_s[idx] = 0.0
		max_age_s[idx] = _rng.randf_range(0.20, 0.50)
		alive[idx] = 1
		total_emitted += 1

	var cnt: int = 0
	for i: int in range(max_particles):
		if alive[i] == 0:
			continue
		age_s[i] += dt
		if age_s[i] >= max_age_s[i]:
			alive[i] = 0
			continue
		var s_val: float = pos_x[i]
		var u_phys: float = valve_flow_m_s
		if s_val >= 0.0 and n_cells > 0:
			var ci: int = clampi(int(clampf(s_val, 0.0, 0.999) * float(n_cells)), 0, n_cells - 1)
			u_phys = u_profile[ci] * 45.0
		vel_x[i] = u_phys
		pos_x[i] += (u_phys * 0.017) * dt
		if pos_x[i] < -0.24 or pos_x[i] > 1.12:
			alive[i] = 0
			continue
		if pos_x[i] >= 0.0 and pos_x[i] <= 1.0 and n_cells > 0:
			var ci2: int = clampi(int(clampf(pos_x[i], 0.0, 0.999) * float(n_cells)), 0, n_cells - 1)
			var tt: float = SimConstants.AMBIENT_TEMP_K + t_profile[ci2] * 920.0
			temp_k[i] = lerpf(temp_k[i], tt, minf(1.0, dt * 6.5))
			mass_frac[i] = lerpf(mass_frac[i], clampf(t_profile[ci2], 0.0, 1.0), minf(1.0, dt * 5.0))
			var pp: float = SimConstants.ATM_PRESSURE_PA + p_profile[ci2] * 6200.0
			density[i] = pp / (SimConstants.R_AIR * maxf(temp_k[i], 220.0))
		else:
			temp_k[i] = lerpf(temp_k[i], SimConstants.AMBIENT_TEMP_K, minf(1.0, dt * 3.0))
			density[i] = lerpf(density[i], SimConstants.AMBIENT_DENSITY_KG_M3, minf(1.0, dt * 4.0))
		cnt += 1
	active_count = cnt


func step_level4(
	dt_s: float,
	u_profile: PackedFloat32Array,
	t_profile: PackedFloat32Array,
	p_profile: PackedFloat32Array,
	mdot_air_kg_s: float,
	n_norm: float,
	flame_lit: bool,
	surge_intensity: float,
	surge_phase: float,
	crouch_factor: float
) -> void:
	# Continuous-flow Brayton tracer space:
	# s in [-0.28..0.0] = ambient air drawn into compressor bellmouth (deflects down slightly on crouch),
	# [0.00..0.34] = compressor, [0.34..0.66] = combustor drum (elevated Y), [0.66..1.18] = turbine & jet exhaust.
	var dt: float = clampf(dt_s, 0.0, 0.05)
	if dt <= 0.0:
		return

	var emit_rate: float = clampf(mdot_air_kg_s * 3400.0 + surge_intensity * 180.0, 0.0, float(max_particles) * 4.0)
	if n_norm > 0.04 and emit_rate < 45.0:
		emit_rate = 45.0
	_emit_accum += emit_rate * dt

	var n_cells: int = u_profile.size()
	while _emit_accum >= 1.0 and n_cells > 0:
		_emit_accum -= 1.0
		var idx: int = _alloc_slot()
		var rev_puff: bool = surge_intensity > 0.14 and sin(surge_phase) > 0.05 and _rng.randf() < clampf(0.28 * surge_intensity, 0.0, 0.45)
		if rev_puff:
			pos_x[idx] = _rng.randf_range(0.02, 0.18)
			pos_y[idx] = _rng.randf_range(-0.65, 0.65)
			pos_z[idx] = 0.13 + _rng.randf_range(-0.015, 0.015)
			vel_x[idx] = -maxf(14.0, 42.0 * surge_intensity)
			vel_y[idx] = 0.0
			temp_k[idx] = lerpf(460.0, 920.0, surge_intensity)
			mass_frac[idx] = 0.55
			density[idx] = SimConstants.AMBIENT_DENSITY_KG_M3 * 1.15
		else:
			var s0: float = _rng.randf_range(-0.26, 0.04) if _rng.randf() < 0.72 else _rng.randf_range(0.32, 0.62)
			var ci: int = clampi(int(clampf(s0, 0.0, 0.999) * float(n_cells)), 0, n_cells - 1)
			pos_x[idx] = s0
			# Player crouching at intake funnels cool air stream downward slightly near mouth
			pos_y[idx] = _rng.randf_range(-0.66, 0.66) - (crouch_factor * 0.18 if s0 < 0.05 else 0.0)
			pos_z[idx] = 0.13 + _rng.randf_range(-0.012, 0.012)
			vel_x[idx] = maxf(8.0, u_profile[ci] * 68.0)
			vel_y[idx] = 0.0
			var tk0: float = SimConstants.AMBIENT_TEMP_K + t_profile[ci] * 1050.0
			temp_k[idx] = SimConstants.AMBIENT_TEMP_K if s0 < 0.05 else tk0
			mass_frac[idx] = 0.0 if s0 < 0.34 else clampf(t_profile[ci], 0.0, 1.0)
			density[idx] = (SimConstants.ATM_PRESSURE_PA * (1.0 + p_profile[ci] * 1.4)) / (SimConstants.R_AIR * maxf(temp_k[idx], 220.0))
		vel_z[idx] = 0.0
		age_s[idx] = 0.0
		max_age_s[idx] = _rng.randf_range(0.32, 0.78)
		alive[idx] = 1
		total_emitted += 1

	var cnt: int = 0
	for i: int in range(max_particles):
		if alive[i] == 0:
			continue
		age_s[i] += dt
		if age_s[i] >= max_age_s[i]:
			alive[i] = 0
			continue
		var s_val: float = pos_x[i]
		var u_phys: float = vel_x[i]
		if n_cells > 0:
			var ci2: int = clampi(int(clampf(s_val, 0.0, 0.999) * float(n_cells)), 0, n_cells - 1)
			u_phys = u_profile[ci2] * 68.0
			if s_val < 0.05 and u_phys >= 0.0:
				u_phys = maxf(8.0, u_phys)
		vel_x[i] = u_phys
		pos_x[i] += (u_phys * 0.016) * dt
		if pos_x[i] < -0.34 or pos_x[i] > 1.24:
			alive[i] = 0
			continue
		if n_cells > 0 and pos_x[i] >= 0.0 and pos_x[i] <= 1.0:
			var ci3: int = clampi(int(clampf(pos_x[i], 0.0, 0.999) * float(n_cells)), 0, n_cells - 1)
			var tt: float = SimConstants.AMBIENT_TEMP_K + t_profile[ci3] * 1050.0
			temp_k[i] = lerpf(temp_k[i], tt, minf(1.0, dt * (7.5 if flame_lit else 3.5)))
			var mf_t: float = clampf(t_profile[ci3], 0.0, 1.0) if (flame_lit and pos_x[i] >= 0.34) else 0.08
			mass_frac[i] = lerpf(mass_frac[i], mf_t, minf(1.0, dt * 5.0))
			density[i] = (SimConstants.ATM_PRESSURE_PA * (1.0 + p_profile[ci3] * 1.4)) / (SimConstants.R_AIR * maxf(temp_k[i], 220.0))
		else:
			temp_k[i] = lerpf(temp_k[i], SimConstants.AMBIENT_TEMP_K, minf(1.0, dt * 3.0))
			density[i] = lerpf(density[i], SimConstants.AMBIENT_DENSITY_KG_M3, minf(1.0, dt * 4.0))
		cnt += 1
	active_count = cnt


func step_level5(
	dt_s: float,
	u_profile: PackedFloat32Array,
	t_profile: PackedFloat32Array,
	p_profile: PackedFloat32Array,
	mdot_air_kg_s: float,
	n_norm: float,
	flame_lit: bool,
	surge_intensity: float,
	surge_phase: float,
	crouch_factor: float
) -> void:
	# Inline single-axis turbojet: straight-through airflow from intake [-0.28..0.0]
	# -> compressor [0.16..0.36] -> annular combustor [0.36..0.62] -> turbine/nozzle [0.62..1.30]
	step_level4(
		dt_s, u_profile, t_profile, p_profile, mdot_air_kg_s, n_norm,
		flame_lit, surge_intensity, surge_phase, crouch_factor
	)


func _alloc_slot() -> int:
	# Prefer a dead slot; fall back to ring overwrite to stay strictly within budget
	for _k: int in range(max_particles):
		var cand: int = _cursor
		_cursor = (_cursor + 1) % max_particles
		if alive[cand] == 0:
			return cand
	var overw: int = _cursor
	_cursor = (_cursor + 1) % max_particles
	return overw
