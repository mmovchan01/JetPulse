class_name JamJarVisual
extends Node3D

## Builds and animates the Level 1 virtual pulsejet rig entirely from code:
##   - Stand base & removable clamp mount (stand_installed)
##   - 3 distinct vessels: Aluminum Can (0.5 L opaque), Glass Jar (1.2 L translucent), Steel Can (1.8 L opaque)
##   - 3 distinct lids/necks: Standard, Wide Throat, Long Narrow Neck (plus live sandbox sizing)
## Driven strictly by JamJarState — no baked animations or fake glow loops.

var stand_clamp_group: Node3D
var vessel_root: Node3D
var glass_vessel_mesh: MeshInstance3D
var metal_vessel_mesh: MeshInstance3D
var lid_mesh: MeshInstance3D
var throat_mesh: MeshInstance3D
var inner_flame_mesh: MeshInstance3D
var throat_glow_mesh: MeshInstance3D
var exhaust_flame_mesh: MeshInstance3D
var cutaway_mesh: MeshInstance3D
var spark_mesh: MeshInstance3D
var flame_light: OmniLight3D
var spark_light: OmniLight3D
var shards_root: Node3D
var fuel_bottle_liquid: MeshInstance3D
var valve_wheel: Node3D
var ignition_switch_led: MeshInstance3D

var _glass_mat: ShaderMaterial
var _vessel_metal_mat: ShaderMaterial
var _lid_metal_mat: ShaderMaterial
var _flame_in_mat: ShaderMaterial
var _flame_ex_mat: ShaderMaterial
var _cutaway_mat: ShaderMaterial
var _spark_mat: StandardMaterial3D
var _led_mat: StandardMaterial3D
var _active_geo_sig: String = ""
var _last_shatter_counter: int = 0
var _shard_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_shard_rng.seed = 4201
	_init_materials()
	_build_stand()
	_build_vessel_assembly()
	_build_flames_and_cutaway()
	_build_controls_props()
	apply_geometry(JamJarParams.VesselType.ALUMINUM_CAN, 0.0005, 0.018, 0.036)


func _init_materials() -> void:
	var glass_shader: Shader = load("res://shaders/glass_vessel.gdshader")
	_glass_mat = ShaderMaterial.new()
	_glass_mat.shader = glass_shader

	var metal_shader: Shader = load("res://shaders/metal_heat.gdshader")
	_vessel_metal_mat = ShaderMaterial.new()
	_vessel_metal_mat.shader = metal_shader
	_vessel_metal_mat.set_shader_parameter("u_base_color", Color(0.76, 0.79, 0.82))
	_vessel_metal_mat.set_shader_parameter("u_base_roughness", 0.28)

	_lid_metal_mat = ShaderMaterial.new()
	_lid_metal_mat.shader = metal_shader
	_lid_metal_mat.set_shader_parameter("u_base_color", Color(0.56, 0.53, 0.50))
	_lid_metal_mat.set_shader_parameter("u_base_roughness", 0.38)

	var flame_shader: Shader = load("res://shaders/pulse_flame.gdshader")
	_flame_in_mat = ShaderMaterial.new()
	_flame_in_mat.shader = flame_shader
	_flame_in_mat.set_shader_parameter("u_is_exhaust", 0.0)

	_flame_ex_mat = ShaderMaterial.new()
	_flame_ex_mat.shader = flame_shader
	_flame_ex_mat.set_shader_parameter("u_is_exhaust", 1.0)

	var cut_shader: Shader = load("res://shaders/cutaway_field.gdshader")
	_cutaway_mat = ShaderMaterial.new()
	_cutaway_mat.shader = cut_shader

	_spark_mat = StandardMaterial3D.new()
	_spark_mat.albedo_color = Color(0.55, 0.85, 1.0)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = Color(0.45, 0.82, 1.0)
	_spark_mat.emission_energy_multiplier = 6.0
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.25, 0.25, 0.28)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.2, 0.2, 0.2)
	_led_mat.emission_energy_multiplier = 0.0


func _build_stand() -> void:
	var steel_mat: StandardMaterial3D = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.24, 0.25, 0.27)
	steel_mat.metallic = 0.82
	steel_mat.roughness = 0.45

	var base: MeshInstance3D = MeshInstance3D.new()
	var base_box: BoxMesh = BoxMesh.new()
	base_box.size = Vector3(0.36, 0.025, 0.28)
	base.mesh = base_box
	base.material_override = steel_mat
	base.position = Vector3(0.0, 0.0125, 0.0)
	base.name = "StandBase"
	add_child(base)

	# Removable clamp mount (part 1 of 3-part assembly)
	stand_clamp_group = Node3D.new()
	stand_clamp_group.name = "StandClampMount"
	add_child(stand_clamp_group)

	var post: MeshInstance3D = MeshInstance3D.new()
	var post_box: BoxMesh = BoxMesh.new()
	post_box.size = Vector3(0.030, 0.29, 0.030)
	post.mesh = post_box
	post.material_override = steel_mat
	post.position = Vector3(0.0, 0.155, -0.105)
	stand_clamp_group.add_child(post)

	var ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.056
	ring_mesh.outer_radius = 0.068
	ring.mesh = ring_mesh
	ring.material_override = steel_mat
	ring.position = Vector3(0.0, 0.092, 0.0)
	stand_clamp_group.add_child(ring)

	# Interactable socket target on stand base (install mount / fit vessel or lid)
	var stand_body: StaticBody3D = StaticBody3D.new()
	stand_body.set_meta("interact_id", "stand_mount")
	stand_body.set_meta("prompt_ru", "Установить крепление стенда / деталь")
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.34, 0.24, 0.26)
	col.shape = shape
	col.position = Vector3(0.0, 0.12, 0.0)
	stand_body.add_child(col)
	add_child(stand_body)


func _build_vessel_assembly() -> void:
	vessel_root = Node3D.new()
	vessel_root.position = Vector3(0.0, 0.125, 0.0)
	add_child(vessel_root)

	glass_vessel_mesh = MeshInstance3D.new()
	glass_vessel_mesh.material_override = _glass_mat
	glass_vessel_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vessel_root.add_child(glass_vessel_mesh)

	metal_vessel_mesh = MeshInstance3D.new()
	metal_vessel_mesh.material_override = _vessel_metal_mat
	vessel_root.add_child(metal_vessel_mesh)

	lid_mesh = MeshInstance3D.new()
	lid_mesh.material_override = _lid_metal_mat
	vessel_root.add_child(lid_mesh)

	throat_mesh = MeshInstance3D.new()
	throat_mesh.material_override = _lid_metal_mat
	vessel_root.add_child(throat_mesh)

	var wire_mat: StandardMaterial3D = StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.72, 0.50, 0.26)
	wire_mat.metallic = 0.85
	wire_mat.roughness = 0.35

	for side: float in [-1.0, 1.0]:
		var rod: MeshInstance3D = MeshInstance3D.new()
		var rod_m: CylinderMesh = CylinderMesh.new()
		rod_m.top_radius = 0.0022
		rod_m.bottom_radius = 0.0022
		rod_m.height = 0.055
		rod.mesh = rod_m
		rod.material_override = wire_mat
		rod.position = Vector3(side * 0.017, 0.088, 0.0)
		rod.rotation_degrees = Vector3(0.0, 0.0, side * 52.0)
		vessel_root.add_child(rod)

	spark_mesh = MeshInstance3D.new()
	var sp_sphere: SphereMesh = SphereMesh.new()
	sp_sphere.radius = 0.009
	sp_sphere.height = 0.018
	spark_mesh.mesh = sp_sphere
	spark_mesh.material_override = _spark_mat
	spark_mesh.position = Vector3(0.0, 0.072, 0.0)
	spark_mesh.visible = false
	vessel_root.add_child(spark_mesh)

	shards_root = Node3D.new()
	shards_root.name = "GlassShards"
	add_child(shards_root)


func _build_flames_and_cutaway() -> void:
	inner_flame_mesh = MeshInstance3D.new()
	var in_sphere: SphereMesh = SphereMesh.new()
	in_sphere.radius = 0.044
	in_sphere.height = 0.11
	in_sphere.radial_segments = 24
	in_sphere.rings = 14
	inner_flame_mesh.mesh = in_sphere
	inner_flame_mesh.material_override = _flame_in_mat
	inner_flame_mesh.position = Vector3(0.0, -0.004, 0.0)
	inner_flame_mesh.visible = false
	vessel_root.add_child(inner_flame_mesh)

	# Small bright core visible strictly inside the open neck lip even on opaque metal cans
	throat_glow_mesh = MeshInstance3D.new()
	var tg_sphere: SphereMesh = SphereMesh.new()
	tg_sphere.radius = 0.014
	tg_sphere.height = 0.028
	throat_glow_mesh.mesh = tg_sphere
	throat_glow_mesh.material_override = _flame_in_mat
	throat_glow_mesh.visible = false
	vessel_root.add_child(throat_glow_mesh)

	# Subsonic exhaust plume emerging from throat (tapered plume, NO Mach diamonds)
	exhaust_flame_mesh = MeshInstance3D.new()
	var ex_cone: CylinderMesh = CylinderMesh.new()
	ex_cone.top_radius = 0.036
	ex_cone.bottom_radius = 0.012
	ex_cone.height = 0.18
	ex_cone.radial_segments = 20
	ex_cone.cap_top = false
	ex_cone.cap_bottom = false
	exhaust_flame_mesh.mesh = ex_cone
	exhaust_flame_mesh.material_override = _flame_ex_mat
	exhaust_flame_mesh.position = Vector3(0.0, 0.21, 0.0)
	exhaust_flame_mesh.visible = false
	vessel_root.add_child(exhaust_flame_mesh)

	# Live cross-section cutaway field plane inside chamber & throat
	cutaway_mesh = MeshInstance3D.new()
	var plane: QuadMesh = QuadMesh.new()
	plane.size = Vector2(0.118, 0.235)
	cutaway_mesh.mesh = plane
	cutaway_mesh.material_override = _cutaway_mat
	cutaway_mesh.position = Vector3(0.0, 0.025, 0.0)
	vessel_root.add_child(cutaway_mesh)

	flame_light = OmniLight3D.new()
	flame_light.light_color = Color(1.0, 0.62, 0.22)
	flame_light.light_energy = 0.0
	flame_light.omni_range = 2.8
	flame_light.position = Vector3(0.0, 0.04, 0.0)
	vessel_root.add_child(flame_light)

	spark_light = OmniLight3D.new()
	spark_light.light_color = Color(0.45, 0.78, 1.0)
	spark_light.light_energy = 0.0
	spark_light.omni_range = 0.9
	spark_light.position = Vector3(0.0, 0.072, 0.0)
	vessel_root.add_child(spark_light)


func _build_controls_props() -> void:
	# Fuel reservoir bottle with live liquid level
	var bottle_glass: StandardMaterial3D = StandardMaterial3D.new()
	bottle_glass.albedo_color = Color(0.76, 0.85, 0.88, 0.35)
	bottle_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bottle_glass.roughness = 0.10

	var bottle: MeshInstance3D = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.036
	bm.bottom_radius = 0.036
	bm.height = 0.13
	bottle.mesh = bm
	bottle.material_override = bottle_glass
	bottle.position = Vector3(0.26, 0.065, -0.02)
	add_child(bottle)

	var liq_mat: StandardMaterial3D = StandardMaterial3D.new()
	liq_mat.albedo_color = Color(0.28, 0.68, 0.88, 0.75)
	liq_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fuel_bottle_liquid = MeshInstance3D.new()
	var lm: CylinderMesh = CylinderMesh.new()
	lm.top_radius = 0.032
	lm.bottom_radius = 0.032
	lm.height = 0.10
	fuel_bottle_liquid.mesh = lm
	fuel_bottle_liquid.material_override = liq_mat
	fuel_bottle_liquid.position = Vector3(0.26, 0.055, -0.02)
	add_child(fuel_bottle_liquid)

	# Brass fuel throttle valve wheel
	var brass_mat: StandardMaterial3D = StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.78, 0.58, 0.24)
	brass_mat.metallic = 0.88
	brass_mat.roughness = 0.32
	valve_wheel = Node3D.new()
	valve_wheel.position = Vector3(0.17, 0.08, 0.09)
	add_child(valve_wheel)
	var vw_mesh: MeshInstance3D = MeshInstance3D.new()
	var vw_torus: TorusMesh = TorusMesh.new()
	vw_torus.inner_radius = 0.018
	vw_torus.outer_radius = 0.028
	vw_mesh.mesh = vw_torus
	vw_mesh.material_override = brass_mat
	vw_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	valve_wheel.add_child(vw_mesh)

	var valve_body: StaticBody3D = StaticBody3D.new()
	valve_body.set_meta("interact_id", "bump_throttle")
	valve_body.set_meta("prompt_ru", "Подача топлива (+10 %)")
	var vcol: CollisionShape3D = CollisionShape3D.new()
	var vshape: SphereShape3D = SphereShape3D.new()
	vshape.radius = 0.048
	vcol.shape = vshape
	valve_body.add_child(vcol)
	valve_wheel.add_child(valve_body)

	# Ignition button box
	var box_mat: StandardMaterial3D = StandardMaterial3D.new()
	box_mat.albedo_color = Color(0.16, 0.17, 0.19)
	box_mat.roughness = 0.55
	var ign_box: MeshInstance3D = MeshInstance3D.new()
	var ibm: BoxMesh = BoxMesh.new()
	ibm.size = Vector3(0.085, 0.055, 0.09)
	ign_box.mesh = ibm
	ign_box.material_override = box_mat
	ign_box.position = Vector3(-0.25, 0.0275, 0.04)
	add_child(ign_box)

	ignition_switch_led = MeshInstance3D.new()
	var led_m: SphereMesh = SphereMesh.new()
	led_m.radius = 0.010
	led_m.height = 0.020
	ignition_switch_led.mesh = led_m
	ignition_switch_led.material_override = _led_mat
	ignition_switch_led.position = Vector3(-0.25, 0.060, 0.04)
	add_child(ignition_switch_led)

	var ign_body: StaticBody3D = StaticBody3D.new()
	ign_body.set_meta("interact_id", "toggle_igniter")
	ign_body.set_meta("prompt_ru", "Вкл/выкл искру зажигания")
	var icol: CollisionShape3D = CollisionShape3D.new()
	var ishape: BoxShape3D = BoxShape3D.new()
	ishape.size = Vector3(0.10, 0.08, 0.10)
	icol.shape = ishape
	ign_body.add_child(icol)
	ign_box.add_child(ign_body)

	# Copper fuel line
	var tube: MeshInstance3D = MeshInstance3D.new()
	var tm: CylinderMesh = CylinderMesh.new()
	tm.top_radius = 0.004
	tm.bottom_radius = 0.004
	tm.height = 0.25
	tube.mesh = tm
	var copper: StandardMaterial3D = StandardMaterial3D.new()
	copper.albedo_color = Color(0.76, 0.44, 0.26)
	copper.metallic = 0.90
	copper.roughness = 0.28
	tube.material_override = copper
	tube.position = Vector3(0.14, 0.095, 0.01)
	tube.rotation_degrees = Vector3(0.0, 0.0, 74.0)
	add_child(tube)


func apply_geometry(vessel_type: int, vol_m3: float, neck_diam_m: float, neck_len_m: float) -> void:
	var sig: String = "%d_%.4f_%.4f_%.4f" % [vessel_type, vol_m3, neck_diam_m, neck_len_m]
	if sig == _active_geo_sig:
		return
	_active_geo_sig = sig

	# Scale visually by cube root of chamber volume relative to 1.2 L reference
	var vol_scale: float = pow(clampf(vol_m3 / 0.0012, 0.35, 2.2), 1.0 / 3.0)
	var outer_r: float = 0.058 * vol_scale
	var height: float = 0.17 * vol_scale
	var throat_r: float = clampf(neck_diam_m * 0.88, 0.010, 0.028)
	var throat_h: float = clampf(neck_len_m * 1.15, 0.024, 0.075)

	var vessel_mesh_res: ArrayMesh = _build_hollow_jar_mesh(outer_r, height) if vessel_type == JamJarParams.VesselType.GLASS_JAR else _build_metal_can_mesh(outer_r * 0.96, height)
	glass_vessel_mesh.mesh = vessel_mesh_res
	metal_vessel_mesh.mesh = vessel_mesh_res

	if vessel_type == JamJarParams.VesselType.ALUMINUM_CAN:
		_vessel_metal_mat.set_shader_parameter("u_base_color", Color(0.78, 0.81, 0.84))
		_vessel_metal_mat.set_shader_parameter("u_base_roughness", 0.26)
	elif vessel_type == JamJarParams.VesselType.STEEL_CAN:
		_vessel_metal_mat.set_shader_parameter("u_base_color", Color(0.45, 0.44, 0.42))
		_vessel_metal_mat.set_shader_parameter("u_base_roughness", 0.44)

	# Hollow opaque metal collar lid (real aperture into the chamber!)
	lid_mesh.mesh = _build_hollow_tube_mesh(throat_r, maxf(outer_r * 0.90, throat_r + 0.010), 0.024)
	lid_mesh.position = Vector3(0.0, height * 0.46, 0.0)

	throat_mesh.mesh = _build_hollow_tube_mesh(throat_r, throat_r + 0.0045, throat_h)
	throat_mesh.position = Vector3(0.0, height * 0.46 + 0.020, 0.0)

	throat_glow_mesh.position = Vector3(0.0, height * 0.46 + 0.020 + throat_h * 0.35, 0.0)
	exhaust_flame_mesh.position = Vector3(0.0, height * 0.46 + 0.020 + throat_h + 0.082, 0.0)
	exhaust_flame_mesh.scale = Vector3(maxf(0.75, throat_r / 0.016), 1.0, maxf(0.75, throat_r / 0.016))
	cutaway_mesh.scale = Vector3(vol_scale, vol_scale, 1.0)
	inner_flame_mesh.scale = Vector3(vol_scale, vol_scale, vol_scale)


func update_from_state(s: JamJarState, cutaway_enabled: bool) -> void:
	apply_geometry(s.vessel_type, s.chamber_volume_m3, s.neck_diameter_m, s.neck_length_m)

	stand_clamp_group.visible = s.stand_installed
	var is_glass: bool = s.vessel_type == JamJarParams.VesselType.GLASS_JAR
	glass_vessel_mesh.visible = s.vessel_installed and is_glass and not s.shattered
	metal_vessel_mesh.visible = s.vessel_installed and not is_glass
	lid_mesh.visible = s.lid_installed
	throat_mesh.visible = s.lid_installed

	var cut_val: float = 1.0 if cutaway_enabled else 0.0
	var heat_norm: float = clampf(s.wall_heat_norm, 0.0, 1.2)
	var glass_heat_norm: float = clampf((s.wall_inner_temp_k - 293.15) / 550.0, 0.0, 1.0)

	_glass_mat.set_shader_parameter("u_heat_norm", glass_heat_norm)
	_glass_mat.set_shader_parameter("u_stress_norm", clampf(s.stress_ratio, 0.0, 1.5))
	_glass_mat.set_shader_parameter("u_crack_damage", clampf(s.crack_damage, 0.0, 1.0))
	_glass_mat.set_shader_parameter("u_soot_level", clampf(s.soot_level, 0.0, 1.0))
	_glass_mat.set_shader_parameter("u_cutaway", cut_val)

	# Metal vessels remain strictly OPAQUE unless cutaway_enabled is active!
	_vessel_metal_mat.set_shader_parameter("u_heat_norm", clampf(heat_norm, 0.0, 1.0))
	_vessel_metal_mat.set_shader_parameter("u_soot_level", clampf(s.soot_level, 0.0, 1.0))
	_vessel_metal_mat.set_shader_parameter("u_cutaway", cut_val)

	_lid_metal_mat.set_shader_parameter("u_heat_norm", clampf(heat_norm * 0.85, 0.0, 1.0))
	_lid_metal_mat.set_shader_parameter("u_soot_level", clampf(s.soot_level, 0.0, 1.0))
	_lid_metal_mat.set_shader_parameter("u_cutaway", cut_val)

	# Subtle visual thermal bulge on overheated metal vessel
	metal_vessel_mesh.scale = Vector3(1.045, 0.96, 1.045) if s.overheated else Vector3.ONE

	# Internal flame visible through glass wall OR when cutaway is enabled on metal!
	var active_flame: bool = (s.combustion_intensity > 0.02 or (s.ignited and s.running)) and not s.shattered and not s.overheated and s.vessel_installed
	inner_flame_mesh.visible = active_flame and (is_glass or cutaway_enabled)
	throat_glow_mesh.visible = active_flame and s.lid_installed
	exhaust_flame_mesh.visible = active_flame and s.cutaway_flow_norm > 0.03

	if active_flame:
		var intens: float = clampf(s.combustion_intensity * 1.4 + (0.22 if s.running else 0.0), 0.0, 1.5)
		_flame_in_mat.set_shader_parameter("u_intensity", intens)
		_flame_in_mat.set_shader_parameter("u_phi", clampf(s.equivalence_ratio, 0.0, 4.0))
		_flame_in_mat.set_shader_parameter("u_velocity_norm", s.cutaway_flow_norm)
		_flame_in_mat.set_shader_parameter("u_phase", s.cycle_phase_rad)
		_flame_in_mat.set_shader_parameter("u_soot", s.soot_level)

		_flame_ex_mat.set_shader_parameter("u_intensity", intens)
		_flame_ex_mat.set_shader_parameter("u_phi", clampf(s.equivalence_ratio, 0.0, 4.0))
		_flame_ex_mat.set_shader_parameter("u_velocity_norm", s.cutaway_flow_norm)
		_flame_ex_mat.set_shader_parameter("u_phase", s.cycle_phase_rad)
		_flame_ex_mat.set_shader_parameter("u_soot", s.soot_level)

		var lean_mix: float = clampf(1.0 - (s.equivalence_ratio - 0.55) / 1.4, 0.0, 1.0)
		var pulse_wave: float = pow(0.5 + 0.5 * sin(s.cycle_phase_rad), 2.0)
		flame_light.light_color = Color(0.45, 0.78, 1.0).lerp(Color(1.0, 0.56, 0.18), 1.0 - lean_mix)
		var vis_mult: float = 1.0 if (is_glass or cutaway_enabled) else 0.35
		flame_light.light_energy = intens * (0.25 + 1.95 * pulse_wave) * vis_mult
	else:
		flame_light.light_energy = lerpf(flame_light.light_energy, 0.0, 0.25)

	spark_mesh.visible = s.spark_flash > 0.15 and not s.shattered and not s.overheated and s.assembly_complete
	spark_light.light_energy = s.spark_flash * 1.6 if spark_mesh.visible else 0.0

	# Live cutaway plane
	cutaway_mesh.visible = cutaway_enabled and s.vessel_installed and not s.shattered
	_cutaway_mat.set_shader_parameter("u_enabled", cut_val)
	_cutaway_mat.set_shader_parameter("u_pressure_norm", s.cutaway_pressure_norm)
	_cutaway_mat.set_shader_parameter("u_temp_norm", s.cutaway_temp_norm)
	_cutaway_mat.set_shader_parameter("u_mixture_norm", s.cutaway_mixture_norm)
	_cutaway_mat.set_shader_parameter("u_flow_norm", s.cutaway_flow_norm)
	_cutaway_mat.set_shader_parameter("u_phase", s.cycle_phase_rad)

	valve_wheel.rotation_degrees = Vector3(0.0, 0.0, -s.throttle * 270.0)
	fuel_bottle_liquid.scale = Vector3(1.0, maxf(0.02, s.fuel_level_frac), 1.0)
	fuel_bottle_liquid.position.y = 0.005 + 0.050 * maxf(0.02, s.fuel_level_frac)

	if s.igniter_active and s.assembly_complete and not s.shattered and not s.overheated:
		_led_mat.emission = Color(0.25, 0.85, 1.0)
		_led_mat.emission_energy_multiplier = 3.0
	elif s.failed:
		_led_mat.emission = Color(1.0, 0.22, 0.14)
		_led_mat.emission_energy_multiplier = 2.4
	else:
		_led_mat.emission_energy_multiplier = 0.0

	if s.shatter_event_counter > _last_shatter_counter:
		_last_shatter_counter = s.shatter_event_counter
		_spawn_glass_shards()
	elif not s.shattered and shards_root.get_child_count() > 0:
		clear_shards()


func clear_shards() -> void:
	for child: Node in shards_root.get_children():
		child.queue_free()


func reset_visual_counters() -> void:
	_last_shatter_counter = 0
	clear_shards()


func _spawn_glass_shards() -> void:
	clear_shards()
	var shard_mat: StandardMaterial3D = StandardMaterial3D.new()
	shard_mat.albedo_color = Color(0.82, 0.94, 0.96, 0.65)
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mat.roughness = 0.08
	shard_mat.metallic = 0.05

	for _i: int in range(18):
		var rb: RigidBody3D = RigidBody3D.new()
		rb.mass = 0.012
		var angle: float = _shard_rng.randf_range(0.0, TAU)
		var height: float = _shard_rng.randf_range(0.05, 0.18)
		rb.position = Vector3(cos(angle) * 0.055, height, sin(angle) * 0.055)

		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(
			_shard_rng.randf_range(0.016, 0.036),
			_shard_rng.randf_range(0.018, 0.042),
			0.004
		)
		mi.mesh = bm
		mi.material_override = shard_mat
		rb.add_child(mi)

		var col: CollisionShape3D = CollisionShape3D.new()
		var sh: BoxShape3D = BoxShape3D.new()
		sh.size = bm.size
		col.shape = sh
		rb.add_child(col)

		shards_root.add_child(rb)
		var out_dir: Vector3 = Vector3(cos(angle), _shard_rng.randf_range(0.15, 0.65), sin(angle)).normalized()
		rb.apply_central_impulse(out_dir * _shard_rng.randf_range(0.018, 0.048))


func _build_hollow_jar_mesh(outer_r: float, height: float) -> ArrayMesh:
	var profile: Array[Vector2] = [
		Vector2(0.0, -height * 0.5),
		Vector2(outer_r * 0.90, -height * 0.5),
		Vector2(outer_r, -height * 0.42),
		Vector2(outer_r, height * 0.24),
		Vector2(outer_r * 0.86, height * 0.42),
		Vector2(outer_r * 0.84, height * 0.50),
	]
	return _lathe_profile(profile, 28)


func _build_metal_can_mesh(outer_r: float, height: float) -> ArrayMesh:
	var profile: Array[Vector2] = [
		Vector2(0.0, -height * 0.5),
		Vector2(outer_r * 0.95, -height * 0.5),
		Vector2(outer_r, -height * 0.46),
		Vector2(outer_r, height * 0.44),
		Vector2(outer_r * 0.92, height * 0.50),
	]
	return _lathe_profile(profile, 28)


func _build_hollow_tube_mesh(inner_r: float, outer_r: float, height: float) -> ArrayMesh:
	var profile: Array[Vector2] = [
		Vector2(inner_r, 0.0),
		Vector2(outer_r, 0.0),
		Vector2(outer_r, height),
		Vector2(inner_r, height),
		Vector2(inner_r, 0.0),
	]
	return _lathe_profile(profile, 24)


func _lathe_profile(profile: Array[Vector2], segments: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(profile.size() - 1):
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		var v0: float = float(i) / float(profile.size() - 1)
		var v1: float = float(i + 1) / float(profile.size() - 1)
		for s: int in range(segments):
			var a0: float = float(s) / float(segments) * TAU
			var a1: float = float(s + 1) / float(segments) * TAU
			var u0: float = float(s) / float(segments)
			var u1: float = float(s + 1) / float(segments)

			var c00: Vector3 = Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var c10: Vector3 = Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var c01: Vector3 = Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var c11: Vector3 = Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(c00)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(c10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(c11)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(c00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(c11)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(c01)

	st.generate_normals()
	return st.commit()
