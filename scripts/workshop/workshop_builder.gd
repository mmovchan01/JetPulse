class_name WorkshopBuilder
extends Node3D

## Builds an atmospheric, PBR-lit industrial engineering workshop in code:
##   - Equirectangular HDR workshop reflection sky + live ReflectionProbe
##   - Warm pendant key spot + cool shop fluorescent + grazing rim light + moonlit window
##   - Normal/roughness-mapped concrete floor, block walls w/ dado, oak butcher-block bench,
##     galvanized pegboard with 3D tools, open steel shelf with props, framed Helmholtz blueprint
##     board, benchtop CRT oscilloscope, conduit pipes, beams, and baseboards.

const BENCH_TOP_Y: float = 0.86
const BENCH_POS: Vector3 = Vector3(0.0, 0.0, -1.65)
const BENCH_SIZE: Vector3 = Vector3(2.30, 0.075, 0.96)

var main_spot: SpotLight3D
var rim_spot: SpotLight3D
var fill_light: OmniLight3D
var window_light: SpotLight3D
var world_env: WorldEnvironment
var env_resource: Environment
var reflection_probe: ReflectionProbe


func build_workshop() -> void:
	_build_environment()
	_build_room_shell()
	_build_architecture_details()
	_build_workbench()
	_build_pendant_lamp()
	_build_pegboard_and_tools()
	_build_open_steel_shelf()
	_build_benchtop_oscilloscope()
	_build_blueprint_board()
	_build_moonlit_window()
	_build_reflection_probe()


func apply_quality_preset(preset: int) -> void:
	if world_env == null or env_resource == null:
		return
	var vp: Viewport = get_viewport()
	match preset:
		0: # Низкое
			if main_spot != null:
				main_spot.shadow_enabled = false
			if rim_spot != null:
				rim_spot.visible = false
			env_resource.ssao_enabled = false
			env_resource.ssil_enabled = false
			env_resource.glow_enabled = false
			env_resource.volumetric_fog_enabled = false
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_DISABLED
		1: # Среднее
			if main_spot != null:
				main_spot.shadow_enabled = true
			if rim_spot != null:
				rim_spot.visible = true
			env_resource.ssao_enabled = false
			env_resource.ssil_enabled = false
			env_resource.glow_enabled = true
			env_resource.volumetric_fog_enabled = false
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_2X
		2: # Высокое
			if main_spot != null:
				main_spot.shadow_enabled = true
			if rim_spot != null:
				rim_spot.visible = true
			env_resource.ssao_enabled = true
			env_resource.ssao_radius = 0.45
			env_resource.ssao_intensity = 1.65
			env_resource.ssil_enabled = true
			env_resource.ssil_radius = 1.4
			env_resource.ssil_intensity = 0.65
			env_resource.glow_enabled = true
			env_resource.volumetric_fog_enabled = true
			env_resource.volumetric_fog_density = 0.014
			env_resource.volumetric_fog_albedo = Color(0.86, 0.88, 0.94)
			env_resource.volumetric_fog_length = 9.0
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_4X


func _build_environment() -> void:
	env_resource = Environment.new()
	var sky_mat: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	sky_mat.panorama = ProceduralTextures.make_workshop_sky_texture(256, 128)
	sky_mat.energy_multiplier = 1.25
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	env_resource.background_mode = Environment.BG_COLOR
	env_resource.background_color = Color(0.03, 0.035, 0.045)
	env_resource.sky = sky
	env_resource.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_resource.ambient_light_energy = 0.55
	env_resource.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env_resource.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_resource.tonemap_exposure = 1.12
	env_resource.tonemap_white = 1.25

	env_resource.glow_enabled = true
	env_resource.glow_intensity = 0.28
	env_resource.glow_bloom = 0.05
	env_resource.glow_hdr_threshold = 1.45
	env_resource.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env_resource.adjustment_enabled = true
	env_resource.adjustment_contrast = 1.08
	env_resource.adjustment_saturation = 1.10

	world_env = WorldEnvironment.new()
	world_env.environment = env_resource
	add_child(world_env)


func _build_reflection_probe() -> void:
	reflection_probe = ReflectionProbe.new()
	reflection_probe.size = Vector3(6.6, 3.2, 5.8)
	reflection_probe.position = Vector3(0.0, 1.50, -0.30)
	reflection_probe.box_projection = true
	reflection_probe.interior = true
	reflection_probe.enable_shadows = false
	reflection_probe.intensity = 1.15
	reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(reflection_probe)


func _build_room_shell() -> void:
	var floor_pbr: Dictionary = ProceduralTextures.make_concrete_pbr(256, 202)
	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_texture = floor_pbr["albedo"]
	floor_mat.normal_enabled = true
	floor_mat.normal_texture = floor_pbr["normal"]
	floor_mat.normal_scale = 0.85
	floor_mat.roughness_texture = floor_pbr["roughness"]
	floor_mat.uv1_scale = Vector3(4.5, 4.5, 1.0)

	var wall_pbr: Dictionary = ProceduralTextures.make_wall_pbr(256, 303)
	var wall_mat: StandardMaterial3D = StandardMaterial3D.new()
	wall_mat.albedo_texture = wall_pbr["albedo"]
	wall_mat.normal_enabled = true
	wall_mat.normal_texture = wall_pbr["normal"]
	wall_mat.normal_scale = 0.75
	wall_mat.roughness_texture = wall_pbr["roughness"]
	wall_mat.uv1_scale = Vector3(3.2, 1.0, 1.0)

	var ceil_mat: StandardMaterial3D = StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.11, 0.115, 0.125)
	ceil_mat.roughness = 0.92

	_add_static_box("Floor", Vector3(6.8, 0.2, 6.0), Vector3(0.0, -0.1, 0.1), floor_mat)
	_add_static_box("Ceiling", Vector3(6.8, 0.2, 6.0), Vector3(0.0, 3.2, 0.1), ceil_mat)
	_add_static_box("WallBack", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, -2.5), wall_mat)
	_add_static_box("WallFront", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, 2.8), wall_mat)
	_add_static_box("WallLeft", Vector3(0.2, 3.4, 6.0), Vector3(-3.3, 1.55, 0.1), wall_mat)
	_add_static_box("WallRight", Vector3(0.2, 3.4, 6.0), Vector3(3.3, 1.55, 0.1), wall_mat)


func _build_architecture_details() -> void:
	var iron_mat: StandardMaterial3D = _make_metal_mat(Color(0.14, 0.15, 0.17), 0.85, 0.44)
	var pipe_mat: StandardMaterial3D = _make_metal_mat(Color(0.42, 0.44, 0.46), 0.88, 0.34)
	var wood_trim: StandardMaterial3D = StandardMaterial3D.new()
	wood_trim.albedo_color = Color(0.10, 0.11, 0.12)
	wood_trim.roughness = 0.72

	# Baseboards along all 4 walls
	_add_box_mesh("BaseBack", Vector3(6.4, 0.12, 0.03), Vector3(0.0, 0.06, -2.385), wood_trim)
	_add_box_mesh("BaseFront", Vector3(6.4, 0.12, 0.03), Vector3(0.0, 0.06, 2.685), wood_trim)
	_add_box_mesh("BaseLeft", Vector3(0.03, 0.12, 5.1), Vector3(-3.185, 0.06, 0.15), wood_trim)
	_add_box_mesh("BaseRight", Vector3(0.03, 0.12, 5.1), Vector3(3.185, 0.06, 0.15), wood_trim)

	# Structural vertical steel wall pilasters
	for x_pos: float in [-2.9, -1.65, 1.65, 2.9]:
		_add_box_mesh("Pilaster_%.1f" % x_pos, Vector3(0.12, 3.12, 0.09), Vector3(x_pos, 1.55, -2.36), iron_mat)

	# Ceiling steel rafters
	for z_pos: float in [-1.8, -0.4, 1.0]:
		_add_box_mesh("Rafter_%.1f" % z_pos, Vector3(6.4, 0.14, 0.12), Vector3(0.0, 3.03, z_pos), iron_mat)

	# Overhead electrical conduit & cool fluorescent shop fixture
	var conduit: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.015
	cm.bottom_radius = 0.015
	cm.height = 6.2
	conduit.mesh = cm
	conduit.material_override = pipe_mat
	conduit.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	conduit.position = Vector3(0.0, 2.62, -2.35)
	add_child(conduit)

	# Industrial dual-tube cool fluorescent lamp on ceiling for natural warm/cool split
	_add_box_mesh("FluorHousing", Vector3(1.55, 0.05, 0.18), Vector3(0.0, 2.96, 0.25), iron_mat)
	var tube_mat: StandardMaterial3D = StandardMaterial3D.new()
	tube_mat.albedo_color = Color(0.84, 0.92, 1.0)
	tube_mat.emission_enabled = true
	tube_mat.emission = Color(0.76, 0.88, 1.0)
	tube_mat.emission_energy_multiplier = 2.6
	for tz: float in [-0.04, 0.04]:
		var tube: MeshInstance3D = MeshInstance3D.new()
		var tm: CylinderMesh = CylinderMesh.new()
		tm.top_radius = 0.018
		tm.bottom_radius = 0.018
		tm.height = 1.46
		tube.mesh = tm
		tube.material_override = tube_mat
		tube.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		tube.position = Vector3(0.0, 2.92, 0.25 + tz)
		add_child(tube)

	# Vertical metal conduit drop into bench power strip
	var drop: MeshInstance3D = MeshInstance3D.new()
	var dm: CylinderMesh = CylinderMesh.new()
	dm.top_radius = 0.011
	dm.bottom_radius = 0.011
	dm.height = 1.72
	drop.mesh = dm
	drop.material_override = pipe_mat
	drop.position = Vector3(1.32, 1.76, -2.35)
	add_child(drop)


func _build_workbench() -> void:
	var wood_pbr: Dictionary = ProceduralTextures.make_wood_pbr(256, 101)
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_texture = wood_pbr["albedo"]
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = wood_pbr["normal"]
	wood_mat.normal_scale = 0.70
	wood_mat.roughness_texture = wood_pbr["roughness"]
	wood_mat.clearcoat_enabled = true
	wood_mat.clearcoat = 0.28
	wood_mat.clearcoat_roughness = 0.34
	wood_mat.uv1_scale = Vector3(1.8, 1.0, 1.0)

	var iron_mat: StandardMaterial3D = _make_metal_mat(Color(0.15, 0.16, 0.18), 0.86, 0.40)
	var trim_mat: StandardMaterial3D = _make_metal_mat(Color(0.28, 0.26, 0.22), 0.88, 0.36)

	# Solid butcher-block tabletop
	_add_static_box(
		"WorkbenchTop",
		BENCH_SIZE,
		Vector3(BENCH_POS.x, BENCH_TOP_Y - BENCH_SIZE.y * 0.5, BENCH_POS.z),
		wood_mat
	)
	# Subtle steel protective front/side edge rail
	_add_box_mesh("BenchFrontTrim", Vector3(BENCH_SIZE.x + 0.01, 0.022, 0.012), Vector3(BENCH_POS.x, BENCH_TOP_Y - 0.011, BENCH_POS.z + BENCH_SIZE.z * 0.5 + 0.004), trim_mat)
	# Apron beams under tabletop
	_add_box_mesh("BenchApronFront", Vector3(2.12, 0.075, 0.045), Vector3(BENCH_POS.x, BENCH_TOP_Y - 0.11, BENCH_POS.z + 0.40), iron_mat)
	_add_box_mesh("BenchApronLeft", Vector3(0.045, 0.075, 0.82), Vector3(BENCH_POS.x - 1.05, BENCH_TOP_Y - 0.11, BENCH_POS.z), iron_mat)
	_add_box_mesh("BenchApronRight", Vector3(0.045, 0.075, 0.82), Vector3(BENCH_POS.x + 1.05, BENCH_TOP_Y - 0.11, BENCH_POS.z), iron_mat)

	# Steel frame legs + corner gusset plates + foot pads
	var leg_offsets: Array[Vector3] = [
		Vector3(-1.05, 0.39, -0.40),
		Vector3(1.05, 0.39, -0.40),
		Vector3(-1.05, 0.39, 0.40),
		Vector3(1.05, 0.39, 0.40),
	]
	for i: int in range(leg_offsets.size()):
		_add_static_box("BenchLeg_%d" % i, Vector3(0.068, 0.78, 0.068), BENCH_POS + leg_offsets[i], iron_mat)
		_add_box_mesh("BenchFoot_%d" % i, Vector3(0.10, 0.02, 0.10), Vector3(BENCH_POS.x + leg_offsets[i].x, 0.01, BENCH_POS.z + leg_offsets[i].z), trim_mat)

	# Lower shelf with solid collision + under-bench workshop props (jerrycan + supply box)
	_add_static_box("BenchLowerShelf", Vector3(2.10, 0.036, 0.80), Vector3(BENCH_POS.x, 0.22, BENCH_POS.z), iron_mat)
	var jerry_mat: StandardMaterial3D = _make_metal_mat(Color(0.56, 0.16, 0.14), 0.35, 0.42)
	_add_box_mesh("UnderJerrycan", Vector3(0.16, 0.28, 0.24), Vector3(BENCH_POS.x + 0.68, 0.38, BENCH_POS.z + 0.05), jerry_mat)
	_add_box_mesh("UnderJerryCap", Vector3(0.045, 0.04, 0.045), Vector3(BENCH_POS.x + 0.68, 0.54, BENCH_POS.z + 0.10), trim_mat)
	var crate_mat: StandardMaterial3D = StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.46, 0.36, 0.24)
	crate_mat.roughness = 0.86
	_add_box_mesh("UnderBox", Vector3(0.38, 0.24, 0.30), Vector3(BENCH_POS.x - 0.62, 0.36, BENCH_POS.z + 0.04), crate_mat)

	# Heat-resistant dark slate test mat with subtle alignment grid & scorch mark (solid collider)
	var mat_pbr: Dictionary = ProceduralTextures.make_test_mat_pbr(256)
	var mat_m: StandardMaterial3D = StandardMaterial3D.new()
	mat_m.albedo_texture = mat_pbr["albedo"]
	mat_m.normal_enabled = true
	mat_m.normal_texture = mat_pbr["normal"]
	mat_m.normal_scale = 0.45
	mat_m.roughness = 0.72
	mat_m.metallic = 0.18
	_add_static_box("TestStandMat", Vector3(0.84, 0.012, 0.62), Vector3(BENCH_POS.x, BENCH_TOP_Y + 0.006, BENCH_POS.z), mat_m)

	# Bench power strip with glowing red rocker switch
	_add_box_mesh("PowerStrip", Vector3(0.30, 0.036, 0.068), Vector3(BENCH_POS.x - 0.84, BENCH_TOP_Y + 0.018, BENCH_POS.z - 0.38), iron_mat)
	var sw_mat: StandardMaterial3D = StandardMaterial3D.new()
	sw_mat.albedo_color = Color(1.0, 0.22, 0.14)
	sw_mat.emission_enabled = true
	sw_mat.emission = Color(1.0, 0.22, 0.12)
	sw_mat.emission_energy_multiplier = 2.6
	_add_box_mesh("PowerStripSwitch", Vector3(0.022, 0.016, 0.022), Vector3(BENCH_POS.x - 0.94, BENCH_TOP_Y + 0.040, BENCH_POS.z - 0.38), sw_mat)


func _build_pendant_lamp() -> void:
	var cord_mat: StandardMaterial3D = StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.06, 0.06, 0.07)
	var shade_mat: StandardMaterial3D = _make_metal_mat(Color(0.14, 0.22, 0.19), 0.72, 0.36)
	var shade_in_mat: StandardMaterial3D = StandardMaterial3D.new()
	shade_in_mat.albedo_color = Color(0.95, 0.92, 0.86)
	shade_in_mat.emission_enabled = true
	shade_in_mat.emission = Color(1.0, 0.84, 0.60)
	shade_in_mat.emission_energy_multiplier = 1.6
	shade_in_mat.cull_mode = BaseMaterial3D.CULL_FRONT

	var lamp_pos: Vector3 = Vector3(BENCH_POS.x, 2.22, BENCH_POS.z + 0.08)
	var cord: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.008
	cm.height = 0.90
	cord.mesh = cm
	cord.material_override = cord_mat
	cord.position = Vector3(lamp_pos.x, 2.67, lamp_pos.z)
	add_child(cord)

	var shade: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.055
	sm.bottom_radius = 0.27
	sm.height = 0.17
	sm.radial_segments = 32
	sm.cap_bottom = false
	shade.mesh = sm
	shade.material_override = shade_mat
	shade.position = lamp_pos
	add_child(shade)

	var shade_inner: MeshInstance3D = MeshInstance3D.new()
	shade_inner.mesh = sm
	shade_inner.material_override = shade_in_mat
	shade_inner.position = lamp_pos + Vector3(0.0, -0.004, 0.0)
	add_child(shade_inner)

	var bulb_mat: StandardMaterial3D = StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.92, 0.76)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.83, 0.56)
	bulb_mat.emission_energy_multiplier = 4.5
	var bulb: MeshInstance3D = MeshInstance3D.new()
	var bm: SphereMesh = SphereMesh.new()
	bm.radius = 0.042
	bm.height = 0.084
	bulb.mesh = bm
	bulb.material_override = bulb_mat
	bulb.position = lamp_pos + Vector3(0.0, -0.042, 0.0)
	add_child(bulb)

	# Primary warm tungsten key light directly over the rig
	main_spot = SpotLight3D.new()
	main_spot.light_color = Color(1.0, 0.87, 0.68)
	main_spot.light_energy = 7.8
	main_spot.spot_range = 6.2
	main_spot.spot_angle = 56.0
	main_spot.spot_angle_attenuation = 1.15
	main_spot.light_volumetric_fog_energy = 2.8
	main_spot.shadow_enabled = true
	main_spot.shadow_bias = 0.025
	main_spot.shadow_normal_bias = 1.2
	main_spot.shadow_blur = 1.6
	main_spot.position = lamp_pos + Vector3(0.0, -0.08, 0.0)
	main_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(main_spot)

	# Grazing cool rim light from back-left to pop glass rims, metallic edges & sparks
	rim_spot = SpotLight3D.new()
	rim_spot.light_color = Color(0.62, 0.82, 1.0)
	rim_spot.light_energy = 4.2
	rim_spot.spot_range = 4.8
	rim_spot.spot_angle = 44.0
	rim_spot.shadow_enabled = false
	add_child(rim_spot)
	rim_spot.look_at_from_position(Vector3(-1.35, 1.85, -2.15), Vector3(0.0, BENCH_TOP_Y + 0.16, BENCH_POS.z), Vector3.UP)

	# Gentle cool ceiling tube bounce fill so room corners remain readable
	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(0.70, 0.82, 1.0)
	fill_light.light_energy = 1.45
	fill_light.omni_range = 7.5
	fill_light.position = Vector3(0.2, 2.75, 0.35)
	add_child(fill_light)


func _build_pegboard_and_tools() -> void:
	var peg_pbr: Dictionary = ProceduralTextures.make_pegboard_pbr(128)
	var peg_mat: StandardMaterial3D = StandardMaterial3D.new()
	peg_mat.albedo_texture = peg_pbr["albedo"]
	peg_mat.normal_enabled = true
	peg_mat.normal_texture = peg_pbr["normal"]
	peg_mat.normal_scale = 1.2
	peg_mat.uv1_scale = Vector3(11.75, 5.4, 1.0)
	peg_mat.metallic = 0.42
	peg_mat.roughness = 0.62

	var frame_mat: StandardMaterial3D = _make_metal_mat(Color(0.14, 0.15, 0.17), 0.85, 0.42)
	var chrome_mat: StandardMaterial3D = _make_metal_mat(Color(0.78, 0.80, 0.83), 0.96, 0.20)
	var red_handle: StandardMaterial3D = StandardMaterial3D.new()
	red_handle.albedo_color = Color(0.74, 0.16, 0.14)
	red_handle.roughness = 0.42
	var yellow_handle: StandardMaterial3D = StandardMaterial3D.new()
	yellow_handle.albedo_color = Color(0.86, 0.64, 0.12)
	yellow_handle.roughness = 0.40

	_add_box_mesh("Pegboard", Vector3(2.35, 1.08, 0.025), Vector3(0.0, 1.62, -2.375), peg_mat)
	# Frame rails
	_add_box_mesh("PegTop", Vector3(2.41, 0.035, 0.045), Vector3(0.0, 2.17, -2.37), frame_mat)
	_add_box_mesh("PegBot", Vector3(2.41, 0.035, 0.045), Vector3(0.0, 1.07, -2.37), frame_mat)
	_add_box_mesh("PegL", Vector3(0.035, 1.12, 0.045), Vector3(-1.19, 1.62, -2.37), frame_mat)
	_add_box_mesh("PegR", Vector3(0.035, 1.12, 0.045), Vector3(1.19, 1.62, -2.37), frame_mat)

	# Row of chrome combination wrenches on left side of pegboard
	for i: int in range(5):
		var wx: float = -1.04 + float(i) * 0.078
		var wh: float = 0.28 - float(i) * 0.032
		_add_box_mesh("Wrench_%d" % i, Vector3(0.018, wh, 0.008), Vector3(wx, 1.72 - float(i) * 0.014, -2.345), chrome_mat)
		_add_box_mesh("WrenchHead_%d" % i, Vector3(0.036, 0.036, 0.010), Vector3(wx, 1.72 - float(i) * 0.014 + wh * 0.5, -2.345), chrome_mat)

	# Screwdriver rack below wrenches
	for j: int in range(4):
		var sx: float = -1.02 + float(j) * 0.072
		var hmat: StandardMaterial3D = red_handle if (j % 2 == 0) else yellow_handle
		_add_box_mesh("SDHandle_%d" % j, Vector3(0.026, 0.095, 0.026), Vector3(sx, 1.38, -2.342), hmat)
		_add_box_mesh("SDShaft_%d" % j, Vector3(0.006, 0.14, 0.006), Vector3(sx, 1.26, -2.342), chrome_mat)

	# Safety label enamel plate on center top rail of pegboard
	var sign_lbl: Label3D = Label3D.new()
	sign_lbl.text = "СТЕНД 1 · РЕЗОНАТОР ГЕЛЬМГОЛЬЦА"
	sign_lbl.font_size = 24
	sign_lbl.pixel_size = 0.0020
	sign_lbl.modulate = Color(0.98, 0.80, 0.36)
	sign_lbl.outline_modulate = Color(0.04, 0.04, 0.05)
	sign_lbl.outline_size = 6
	sign_lbl.position = Vector3(0.0, 2.04, -2.34)
	add_child(sign_lbl)

	var warn_plate: StandardMaterial3D = StandardMaterial3D.new()
	warn_plate.albedo_color = Color(0.10, 0.12, 0.14)
	warn_plate.roughness = 0.40
	warn_plate.metallic = 0.45
	_add_box_mesh("SignPlate", Vector3(0.86, 0.11, 0.012), Vector3(0.0, 2.04, -2.355), warn_plate)


func _build_blueprint_board() -> void:
	# Centered framed Helmholtz schematic mounted cleanly between pegboard tools & right HUD
	var frame_mat: StandardMaterial3D = _make_metal_mat(Color(0.22, 0.23, 0.26), 0.85, 0.38)
	var board_mat: StandardMaterial3D = StandardMaterial3D.new()
	board_mat.albedo_texture = ProceduralTextures.make_schematic_board_texture(320, 180)
	board_mat.roughness = 0.52

	_add_box_mesh("BlueprintFrame", Vector3(0.76, 0.44, 0.020), Vector3(-0.08, 1.66, -2.355), frame_mat)
	var quad_mi: MeshInstance3D = MeshInstance3D.new()
	quad_mi.name = "BlueprintFace"
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.70, 0.39)
	quad_mi.mesh = qm
	quad_mi.material_override = board_mat
	quad_mi.position = Vector3(-0.08, 1.66, -2.342)
	add_child(quad_mi)

	var formula_lbl: Label3D = Label3D.new()
	formula_lbl.text = "f = (c / 2π) · √(A / V·Lэфф)  |  ОПАСНОСТЬ: ТЕРМОШОК СТЕКЛА"
	formula_lbl.font_size = 15
	formula_lbl.pixel_size = 0.0014
	formula_lbl.modulate = Color(0.86, 0.94, 1.0)
	formula_lbl.outline_modulate = Color(0.02, 0.04, 0.08)
	formula_lbl.outline_size = 4
	formula_lbl.position = Vector3(-0.08, 1.38, -2.336)
	add_child(formula_lbl)


func _build_open_steel_shelf() -> void:
	# Open industrial shelving unit on the left (replaces flat grey cube)
	var steel_mat: StandardMaterial3D = _make_metal_mat(Color(0.20, 0.22, 0.25), 0.84, 0.42)
	var base_pos: Vector3 = Vector3(-2.35, 0.0, -1.92)
	var w: float = 1.06
	var d: float = 0.44
	var h: float = 1.78

	# Solid invisible collision volume around rack so player never walks inside
	var sb: StaticBody3D = StaticBody3D.new()
	sb.position = Vector3(base_pos.x, h * 0.5, base_pos.z)
	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(w, h, d)
	col.shape = sh
	sb.add_child(col)
	add_child(sb)

	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			_add_box_mesh("ShelfPost", Vector3(0.036, h, 0.036), Vector3(base_pos.x + sx * (w - 0.04), h * 0.5, base_pos.z + sz * (d - 0.04)), steel_mat)
	for sy: float in [0.16, 0.72, 1.26, 1.74]:
		_add_box_mesh("ShelfDeck", Vector3(w, 0.024, d), Vector3(base_pos.x, sy, base_pos.z), steel_mat)

	# Stocked props: blue steel toolbox, red extinguisher canister, spare tin drums, amber bottle
	var blue_mat: StandardMaterial3D = _make_metal_mat(Color(0.16, 0.34, 0.62), 0.55, 0.36)
	var red_mat: StandardMaterial3D = _make_metal_mat(Color(0.70, 0.14, 0.12), 0.48, 0.34)
	var tin_mat: StandardMaterial3D = _make_metal_mat(Color(0.68, 0.70, 0.72), 0.92, 0.28)
	var amber_glass: StandardMaterial3D = StandardMaterial3D.new()
	amber_glass.albedo_color = Color(0.68, 0.36, 0.08, 0.72)
	amber_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber_glass.roughness = 0.08

	_add_box_mesh("Toolbox", Vector3(0.42, 0.18, 0.24), Vector3(base_pos.x - 0.20, 0.82, base_pos.z), blue_mat)
	_add_cyl_mesh("Extinguisher", 0.068, 0.44, Vector3(base_pos.x + 0.32, 0.39, base_pos.z), red_mat)
	_add_cyl_mesh("SpareDrum1", 0.082, 0.22, Vector3(base_pos.x - 0.24, 1.38, base_pos.z), tin_mat)
	_add_cyl_mesh("SpareDrum2", 0.068, 0.19, Vector3(base_pos.x + 0.04, 1.365, base_pos.z + 0.03), tin_mat)
	_add_cyl_mesh("AmberBottle", 0.052, 0.21, Vector3(base_pos.x + 0.28, 1.375, base_pos.z), amber_glass)


func _build_benchtop_oscilloscope() -> void:
	# Decorative vintage benchtop analog oscilloscope prop on far right of bench
	var body_mat: StandardMaterial3D = _make_metal_mat(Color(0.24, 0.27, 0.30), 0.45, 0.48)
	var bezel_mat: StandardMaterial3D = _make_metal_mat(Color(0.11, 0.12, 0.14), 0.35, 0.55)
	var knob_mat: StandardMaterial3D = _make_metal_mat(Color(0.76, 0.78, 0.80), 0.90, 0.28)

	var root_pos: Vector3 = Vector3(BENCH_POS.x + 0.90, BENCH_TOP_Y + 0.135, BENCH_POS.z - 0.16)
	var scope_node: Node3D = Node3D.new()
	scope_node.position = root_pos
	scope_node.rotation_degrees = Vector3(0.0, -26.0, 0.0)
	add_child(scope_node)

	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.32, 0.22, 0.28)
	body.mesh = bm
	body.material_override = body_mat
	scope_node.add_child(body)

	var screen_mat: StandardMaterial3D = StandardMaterial3D.new()
	var crt_tex: ImageTexture = ProceduralTextures.make_crt_oscilloscope_texture(256, 160)
	screen_mat.albedo_texture = crt_tex
	screen_mat.emission_enabled = true
	screen_mat.emission_texture = crt_tex
	screen_mat.emission_energy_multiplier = 1.65
	screen_mat.roughness = 0.12
	var crt: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.16, 0.11, 0.012)
	crt.mesh = cm
	crt.material_override = screen_mat
	crt.position = Vector3(-0.055, 0.015, 0.138)
	scope_node.add_child(crt)

	var bezel: MeshInstance3D = MeshInstance3D.new()
	var bzm: BoxMesh = BoxMesh.new()
	bzm.size = Vector3(0.18, 0.13, 0.010)
	bezel.mesh = bzm
	bezel.material_override = bezel_mat
	bezel.position = Vector3(-0.055, 0.015, 0.135)
	scope_node.add_child(bezel)

	for ky: float in [0.05, 0.0, -0.05]:
		for kx: float in [0.075, 0.12]:
			var knob: MeshInstance3D = MeshInstance3D.new()
			var km: CylinderMesh = CylinderMesh.new()
			km.top_radius = 0.013
			km.bottom_radius = 0.015
			km.height = 0.018
			knob.mesh = km
			knob.material_override = knob_mat
			knob.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			knob.position = Vector3(kx, ky, 0.145)
			scope_node.add_child(knob)


func _build_moonlit_window() -> void:
	# Frosted night-blue industrial window on the right wall for natural depth & cool rim fill
	var frame_mat: StandardMaterial3D = _make_metal_mat(Color(0.12, 0.13, 0.15), 0.78, 0.45)
	var pane_mat: StandardMaterial3D = StandardMaterial3D.new()
	pane_mat.albedo_color = Color(0.24, 0.42, 0.72)
	pane_mat.emission_enabled = true
	pane_mat.emission = Color(0.20, 0.42, 0.78)
	pane_mat.emission_energy_multiplier = 1.45
	pane_mat.roughness = 0.18

	_add_box_mesh("WinPane", Vector3(0.02, 1.05, 1.45), Vector3(3.185, 1.80, -0.55), pane_mat)
	_add_box_mesh("WinTop", Vector3(0.07, 0.06, 1.56), Vector3(3.17, 2.34, -0.55), frame_mat)
	_add_box_mesh("WinBot", Vector3(0.10, 0.06, 1.58), Vector3(3.16, 1.26, -0.55), frame_mat)
	_add_box_mesh("WinMullionV", Vector3(0.05, 1.08, 0.04), Vector3(3.17, 1.80, -0.55), frame_mat)
	_add_box_mesh("WinMullionH", Vector3(0.05, 0.04, 1.48), Vector3(3.17, 1.80, -0.55), frame_mat)

	window_light = SpotLight3D.new()
	window_light.light_color = Color(0.45, 0.68, 1.0)
	window_light.light_energy = 2.6
	window_light.spot_range = 6.5
	window_light.spot_angle = 50.0
	add_child(window_light)
	window_light.look_at_from_position(Vector3(3.02, 1.82, -0.55), Vector3(0.0, 0.90, -1.55), Vector3.UP)


func _make_metal_mat(col: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = rough
	m.normal_enabled = true
	m.normal_texture = ProceduralTextures.make_brushed_metal_normal(128)
	m.normal_scale = 0.25
	return m


func _add_box_mesh(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _add_cyl_mesh(node_name: String, r: float, h: float, pos: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 24
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _add_static_box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = node_name
	sb.position = pos

	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)

	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = size
	col.shape = sh
	sb.add_child(col)

	add_child(sb)
