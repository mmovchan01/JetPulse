class_name FlowParticleSystem
extends MultiMeshInstance3D

## Single-draw-call MultiMesh renderer driving FlowTracerField inside Level 1 & Level 2
## X-ray cutaways. Uses ThermoOptics.blackbody_rgb and thermal_opacity as single source of truth.

var field: FlowTracerField = FlowTracerField.new(FlowTracerField.BUDGET_HIGH, 9001)
var _mm: MultiMesh = MultiMesh.new()
var _mat: ShaderMaterial = ShaderMaterial.new()
var _quality_preset: int = 2


func _init(seed_val: int = 9001) -> void:
	field = FlowTracerField.new(FlowTracerField.BUDGET_HIGH, seed_val)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_setup_multimesh()


func _setup_multimesh() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = field.max_particles
	_mm.visible_instance_count = 0
	multimesh = _mm

	var sh: Shader = load("res://shaders/flow_particle.gdshader") as Shader
	_mat.shader = sh
	material_override = _mat


func set_quality_preset(preset: int) -> void:
	var p: int = clampi(preset, 0, 2)
	if p == _quality_preset and _mm.instance_count == field.max_particles:
		return
	_quality_preset = p
	field.set_budget_for_quality(p)
	_mm.instance_count = field.max_particles
	_mm.visible_instance_count = 0


func get_budget() -> int:
	return field.max_particles


func get_active_count() -> int:
	return field.active_count


func reset() -> void:
	field.reset()
	_mm.visible_instance_count = 0


func update_level1(
	dt_s: float,
	neck_velocity_m_s: float,
	mass_flow_kg_s: float,
	gas_temp_k: float,
	pressure_pa: float,
	burned_frac: float,
	ignited: bool,
	chamber_r_m: float,
	chamber_h_m: float,
	throat_y_m: float,
	lights_off: bool
) -> void:
	field.step_level1(
		dt_s, neck_velocity_m_s, mass_flow_kg_s, gas_temp_k, pressure_pa,
		burned_frac, ignited, chamber_r_m, chamber_h_m, throat_y_m
	)
	var out_idx: int = 0
	var dark_boost: float = 1.65 if lights_off else 1.0
	for i: int in range(field.max_particles):
		if field.alive[i] == 0:
			continue
		var life_t: float = clampf(field.age_s[i] / maxf(field.max_age_s[i], 0.01), 0.0, 1.0)
		var fade: float = sin(life_t * PI)
		var tk: float = field.temp_k[i]
		var col: Color = ThermoOptics.blackbody_rgb(tk)
		var alpha: float = ThermoOptics.thermal_opacity(tk, field.density[i], field.mass_frac[i]) * fade
		var spd: float = sqrt(field.vel_x[i] * field.vel_x[i] + field.vel_y[i] * field.vel_y[i])
		var dir: Vector3 = Vector3(field.vel_x[i], field.vel_y[i], 0.0)
		if dir.length_squared() < 1.0e-6:
			dir = Vector3.UP
		else:
			dir = dir.normalized()
		var side: Vector3 = Vector3(-dir.y, dir.x, 0.0)
		var streak_len: float = clampf(0.006 + spd * 0.014, 0.006, 0.022)
		var streak_w: float = clampf(0.0018 + field.mass_frac[i] * 0.0018, 0.0018, 0.0038)
		var basis: Basis = Basis(side * streak_w, dir * streak_len, Vector3.FORWARD * streak_w)
		var xform: Transform3D = Transform3D(basis, Vector3(field.pos_x[i], field.pos_y[i], field.pos_z[i]))
		_mm.set_instance_transform(out_idx, xform)
		_mm.set_instance_color(out_idx, Color(col.r, col.g, col.b, alpha))
		var hdr: float = clampf((tk - 520.0) / 1100.0, 0.0, 1.1) * dark_boost
		_mm.set_instance_custom_data(out_idx, Color(hdr, field.density[i], field.mass_frac[i], alpha))
		out_idx += 1
	_mm.visible_instance_count = out_idx


func update_level2(
	dt_s: float,
	u_profile: PackedFloat32Array,
	t_profile: PackedFloat32Array,
	p_profile: PackedFloat32Array,
	mass_flow_kg_s: float,
	running: bool,
	pts: Array[Vector3],
	radii: Array[float],
	lights_off: bool
) -> void:
	field.step_level2(dt_s, u_profile, t_profile, p_profile, mass_flow_kg_s, running, pts, radii)
	var out_idx: int = 0
	var dark_boost: float = 1.65 if lights_off else 1.0
	var n_pts: int = pts.size()
	if n_pts < 2:
		_mm.visible_instance_count = 0
		return
	for i: int in range(field.max_particles):
		if field.alive[i] == 0:
			continue
		var life_t: float = clampf(field.age_s[i] / maxf(field.max_age_s[i], 0.01), 0.0, 1.0)
		var fade: float = sin(life_t * PI)
		var tk: float = field.temp_k[i]
		var col: Color = ThermoOptics.blackbody_rgb(tk)
		var alpha: float = ThermoOptics.thermal_opacity(tk, field.density[i], field.mass_frac[i]) * fade
		var world_p: Vector3 = field.sample_world_pos_level2(i, pts, radii)
		var s_clamped: float = clampf(field.pos_x[i], 0.0, 0.999)
		var ci: int = clampi(int(s_clamped * float(n_pts - 1)), 0, n_pts - 2)
		var tang: Vector3 = (pts[ci + 1] - pts[ci]).normalized()
		if field.vel_x[i] < 0.0:
			tang = -tang
		var side: Vector3 = Vector3(-tang.y, tang.x, 0.0).normalized()
		var spd: float = absf(field.vel_x[i])
		var streak_len: float = clampf(0.008 + spd * 0.0007, 0.008, 0.028)
		var streak_w: float = clampf(0.0020 + field.mass_frac[i] * 0.0018, 0.0020, 0.0040)
		var basis: Basis = Basis(side * streak_w, tang * streak_len, Vector3.FORWARD * streak_w)
		_mm.set_instance_transform(out_idx, Transform3D(basis, world_p))
		_mm.set_instance_color(out_idx, Color(col.r, col.g, col.b, alpha))
		var hdr: float = clampf((tk - 520.0) / 1100.0, 0.0, 1.1) * dark_boost
		_mm.set_instance_custom_data(out_idx, Color(hdr, field.density[i], field.mass_frac[i], alpha))
		out_idx += 1
	_mm.visible_instance_count = out_idx


func update_level3(
	dt_s: float,
	u_profile: PackedFloat32Array,
	t_profile: PackedFloat32Array,
	p_profile: PackedFloat32Array,
	valve_flow_m_s: float,
	valve_open_frac: float,
	reverse_puff: float,
	mass_flow_kg_s: float,
	running: bool,
	valve_x_m: float,
	tail_x_m: float,
	center_y_m: float,
	comb_r_m: float,
	tail_r_m: float,
	lights_off: bool
) -> void:
	field.step_level3(dt_s, u_profile, t_profile, p_profile, valve_flow_m_s, valve_open_frac, reverse_puff, mass_flow_kg_s, running)
	var out_idx: int = 0
	var dark_boost: float = 1.65 if lights_off else 1.0
	var span_x: float = maxf(0.15, tail_x_m - valve_x_m)
	for i: int in range(field.max_particles):
		if field.alive[i] == 0:
			continue
		var life_t: float = clampf(field.age_s[i] / maxf(field.max_age_s[i], 0.01), 0.0, 1.0)
		var fade: float = sin(life_t * PI)
		var tk: float = field.temp_k[i]
		var col: Color = ThermoOptics.blackbody_rgb(tk)
		var alpha: float = ThermoOptics.thermal_opacity(tk, field.density[i], field.mass_frac[i]) * fade
		var s_val: float = field.pos_x[i]
		var world_x: float = valve_x_m + s_val * span_x
		var rad_here: float = comb_r_m if s_val < 0.24 else (lerpf(comb_r_m, tail_r_m, clampf((s_val - 0.24) / 0.16, 0.0, 1.0)) if s_val < 0.40 else tail_r_m)
		var world_y: float = center_y_m + field.pos_y[i] * maxf(0.008, rad_here - 0.006)
		var dir: Vector3 = Vector3.RIGHT if field.vel_x[i] >= 0.0 else Vector3.LEFT
		var side: Vector3 = Vector3.UP
		var spd: float = absf(field.vel_x[i])
		var streak_len: float = clampf(0.008 + spd * 0.0007, 0.008, 0.028)
		var streak_w: float = clampf(0.0020 + field.mass_frac[i] * 0.0018, 0.0020, 0.0040)
		var basis: Basis = Basis(side * streak_w, dir * streak_len, Vector3.FORWARD * streak_w)
		_mm.set_instance_transform(out_idx, Transform3D(basis, Vector3(world_x, world_y, field.pos_z[i])))
		_mm.set_instance_color(out_idx, Color(col.r, col.g, col.b, alpha))
		var hdr: float = clampf((tk - 520.0) / 1100.0, 0.0, 1.1) * dark_boost
		_mm.set_instance_custom_data(out_idx, Color(hdr, field.density[i], field.mass_frac[i], alpha))
		out_idx += 1
	_mm.visible_instance_count = out_idx


func update_level4(
	dt_s: float,
	u_profile: PackedFloat32Array,
	t_profile: PackedFloat32Array,
	p_profile: PackedFloat32Array,
	mdot_air_kg_s: float,
	n_norm: float,
	flame_lit: bool,
	surge_intensity: float,
	surge_phase: float,
	crouch_factor: float,
	intake_x_m: float,
	nozzle_x_m: float,
	center_y_m: float,
	lights_off: bool
) -> void:
	field.step_level4(
		dt_s, u_profile, t_profile, p_profile, mdot_air_kg_s, n_norm,
		flame_lit, surge_intensity, surge_phase, crouch_factor
	)
	var out_idx: int = 0
	var dark_boost: float = 1.65 if lights_off else 1.0
	var span_x: float = maxf(0.20, nozzle_x_m - intake_x_m)
	for i: int in range(field.max_particles):
		if field.alive[i] == 0:
			continue
		var life_t: float = clampf(field.age_s[i] / maxf(field.max_age_s[i], 0.01), 0.0, 1.0)
		var fade: float = sin(life_t * PI)
		var tk: float = field.temp_k[i]
		# Keep cool compressed intake air visibly cyan-tinted inside cutaway X-ray
		var col: Color = Color(0.28, 0.80, 1.0) if tk < 500.0 else ThermoOptics.blackbody_rgb(tk)
		var base_a: float = 0.45 if tk < 500.0 else ThermoOptics.thermal_opacity(tk, field.density[i], field.mass_frac[i])
		var alpha: float = clampf(base_a * fade, 0.0, 0.92)
		var s_val: float = field.pos_x[i]
		var world_x: float = intake_x_m + s_val * span_x
		# Flow rises gracefully through top combustor drum [0.34..0.66], then expands down into turbine
		var zone_y_off: float = 0.0
		if s_val >= 0.25 and s_val < 0.72:
			zone_y_off = 0.088 * sin(clampf((s_val - 0.25) / 0.47, 0.0, 1.0) * PI)
		var world_y: float = center_y_m + zone_y_off + field.pos_y[i] * 0.052
		var dir: Vector3 = Vector3.RIGHT if field.vel_x[i] >= 0.0 else Vector3.LEFT
		var side: Vector3 = Vector3.UP
		var spd: float = absf(field.vel_x[i])
		var streak_len: float = clampf(0.010 + spd * 0.0006, 0.010, 0.032)
		var streak_w: float = clampf(0.0022 + field.mass_frac[i] * 0.0016, 0.0022, 0.0040)
		var basis: Basis = Basis(side * streak_w, dir * streak_len, Vector3.FORWARD * streak_w)
		_mm.set_instance_transform(out_idx, Transform3D(basis, Vector3(world_x, world_y, field.pos_z[i])))
		_mm.set_instance_color(out_idx, Color(col.r, col.g, col.b, alpha))
		var hdr: float = clampf((tk - 520.0) / 1100.0, 0.15, 1.15) * dark_boost
		_mm.set_instance_custom_data(out_idx, Color(hdr, field.density[i], field.mass_frac[i], alpha))
		out_idx += 1
	_mm.visible_instance_count = out_idx


func update_level5(
	dt_s: float,
	u_profile: PackedFloat32Array,
	t_profile: PackedFloat32Array,
	p_profile: PackedFloat32Array,
	mdot_air_kg_s: float,
	n_norm: float,
	flame_lit: bool,
	surge_intensity: float,
	surge_phase: float,
	crouch_factor: float,
	intake_x_m: float,
	nozzle_x_m: float,
	center_y_m: float,
	lights_off: bool
) -> void:
	field.step_level5(
		dt_s, u_profile, t_profile, p_profile, mdot_air_kg_s, n_norm,
		flame_lit, surge_intensity, surge_phase, crouch_factor
	)
	var out_idx: int = 0
	var dark_boost: float = 1.65 if lights_off else 1.0
	var span_x: float = maxf(0.25, nozzle_x_m - intake_x_m)
	for i: int in range(field.max_particles):
		if field.alive[i] == 0:
			continue
		var life_t: float = clampf(field.age_s[i] / maxf(field.max_age_s[i], 0.01), 0.0, 1.0)
		var fade: float = sin(life_t * PI)
		var tk: float = field.temp_k[i]
		var col: Color = Color(0.28, 0.82, 1.0) if tk < 500.0 else ThermoOptics.blackbody_rgb(tk)
		var base_a: float = 0.44 if tk < 500.0 else ThermoOptics.thermal_opacity(tk, field.density[i], field.mass_frac[i])
		var alpha: float = clampf(base_a * fade, 0.0, 0.92)
		var s_val: float = field.pos_x[i]
		var world_x: float = intake_x_m + s_val * span_x
		# Straight inline flow tapers subtly inside converging nozzle [0.80..1.00]
		var rad_here: float = 0.056 if s_val < 0.78 else lerpf(0.056, 0.032, clampf((s_val - 0.78) / 0.22, 0.0, 1.0))
		var world_y: float = center_y_m + field.pos_y[i] * rad_here
		var dir: Vector3 = Vector3.RIGHT if field.vel_x[i] >= 0.0 else Vector3.LEFT
		var side: Vector3 = Vector3.UP
		var spd: float = absf(field.vel_x[i])
		var streak_len: float = clampf(0.012 + spd * 0.0007, 0.012, 0.036)
		var streak_w: float = clampf(0.0020 + field.mass_frac[i] * 0.0016, 0.0020, 0.0038)
		var basis: Basis = Basis(side * streak_w, dir * streak_len, Vector3.FORWARD * streak_w)
		_mm.set_instance_transform(out_idx, Transform3D(basis, Vector3(world_x, world_y, field.pos_z[i])))
		_mm.set_instance_color(out_idx, Color(col.r, col.g, col.b, alpha))
		var hdr: float = clampf((tk - 520.0) / 1100.0, 0.14, 1.15) * dark_boost
		_mm.set_instance_custom_data(out_idx, Color(hdr, field.density[i], field.mass_frac[i], alpha))
		out_idx += 1
	_mm.visible_instance_count = out_idx
