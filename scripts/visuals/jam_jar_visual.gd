class_name JamJarVisual
extends Node3D

## Hero-detail Level 1 virtual pulsejet rig built entirely in procedural 3D:
##   - Heavy cast-iron beveled stand with rubber leveling feet, hex bolts, sliding clamp collar & thumbscrew
##   - 3 distinct detailed vessels:
##       * Aluminum Can (0.5 L necked beverage profile, rolled chime, opaque metal)
##       * Glass Jar (1.2 L double-walled soda-lime jar with neck thread rings, translucent)
##       * Steel Can (1.8 L corrugated tin profile with stiffening ribs & rolled beads, opaque metal)
##   - 3 distinct stepped hollow flange lids/necks with hex collar & flared lip
##   - Ceramic spark insulators, HV ignition wires, reagent fuel bottle w/ ribbed cap,
##     machined brass needle-valve block, copper fuel line w/ compression nuts.
## Driven strictly by JamJarState — zero baked animations.

var stand_clamp_group: Node3D
var vessel_root: Node3D
var electrodes_group: Node3D
var hv_cable_mesh: MeshInstance3D
var glass_vessel_mesh: MeshInstance3D
var metal_vessel_mesh: MeshInstance3D
var lid_mesh: MeshInstance3D
var throat_mesh: MeshInstance3D
var inner_flame_mesh: MeshInstance3D
var throat_glow_mesh: MeshInstance3D
var exhaust_flame_mesh: MeshInstance3D
var shimmer_mesh: MeshInstance3D
var cutaway_mesh: MeshInstance3D
var spark_mesh: MeshInstance3D
var flame_light: OmniLight3D
var spark_light: OmniLight3D
var shards_root: Node3D
var fuel_bottle_liquid: MeshInstance3D
var valve_wheel: Node3D
var ignition_switch_led: MeshInstance3D
var diffuser_cone_mesh: MeshInstance3D
var diffuser_group: Node3D
var jar_label_mesh: MeshInstance3D
var jar_drops_mesh: MeshInstance3D
var soot_ring_mesh: MeshInstance3D
var ghost_vessel_mesh: MeshInstance3D
var ghost_lid_mesh: MeshInstance3D
var lbl_stand: Label3D
var lbl_fuel: Label3D
var lbl_spark: Label3D

var _glass_mat: ShaderMaterial
var _vessel_metal_mat: ShaderMaterial
var _lid_metal_mat: ShaderMaterial
var _flame_in_mat: ShaderMaterial
var _flame_ex_mat: ShaderMaterial
var _shimmer_mat: ShaderMaterial
var _shimmer_allowed: bool = true
var _cutaway_mat: ShaderMaterial
var flow_particles: FlowParticleSystem
var _lights_off: bool = false
var _last_sim_t: float = 0.0
var _spark_mat: StandardMaterial3D
var _led_mat: StandardMaterial3D
var _valve_mat: StandardMaterial3D
var _ign_box_mat: StandardMaterial3D
var _hovered_interact_id: String = ""
var _brushed_norm: ImageTexture
var _scratch_rough: ImageTexture
var _active_geo_sig: String = ""
var _last_shatter_counter: int = 0
var _shard_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_shard_rng.seed = 4201
	_brushed_norm = ProceduralTextures.make_brushed_metal_normal(128)
	_scratch_rough = ProceduralTextures.make_scratch_roughness(256)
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
	_vessel_metal_mat.set_shader_parameter("u_base_color", Color(0.80, 0.83, 0.86))
	_vessel_metal_mat.set_shader_parameter("u_base_roughness", 0.24)

	_lid_metal_mat = ShaderMaterial.new()
	_lid_metal_mat.shader = metal_shader
	_lid_metal_mat.set_shader_parameter("u_base_color", Color(0.82, 0.64, 0.26))
	_lid_metal_mat.set_shader_parameter("u_base_roughness", 0.26)

	var flame_shader: Shader = load("res://shaders/pulse_flame.gdshader")
	_flame_in_mat = ShaderMaterial.new()
	_flame_in_mat.shader = flame_shader

	_flame_ex_mat = ShaderMaterial.new()
	_flame_ex_mat.shader = flame_shader

	var shimmer_shader: Shader = load("res://shaders/heat_shimmer.gdshader")
	_shimmer_mat = ShaderMaterial.new()
	_shimmer_mat.shader = shimmer_shader

	var cut_shader: Shader = load("res://shaders/cutaway_field.gdshader")
	_cutaway_mat = ShaderMaterial.new()
	_cutaway_mat.shader = cut_shader

	_spark_mat = StandardMaterial3D.new()
	_spark_mat.albedo_color = Color(0.60, 0.90, 1.0)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = Color(0.45, 0.85, 1.0)
	_spark_mat.emission_energy_multiplier = 7.5
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.22, 0.22, 0.25)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.2, 0.2, 0.2)
	_led_mat.emission_energy_multiplier = 0.0


func _make_metal(col: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = rough
	m.roughness_texture = _scratch_rough
	m.normal_enabled = true
	m.normal_texture = _brushed_norm
	m.normal_scale = 0.05
	return m


func _build_stand() -> void:
	var cast_iron: StandardMaterial3D = _make_metal(Color(0.16, 0.17, 0.19), 0.82, 0.46)
	var steel_rod: StandardMaterial3D = _make_metal(Color(0.76, 0.78, 0.82), 0.96, 0.20)
	var brass_mat: StandardMaterial3D = _make_metal(Color(0.84, 0.64, 0.26), 0.94, 0.26)
	var rubber_mat: StandardMaterial3D = StandardMaterial3D.new()
	rubber_mat.albedo_color = Color(0.07, 0.07, 0.08)
	rubber_mat.roughness = 0.88

	# Off-white heat-resistant speckled ceramic square tile + soft contact shadow beneath the stand
	var tile_pbr: Dictionary = ProceduralTextures.make_ceramic_tile_pbr(256)
	var tile_mat: StandardMaterial3D = StandardMaterial3D.new()
	tile_mat.albedo_texture = tile_pbr["albedo"]
	tile_mat.normal_enabled = true
	tile_mat.normal_texture = tile_pbr["normal"]
	tile_mat.normal_scale = 0.45
	tile_mat.roughness = 0.68
	tile_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var tile_mi: MeshInstance3D = MeshInstance3D.new()
	var tlm: BoxMesh = BoxMesh.new()
	tlm.size = Vector3(0.42, 0.014, 0.34)
	tile_mi.mesh = tlm
	tile_mi.material_override = tile_mat
	tile_mi.position = Vector3(0.0, 0.007, 0.0)
	add_child(tile_mi)

	var sh_mat: StandardMaterial3D = StandardMaterial3D.new()
	sh_mat.albedo_texture = ProceduralTextures.make_contact_shadow_texture(128)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var csh: MeshInstance3D = MeshInstance3D.new()
	var cqm: QuadMesh = QuadMesh.new()
	cqm.size = Vector2(0.19, 0.19)
	csh.mesh = cqm
	csh.material_override = sh_mat
	csh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	csh.position = Vector3(0.0, 0.037, 0.0)
	add_child(csh)

	# Heavy beveled cast-iron base plate with 4 rubber feet and 4 corner hex bolts
	var base: MeshInstance3D = MeshInstance3D.new()
	var base_box: BoxMesh = BoxMesh.new()
	base_box.size = Vector3(0.38, 0.022, 0.30)
	base.mesh = base_box
	base.material_override = cast_iron
	base.position = Vector3(0.0, 0.017, 0.0)
	base.name = "StandBase"
	add_child(base)

	var top_plate: MeshInstance3D = MeshInstance3D.new()
	var tp_box: BoxMesh = BoxMesh.new()
	tp_box.size = Vector3(0.34, 0.008, 0.26)
	top_plate.mesh = tp_box
	top_plate.material_override = _make_metal(Color(0.24, 0.26, 0.28), 0.88, 0.34)
	top_plate.position = Vector3(0.0, 0.032, 0.0)
	add_child(top_plate)

	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot: MeshInstance3D = MeshInstance3D.new()
			var fm: CylinderMesh = CylinderMesh.new()
			fm.top_radius = 0.016
			fm.bottom_radius = 0.018
			fm.height = 0.008
			foot.mesh = fm
			foot.material_override = rubber_mat
			foot.position = Vector3(sx * 0.16, 0.004, sz * 0.12)
			add_child(foot)

			var bolt: MeshInstance3D = MeshInstance3D.new()
			var bm: CylinderMesh = CylinderMesh.new()
			bm.top_radius = 0.008
			bm.bottom_radius = 0.008
			bm.height = 0.010
			bm.radial_segments = 6
			bolt.mesh = bm
			bolt.material_override = steel_rod
			bolt.position = Vector3(sx * 0.145, 0.039, sz * 0.105)
			add_child(bolt)

	# Removable precision clamp mount (part 1 of 3-part assembly)
	stand_clamp_group = Node3D.new()
	stand_clamp_group.name = "StandClampMount"
	add_child(stand_clamp_group)

	# Base mounting flange collar
	var flange: MeshInstance3D = MeshInstance3D.new()
	var flm: CylinderMesh = CylinderMesh.new()
	flm.top_radius = 0.026
	flm.bottom_radius = 0.032
	flm.height = 0.020
	flange.mesh = flm
	flange.material_override = cast_iron
	flange.position = Vector3(0.0, 0.044, -0.105)
	stand_clamp_group.add_child(flange)

	# Polished stainless vertical column
	var post: MeshInstance3D = MeshInstance3D.new()
	var post_cyl: CylinderMesh = CylinderMesh.new()
	post_cyl.top_radius = 0.011
	post_cyl.bottom_radius = 0.011
	post_cyl.height = 0.30
	post_cyl.radial_segments = 24
	post.mesh = post_cyl
	post.material_override = steel_rod
	post.position = Vector3(0.0, 0.19, -0.105)
	stand_clamp_group.add_child(post)

	# Sliding bosshead collar + brass thumbscrew + twin clamp arm
	var boss: MeshInstance3D = MeshInstance3D.new()
	var bsm: BoxMesh = BoxMesh.new()
	bsm.size = Vector3(0.044, 0.038, 0.056)
	boss.mesh = bsm
	boss.material_override = cast_iron
	boss.position = Vector3(0.0, 0.105, -0.095)
	stand_clamp_group.add_child(boss)

	var thumb: MeshInstance3D = MeshInstance3D.new()
	var thm: CylinderMesh = CylinderMesh.new()
	thm.top_radius = 0.012
	thm.bottom_radius = 0.012
	thm.height = 0.024
	thm.radial_segments = 16
	thumb.mesh = thm
	thumb.material_override = brass_mat
	thumb.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	thumb.position = Vector3(0.032, 0.105, -0.105)
	stand_clamp_group.add_child(thumb)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var arm_m: BoxMesh = BoxMesh.new()
	arm_m.size = Vector3(0.022, 0.016, 0.058)
	arm.mesh = arm_m
	arm.material_override = steel_rod
	arm.position = Vector3(0.0, 0.105, -0.068)
	stand_clamp_group.add_child(arm)

	# Split rubber-lined ring clamp embracing vessel waist
	var ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.056
	ring_mesh.outer_radius = 0.067
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 16
	ring.mesh = ring_mesh
	ring.material_override = rubber_mat
	ring.position = Vector3(0.0, 0.105, 0.0)
	stand_clamp_group.add_child(ring)

	var outer_band: MeshInstance3D = MeshInstance3D.new()
	var ob_mesh: TorusMesh = TorusMesh.new()
	ob_mesh.inner_radius = 0.065
	ob_mesh.outer_radius = 0.070
	ob_mesh.rings = 32
	ob_mesh.ring_segments = 12
	outer_band.mesh = ob_mesh
	outer_band.material_override = steel_rod
	outer_band.position = Vector3(0.0, 0.105, 0.0)
	stand_clamp_group.add_child(outer_band)

	# Interactable socket target on stand base (layer 2 = raycast-only so physics shards never collide with it!)
	var stand_body: StaticBody3D = StaticBody3D.new()
	stand_body.collision_layer = 2
	stand_body.collision_mask = 0
	stand_body.set_meta("interact_id", "stand_mount")
	stand_body.set_meta("prompt_ru", "Установить крепление стенда / деталь")
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.36, 0.25, 0.28)
	col.shape = shape
	col.position = Vector3(0.0, 0.125, 0.0)
	stand_body.add_child(col)
	add_child(stand_body)


func _build_vessel_assembly() -> void:
	vessel_root = Node3D.new()
	vessel_root.position = Vector3(0.0, 0.128, 0.0)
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

	# Internal copper conical diffuser baffle + 4 copper wire struts hooking over jar rim!
	diffuser_group = Node3D.new()
	vessel_root.add_child(diffuser_group)
	var copper_diff_mat: StandardMaterial3D = _make_metal(Color(0.84, 0.44, 0.22), 0.92, 0.28)
	copper_diff_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	diffuser_cone_mesh = MeshInstance3D.new()
	var dfm: CylinderMesh = CylinderMesh.new()
	dfm.top_radius = 0.015
	dfm.bottom_radius = 0.033
	dfm.height = 0.032
	dfm.radial_segments = 32
	dfm.cap_bottom = false
	diffuser_cone_mesh.mesh = dfm
	diffuser_cone_mesh.material_override = copper_diff_mat
	diffuser_cone_mesh.position = Vector3(0.0, 0.038, 0.0)
	diffuser_group.add_child(diffuser_cone_mesh)
	for wi: int in range(4):
		var wa: float = float(wi) * PI * 0.5 + 0.65
		var ca: float = cos(wa)
		var sa: float = sin(wa)
		_add_pipe_between(diffuser_group, Vector3(ca * 0.017, 0.052, sa * 0.017), Vector3(ca * 0.042, 0.078, sa * 0.042), 0.0012, copper_diff_mat)
		_add_pipe_between(diffuser_group, Vector3(ca * 0.042, 0.078, sa * 0.042), Vector3(ca * 0.050, 0.078, sa * 0.050), 0.0012, copper_diff_mat)

	# Side-angled vintage paper jam label (doesn't obstruct flame view!) + subtle condensation droplets
	var jl_mat: StandardMaterial3D = StandardMaterial3D.new()
	jl_mat.albedo_texture = ProceduralTextures.make_jam_label_texture(128, 96)
	jl_mat.roughness = 0.84
	jl_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	jar_label_mesh = MeshInstance3D.new()
	var jlm: CylinderMesh = CylinderMesh.new()
	jlm.top_radius = 0.0595; jlm.bottom_radius = 0.0595; jlm.height = 0.056; jlm.radial_segments = 24
	jar_label_mesh.mesh = jlm
	jar_label_mesh.material_override = jl_mat
	jar_label_mesh.position = Vector3(0.0, -0.018, 0.0)
	# Trim to curved patch on left-rear side via tiny plane-curved surface using scale/rotation hack or ArrayMesh:
	var jst: SurfaceTool = SurfaceTool.new()
	jst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for si: int in range(12):
		var a0: float = -2.45 + float(si) / 12.0 * 1.45
		var a1: float = -2.45 + float(si + 1) / 12.0 * 1.45
		var u0: float = float(si) / 12.0
		var u1: float = float(si + 1) / 12.0
		var p00: Vector3 = Vector3(cos(a0) * 0.0595, -0.028, sin(a0) * 0.0595)
		var p10: Vector3 = Vector3(cos(a1) * 0.0595, -0.028, sin(a1) * 0.0595)
		var p01: Vector3 = Vector3(cos(a0) * 0.0595, 0.028, sin(a0) * 0.0595)
		var p11: Vector3 = Vector3(cos(a1) * 0.0595, 0.028, sin(a1) * 0.0595)
		jst.set_uv(Vector2(u0, 1.0)); jst.add_vertex(p00)
		jst.set_uv(Vector2(u1, 1.0)); jst.add_vertex(p10)
		jst.set_uv(Vector2(u1, 0.0)); jst.add_vertex(p11)
		jst.set_uv(Vector2(u0, 1.0)); jst.add_vertex(p00)
		jst.set_uv(Vector2(u1, 0.0)); jst.add_vertex(p11)
		jst.set_uv(Vector2(u0, 0.0)); jst.add_vertex(p01)
	jst.generate_normals()
	jar_label_mesh.mesh = jst.commit()
	vessel_root.add_child(jar_label_mesh)

	var dr_mat: StandardMaterial3D = StandardMaterial3D.new()
	dr_mat.albedo_color = Color(0.86, 0.94, 1.0, 0.09)
	dr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dr_mat.roughness = 0.06
	dr_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dr_mat.albedo_texture = ProceduralTextures.make_droplet_texture(128)
	jar_drops_mesh = MeshInstance3D.new()
	var drm: CylinderMesh = CylinderMesh.new()
	drm.top_radius = 0.0535; drm.bottom_radius = 0.0535; drm.height = 0.105; drm.radial_segments = 32
	drm.cap_top = false; drm.cap_bottom = false
	jar_drops_mesh.mesh = drm
	jar_drops_mesh.material_override = dr_mat
	jar_drops_mesh.position = Vector3(0.0, -0.008, 0.0)
	jar_drops_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vessel_root.add_child(jar_drops_mesh)

	# Soot halo decal around exhaust hole on lid top
	var sr_mat: StandardMaterial3D = StandardMaterial3D.new()
	sr_mat.albedo_texture = ProceduralTextures.make_contact_shadow_texture(128)
	sr_mat.albedo_color = Color(0.06, 0.05, 0.04, 0.55)
	sr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sr_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sr_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soot_ring_mesh = MeshInstance3D.new()
	var srm: QuadMesh = QuadMesh.new()
	srm.size = Vector2(0.068, 0.068)
	soot_ring_mesh.mesh = srm
	soot_ring_mesh.material_override = sr_mat
	soot_ring_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	soot_ring_mesh.position = Vector3(0.0, 0.098, 0.0)
	vessel_root.add_child(soot_ring_mesh)

	# Translucent amber assembly ghost silhouettes (make stand self-explanatory before parts are installed!)
	var ghost_mat: StandardMaterial3D = StandardMaterial3D.new()
	ghost_mat.albedo_color = Color(0.96, 0.68, 0.24, 0.22)
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.emission_enabled = true
	ghost_mat.emission = Color(0.96, 0.66, 0.22)
	ghost_mat.emission_energy_multiplier = 0.65
	ghost_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	ghost_vessel_mesh = MeshInstance3D.new()
	var gvm: CylinderMesh = CylinderMesh.new()
	gvm.top_radius = 0.056; gvm.bottom_radius = 0.056; gvm.height = 0.15; gvm.radial_segments = 24
	ghost_vessel_mesh.mesh = gvm
	ghost_vessel_mesh.material_override = ghost_mat
	ghost_vessel_mesh.visible = false
	vessel_root.add_child(ghost_vessel_mesh)

	ghost_lid_mesh = MeshInstance3D.new()
	var glm: CylinderMesh = CylinderMesh.new()
	glm.top_radius = 0.048; glm.bottom_radius = 0.050; glm.height = 0.028; glm.radial_segments = 24
	ghost_lid_mesh.mesh = glm
	ghost_lid_mesh.material_override = ghost_mat
	ghost_lid_mesh.position = Vector3(0.0, 0.088, 0.0)
	ghost_lid_mesh.visible = false
	vessel_root.add_child(ghost_lid_mesh)

	# Porcelain spark plug insulators + tungsten/copper electrodes
	var ceramic_mat: StandardMaterial3D = StandardMaterial3D.new()
	ceramic_mat.albedo_color = Color(0.92, 0.90, 0.86)
	ceramic_mat.roughness = 0.22
	var wire_mat: StandardMaterial3D = _make_metal(Color(0.84, 0.56, 0.28), 0.92, 0.26)
	var hv_cable: StandardMaterial3D = StandardMaterial3D.new()
	hv_cable.albedo_color = Color(0.68, 0.18, 0.14)
	hv_cable.roughness = 0.45

	electrodes_group = Node3D.new()
	electrodes_group.name = "ElectrodesGroup"
	vessel_root.add_child(electrodes_group)

	for side: float in [-1.0, 1.0]:
		var ins: MeshInstance3D = MeshInstance3D.new()
		var ins_m: CylinderMesh = CylinderMesh.new()
		ins_m.top_radius = 0.0055
		ins_m.bottom_radius = 0.0068
		ins_m.height = 0.022
		ins.mesh = ins_m
		ins.material_override = ceramic_mat
		ins.position = Vector3(side * 0.042, 0.104, 0.0)
		ins.rotation_degrees = Vector3(0.0, 0.0, side * 52.0)
		electrodes_group.add_child(ins)

		var rod: MeshInstance3D = MeshInstance3D.new()
		var rod_m: CylinderMesh = CylinderMesh.new()
		rod_m.top_radius = 0.0020
		rod_m.bottom_radius = 0.0020
		rod_m.height = 0.062
		rod.mesh = rod_m
		rod.material_override = wire_mat
		rod.position = Vector3(side * 0.020, 0.088, 0.0)
		rod.rotation_degrees = Vector3(0.0, 0.0, side * 52.0)
		electrodes_group.add_child(rod)

	# HV cable run connecting ignition box cleanly to left porcelain electrode (updates dynamically on shatter!)
	hv_cable_mesh = _add_pipe_between(self, Vector3(-0.23, 0.062, 0.045), Vector3(-0.048, 0.228, 0.0), 0.0036, hv_cable)

	spark_mesh = MeshInstance3D.new()
	var sp_sphere: SphereMesh = SphereMesh.new()
	sp_sphere.radius = 0.009
	sp_sphere.height = 0.018
	spark_mesh.mesh = sp_sphere
	spark_mesh.material_override = _spark_mat
	spark_mesh.position = Vector3(0.0, 0.072, 0.0)
	spark_mesh.visible = false
	electrodes_group.add_child(spark_mesh)

	shards_root = Node3D.new()
	shards_root.name = "GlassShards"
	add_child(shards_root)


func _build_flames_and_cutaway() -> void:
	inner_flame_mesh = MeshInstance3D.new()
	var in_sphere: SphereMesh = SphereMesh.new()
	in_sphere.radius = 0.044
	in_sphere.height = 0.115
	in_sphere.radial_segments = 28
	in_sphere.rings = 16
	inner_flame_mesh.mesh = in_sphere
	inner_flame_mesh.material_override = _flame_in_mat
	inner_flame_mesh.position = Vector3(0.0, -0.004, 0.0)
	inner_flame_mesh.visible = false
	vessel_root.add_child(inner_flame_mesh)

	throat_glow_mesh = MeshInstance3D.new()
	var tg_sphere: SphereMesh = SphereMesh.new()
	tg_sphere.radius = 0.014
	tg_sphere.height = 0.028
	throat_glow_mesh.mesh = tg_sphere
	throat_glow_mesh.material_override = _flame_in_mat
	throat_glow_mesh.visible = false
	vessel_root.add_child(throat_glow_mesh)

	exhaust_flame_mesh = MeshInstance3D.new()
	var ex_cone: CylinderMesh = CylinderMesh.new()
	ex_cone.top_radius = 0.004
	ex_cone.bottom_radius = 0.020
	ex_cone.height = 0.22
	ex_cone.radial_segments = 24
	ex_cone.cap_top = false
	ex_cone.cap_bottom = false
	exhaust_flame_mesh.mesh = ex_cone
	exhaust_flame_mesh.material_override = _flame_ex_mat
	exhaust_flame_mesh.position = Vector3(0.0, 0.22, 0.0)
	exhaust_flame_mesh.visible = false
	var ex_core_mi: MeshInstance3D = MeshInstance3D.new()
	var ex_core_cone: CylinderMesh = CylinderMesh.new()
	ex_core_cone.top_radius = 0.002
	ex_core_cone.bottom_radius = 0.011
	ex_core_cone.height = 0.135
	ex_core_cone.radial_segments = 16
	ex_core_cone.cap_top = false
	ex_core_cone.cap_bottom = false
	ex_core_mi.mesh = ex_core_cone
	ex_core_mi.material_override = _flame_in_mat
	ex_core_mi.position = Vector3(0.0, -0.042, 0.0)
	exhaust_flame_mesh.add_child(ex_core_mi)
	vessel_root.add_child(exhaust_flame_mesh)

	# Restrained exhaust heat shimmer cone (toggled OFF on Low quality preset)
	shimmer_mesh = MeshInstance3D.new()
	var sh_cone: CylinderMesh = CylinderMesh.new()
	sh_cone.top_radius = 0.036
	sh_cone.bottom_radius = 0.022
	sh_cone.height = 0.28
	sh_cone.radial_segments = 16
	sh_cone.cap_top = false
	sh_cone.cap_bottom = false
	shimmer_mesh.mesh = sh_cone
	shimmer_mesh.material_override = _shimmer_mat
	shimmer_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shimmer_mesh.position = Vector3(0.0, 0.30, 0.0)
	shimmer_mesh.visible = false
	vessel_root.add_child(shimmer_mesh)

	cutaway_mesh = MeshInstance3D.new()
	var plane: QuadMesh = QuadMesh.new()
	plane.size = Vector2(0.106, 0.162)
	cutaway_mesh.mesh = plane
	cutaway_mesh.material_override = _cutaway_mat
	cutaway_mesh.position = Vector3(0.0, 0.002, 0.001)
	vessel_root.add_child(cutaway_mesh)
	flow_particles = FlowParticleSystem.new(9001)
	vessel_root.add_child(flow_particles)

	# Place flame light slightly in front of jar so inverse-square falloff never blasts glass white
	flame_light = OmniLight3D.new()
	flame_light.light_color = Color(1.0, 0.56, 0.16)
	flame_light.light_energy = 0.0
	flame_light.omni_range = 2.6
	flame_light.omni_attenuation = 2.0
	flame_light.position = Vector3(0.0, 0.05, 0.16)
	vessel_root.add_child(flame_light)

	spark_light = OmniLight3D.new()
	spark_light.light_color = Color(0.45, 0.80, 1.0)
	spark_light.light_energy = 0.0
	spark_light.omni_range = 1.2
	spark_light.position = Vector3(0.0, 0.072, 0.0)
	vessel_root.add_child(spark_light)


func _build_controls_props() -> void:
	# Reagent fuel bottle with beveled shoulder, blue ribbed cap & brass barb fitting
	var bottle_glass: StandardMaterial3D = StandardMaterial3D.new()
	bottle_glass.albedo_color = Color(0.76, 0.86, 0.88, 0.24)
	bottle_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bottle_glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	bottle_glass.roughness = 0.08
	bottle_glass.clearcoat_enabled = true
	bottle_glass.clearcoat = 0.72
	bottle_glass.clearcoat_roughness = 0.06

	var bottle_profile: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(0.036, 0.0),
		Vector2(0.038, 0.010),
		Vector2(0.038, 0.095),
		Vector2(0.024, 0.118),
		Vector2(0.018, 0.125),
		Vector2(0.018, 0.138),
	]
	var bottle: MeshInstance3D = MeshInstance3D.new()
	bottle.mesh = _lathe_profile(bottle_profile, 28)
	bottle.material_override = bottle_glass
	bottle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bottle.position = Vector3(0.27, 0.012, -0.02)
	add_child(bottle)

	# Dark printed reagent label band on fuel bottle
	var lbl_band: MeshInstance3D = MeshInstance3D.new()
	var lbm: CylinderMesh = CylinderMesh.new()
	lbm.top_radius = 0.0388
	lbm.bottom_radius = 0.0388
	lbm.height = 0.036
	lbm.cap_top = false
	lbm.cap_bottom = false
	lbl_band.mesh = lbm
	var lbl_mat: StandardMaterial3D = StandardMaterial3D.new()
	lbl_mat.albedo_color = Color(0.14, 0.22, 0.30)
	lbl_mat.roughness = 0.65
	lbl_band.material_override = lbl_mat
	lbl_band.position = Vector3(0.27, 0.062, -0.02)
	add_child(lbl_band)

	var cap_mat: StandardMaterial3D = StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.12, 0.32, 0.60)
	cap_mat.roughness = 0.45
	var cap: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.021
	cm.bottom_radius = 0.021
	cm.height = 0.022
	cap.mesh = cm
	cap.material_override = cap_mat
	cap.position = Vector3(0.27, 0.155, -0.02)
	add_child(cap)

	# Realistic amber-tinted ethanol liquid meniscus inside bottle
	var liq_mat: StandardMaterial3D = StandardMaterial3D.new()
	liq_mat.albedo_color = Color(0.84, 0.56, 0.18, 0.78)
	liq_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	liq_mat.roughness = 0.10
	fuel_bottle_liquid = MeshInstance3D.new()
	var lm: CylinderMesh = CylinderMesh.new()
	lm.top_radius = 0.033
	lm.bottom_radius = 0.033
	lm.height = 0.095
	fuel_bottle_liquid.mesh = lm
	fuel_bottle_liquid.material_override = liq_mat
	fuel_bottle_liquid.position = Vector3(0.27, 0.062, -0.02)
	add_child(fuel_bottle_liquid)

	# Machined brass needle-valve block + spoked handwheel + compression fittings
	var brass_mat: StandardMaterial3D = _make_metal(Color(0.86, 0.66, 0.26), 0.94, 0.24)
	var copper: StandardMaterial3D = _make_metal(Color(0.84, 0.48, 0.26), 0.94, 0.24)

	var v_block: MeshInstance3D = MeshInstance3D.new()
	var vbm: BoxMesh = BoxMesh.new()
	vbm.size = Vector3(0.036, 0.044, 0.032)
	v_block.mesh = vbm
	v_block.material_override = brass_mat
	v_block.position = Vector3(0.17, 0.08, 0.045)
	add_child(v_block)

	var v_stem: MeshInstance3D = MeshInstance3D.new()
	var vsm: CylinderMesh = CylinderMesh.new()
	vsm.top_radius = 0.006
	vsm.bottom_radius = 0.008
	vsm.height = 0.042
	v_stem.mesh = vsm
	v_stem.material_override = brass_mat
	v_stem.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	v_stem.position = Vector3(0.17, 0.08, 0.072)
	add_child(v_stem)

	valve_wheel = Node3D.new()
	valve_wheel.position = Vector3(0.17, 0.08, 0.094)
	add_child(valve_wheel)
	var vw_mesh: MeshInstance3D = MeshInstance3D.new()
	var vw_torus: TorusMesh = TorusMesh.new()
	vw_torus.inner_radius = 0.019
	vw_torus.outer_radius = 0.028
	_valve_mat = _make_metal(Color(0.76, 0.16, 0.14), 0.42, 0.34)
	vw_mesh.mesh = vw_torus
	vw_mesh.material_override = _valve_mat
	vw_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	valve_wheel.add_child(vw_mesh)
	for sp_ang: float in [0.0, 90.0]:
		var sp: MeshInstance3D = MeshInstance3D.new()
		var spm: BoxMesh = BoxMesh.new()
		spm.size = Vector3(0.046, 0.006, 0.006)
		sp.mesh = spm
		sp.material_override = brass_mat
		sp.rotation_degrees = Vector3(0.0, 0.0, sp_ang)
		valve_wheel.add_child(sp)

	var valve_body: StaticBody3D = StaticBody3D.new()
	valve_body.collision_layer = 2
	valve_body.collision_mask = 0
	valve_body.set_meta("interact_id", "bump_throttle")
	valve_body.set_meta("prompt_ru", "Подача топлива (+10 %)")
	var vcol: CollisionShape3D = CollisionShape3D.new()
	var vshape: SphereShape3D = SphereShape3D.new()
	vshape.radius = 0.052
	vcol.shape = vshape
	valve_body.add_child(vcol)
	valve_wheel.add_child(valve_body)

	# Heavy steel ignition controller box w/ angled faceplate, toggle switch & guarded LED
	_ign_box_mat = _make_metal(Color(0.16, 0.18, 0.20), 0.72, 0.42)
	var ign_box: MeshInstance3D = MeshInstance3D.new()
	var ibm: BoxMesh = BoxMesh.new()
	ibm.size = Vector3(0.10, 0.058, 0.105)
	ign_box.mesh = ibm
	ign_box.material_override = _ign_box_mat
	ign_box.position = Vector3(-0.26, 0.036, 0.045)
	add_child(ign_box)

	# 4 rubber feet grounding box cleanly on bench (box bottom y=0.007, feet 0..0.007)
	var foot_mat: StandardMaterial3D = StandardMaterial3D.new()
	foot_mat.albedo_color = Color(0.06, 0.06, 0.07)
	foot_mat.roughness = 0.88
	for fx: float in [-0.040, 0.040]:
		for fz: float in [-0.042, 0.042]:
			var foot: MeshInstance3D = MeshInstance3D.new()
			var fm: CylinderMesh = CylinderMesh.new()
			fm.top_radius = 0.007; fm.bottom_radius = 0.008; fm.height = 0.008; fm.radial_segments = 12
			foot.mesh = fm
			foot.material_override = foot_mat
			foot.position = Vector3(-0.26 + fx, 0.004, 0.045 + fz)
			add_child(foot)

	# 4 corner hex screws + knurled voltage knob on top of ignition box
	var brass_screw_mat: StandardMaterial3D = _make_metal(Color(0.76, 0.62, 0.30), 0.90, 0.28)
	for sx: float in [-0.042, 0.042]:
		for sz: float in [-0.044, 0.044]:
			var scr: MeshInstance3D = MeshInstance3D.new()
			var scm: CylinderMesh = CylinderMesh.new()
			scm.top_radius = 0.003; scm.bottom_radius = 0.003; scm.height = 0.003; scm.radial_segments = 6
			scr.mesh = scm
			scr.material_override = brass_screw_mat
			scr.position = Vector3(-0.26 + sx, 0.0665, 0.045 + sz)
			add_child(scr)

	var knob: MeshInstance3D = MeshInstance3D.new()
	var knm: CylinderMesh = CylinderMesh.new()
	knm.top_radius = 0.011; knm.bottom_radius = 0.013; knm.height = 0.016; knm.radial_segments = 16
	knob.mesh = knm
	knob.material_override = foot_mat
	knob.position = Vector3(-0.228, 0.072, 0.068)
	add_child(knob)

	var knob_cap: MeshInstance3D = MeshInstance3D.new()
	var kcm: CylinderMesh = CylinderMesh.new()
	kcm.top_radius = 0.008; kcm.bottom_radius = 0.008; kcm.height = 0.003; kcm.radial_segments = 16
	knob_cap.mesh = kcm
	knob_cap.material_override = brass_screw_mat
	knob_cap.position = Vector3(-0.228, 0.081, 0.068)
	add_child(knob_cap)

	# Beveled steel frame + analog mini-voltmeter dial on front face of ignition controller box
	var dial_frame: MeshInstance3D = MeshInstance3D.new()
	var dfbm: BoxMesh = BoxMesh.new()
	dfbm.size = Vector3(0.052, 0.042, 0.003)
	dial_frame.mesh = dfbm
	dial_frame.material_override = _make_metal(Color(0.62, 0.65, 0.68), 0.88, 0.28)
	dial_frame.position = Vector3(-0.26, 0.038, 0.0975)
	add_child(dial_frame)

	var dial_mat: StandardMaterial3D = StandardMaterial3D.new()
	dial_mat.albedo_texture = ProceduralTextures.make_analog_dial_texture(96)
	dial_mat.roughness = 0.35
	var dial_mi: MeshInstance3D = MeshInstance3D.new()
	var dqm: QuadMesh = QuadMesh.new()
	dqm.size = Vector2(0.046, 0.036)
	dial_mi.mesh = dqm
	dial_mi.material_override = dial_mat
	dial_mi.position = Vector3(-0.26, 0.038, 0.0996)
	add_child(dial_mi)

	# Subtle floating billboard callouts (only shown for the active next step or on hover — keeps cutting mat spotless!)
	lbl_spark = _make_floating_tag("Искра", Vector3(-0.26, 0.118, 0.045))
	lbl_stand = _make_floating_tag("Соберите стенд", Vector3(0.0, 0.220, 0.0))
	lbl_fuel = _make_floating_tag("Топливо 0%", Vector3(0.17, 0.150, 0.094))

	var bezel: MeshInstance3D = MeshInstance3D.new()
	var bzm: CylinderMesh = CylinderMesh.new()
	bzm.top_radius = 0.013
	bzm.bottom_radius = 0.014
	bzm.height = 0.006
	bezel.mesh = bzm
	bezel.material_override = _make_metal(Color(0.75, 0.78, 0.80), 0.94, 0.22)
	bezel.position = Vector3(-0.26, 0.066, 0.045)
	add_child(bezel)

	ignition_switch_led = MeshInstance3D.new()
	var led_m: SphereMesh = SphereMesh.new()
	led_m.radius = 0.009
	led_m.height = 0.018
	ignition_switch_led.mesh = led_m
	ignition_switch_led.material_override = _led_mat
	ignition_switch_led.position = Vector3(-0.26, 0.070, 0.045)
	add_child(ignition_switch_led)

	var sw_tog: MeshInstance3D = MeshInstance3D.new()
	var stm: CylinderMesh = CylinderMesh.new()
	stm.top_radius = 0.004
	stm.bottom_radius = 0.004
	stm.height = 0.026
	sw_tog.mesh = stm
	sw_tog.material_override = _make_metal(Color(0.84, 0.86, 0.88), 0.95, 0.18)
	sw_tog.position = Vector3(-0.29, 0.074, 0.068)
	sw_tog.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	add_child(sw_tog)

	var ign_body: StaticBody3D = StaticBody3D.new()
	ign_body.collision_layer = 2
	ign_body.collision_mask = 0
	ign_body.set_meta("interact_id", "toggle_igniter")
	ign_body.set_meta("prompt_ru", "Вкл/выкл искру зажигания")
	var icol: CollisionShape3D = CollisionShape3D.new()
	var ishape: BoxShape3D = BoxShape3D.new()
	ishape.size = Vector3(0.12, 0.09, 0.12)
	icol.shape = ishape
	ign_body.add_child(icol)
	ign_box.add_child(ign_body)

	# Copper fuel line routed cleanly in 2 exact segments: bottle -> valve block -> chamber base
	_add_pipe_between(self, Vector3(0.236, 0.092, -0.02), Vector3(0.17, 0.080, 0.045), 0.0042, copper)
	_add_pipe_between(self, Vector3(0.17, 0.080, 0.045), Vector3(0.056, 0.098, 0.012), 0.0042, copper)

	var nut: MeshInstance3D = MeshInstance3D.new()
	var nm: CylinderMesh = CylinderMesh.new()
	nm.top_radius = 0.009
	nm.bottom_radius = 0.009
	nm.height = 0.014
	nm.radial_segments = 6
	nut.mesh = nm
	nut.material_override = brass_mat
	nut.position = Vector3(0.150, 0.084, 0.039)
	nut.rotation_degrees = Vector3(0.0, 0.0, 82.0)
	add_child(nut)


func apply_geometry(vessel_type: int, vol_m3: float, neck_diam_m: float, neck_len_m: float) -> void:
	var sig: String = "%d_%.4f_%.4f_%.4f" % [vessel_type, vol_m3, neck_diam_m, neck_len_m]
	if sig == _active_geo_sig:
		return
	_active_geo_sig = sig

	var vol_scale: float = pow(clampf(vol_m3 / 0.0012, 0.20, 6.4), 1.0 / 3.0)
	var outer_r: float = 0.058 * vol_scale
	var height: float = 0.17 * vol_scale
	vessel_root.position.y = 0.043 + height * 0.5
	var throat_r: float = clampf(neck_diam_m * 0.88, 0.010, 0.028)
	var throat_h: float = clampf(neck_len_m * 1.15, 0.024, 0.075)

	var vessel_mesh_res: ArrayMesh = build_vessel_mesh(vessel_type, outer_r, height)
	glass_vessel_mesh.mesh = vessel_mesh_res
	metal_vessel_mesh.mesh = vessel_mesh_res

	var v_entry: Dictionary = JamJarParams.get_vessel_entry(vessel_type)
	var cr: Variant = v_entry.get("color_rgb", [0.75, 0.78, 0.82])
	if typeof(cr) == TYPE_ARRAY and (cr as Array).size() >= 3:
		_vessel_metal_mat.set_shader_parameter("u_base_color", Color(float(cr[0]), float(cr[1]), float(cr[2])))
	_vessel_metal_mat.set_shader_parameter("u_base_roughness", float(v_entry.get("roughness", 0.32)))

	lid_mesh.mesh = build_flanged_lid_mesh(throat_r, maxf(outer_r * 0.90, throat_r + 0.012), 0.028)
	lid_mesh.position = Vector3(0.0, height * 0.46, 0.0)

	throat_mesh.mesh = _build_flared_throat_mesh(throat_r, throat_r + 0.0048, throat_h)
	throat_mesh.position = Vector3(0.0, height * 0.46 + 0.022, 0.0)

	throat_glow_mesh.position = Vector3(0.0, height * 0.46 + 0.022 + throat_h * 0.38, 0.0)
	exhaust_flame_mesh.position = Vector3(0.0, height * 0.46 + 0.022 + throat_h + 0.086, 0.0)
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
	diffuser_group.visible = s.lid_installed and s.vessel_installed and (is_glass or cutaway_enabled) and not s.shattered
	jar_label_mesh.visible = s.vessel_installed and is_glass and not s.shattered
	jar_drops_mesh.visible = s.vessel_installed and is_glass and not s.shattered
	soot_ring_mesh.visible = s.lid_installed and not s.shattered and s.soot_level > 0.08
	ghost_vessel_mesh.visible = not s.vessel_installed and not s.shattered
	ghost_lid_mesh.visible = s.vessel_installed and not s.lid_installed and not s.shattered
	lbl_stand.text = "Соберите стенд" if not s.assembly_complete else "Готов"
	lbl_fuel.text = "Топливо %.0f%%" % (s.throttle * 100.0)
	lbl_spark.text = "Искра ВКЛ" if s.igniter_active else "Искра"

	# Smart guided highlights + floating labels ONLY when needed or hovered
	var pulse_h: float = 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.006)
	var need_assemble: bool = not s.assembly_complete and not s.shattered
	var need_fuel: bool = s.assembly_complete and not s.ignited and s.throttle < 0.08 and not s.shattered and not s.overheated
	var need_spark: bool = s.assembly_complete and not s.ignited and s.throttle >= 0.08 and not s.shattered and not s.overheated
	var hov_stand: bool = _hovered_interact_id == "stand_mount"
	var hov_fuel: bool = _hovered_interact_id == "bump_throttle"
	var hov_spark: bool = _hovered_interact_id == "toggle_igniter"

	lbl_stand.visible = need_assemble or hov_stand
	lbl_stand.modulate = Color(0.28, 0.92, 0.72) if s.assembly_complete else Color(0.98, 0.72, 0.28)
	lbl_fuel.visible = need_fuel or hov_fuel
	lbl_fuel.modulate = Color(0.98, 0.72, 0.28) if (need_fuel or hov_fuel) else Color(0.90, 0.92, 0.95)
	lbl_spark.visible = need_spark or hov_spark
	lbl_spark.modulate = Color(0.28, 0.92, 0.72) if s.igniter_active else Color(0.98, 0.72, 0.28)

	if _valve_mat != null:
		_valve_mat.emission_enabled = need_fuel or hov_fuel
		_valve_mat.emission = Color(0.98, 0.62, 0.18)
		_valve_mat.emission_energy_multiplier = (0.75 if hov_fuel else 0.48 * pulse_h) if (need_fuel or hov_fuel) else 0.0
	if _ign_box_mat != null:
		_ign_box_mat.emission_enabled = need_spark or hov_spark
		_ign_box_mat.emission = Color(0.32, 0.84, 1.0) if s.igniter_active else Color(0.98, 0.68, 0.22)
		_ign_box_mat.emission_energy_multiplier = (0.62 if hov_spark else 0.36 * pulse_h) if (need_spark or hov_spark) else 0.0

	# Drop lid & throat onto the stand base when glass shatters (never hover in mid-air!)
	var vol_scale: float = pow(clampf(s.chamber_volume_m3 / 0.0012, 0.20, 6.4), 1.0 / 3.0)
	var h_ref: float = 0.17 * vol_scale
	if s.shattered:
		lid_mesh.position = Vector3(0.045, -0.090, 0.032)
		lid_mesh.rotation_degrees = Vector3(14.0, 0.0, -24.0)
		throat_mesh.position = Vector3(0.054, -0.072, 0.036)
		throat_mesh.rotation_degrees = Vector3(14.0, 0.0, -24.0)
		electrodes_group.visible = false
		_orient_pipe_between(hv_cable_mesh, Vector3(-0.23, 0.062, 0.045), Vector3(-0.085, 0.020, 0.055))
	else:
		lid_mesh.position = Vector3(0.0, h_ref * 0.46, 0.0)
		lid_mesh.rotation_degrees = Vector3.ZERO
		soot_ring_mesh.position = Vector3(0.0, h_ref * 0.46 + 0.0285, 0.0)
		throat_mesh.position = Vector3(0.0, h_ref * 0.46 + 0.022, 0.0)
		throat_mesh.rotation_degrees = Vector3.ZERO
		electrodes_group.visible = s.vessel_installed and s.lid_installed
		if s.vessel_installed and s.lid_installed:
			_orient_pipe_between(hv_cable_mesh, Vector3(-0.23, 0.062, 0.045), Vector3(-0.048, vessel_root.position.y + lid_mesh.position.y + 0.024, 0.0))
		else:
			_orient_pipe_between(hv_cable_mesh, Vector3(-0.23, 0.062, 0.045), Vector3(-0.14, 0.016, 0.11))

	var cut_val: float = 1.0 if cutaway_enabled else 0.0
	var heat_norm: float = clampf(s.wall_heat_norm, 0.0, 1.2)
	var glass_heat_norm: float = clampf((s.wall_inner_temp_k - 293.15) / 550.0, 0.0, 1.0)

	_glass_mat.set_shader_parameter("u_heat_norm", glass_heat_norm)
	_glass_mat.set_shader_parameter("u_stress_norm", clampf(s.stress_ratio, 0.0, 1.5))
	_glass_mat.set_shader_parameter("u_crack_damage", clampf(s.crack_damage, 0.0, 1.0))
	_glass_mat.set_shader_parameter("u_soot_level", clampf(s.soot_level, 0.0, 1.0))
	_glass_mat.set_shader_parameter("u_cutaway", cut_val)

	_vessel_metal_mat.set_shader_parameter("u_heat_norm", clampf(heat_norm, 0.0, 1.0))
	_vessel_metal_mat.set_shader_parameter("u_soot_level", clampf(s.soot_level, 0.0, 1.0))
	_vessel_metal_mat.set_shader_parameter("u_cutaway", cut_val)

	_lid_metal_mat.set_shader_parameter("u_heat_norm", clampf(heat_norm * 0.85, 0.0, 1.0))
	_lid_metal_mat.set_shader_parameter("u_soot_level", clampf(s.soot_level, 0.0, 1.0))
	_lid_metal_mat.set_shader_parameter("u_cutaway", cut_val)

	metal_vessel_mesh.scale = Vector3(1.045, 0.96, 1.045) if s.overheated else Vector3.ONE

	var dt_vis: float = clampf(s.time_s - _last_sim_t, 0.0, 0.05)
	_last_sim_t = s.time_s
	var active_flame: bool = (s.combustion_intensity > 0.02 or (s.ignited and s.running)) and not s.shattered and not s.overheated and not s.overpressured and s.vessel_installed
	inner_flame_mesh.visible = active_flame and (is_glass or cutaway_enabled)
	throat_glow_mesh.visible = active_flame and s.lid_installed
	exhaust_flame_mesh.visible = active_flame and s.cutaway_flow_norm > 0.03
	shimmer_mesh.visible = _shimmer_allowed and active_flame and s.lid_installed and (s.cutaway_flow_norm > 0.02 or s.combustion_intensity > 0.12)

	var l_off_f: float = 1.0 if _lights_off else 0.0
	var f_col: Color = Color(s.flame_color_r, s.flame_color_g, s.flame_color_b)
	var th_comp: Dictionary = ThermoOptics.compute_flame_components(s.gas_temp_k, s.equivalence_ratio, s.combustion_intensity if active_flame else 0.0)
	var th_col: Color = th_comp["thermal_color"]
	var ch_col: Color = th_comp["chemi_color"]
	var shock_f: float = 1.0 if s.show_shock_diamonds else 0.0
	if active_flame:
		var intens: float = clampf(s.combustion_intensity * 0.98 + (0.14 if s.running else 0.0), 0.0, 1.15)
		_flame_in_mat.set_shader_parameter("u_is_exhaust", 0.0)
		_flame_ex_mat.set_shader_parameter("u_is_exhaust", 1.0)
		for fm: ShaderMaterial in [_flame_in_mat, _flame_ex_mat]:
			fm.set_shader_parameter("u_intensity", intens)
			fm.set_shader_parameter("u_phase", s.cycle_phase_rad)
			fm.set_shader_parameter("u_velocity_norm", s.cutaway_flow_norm)
			fm.set_shader_parameter("u_phi", clampf(s.equivalence_ratio, 0.0, 4.0))
			fm.set_shader_parameter("u_thermal_lum", s.flame_thermal_lum)
			fm.set_shader_parameter("u_chemi_lum", s.flame_chemi_lum)
			fm.set_shader_parameter("u_thermal_color", th_col)
			fm.set_shader_parameter("u_chemi_color", ch_col)
			fm.set_shader_parameter("u_lights_off", l_off_f)
			fm.set_shader_parameter("u_soot", s.soot_level)
			fm.set_shader_parameter("u_spark", s.spark_flash)
			fm.set_shader_parameter("u_show_shock_diamonds", shock_f)

		_shimmer_mat.set_shader_parameter("u_strength", s.shimmer_strength)
		_shimmer_mat.set_shader_parameter("u_phase", s.cycle_phase_rad)
		_shimmer_mat.set_shader_parameter("u_time", s.time_s)

		# Restrained co-located emission bounce proxy scaled strictly by flame_luminance (never blasts glass white!)
		var pulse_wave: float = pow(0.5 + 0.5 * sin(s.cycle_phase_rad), 2.0)
		flame_light.light_color = f_col if s.flame_luminance > 0.01 else th_col
		var vis_mult: float = 1.0 if (is_glass or cutaway_enabled) else 0.30
		var base_e: float = 0.04 + clampf(s.flame_luminance * 0.14, 0.0, 0.24)
		var dark_gain: float = 3.2 if _lights_off else 0.65
		flame_light.light_energy = clampf(base_e * (0.45 + 0.90 * pulse_wave) * vis_mult * dark_gain, 0.0, 1.35)
	else:
		flame_light.light_energy = lerpf(flame_light.light_energy, 0.0, 0.25)

	spark_mesh.visible = s.spark_flash > 0.15 and not s.shattered and not s.overheated and s.assembly_complete
	spark_light.light_energy = s.spark_flash * 0.65 if spark_mesh.visible else 0.0

	var show_cut: bool = cutaway_enabled and s.vessel_installed and not s.shattered
	cutaway_mesh.visible = show_cut
	_cutaway_mat.set_shader_parameter("u_active", cut_val)
	_cutaway_mat.set_shader_parameter("u_pressure_norm", s.cutaway_pressure_norm)
	_cutaway_mat.set_shader_parameter("u_temp_norm", s.cutaway_temp_norm)
	_cutaway_mat.set_shader_parameter("u_mixture_norm", s.cutaway_mixture_norm)
	_cutaway_mat.set_shader_parameter("u_flow_norm", s.cutaway_flow_norm)
	_cutaway_mat.set_shader_parameter("u_wave_phase", s.wave_travel_phase_rad)
	_cutaway_mat.set_shader_parameter("u_acoustic_speed", s.acoustic_speed_m_s)
	_cutaway_mat.set_shader_parameter("u_combustion_intensity", s.combustion_intensity)
	_cutaway_mat.set_shader_parameter("u_lights_off", l_off_f)
	if flow_particles != null:
		flow_particles.visible = show_cut
		if show_cut:
			var eff_mdot: float = maxf(absf(s.mass_flow_kg_s), s.nozzle_mass_flow_kg_s)
			var burned_frac: float = clampf(s.prod_mass_kg / maxf(s.air_mass_kg + s.fuel_mass_kg + s.prod_mass_kg, 1.0e-6), 0.0, 1.0)
			flow_particles.update_level1(
				dt_vis if dt_vis > 0.0 else 0.016,
				s.neck_velocity_m_s, eff_mdot, s.gas_temp_k, s.pressure_pa,
				burned_frac, s.ignited and not s.overpressured, 0.058 * vol_scale, 0.17 * vol_scale, 0.085 * vol_scale + 0.024, _lights_off
			)

	valve_wheel.rotation_degrees = Vector3(0.0, 0.0, -s.throttle * 270.0)
	fuel_bottle_liquid.scale = Vector3(1.0, maxf(0.02, s.fuel_level_frac), 1.0)
	fuel_bottle_liquid.position.y = 0.015 + 0.047 * maxf(0.02, s.fuel_level_frac)

	if s.igniter_active and s.assembly_complete and not s.shattered and not s.overheated:
		_led_mat.emission = Color(0.25, 0.88, 1.0)
		_led_mat.emission_energy_multiplier = 3.6
	elif s.failed:
		_led_mat.emission = Color(1.0, 0.22, 0.14)
		_led_mat.emission_energy_multiplier = 2.8
	else:
		_led_mat.emission_energy_multiplier = 0.0

	if s.shatter_event_counter > _last_shatter_counter:
		_last_shatter_counter = s.shatter_event_counter
		_spawn_glass_shards()
	elif not s.shattered and shards_root.get_child_count() > 0:
		clear_shards()


func set_lights_off(off: bool) -> void:
	_lights_off = off


func set_particle_density(preset: int) -> void:
	if flow_particles != null:
		flow_particles.set_quality_preset(preset)


func reset_particles() -> void:
	if flow_particles != null:
		flow_particles.reset()


func clear_shards() -> void:
	for child: Node in shards_root.get_children():
		child.queue_free()


func set_hovered_interact(interact_id: String) -> void:
	_hovered_interact_id = interact_id


func _make_floating_tag(txt: String, pos: Vector3) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = txt
	l.font_size = 20
	l.pixel_size = 0.00095
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(0.98, 0.72, 0.28)
	l.outline_modulate = Color(0.03, 0.04, 0.05, 0.95)
	l.outline_size = 6
	l.position = pos
	l.visible = false
	add_child(l)
	return l


func set_shimmer_enabled(enabled: bool) -> void:
	_shimmer_allowed = enabled
	if shimmer_mesh != null and not enabled:
		shimmer_mesh.visible = false


func reset_visual_counters() -> void:
	_last_shatter_counter = 0
	clear_shards()


func _spawn_glass_shards() -> void:
	clear_shards()
	var shard_mat: StandardMaterial3D = StandardMaterial3D.new()
	shard_mat.albedo_color = Color(0.58, 0.80, 0.82, 0.44)
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mat.roughness = 0.04
	shard_mat.clearcoat_enabled = true
	shard_mat.clearcoat = 1.0
	shard_mat.metallic = 0.08

	var shard_phys: PhysicsMaterial = PhysicsMaterial.new()
	shard_phys.bounce = 0.06
	shard_phys.friction = 0.88

	for _i: int in range(22):
		var rb: RigidBody3D = RigidBody3D.new()
		rb.mass = 0.012
		# Layer 4 colliding ONLY with layer 1 (bench/floor), NEVER with invisible interact triggers (layer 2) or sibling shards!
		rb.collision_layer = 4
		rb.collision_mask = 1
		rb.linear_damp = 1.6
		rb.angular_damp = 2.0
		rb.physics_material_override = shard_phys
		var angle: float = _shard_rng.randf_range(0.0, TAU)
		var height: float = _shard_rng.randf_range(0.06, 0.17)
		rb.position = Vector3(cos(angle) * 0.068, height, sin(angle) * 0.068)

		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(
			_shard_rng.randf_range(0.015, 0.036),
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


static func build_vessel_mesh(vessel_type: int, outer_r: float, height: float) -> ArrayMesh:
	match vessel_type:
		JamJarParams.VesselType.GLASS_JAR:
			return _build_threaded_jar_mesh(outer_r, height)
		JamJarParams.VesselType.ALUMINUM_CAN:
			return _build_aluminum_can_mesh(outer_r * 0.94, height)
		_:
			return _build_ribbed_steel_can_mesh(outer_r * 0.96, height)


static func build_vessel_inner_mesh(vessel_type: int, outer_r: float, height: float) -> ArrayMesh:
	# Textured bare-metal inner lining + bottom floor for spare cans (sits cleanly 1.2 mm inside the inner wall!)
	var h0: float = -height * 0.5
	var h1: float = height * 0.5
	var r_in: float = outer_r - 0.0052
	if vessel_type == JamJarParams.VesselType.ALUMINUM_CAN:
		r_in = outer_r * 0.94 - 0.0040
	elif vessel_type == JamJarParams.VesselType.STEEL_CAN:
		r_in = outer_r * 0.96 * 0.945 - 0.0046
	var r_neck: float = r_in * 0.88 if vessel_type == JamJarParams.VesselType.ALUMINUM_CAN else r_in * 0.97
	var profile: Array[Vector2] = [
		Vector2(r_neck, h1 - 0.008),
		Vector2(r_in, h1 - 0.022),
		Vector2(r_in, h0 + 0.013),
		Vector2(r_in * 0.88, h0 + 0.011),
		Vector2(0.0, h0 + 0.012),
	]
	return _lathe_profile(profile, 36)


static func _build_threaded_jar_mesh(outer_r: float, height: float) -> ArrayMesh:
	# Solid double-walled soda-lime jar: outer punt/shoulder/thread rings + rounded lip + inner wall & floor
	var h0: float = -height * 0.5
	var t: float = 0.0038
	var profile: Array[Vector2] = [
		Vector2(0.0, h0 + 0.006),
		Vector2(outer_r * 0.72, h0),
		Vector2(outer_r * 0.92, h0 + 0.006),
		Vector2(outer_r, h0 + 0.022),
		Vector2(outer_r, height * 0.16),
		Vector2(outer_r * 0.95, height * 0.30),
		Vector2(outer_r * 0.80, height * 0.39),
		Vector2(outer_r * 0.77, height * 0.42),
		Vector2(outer_r * 0.82, height * 0.435),
		Vector2(outer_r * 0.77, height * 0.455),
		Vector2(outer_r * 0.82, height * 0.475),
		Vector2(outer_r * 0.78, height * 0.50),
		Vector2(outer_r * 0.78 - t, height * 0.50),
		Vector2(outer_r * 0.77 - t, height * 0.39),
		Vector2(outer_r * 0.95 - t, height * 0.29),
		Vector2(outer_r - t, height * 0.15),
		Vector2(outer_r - t, h0 + 0.022),
		Vector2(outer_r * 0.86 - t, h0 + 0.011),
		Vector2(0.0, h0 + 0.012),
	]
	return _lathe_profile(profile, 56)


static func _build_aluminum_can_mesh(outer_r: float, height: float) -> ArrayMesh:
	# Solid double-walled necked aluminum can with rolled bottom chime, double-seamed lip & inner wall
	var h0: float = -height * 0.5
	var t: float = 0.0028
	var profile: Array[Vector2] = [
		Vector2(0.0, h0 + 0.008),
		Vector2(outer_r * 0.78, h0),
		Vector2(outer_r * 0.88, h0 + 0.004),
		Vector2(outer_r * 0.98, h0 + 0.018),
		Vector2(outer_r, h0 + 0.030),
		Vector2(outer_r, height * 0.34),
		Vector2(outer_r * 0.91, height * 0.45),
		Vector2(outer_r * 0.86, height * 0.48),
		Vector2(outer_r * 0.92, height * 0.50),
		Vector2(outer_r * 0.84, height * 0.50),
		Vector2(outer_r * 0.83, height * 0.48),
		Vector2(outer_r - t, height * 0.34),
		Vector2(outer_r - t, h0 + 0.024),
		Vector2(outer_r * 0.82, h0 + 0.012),
		Vector2(0.0, h0 + 0.013),
	]
	return _lathe_profile(profile, 44)


static func _build_ribbed_steel_can_mesh(outer_r: float, height: float) -> ArrayMesh:
	# Solid double-walled corrugated tin/steel canister with rolled beads, stiffening ribs & inner wall
	var h0: float = -height * 0.5
	var h1: float = height * 0.5
	var rib_in: float = outer_r * 0.945
	var t: float = 0.0034
	var profile: Array[Vector2] = [
		Vector2(0.0, h0),
		Vector2(outer_r * 0.96, h0),
		Vector2(outer_r * 1.03, h0 + 0.006),
		Vector2(outer_r * 0.97, h0 + 0.014),
		Vector2(rib_in, lerpf(h0, h1, 0.24)),
		Vector2(outer_r, lerpf(h0, h1, 0.28)),
		Vector2(rib_in, lerpf(h0, h1, 0.40)),
		Vector2(outer_r, lerpf(h0, h1, 0.44)),
		Vector2(rib_in, lerpf(h0, h1, 0.56)),
		Vector2(outer_r, lerpf(h0, h1, 0.60)),
		Vector2(rib_in, lerpf(h0, h1, 0.72)),
		Vector2(outer_r, lerpf(h0, h1, 0.76)),
		Vector2(outer_r * 0.97, h1 - 0.014),
		Vector2(outer_r * 1.03, h1 - 0.005),
		Vector2(outer_r * 0.94, h1),
		Vector2(outer_r * 0.94 - t, h1 - 0.008),
		Vector2(rib_in - t, h1 - 0.020),
		Vector2(rib_in - t, h0 + 0.014),
		Vector2(outer_r * 0.86, h0 + 0.008),
		Vector2(0.0, h0 + 0.009),
	]
	return _lathe_profile(profile, 44)


static func build_flanged_lid_mesh(inner_r: float, outer_r: float, height: float) -> ArrayMesh:
	# 120-segment vertical crimped golden-brass twist lid with rolled lip & stepped dome boss
	var profile: Array[Vector2] = [
		Vector2(inner_r, 0.0),
		Vector2(outer_r * 1.045, 0.0),
		Vector2(outer_r * 1.045, height * 0.44),
		Vector2(outer_r * 0.97, height * 0.56),
		Vector2(outer_r * 0.97, height * 0.78),
		Vector2(inner_r + 0.011, height * 0.86),
		Vector2(inner_r + 0.011, height),
		Vector2(inner_r, height),
		Vector2(inner_r, 0.0),
	]
	var segments: int = 120
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(profile.size() - 1):
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		var is_skirt0: bool = (i == 1)
		var v0: float = float(i) / float(profile.size() - 1)
		var v1: float = float(i + 1) / float(profile.size() - 1)
		for s: int in range(segments):
			var a0: float = float(s) / float(segments) * TAU
			var a1: float = float(s + 1) / float(segments) * TAU
			var k0: float = (1.0 + (0.022 if sin(a0 * 60.0) > 0.15 else 0.0)) if is_skirt0 else 1.0
			var k1: float = (1.0 + (0.022 if sin(a1 * 60.0) > 0.15 else 0.0)) if is_skirt0 else 1.0
			var r00: float = p0.x * (k0 if i == 1 else 1.0)
			var r10: float = p0.x * (k1 if i == 1 else 1.0)
			var r01: float = p1.x * (k0 if i == 1 else 1.0)
			var r11: float = p1.x * (k1 if i == 1 else 1.0)
			var c00: Vector3 = Vector3(cos(a0) * r00, p0.y, sin(a0) * r00)
			var c10: Vector3 = Vector3(cos(a1) * r10, p0.y, sin(a1) * r10)
			var c01: Vector3 = Vector3(cos(a0) * r01, p1.y, sin(a0) * r01)
			var c11: Vector3 = Vector3(cos(a1) * r11, p1.y, sin(a1) * r11)
			var u0: float = float(s) / float(segments)
			var u1: float = float(s + 1) / float(segments)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(c00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(c10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(c11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(c00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(c11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(c01)
	st.generate_normals()
	return st.commit()


static func _build_flared_throat_mesh(inner_r: float, outer_r: float, height: float) -> ArrayMesh:
	# Machined exhaust throat tube with base shoulder & flared rolled top lip
	var profile: Array[Vector2] = [
		Vector2(inner_r, 0.0),
		Vector2(outer_r + 0.004, 0.0),
		Vector2(outer_r + 0.004, height * 0.14),
		Vector2(outer_r, height * 0.18),
		Vector2(outer_r, height * 0.88),
		Vector2(outer_r + 0.0035, height * 0.96),
		Vector2(outer_r + 0.0020, height),
		Vector2(inner_r + 0.001, height),
		Vector2(inner_r, height * 0.92),
		Vector2(inner_r, 0.0),
	]
	return _lathe_profile(profile, 32)


static func _orient_pipe_between(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	if mi == null:
		return
	var dir: Vector3 = b - a
	var length: float = dir.length()
	if length < 0.001:
		return
	var cm: CylinderMesh = mi.mesh as CylinderMesh
	if cm != null:
		cm.height = length
	var y_axis: Vector3 = dir.normalized()
	var ref_up: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var x_axis: Vector3 = ref_up.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	mi.transform = Transform3D(Basis(x_axis, y_axis, z_axis), (a + b) * 0.5)


static func _add_pipe_between(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = maxf((b - a).length(), 0.001)
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	_orient_pipe_between(mi, a, b)
	parent.add_child(mi)
	return mi


static func _lathe_profile(profile: Array[Vector2], segments: int) -> ArrayMesh:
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
