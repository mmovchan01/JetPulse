class_name WorkshopBuilder
extends Node3D

## Atmospheric warm golden-hour industrial engineering garage workshop:
##   - Cracked oiled concrete floor, peeling sage-olive dado plaster walls, red brick right wall
##   - Golden-hour sunset window (left) + warm pendant lamp + articulated swing-arm desk lamp
##   - Aged dark walnut-oak workbench w/ lower shelf, drawer cabinet, green cutting mat,
##     blue bench vise, red gas cylinder, red jerrycan, wooden crates, overhead wooden shelf,
##     warm brown pegboard w/ wrenches/screwdrivers/hacksaw/pliers, hanging copper coil,
##     «НОЯБРЬ» calendar, vintage cream «ПУЛЬСИРУЮЩИЙ ВРД» poster, and benchtop CRT oscilloscope.

const BENCH_TOP_Y: float = 0.86
const BENCH_POS: Vector3 = Vector3(0.0, 0.0, -1.65)
const BENCH_SIZE: Vector3 = Vector3(2.38, 0.075, 0.96)

var main_spot: SpotLight3D
var rim_spot: SpotLight3D
var fill_light: OmniLight3D
var window_light: SpotLight3D
var desk_spot: SpotLight3D
var world_env: WorldEnvironment
var env_resource: Environment
var reflection_probe: ReflectionProbe
var _scratch_rough: ImageTexture
var _sky_mat: PanoramaSkyMaterial
var _shade_in_mat: StandardMaterial3D
var _bulb_mat: StandardMaterial3D
var _dust_mat: StandardMaterial3D
var _crt_led_mat: StandardMaterial3D
var _crt_screen_mat: StandardMaterial3D
var _win_pane_mat: StandardMaterial3D
var lights_on: bool = true
var _exposure_cur: float = ThermoOptics.EXPOSURE_LIGHTS_ON
var _base_probe_intensity: float = 1.05


func build_workshop() -> void:
	_scratch_rough = ProceduralTextures.make_scratch_roughness(256)
	_build_environment()
	_build_room_shell()
	_build_architecture_details()
	_build_workbench()
	_build_pendant_lamp()
	_build_swing_desk_lamp()
	_build_pegboard_and_tools()
	_build_overhead_shelf()
	_build_blueprint_and_calendar()
	_build_workshop_story_props()
	_build_benchtop_oscilloscope()
	_build_sunset_window()
	_build_reflection_probe()


func set_lights_on(on: bool) -> void:
	lights_on = on
	if main_spot != null: main_spot.visible = on
	if rim_spot != null: rim_spot.visible = on
	if fill_light != null: fill_light.visible = on
	if desk_spot != null: desk_spot.visible = on
	if window_light != null: window_light.visible = on
	if _shade_in_mat != null: _shade_in_mat.emission_energy_multiplier = 1.5 if on else 0.0
	if _bulb_mat != null: _bulb_mat.emission_energy_multiplier = 3.8 if on else 0.0
	if _dust_mat != null: _dust_mat.emission_energy_multiplier = 0.45 if on else 0.0
	if _win_pane_mat != null:
		_win_pane_mat.emission_energy_multiplier = 2.0 if on else 0.04
		_win_pane_mat.albedo_color = Color(0.95, 0.68, 0.42) if on else Color(0.05, 0.07, 0.12)
	if _crt_screen_mat != null: _crt_screen_mat.emission_energy_multiplier = 1.45 if on else 0.32
	if _crt_led_mat != null: _crt_led_mat.emission_energy_multiplier = 2.4 if on else 0.55
	if env_resource != null:
		env_resource.ambient_light_energy = 0.22 if on else 0.028
		env_resource.background_color = Color(0.025, 0.024, 0.026) if on else Color(0.006, 0.007, 0.012)
	if _sky_mat != null: _sky_mat.energy_multiplier = 0.52 if on else 0.04
	if reflection_probe != null: reflection_probe.intensity = _base_probe_intensity if on else 0.14


func update_exposure_and_glow(dt: float, flame_luminance: float, snap: bool = false) -> void:
	if env_resource == null:
		return
	var target_exp: float = ThermoOptics.EXPOSURE_LIGHTS_ON if lights_on else ThermoOptics.EXPOSURE_LIGHTS_OFF
	if snap:
		_exposure_cur = target_exp
	else:
		_exposure_cur = lerpf(_exposure_cur, target_exp, minf(1.0, maxf(dt, 0.016) * 5.0))
	env_resource.tonemap_exposure = _exposure_cur
	# Glow & bloom driven directly by physical flame luminance (restrained optical halo, never haze!)
	var lum_n: float = clampf(flame_luminance / 2.2, 0.0, 1.25)
	if lights_on:
		env_resource.glow_intensity = 0.10 + 0.12 * lum_n
		env_resource.glow_bloom = 0.012 + 0.018 * lum_n
		env_resource.glow_hdr_threshold = lerpf(2.2, 1.65, clampf(lum_n, 0.0, 1.0))
	else:
		env_resource.glow_intensity = 0.14 + 0.24 * lum_n
		env_resource.glow_bloom = 0.015 + 0.032 * lum_n
		env_resource.glow_hdr_threshold = lerpf(1.85, 1.32, clampf(lum_n, 0.0, 1.0))


func apply_quality_preset(preset: int) -> void:
	if world_env == null or env_resource == null:
		return
	var vp: Viewport = get_viewport()
	match preset:
		0: # Низкое
			if main_spot != null:
				main_spot.shadow_enabled = false
			if window_light != null:
				window_light.shadow_enabled = false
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
			if window_light != null:
				window_light.shadow_enabled = false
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
			if window_light != null:
				window_light.shadow_enabled = true
			if rim_spot != null:
				rim_spot.visible = true
			env_resource.ssao_enabled = true
			env_resource.ssao_radius = 0.42
			env_resource.ssao_intensity = 1.85
			env_resource.ssil_enabled = true
			env_resource.ssil_radius = 1.4
			env_resource.ssil_intensity = 0.70
			env_resource.glow_enabled = true
			env_resource.volumetric_fog_enabled = true
			env_resource.volumetric_fog_density = 0.012
			env_resource.volumetric_fog_albedo = Color(0.96, 0.86, 0.72)
			env_resource.volumetric_fog_length = 9.0
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_4X


func set_sdfgi_enabled(enabled: bool) -> void:
	if env_resource == null:
		return
	env_resource.sdfgi_enabled = enabled
	if enabled:
		env_resource.sdfgi_use_occlusion = true
		env_resource.sdfgi_read_sky_light = true
		env_resource.sdfgi_energy = 0.85
		env_resource.sdfgi_cascades = 3
	_base_probe_intensity = 0.65 if enabled else 1.05
	if reflection_probe != null and lights_on:
		reflection_probe.intensity = _base_probe_intensity


func _build_environment() -> void:
	env_resource = Environment.new()
	_sky_mat = PanoramaSkyMaterial.new()
	_sky_mat.panorama = ProceduralTextures.make_workshop_sky_texture(256, 128)
	_sky_mat.energy_multiplier = 0.52
	var sky: Sky = Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	env_resource.background_mode = Environment.BG_COLOR
	env_resource.background_color = Color(0.025, 0.024, 0.026)
	env_resource.sky = sky
	env_resource.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_resource.ambient_light_energy = 0.22
	env_resource.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env_resource.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_resource.tonemap_exposure = 0.92
	env_resource.tonemap_white = 1.6

	env_resource.glow_enabled = true
	env_resource.glow_intensity = 0.14
	env_resource.glow_bloom = 0.02
	env_resource.glow_hdr_threshold = 2.1
	env_resource.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env_resource.adjustment_enabled = true
	env_resource.adjustment_contrast = 1.14
	env_resource.adjustment_saturation = 1.14

	world_env = WorldEnvironment.new()
	world_env.environment = env_resource
	add_child(world_env)


func _build_reflection_probe() -> void:
	reflection_probe = ReflectionProbe.new()
	reflection_probe.size = Vector3(6.8, 3.3, 5.9)
	reflection_probe.position = Vector3(0.0, 1.50, -0.20)
	reflection_probe.box_projection = true
	reflection_probe.interior = true
	reflection_probe.enable_shadows = false
	reflection_probe.intensity = 1.05
	reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(reflection_probe)


func _build_room_shell() -> void:
	var floor_pbr: Dictionary = ProceduralTextures.make_concrete_pbr(256, 202)
	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_texture = floor_pbr["albedo"]
	floor_mat.normal_enabled = true
	floor_mat.normal_texture = floor_pbr["normal"]
	floor_mat.normal_scale = 0.90
	floor_mat.roughness_texture = floor_pbr["roughness"]
	floor_mat.uv1_scale = Vector3(3.6, 3.2, 1.0)
	floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var wall_pbr: Dictionary = ProceduralTextures.make_wall_pbr(256, 303)
	var wall_mat: StandardMaterial3D = StandardMaterial3D.new()
	wall_mat.albedo_texture = wall_pbr["albedo"]
	wall_mat.normal_enabled = true
	wall_mat.normal_texture = wall_pbr["normal"]
	wall_mat.normal_scale = 0.85
	wall_mat.roughness_texture = wall_pbr["roughness"]
	wall_mat.uv1_scale = Vector3(2.4, 1.0, 1.0)

	var brick_pbr: Dictionary = ProceduralTextures.make_brick_pbr(256, 404)
	var brick_mat: StandardMaterial3D = StandardMaterial3D.new()
	brick_mat.albedo_texture = brick_pbr["albedo"]
	brick_mat.normal_enabled = true
	brick_mat.normal_texture = brick_pbr["normal"]
	brick_mat.normal_scale = 1.05
	brick_mat.roughness_texture = brick_pbr["roughness"]
	brick_mat.uv1_scale = Vector3(8.5, 4.2, 1.0)
	brick_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var ceil_mat: StandardMaterial3D = StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.11, 0.10, 0.095)
	ceil_mat.roughness = 0.94

	_add_static_box("Floor", Vector3(6.8, 0.2, 6.0), Vector3(0.0, -0.1, 0.1), floor_mat)
	_add_static_box("Ceiling", Vector3(6.8, 0.2, 6.0), Vector3(0.0, 3.2, 0.1), ceil_mat)
	_add_static_box("WallBack", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, -2.5), brick_mat)
	_add_static_box("WallFront", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, 2.8), wall_mat)
	_add_static_box("WallLeft", Vector3(0.2, 3.4, 6.0), Vector3(-3.3, 1.55, 0.1), wall_mat)
	_add_static_box("WallRight", Vector3(0.2, 3.4, 6.0), Vector3(3.3, 1.55, 0.1), brick_mat)


func _build_architecture_details() -> void:
	var iron_mat: StandardMaterial3D = _make_metal_mat(Color(0.14, 0.13, 0.12), 0.78, 0.52)
	var pipe_mat: StandardMaterial3D = _make_metal_mat(Color(0.36, 0.34, 0.32), 0.85, 0.42)
	var wood_trim: StandardMaterial3D = StandardMaterial3D.new()
	wood_trim.albedo_color = Color(0.12, 0.09, 0.07)
	wood_trim.roughness = 0.82

	_add_box_mesh("BaseBack", Vector3(6.4, 0.10, 0.03), Vector3(0.0, 0.05, -2.385), wood_trim)
	_add_box_mesh("BaseFront", Vector3(6.4, 0.10, 0.03), Vector3(0.0, 0.05, 2.685), wood_trim)
	_add_box_mesh("BaseLeft", Vector3(0.03, 0.10, 5.1), Vector3(-3.185, 0.05, 0.15), wood_trim)
	_add_box_mesh("BaseRight", Vector3(0.03, 0.10, 5.1), Vector3(3.185, 0.05, 0.15), wood_trim)

	for z_pos: float in [-1.8, -0.4, 1.0]:
		_add_box_mesh("Rafter_%.1f" % z_pos, Vector3(6.4, 0.14, 0.12), Vector3(0.0, 3.03, z_pos), iron_mat)

	# Exposed industrial steel conduit pipe across back wall & socket box
	var conduit: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.012
	cm.height = 6.2
	conduit.mesh = cm
	conduit.material_override = pipe_mat
	conduit.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	conduit.position = Vector3(0.0, 2.58, -2.36)
	add_child(conduit)

	var socket_mat: StandardMaterial3D = StandardMaterial3D.new()
	socket_mat.albedo_color = Color(0.76, 0.74, 0.68)
	socket_mat.roughness = 0.60
	_add_box_mesh("WallOutlet", Vector3(0.11, 0.11, 0.032), Vector3(1.18, 1.24, -2.38), socket_mat)


func _build_workbench() -> void:
	var wood_pbr: Dictionary = ProceduralTextures.make_wood_pbr(256, 101)
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_texture = wood_pbr["albedo"]
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = wood_pbr["normal"]
	wood_mat.normal_scale = 0.85
	wood_mat.roughness_texture = wood_pbr["roughness"]
	wood_mat.clearcoat_enabled = false
	wood_mat.uv1_scale = Vector3(1.1, 1.0, 1.0)
	wood_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var dark_wood: StandardMaterial3D = StandardMaterial3D.new()
	dark_wood.albedo_color = Color(0.20, 0.12, 0.07)
	dark_wood.roughness = 0.78

	var trim_mat: StandardMaterial3D = _make_metal_mat(Color(0.24, 0.22, 0.19), 0.75, 0.48)

	# Solid aged oak workbench slab
	_add_static_box(
		"WorkbenchTop",
		BENCH_SIZE,
		Vector3(BENCH_POS.x, BENCH_TOP_Y - BENCH_SIZE.y * 0.5, BENCH_POS.z),
		wood_mat
	)
	_add_box_mesh("BenchApronFront", Vector3(2.20, 0.08, 0.05), Vector3(BENCH_POS.x, BENCH_TOP_Y - 0.115, BENCH_POS.z + 0.40), dark_wood)
	_add_box_mesh("BenchApronLeft", Vector3(0.05, 0.08, 0.82), Vector3(BENCH_POS.x - 1.08, BENCH_TOP_Y - 0.115, BENCH_POS.z), dark_wood)
	_add_box_mesh("BenchApronRight", Vector3(0.05, 0.08, 0.82), Vector3(BENCH_POS.x + 1.08, BENCH_TOP_Y - 0.115, BENCH_POS.z), dark_wood)

	var leg_offsets: Array[Vector3] = [
		Vector3(-1.08, 0.39, -0.40),
		Vector3(1.08, 0.39, -0.40),
		Vector3(-1.08, 0.39, 0.40),
		Vector3(1.08, 0.39, 0.40),
	]
	for i: int in range(leg_offsets.size()):
		_add_static_box("BenchLeg_%d" % i, Vector3(0.078, 0.78, 0.078), BENCH_POS + leg_offsets[i], dark_wood)
		_add_box_mesh("BenchFoot_%d" % i, Vector3(0.10, 0.02, 0.10), Vector3(BENCH_POS.x + leg_offsets[i].x, 0.01, BENCH_POS.z + leg_offsets[i].z), trim_mat)

	# Heavy lower wooden shelf + drawer chest on right side + wooden crates/cardboard boxes
	_add_static_box("BenchLowerShelf", Vector3(2.14, 0.036, 0.80), Vector3(BENCH_POS.x, 0.22, BENCH_POS.z), dark_wood)

	# 3-drawer timber tool cabinet under right half of bench w/ machined brass cup pulls
	var pull_mat: StandardMaterial3D = _make_metal_mat(Color(0.76, 0.58, 0.24), 0.90, 0.30)
	_add_box_mesh("DrawerCabinet", Vector3(0.46, 0.50, 0.68), Vector3(BENCH_POS.x + 0.78, 0.50, BENCH_POS.z), dark_wood)
	for di: int in range(3):
		var dy: float = 0.64 - float(di) * 0.14
		_add_box_mesh("DrawerFace_%d" % di, Vector3(0.42, 0.11, 0.022), Vector3(BENCH_POS.x + 0.78, dy, BENCH_POS.z + 0.345), wood_mat)
		_add_box_mesh("DrawerCup_%d" % di, Vector3(0.11, 0.026, 0.010), Vector3(BENCH_POS.x + 0.78, dy, BENCH_POS.z + 0.358), pull_mat)
		_add_cyl_mesh("DrawerBar_%d" % di, 0.0055, 0.095, Vector3(BENCH_POS.x + 0.78, dy, BENCH_POS.z + 0.372), pull_mat).rotation_degrees = Vector3(0.0, 0.0, 90.0)

	# Storage boxes under left half
	var card_mat: StandardMaterial3D = StandardMaterial3D.new()
	card_mat.albedo_color = Color(0.44, 0.33, 0.21)
	card_mat.roughness = 0.90
	var red_box_mat: StandardMaterial3D = StandardMaterial3D.new()
	red_box_mat.albedo_color = Color(0.50, 0.14, 0.12)
	red_box_mat.roughness = 0.58
	_add_box_mesh("CardboardBox", Vector3(0.38, 0.24, 0.32), Vector3(BENCH_POS.x - 0.76, 0.36, BENCH_POS.z + 0.04), card_mat)
	_add_box_mesh("WoodCrate", Vector3(0.34, 0.18, 0.28), Vector3(BENCH_POS.x - 0.30, 0.33, BENCH_POS.z + 0.08), wood_mat)
	_add_box_mesh("RedToolChest", Vector3(0.26, 0.22, 0.22), Vector3(BENCH_POS.x + 0.18, 0.35, BENCH_POS.z + 0.06), red_box_mat)

	# Matte green craft/cutting mat with razor-sharp 1024x768 grid, metric ticks & protractor rings
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_texture = ProceduralTextures.make_green_mat_texture(256)
	gmat.roughness = 0.86
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	gmat.metallic = 0.0
	_add_static_box("TestStandMat", Vector3(0.84, 0.008, 0.62), Vector3(BENCH_POS.x, BENCH_TOP_Y + 0.004, BENCH_POS.z), gmat)


func _build_pendant_lamp() -> void:
	var cord_mat: StandardMaterial3D = StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.06, 0.06, 0.06)
	var shade_mat: StandardMaterial3D = _make_metal_mat(Color(0.14, 0.20, 0.16), 0.65, 0.42)
	_shade_in_mat = StandardMaterial3D.new()
	var shade_in_mat: StandardMaterial3D = _shade_in_mat
	shade_in_mat.albedo_color = Color(0.96, 0.90, 0.78)
	shade_in_mat.emission_enabled = true
	shade_in_mat.emission = Color(1.0, 0.78, 0.46)
	shade_in_mat.emission_energy_multiplier = 1.5
	shade_in_mat.cull_mode = BaseMaterial3D.CULL_FRONT

	var lamp_pos: Vector3 = Vector3(BENCH_POS.x - 0.15, 2.40, BENCH_POS.z + 0.16)
	var cord: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.007
	cm.bottom_radius = 0.007
	cm.height = 0.88
	cord.mesh = cm
	cord.material_override = cord_mat
	cord.position = Vector3(lamp_pos.x, 2.70, lamp_pos.z)
	add_child(cord)

	var shade: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.052
	sm.bottom_radius = 0.25
	sm.height = 0.155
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

	_bulb_mat = StandardMaterial3D.new()
	var bulb_mat: StandardMaterial3D = _bulb_mat
	bulb_mat.albedo_color = Color(1.0, 0.88, 0.64)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.76, 0.42)
	bulb_mat.emission_energy_multiplier = 3.8
	var bulb: MeshInstance3D = MeshInstance3D.new()
	var bm: SphereMesh = SphereMesh.new()
	bm.radius = 0.036
	bm.height = 0.072
	bulb.mesh = bm
	bulb.material_override = bulb_mat
	bulb.position = lamp_pos + Vector3(0.0, -0.04, 0.0)
	add_child(bulb)

	# Cozy warm amber tungsten key spotlight focused tightly on the workbench
	main_spot = SpotLight3D.new()
	main_spot.light_color = Color(1.0, 0.80, 0.56)
	main_spot.light_energy = 3.8
	main_spot.spot_range = 5.4
	main_spot.spot_angle = 48.0
	main_spot.spot_angle_attenuation = 1.35
	main_spot.light_volumetric_fog_energy = 2.0
	main_spot.shadow_enabled = true
	main_spot.shadow_bias = 0.025
	main_spot.shadow_normal_bias = 1.2
	main_spot.shadow_blur = 1.8
	main_spot.position = lamp_pos + Vector3(0.0, -0.08, 0.0)
	main_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(main_spot)

	# Soft cool twilight rim bounce separating glass rims & chrome tools
	rim_spot = SpotLight3D.new()
	rim_spot.light_color = Color(0.56, 0.74, 0.96)
	rim_spot.light_energy = 1.2
	rim_spot.spot_range = 5.0
	rim_spot.spot_angle = 52.0
	rim_spot.shadow_enabled = false
	add_child(rim_spot)
	rim_spot.look_at_from_position(Vector3(1.85, 1.95, -1.95), Vector3(0.0, BENCH_TOP_Y + 0.16, BENCH_POS.z), Vector3.UP)

	# Subtle warm-neutral ceiling bounce so shadows stay rich & readable without washing out walls
	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(0.70, 0.74, 0.86)
	fill_light.light_energy = 0.28
	fill_light.omni_range = 7.0
	fill_light.position = Vector3(0.4, 2.7, 0.35)
	add_child(fill_light)


func _build_swing_desk_lamp() -> void:
	# Articulated swing-arm workbench lamp on right side of bench (direct nod to reference!)
	var arm_mat: StandardMaterial3D = _make_metal_mat(Color(0.20, 0.22, 0.24), 0.85, 0.38)
	var shade_mat: StandardMaterial3D = _make_metal_mat(Color(0.68, 0.62, 0.50), 0.45, 0.46)
	var base_pos: Vector3 = Vector3(BENCH_POS.x + 1.06, BENCH_TOP_Y, BENCH_POS.z - 0.36)

	_add_cyl_mesh("DeskLampBase", 0.068, 0.024, base_pos + Vector3(0.0, 0.012, 0.0), arm_mat)
	_add_seg(base_pos + Vector3(0.0, 0.02, 0.0), base_pos + Vector3(0.08, 0.36, -0.02), 0.008, arm_mat)
	_add_seg(base_pos + Vector3(0.08, 0.36, -0.02), base_pos + Vector3(-0.34, 0.60, 0.14), 0.007, arm_mat)

	var head_pos: Vector3 = base_pos + Vector3(-0.36, 0.58, 0.16)
	var head: MeshInstance3D = MeshInstance3D.new()
	var hm: CylinderMesh = CylinderMesh.new()
	hm.top_radius = 0.032
	hm.bottom_radius = 0.075
	hm.height = 0.11
	hm.cap_bottom = false
	head.mesh = hm
	head.material_override = shade_mat
	head.position = head_pos
	head.rotation_degrees = Vector3(14.0, 0.0, 42.0)
	add_child(head)

	desk_spot = SpotLight3D.new()
	desk_spot.light_color = Color(1.0, 0.80, 0.50)
	desk_spot.light_energy = 0.65
	desk_spot.spot_range = 2.2
	desk_spot.spot_angle = 40.0
	desk_spot.shadow_enabled = false
	add_child(desk_spot)
	desk_spot.look_at_from_position(head_pos + Vector3(-0.04, -0.04, 0.02), Vector3(BENCH_POS.x + 0.18, BENCH_TOP_Y + 0.08, BENCH_POS.z + 0.05), Vector3.UP)


func _build_pegboard_and_tools() -> void:
	# Warm dark walnut-brown masonite pegboard (matches references!)
	var peg_pbr: Dictionary = ProceduralTextures.make_pegboard_pbr(128)
	var peg_mat: StandardMaterial3D = StandardMaterial3D.new()
	peg_mat.albedo_texture = peg_pbr["albedo"]
	peg_mat.normal_enabled = true
	peg_mat.normal_texture = peg_pbr["normal"]
	peg_mat.normal_scale = 1.15
	peg_mat.uv1_scale = Vector3(7.2, 3.8, 1.0)
	peg_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	peg_mat.metallic = 0.08
	peg_mat.roughness = 0.82

	var frame_mat: StandardMaterial3D = StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.18, 0.12, 0.08)
	frame_mat.roughness = 0.78
	var chrome_mat: StandardMaterial3D = _make_metal_mat(Color(0.76, 0.78, 0.80), 0.94, 0.24)
	var red_handle: StandardMaterial3D = StandardMaterial3D.new()
	red_handle.albedo_color = Color(0.68, 0.16, 0.12)
	red_handle.roughness = 0.50
	var yellow_handle: StandardMaterial3D = StandardMaterial3D.new()
	yellow_handle.albedo_color = Color(0.84, 0.62, 0.14)
	yellow_handle.roughness = 0.48

	_add_box_mesh("Pegboard", Vector3(1.90, 0.92, 0.022), Vector3(-0.08, 1.56, -2.375), peg_mat)
	_add_box_mesh("PegTop", Vector3(1.96, 0.032, 0.038), Vector3(-0.08, 2.03, -2.37), frame_mat)
	_add_box_mesh("PegBot", Vector3(1.96, 0.032, 0.038), Vector3(-0.08, 1.09, -2.37), frame_mat)
	_add_box_mesh("PegL", Vector3(0.032, 0.96, 0.038), Vector3(-1.04, 1.56, -2.37), frame_mat)
	_add_box_mesh("PegR", Vector3(0.032, 0.96, 0.038), Vector3(0.88, 1.56, -2.37), frame_mat)

	# Contoured combination wrenches on steel peg hooks (left side) w/ real U-jaw + hollow ring end!
	for i: int in range(5):
		var wx: float = -0.88 + float(i) * 0.074
		var wh: float = 0.28 - float(i) * 0.024
		var wy: float = 1.72 - float(i) * 0.012
		_add_cyl_mesh("WrenchPeg_%d" % i, 0.004, 0.030, Vector3(wx, wy + wh * 0.5 + 0.010, -2.356), chrome_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_add_box_mesh("WrenchShaft_%d" % i, Vector3(0.015, wh, 0.007), Vector3(wx, wy, -2.346), chrome_mat)
		var ring_e: MeshInstance3D = MeshInstance3D.new()
		var rtm: TorusMesh = TorusMesh.new(); rtm.inner_radius = 0.010; rtm.outer_radius = 0.019 - float(i) * 0.001
		ring_e.mesh = rtm; ring_e.material_override = chrome_mat
		ring_e.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring_e.position = Vector3(wx, wy + wh * 0.5, -2.346)
		add_child(ring_e)
		_add_box_mesh("WrenchJawL_%d" % i, Vector3(0.008, 0.026, 0.008), Vector3(wx - 0.010, wy - wh * 0.5 - 0.008, -2.346), chrome_mat)
		_add_box_mesh("WrenchJawR_%d" % i, Vector3(0.008, 0.026, 0.008), Vector3(wx + 0.010, wy - wh * 0.5 - 0.008, -2.346), chrome_mat)

	# Yellow beveled tape measure on pegboard
	_add_cyl_mesh("TapeHook", 0.004, 0.030, Vector3(-0.08, 1.88, -2.356), chrome_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_box_mesh("TapeBody", Vector3(0.078, 0.072, 0.034), Vector3(-0.08, 1.83, -2.344), yellow_handle)
	_add_cyl_mesh("TapeHub", 0.025, 0.038, Vector3(-0.08, 1.83, -2.344), frame_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)

	# Wood hand saw with 26 real triangular teeth + curved oak handle
	var saw_st: SurfaceTool = SurfaceTool.new()
	saw_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ti: int in range(26):
		var x0: float = float(ti) * 0.0135
		var xm: float = x0 + 0.0067
		var x1: float = x0 + 0.0135
		var top_y: float = lerpf(0.068, 0.028, float(ti) / 26.0)
		saw_st.add_vertex(Vector3(x0, 0.0, 0.0)); saw_st.add_vertex(Vector3(x1, 0.0, 0.0)); saw_st.add_vertex(Vector3(x1, top_y, 0.0))
		saw_st.add_vertex(Vector3(x0, 0.0, 0.0)); saw_st.add_vertex(Vector3(x1, top_y, 0.0)); saw_st.add_vertex(Vector3(x0, top_y, 0.0))
		saw_st.add_vertex(Vector3(x0, 0.0, 0.0)); saw_st.add_vertex(Vector3(xm, -0.008, 0.0)); saw_st.add_vertex(Vector3(x1, 0.0, 0.0))
	saw_st.generate_normals()
	var saw_mi: MeshInstance3D = MeshInstance3D.new()
	saw_mi.mesh = saw_st.commit()
	var saw_mat: StandardMaterial3D = chrome_mat.duplicate() as StandardMaterial3D
	saw_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	saw_mi.material_override = saw_mat
	saw_mi.position = Vector3(-0.84, 1.30, -2.346)
	add_child(saw_mi)
	_add_box_mesh("SawHandleTop", Vector3(0.092, 0.024, 0.022), Vector3(-0.88, 1.38, -2.346), frame_mat)
	_add_box_mesh("SawHandleBot", Vector3(0.092, 0.022, 0.022), Vector3(-0.88, 1.30, -2.346), frame_mat)
	_add_box_mesh("SawHandleBack", Vector3(0.024, 0.10, 0.022), Vector3(-0.92, 1.34, -2.346), frame_mat)

	# Screwdriver rack (center-right) with rounded fluted handles & bolster ferrules
	_add_box_mesh("SDRack", Vector3(0.42, 0.022, 0.044), Vector3(0.24, 1.74, -2.345), frame_mat)
	var sd_cols: Array[Color] = [Color(0.84, 0.62, 0.14), Color(0.68, 0.16, 0.12), Color(0.14, 0.36, 0.60), Color(0.18, 0.48, 0.28), Color(0.68, 0.16, 0.12)]
	for j: int in range(5):
		var sx: float = 0.08 + float(j) * 0.078
		var hmat: StandardMaterial3D = StandardMaterial3D.new()
		hmat.albedo_color = sd_cols[j]; hmat.roughness = 0.38
		_add_cyl_mesh("SDHandle_%d" % j, 0.014, 0.092, Vector3(sx, 1.78, -2.340), hmat)
		_add_cyl_mesh("SDBolster_%d" % j, 0.010, 0.014, Vector3(sx, 1.73, -2.340), chrome_mat)
		_add_cyl_mesh("SDShaft_%d" % j, 0.0035, 0.14 - float(j) * 0.008, Vector3(sx, 1.65, -2.340), chrome_mat)

	# Crossed steel pliers with curved dipped handles + curved claw hammer
	_add_seg(Vector3(0.16, 1.24, -2.345), Vector3(0.20, 1.39, -2.345), 0.007, red_handle)
	_add_seg(Vector3(0.24, 1.24, -2.345), Vector3(0.20, 1.39, -2.345), 0.007, red_handle)
	_add_cyl_mesh("PliersPivot", 0.011, 0.012, Vector3(0.20, 1.39, -2.345), chrome_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_seg(Vector3(0.194, 1.39, -2.345), Vector3(0.198, 1.445, -2.345), 0.005, chrome_mat)
	_add_seg(Vector3(0.206, 1.39, -2.345), Vector3(0.202, 1.445, -2.345), 0.005, chrome_mat)
	_add_cyl_mesh("HammerShaft", 0.013, 0.28, Vector3(0.62, 1.38, -2.345), frame_mat)
	_add_box_mesh("HammerHead", Vector3(0.088, 0.032, 0.030), Vector3(0.62, 1.52, -2.345), chrome_mat)
	_add_cyl_mesh("HammerFace", 0.018, 0.022, Vector3(0.57, 1.52, -2.345), chrome_mat).rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_add_seg(Vector3(0.66, 1.525, -2.345), Vector3(0.695, 1.515, -2.345), 0.008, chrome_mat)
	_add_seg(Vector3(0.695, 1.515, -2.345), Vector3(0.715, 1.488, -2.345), 0.007, chrome_mat)

	# Multi-winding coil of copper tubing/wire (6 loops) hanging cleanly on the kraft pegboard
	var copper_mat: StandardMaterial3D = _make_metal_mat(Color(0.84, 0.44, 0.20), 0.92, 0.28)
	_add_cyl_mesh("CoilHook", 0.008, 0.045, Vector3(-0.44, 1.775, -2.352), chrome_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	for ci: int in range(6):
		var coil: MeshInstance3D = MeshInstance3D.new()
		var ct: TorusMesh = TorusMesh.new()
		ct.inner_radius = 0.088 + float(ci % 3) * 0.005
		ct.outer_radius = 0.099 + float(ci % 3) * 0.005
		coil.mesh = ct
		coil.material_override = copper_mat
		coil.rotation_degrees = Vector3(90.0, float((ci % 3) - 1) * 3.0, 0.0)
		coil.position = Vector3(-0.44 + float(ci - 2) * 0.003, 1.66 - float(ci % 2) * 0.005, -2.340 + float(ci) * 0.004)
		add_child(coil)


func _build_overhead_shelf() -> void:
	# Stocked 2-tier workshop shelf: glass screw jars w/ MultiMesh screws, labeled paint tins, «МЕТИЗЫ» box & oil can
	var wood_pbr: Dictionary = ProceduralTextures.make_wood_pbr(256, 109)
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_texture = wood_pbr["albedo"]; wood_mat.roughness = 0.78
	var iron_mat: StandardMaterial3D = _make_metal_mat(Color(0.16, 0.17, 0.18), 0.85, 0.46)
	var steel_mat: StandardMaterial3D = _make_metal_mat(Color(0.70, 0.72, 0.76), 0.92, 0.30)
	var brass_lid: StandardMaterial3D = _make_metal_mat(Color(0.78, 0.62, 0.28), 0.88, 0.32)
	var copper_mat: StandardMaterial3D = _make_metal_mat(Color(0.80, 0.46, 0.22), 0.92, 0.30)

	_add_box_mesh("WallShelf", Vector3(2.02, 0.036, 0.26), Vector3(-0.08, 2.24, -2.26), wood_mat)
	for bx: float in [-0.90, 0.74]:
		_add_seg(Vector3(bx, 2.22, -2.16), Vector3(bx, 2.08, -2.38), 0.008, iron_mat)
		_add_seg(Vector3(bx, 2.22, -2.38), Vector3(bx, 2.07, -2.38), 0.008, iron_mat)

	# 3 clear glass screw jars filled with tiny MultiMesh steel/copper screws
	var jar_gl: StandardMaterial3D = StandardMaterial3D.new()
	jar_gl.albedo_color = Color(0.80, 0.92, 0.90, 0.26)
	jar_gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jar_gl.roughness = 0.06; jar_gl.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var s_rng: RandomNumberGenerator = RandomNumberGenerator.new(); s_rng.seed = 313
	for ji: int in range(3):
		var jx: float = -0.82 + float(ji) * 0.14
		var sc_mm: MultiMesh = MultiMesh.new(); sc_mm.transform_format = MultiMesh.TRANSFORM_3D; sc_mm.instance_count = 36
		var sc_c: CylinderMesh = CylinderMesh.new(); sc_c.top_radius = 0.0025; sc_c.bottom_radius = 0.0012; sc_c.height = 0.022
		sc_c.material = copper_mat if ji == 1 else steel_mat
		sc_mm.mesh = sc_c
		for si: int in range(36):
			var ang: float = s_rng.randf() * TAU
			var rr: float = sqrt(s_rng.randf()) * 0.028
			var p: Vector3 = Vector3(jx + cos(ang) * rr, 2.275 + s_rng.randf() * 0.045, -2.25 + sin(ang) * rr)
			var b: Basis = Basis.from_euler(Vector3(s_rng.randf_range(-1.4, 1.4), 0.0, s_rng.randf_range(-1.4, 1.4)))
			sc_mm.set_instance_transform(si, Transform3D(b, p))
		var sc_node: MultiMeshInstance3D = MultiMeshInstance3D.new(); sc_node.multimesh = sc_mm; add_child(sc_node)
		_add_cyl_mesh("ScrewJar_%d" % ji, 0.042, 0.115, Vector3(jx, 2.318, -2.25), jar_gl)
		_add_cyl_mesh("ScrewLid_%d" % ji, 0.039, 0.018, Vector3(jx, 2.382, -2.25), brass_lid)

	# 3 labeled tin paint cans («ЭМАЛЬ», «ГРУНТ», «КРАСКА») with rolled rim beads
	var p_specs: Array[Dictionary] = [
		{"x": -0.32, "col": Color(0.18, 0.42, 0.64), "lbl": "ЭМАЛЬ"},
		{"x": -0.14, "col": Color(0.60, 0.22, 0.18), "lbl": "ГРУНТ"},
		{"x": 0.04, "col": Color(0.28, 0.48, 0.20), "lbl": "КРАСКА"},
	]
	for ps: Dictionary in p_specs:
		var px: float = float(ps["x"])
		_add_cyl_mesh("PaintCan", 0.056, 0.125, Vector3(px, 2.322, -2.25), steel_mat)
		var lmat: StandardMaterial3D = StandardMaterial3D.new()
		lmat.albedo_texture = ProceduralTextures.make_reagent_label_texture(ps["col"]); lmat.roughness = 0.72
		var lbl_c: MeshInstance3D = _add_cyl_mesh("PaintLbl", 0.057, 0.088, Vector3(px, 2.322, -2.25), lmat)
		lbl_c.material_override = lmat
		_add_plaque_text(str(ps["lbl"]), Vector3(px, 2.322, -2.19), Vector3.ZERO, Color(0.12, 0.12, 0.14), 16)
		for ry: float in [2.264, 2.382]:
			var rm: MeshInstance3D = MeshInstance3D.new()
			var rtm: TorusMesh = TorusMesh.new(); rtm.inner_radius = 0.054; rtm.outer_radius = 0.058
			rm.mesh = rtm; rm.material_override = steel_mat
			rm.rotation_degrees = Vector3(90.0, 0.0, 0.0); rm.position = Vector3(px, ry, -2.25)
			add_child(rm)

	# «МЕТИЗЫ» cardboard box + green oil can
	var cb_mat: StandardMaterial3D = StandardMaterial3D.new(); cb_mat.albedo_color = Color(0.62, 0.46, 0.28); cb_mat.roughness = 0.90
	_add_box_mesh("MetizBox", Vector3(0.28, 0.12, 0.16), Vector3(0.36, 2.32, -2.25), cb_mat)
	var tag_m: StandardMaterial3D = StandardMaterial3D.new(); tag_m.albedo_color = Color(0.92, 0.88, 0.78); tag_m.roughness = 0.78
	var tag: MeshInstance3D = MeshInstance3D.new(); var tqm: QuadMesh = QuadMesh.new(); tqm.size = Vector2(0.15, 0.06)
	tag.mesh = tqm; tag.material_override = tag_m; tag.position = Vector3(0.36, 2.32, -2.168); add_child(tag)
	_add_plaque_text("МЕТИЗЫ", Vector3(0.36, 2.32, -2.166), Vector3.ZERO, Color(0.12, 0.12, 0.14), 18)

	var oil_mat: StandardMaterial3D = _make_metal_mat(Color(0.18, 0.48, 0.28), 0.48, 0.34)
	_add_cyl_mesh("OilCanBase", 0.042, 0.095, Vector3(0.66, 2.307, -2.25), oil_mat)
	var spout: MeshInstance3D = MeshInstance3D.new()
	var spm: CylinderMesh = CylinderMesh.new(); spm.top_radius = 0.005; spm.bottom_radius = 0.036; spm.height = 0.10
	spout.mesh = spm; spout.material_override = oil_mat; spout.position = Vector3(0.66, 2.40, -2.25); add_child(spout)


func _build_blueprint_and_calendar() -> void:
	# «НОЯБРЬ» wall calendar + vintage cream «ПУЛЬСИРУЮЩИЙ ВРД» schematic poster (right of pegboard!)
	var cal_mat: StandardMaterial3D = StandardMaterial3D.new()
	cal_mat.albedo_texture = ProceduralTextures.make_calendar_texture(128, 160)
	cal_mat.roughness = 0.78
	var cal_mi: MeshInstance3D = MeshInstance3D.new()
	var cqm: QuadMesh = QuadMesh.new()
	cqm.size = Vector2(0.24, 0.32)
	cal_mi.mesh = cqm
	cal_mi.material_override = cal_mat
	cal_mi.position = Vector3(1.12, 1.76, -2.382)
	add_child(cal_mi)

	var board_mat: StandardMaterial3D = StandardMaterial3D.new()
	board_mat.albedo_texture = ProceduralTextures.make_schematic_board_texture(320, 180)
	board_mat.roughness = 0.74
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.68, 0.40)
	var poster: MeshInstance3D = MeshInstance3D.new()
	poster.name = "BlueprintFace"
	poster.mesh = qm
	poster.material_override = board_mat
	poster.position = Vector3(1.68, 1.74, -2.382)
	add_child(poster)

	var title_lbl: Label3D = Label3D.new()
	title_lbl.text = "ПУЛЬСИРУЮЩИЙ ВРД · ГЕЛЬМГОЛЬЦ"
	title_lbl.font_size = 15
	title_lbl.pixel_size = 0.0014
	title_lbl.modulate = Color(0.14, 0.14, 0.16)
	title_lbl.position = Vector3(1.68, 1.89, -2.378)
	add_child(title_lbl)


func _build_workshop_story_props() -> void:
	# 1. Red industrial «ОП-4 ОГНЕТУШИТЕЛЬ» wall-mounted right of workbench + gas cylinder left
	var red_cyl: StandardMaterial3D = _make_metal_mat(Color(0.62, 0.12, 0.10), 0.36, 0.42)
	var black_mat: StandardMaterial3D = _make_metal_mat(Color(0.09, 0.09, 0.10), 0.30, 0.62)
	var brass_mat: StandardMaterial3D = _make_metal_mat(Color(0.82, 0.62, 0.24), 0.92, 0.28)
	_add_cyl_mesh("GasCylinder", 0.125, 0.72, Vector3(-1.42, 0.36, -1.62), red_cyl)
	var dome: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.125; sm.height = 0.16
	dome.mesh = sm; dome.material_override = red_cyl
	dome.position = Vector3(-1.42, 0.72, -1.62)
	add_child(dome)
	_add_cyl_mesh("GasValve", 0.025, 0.09, Vector3(-1.42, 0.83, -1.62), brass_mat)

	# «ОП-4» powder fire extinguisher beside bench right — curved wrap label, brass collar & gauge dial!
	var ex: float = 1.48; var ey: float = 1.04; var ez: float = -2.26
	_add_cyl_mesh("ExtBody", 0.074, 0.34, Vector3(ex, ey, ez), red_cyl)
	var efoot: MeshInstance3D = MeshInstance3D.new()
	var efm: TorusMesh = TorusMesh.new(); efm.inner_radius = 0.068; efm.outer_radius = 0.077
	efoot.mesh = efm; efoot.material_override = black_mat
	efoot.position = Vector3(ex, ey - 0.168, ez); add_child(efoot)
	var edome: MeshInstance3D = MeshInstance3D.new()
	var esm: SphereMesh = SphereMesh.new()
	esm.radius = 0.074; esm.height = 0.10
	edome.mesh = esm; edome.material_override = red_cyl
	edome.position = Vector3(ex, ey + 0.17, ez)
	add_child(edome)
	_add_cyl_mesh("ExtCollar", 0.028, 0.020, Vector3(ex, ey + 0.214, ez), brass_mat)
	_add_cyl_mesh("ExtNeck", 0.020, 0.052, Vector3(ex, ey + 0.236, ez), brass_mat)
	_add_box_mesh("ExtLeverTop", Vector3(0.10, 0.012, 0.020), Vector3(ex + 0.032, ey + 0.264, ez), black_mat)
	_add_box_mesh("ExtLeverBot", Vector3(0.085, 0.010, 0.018), Vector3(ex + 0.028, ey + 0.242, ez), black_mat)
	# Pressure gauge dial
	var g_mat: StandardMaterial3D = StandardMaterial3D.new()
	g_mat.albedo_texture = ProceduralTextures.make_analog_dial_texture(96); g_mat.roughness = 0.24
	_add_cyl_mesh("ExtGaugeBody", 0.015, 0.010, Vector3(ex - 0.008, ey + 0.242, ez + 0.024), brass_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_cyl_mesh("ExtGaugeFace", 0.012, 0.002, Vector3(ex - 0.008, ey + 0.242, ez + 0.030), g_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_seg(Vector3(ex - 0.020, ey + 0.232, ez), Vector3(ex - 0.092, ey + 0.205, ez + 0.02), 0.009, black_mat)
	_add_seg(Vector3(ex - 0.092, ey + 0.205, ez + 0.02), Vector3(ex - 0.105, ey - 0.02, ez + 0.05), 0.009, black_mat)
	var eh_cone: CylinderMesh = CylinderMesh.new(); eh_cone.top_radius = 0.011; eh_cone.bottom_radius = 0.022; eh_cone.height = 0.072; eh_cone.radial_segments = 18
	var enoz: MeshInstance3D = MeshInstance3D.new(); enoz.mesh = eh_cone; enoz.material_override = black_mat
	enoz.position = Vector3(ex - 0.105, ey - 0.055, ez + 0.05); add_child(enoz)
	_add_box_mesh("ExtBracket", Vector3(0.165, 0.026, 0.016), Vector3(ex, ey + 0.04, ez - 0.076), black_mat)
	# Curved cylindrical wrapped label (extinguisher_label.png — zero flat sticker box!)
	var ex_lbl_mat: StandardMaterial3D = StandardMaterial3D.new()
	var ex_tex: ImageTexture = ProceduralTextures.load_asset("extinguisher_label.png")
	if ex_tex != null:
		ex_lbl_mat.albedo_texture = ex_tex
	ex_lbl_mat.roughness = 0.68
	ex_lbl_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var ex_wrap: MeshInstance3D = MeshInstance3D.new()
	var st_ex: SurfaceTool = SurfaceTool.new()
	st_ex.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_ex: float = 0.0752; var h_ex: float = 0.128; var seg_ex: int = 24
	for s: int in range(seg_ex):
		var u0: float = float(s) / float(seg_ex); var u1: float = float(s + 1) / float(seg_ex)
		var a0: float = lerpf(-0.98, 0.98, u0); var a1: float = lerpf(-0.98, 0.98, u1)
		var p00: Vector3 = Vector3(sin(a0) * r_ex, -h_ex * 0.5, cos(a0) * r_ex)
		var p10: Vector3 = Vector3(sin(a1) * r_ex, -h_ex * 0.5, cos(a1) * r_ex)
		var p01: Vector3 = Vector3(sin(a0) * r_ex, h_ex * 0.5, cos(a0) * r_ex)
		var p11: Vector3 = Vector3(sin(a1) * r_ex, h_ex * 0.5, cos(a1) * r_ex)
		st_ex.set_uv(Vector2(u0, 1.0)); st_ex.add_vertex(p00)
		st_ex.set_uv(Vector2(u1, 1.0)); st_ex.add_vertex(p10)
		st_ex.set_uv(Vector2(u1, 0.0)); st_ex.add_vertex(p11)
		st_ex.set_uv(Vector2(u0, 1.0)); st_ex.add_vertex(p00)
		st_ex.set_uv(Vector2(u1, 0.0)); st_ex.add_vertex(p11)
		st_ex.set_uv(Vector2(u0, 0.0)); st_ex.add_vertex(p01)
	st_ex.generate_normals()
	ex_wrap.mesh = st_ex.commit()
	ex_wrap.material_override = ex_lbl_mat
	ex_wrap.position = Vector3(ex, ey + 0.01, ez)
	add_child(ex_wrap)

	# 2. Detailed contoured cast-iron bench vise (swivel base, anvil, jaw plates, 10-ring acme screw, T-bar balls)
	var vise_blue: StandardMaterial3D = _make_metal_mat(Color(0.16, 0.28, 0.46), 0.45, 0.44)
	var steel_mat: StandardMaterial3D = _make_metal_mat(Color(0.70, 0.72, 0.75), 0.92, 0.26)
	var vx: float = BENCH_POS.x - 1.06
	var vz: float = BENCH_POS.z + 0.30
	_add_cyl_mesh("ViseSwivelBase", 0.088, 0.026, Vector3(vx, BENCH_TOP_Y + 0.013, vz), vise_blue)
	_add_box_mesh("ViseBody", Vector3(0.105, 0.056, 0.155), Vector3(vx, BENCH_TOP_Y + 0.050, vz), vise_blue)
	_add_box_mesh("ViseAnvil", Vector3(0.068, 0.024, 0.058), Vector3(vx, BENCH_TOP_Y + 0.084, vz - 0.052), steel_mat)
	_add_box_mesh("ViseJawB", Vector3(0.115, 0.076, 0.032), Vector3(vx, BENCH_TOP_Y + 0.094, vz - 0.014), vise_blue)
	_add_box_mesh("ViseJawF", Vector3(0.115, 0.076, 0.028), Vector3(vx, BENCH_TOP_Y + 0.094, vz + 0.058), vise_blue)
	_add_box_mesh("VisePlateB", Vector3(0.118, 0.024, 0.009), Vector3(vx, BENCH_TOP_Y + 0.116, vz + 0.003), steel_mat)
	_add_box_mesh("VisePlateF", Vector3(0.118, 0.024, 0.009), Vector3(vx, BENCH_TOP_Y + 0.116, vz + 0.044), steel_mat)
	_add_cyl_mesh("ViseScrew", 0.013, 0.18, Vector3(vx, BENCH_TOP_Y + 0.054, vz + 0.115), steel_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	for ti: int in range(10):
		var tr: MeshInstance3D = MeshInstance3D.new()
		var ttm: TorusMesh = TorusMesh.new(); ttm.inner_radius = 0.0125; ttm.outer_radius = 0.0155
		tr.mesh = ttm; tr.material_override = black_mat
		tr.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		tr.position = Vector3(vx, BENCH_TOP_Y + 0.054, vz + 0.068 + float(ti) * 0.0085)
		add_child(tr)
	_add_cyl_mesh("ViseKnob", 0.020, 0.028, Vector3(vx, BENCH_TOP_Y + 0.054, vz + 0.195), vise_blue).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_cyl_mesh("ViseHandleBar", 0.0055, 0.16, Vector3(vx, BENCH_TOP_Y + 0.054, vz + 0.195), steel_mat).rotation_degrees = Vector3(0.0, 0.0, 90.0)
	for sx: float in [-0.082, 0.082]:
		var vb: MeshInstance3D = MeshInstance3D.new()
		var vbs: SphereMesh = SphereMesh.new(); vbs.radius = 0.010; vbs.height = 0.020
		vb.mesh = vbs; vb.material_override = steel_mat
		vb.position = Vector3(vx + sx, BENCH_TOP_Y + 0.054, vz + 0.195)
		add_child(vb)

	# 3. Olive-green stamped steel jerrycan on floor right side + red mini bench can
	var olive_mat: StandardMaterial3D = _make_metal_mat(Color(0.28, 0.36, 0.18), 0.44, 0.48)
	var ox: float = 1.56; var oz: float = -1.60
	_add_box_mesh("FloorJerryBody", Vector3(0.30, 0.38, 0.15), Vector3(ox, 0.19, oz), olive_mat)
	for rz: float in [-0.078, 0.078]:
		_add_seg(Vector3(ox - 0.10, 0.07, oz + rz), Vector3(ox + 0.10, 0.31, oz + rz), 0.009, olive_mat)
		_add_seg(Vector3(ox + 0.10, 0.07, oz + rz), Vector3(ox - 0.10, 0.31, oz + rz), 0.009, olive_mat)
	_add_seg(Vector3(ox - 0.07, 0.38, oz), Vector3(ox - 0.07, 0.425, oz), 0.012, olive_mat)
	_add_seg(Vector3(ox - 0.07, 0.425, oz), Vector3(ox + 0.04, 0.425, oz), 0.012, olive_mat)
	_add_seg(Vector3(ox + 0.04, 0.425, oz), Vector3(ox + 0.04, 0.38, oz), 0.012, olive_mat)
	_add_cyl_mesh("FloorJerryCap", 0.022, 0.042, Vector3(ox + 0.11, 0.40, oz), black_mat)

	var jerry_mat: StandardMaterial3D = _make_metal_mat(Color(0.56, 0.12, 0.10), 0.38, 0.42)
	var jx: float = BENCH_POS.x - 0.34
	var jz: float = BENCH_POS.z - 0.24
	_add_box_mesh("BenchJerrycan", Vector3(0.105, 0.132, 0.068), Vector3(jx, BENCH_TOP_Y + 0.066, jz), jerry_mat)
	# Stamped recessed X-ribs + front brass badge on the red bench jerrycan
	for ang_z: float in [34.0, -34.0]:
		var jr: MeshInstance3D = _add_box_mesh("JerryRib", Vector3(0.068, 0.008, 0.004), Vector3(jx, BENCH_TOP_Y + 0.064, jz + 0.035), jerry_mat)
		jr.rotation_degrees = Vector3(0.0, 0.0, ang_z)
	_add_box_mesh("JerryBadge", Vector3(0.034, 0.016, 0.002), Vector3(jx, BENCH_TOP_Y + 0.102, jz + 0.035), brass_mat)
	_add_box_mesh("JerryTopBar", Vector3(0.072, 0.016, 0.020), Vector3(jx - 0.010, BENCH_TOP_Y + 0.148, jz), jerry_mat)
	_add_box_mesh("JerryPostL", Vector3(0.014, 0.022, 0.020), Vector3(jx - 0.039, BENCH_TOP_Y + 0.136, jz), jerry_mat)
	_add_box_mesh("JerryPostR", Vector3(0.014, 0.022, 0.020), Vector3(jx + 0.019, BENCH_TOP_Y + 0.136, jz), jerry_mat)
	_add_cyl_mesh("JerryNeck", 0.013, 0.028, Vector3(jx + 0.034, BENCH_TOP_Y + 0.142, jz), brass_mat)
	_add_cyl_mesh("JerryCap", 0.017, 0.012, Vector3(jx + 0.034, BENCH_TOP_Y + 0.158, jz), steel_mat)

	# 4. Dark steel drip tray holding 3 lathe-profiled reagent bottles w/ knurled caps & labels
	var tray_mat: StandardMaterial3D = _make_metal_mat(Color(0.18, 0.20, 0.22), 0.72, 0.44)
	_add_box_mesh("FuelTray", Vector3(0.32, 0.012, 0.13), Vector3(BENCH_POS.x + 0.99, BENCH_TOP_Y + 0.006, BENCH_POS.z + 0.16), tray_mat)
	var amber: StandardMaterial3D = StandardMaterial3D.new()
	amber.albedo_color = Color(0.46, 0.21, 0.05, 0.90)
	amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber.roughness = 0.14
	var hdpe: StandardMaterial3D = StandardMaterial3D.new()
	hdpe.albedo_color = Color(0.84, 0.82, 0.78); hdpe.roughness = 0.56
	var tin_b: StandardMaterial3D = _make_metal_mat(Color(0.62, 0.65, 0.68), 0.88, 0.34)
	var cap_b: StandardMaterial3D = StandardMaterial3D.new(); cap_b.albedo_color = Color(0.14, 0.34, 0.56); cap_b.roughness = 0.46
	var cap_r: StandardMaterial3D = StandardMaterial3D.new(); cap_r.albedo_color = Color(0.62, 0.16, 0.14); cap_r.roughness = 0.46
	var cap_p: StandardMaterial3D = StandardMaterial3D.new(); cap_p.albedo_color = Color(0.38, 0.24, 0.52); cap_p.roughness = 0.46
	var lbl_a: StandardMaterial3D = StandardMaterial3D.new()
	lbl_a.albedo_texture = ProceduralTextures.load_asset("reagent_ethanol.png")
	if lbl_a.albedo_texture == null: lbl_a.albedo_texture = ProceduralTextures.make_reagent_label_texture(Color(0.68, 0.20, 0.14))
	lbl_a.roughness = 0.74; lbl_a.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var lbl_w: StandardMaterial3D = StandardMaterial3D.new()
	lbl_w.albedo_texture = ProceduralTextures.load_asset("reagent_acetone.png")
	if lbl_w.albedo_texture == null: lbl_w.albedo_texture = ProceduralTextures.make_reagent_label_texture(Color(0.18, 0.42, 0.66))
	lbl_w.roughness = 0.74; lbl_w.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var lbl_p: StandardMaterial3D = StandardMaterial3D.new()
	lbl_p.albedo_texture = ProceduralTextures.load_asset("reagent_kerosene.png")
	if lbl_p.albedo_texture == null: lbl_p.albedo_texture = ProceduralTextures.make_reagent_label_texture(Color(0.42, 0.24, 0.56))
	lbl_p.roughness = 0.74; lbl_p.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_build_reagent_bottle(Vector3(BENCH_POS.x + 0.89, BENCH_TOP_Y + 0.012, BENCH_POS.z + 0.16), 0.032, 0.145, amber, cap_b, lbl_w)
	_build_reagent_bottle(Vector3(BENCH_POS.x + 0.99, BENCH_TOP_Y + 0.012, BENCH_POS.z + 0.16), 0.030, 0.138, hdpe, cap_r, lbl_a)
	_build_reagent_bottle(Vector3(BENCH_POS.x + 1.09, BENCH_TOP_Y + 0.012, BENCH_POS.z + 0.16), 0.031, 0.142, tin_b, cap_p, lbl_p)

	# 5. Foreground storytelling bench props (notebook + pencil + matchbox + 30cm ruler + safety goggles!)
	var nb_mat: StandardMaterial3D = StandardMaterial3D.new()
	nb_mat.albedo_texture = ProceduralTextures.make_notebook_texture(192, 256); nb_mat.roughness = 0.88
	var nb_cover: StandardMaterial3D = StandardMaterial3D.new(); nb_cover.albedo_color = Color(0.32, 0.16, 0.12); nb_cover.roughness = 0.68
	var nb: Node3D = Node3D.new()
	nb.position = Vector3(BENCH_POS.x - 0.52, BENCH_TOP_Y + 0.006, BENCH_POS.z + 0.31)
	nb.rotation_degrees = Vector3(0.0, 16.0, 0.0)
	add_child(nb)
	var nbc: MeshInstance3D = MeshInstance3D.new()
	var ncb: BoxMesh = BoxMesh.new(); ncb.size = Vector3(0.16, 0.010, 0.21)
	nbc.mesh = ncb; nbc.material_override = nb_cover; nb.add_child(nbc)
	var nbp: MeshInstance3D = MeshInstance3D.new()
	var nqp: QuadMesh = QuadMesh.new(); nqp.size = Vector2(0.148, 0.196)
	nbp.mesh = nqp; nbp.material_override = nb_mat
	nbp.position = Vector3(0.0, 0.0056, 0.0); nbp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	nb.add_child(nbp)

	var pen_mat: StandardMaterial3D = StandardMaterial3D.new(); pen_mat.albedo_color = Color(0.86, 0.64, 0.14); pen_mat.roughness = 0.42
	var pen: MeshInstance3D = _add_cyl_mesh("BenchPencil", 0.0042, 0.15, Vector3(BENCH_POS.x - 0.37, BENCH_TOP_Y + 0.0045, BENCH_POS.z + 0.32), pen_mat)
	pen.rotation_degrees = Vector3(90.0, 28.0, 0.0)
	var eras: StandardMaterial3D = StandardMaterial3D.new(); eras.albedo_color = Color(0.84, 0.50, 0.46); eras.roughness = 0.72
	_add_cyl_mesh("PencilEraser", 0.0044, 0.012, Vector3(BENCH_POS.x - 0.335, BENCH_TOP_Y + 0.0045, BENCH_POS.z + 0.386), eras).rotation_degrees = Vector3(90.0, 28.0, 0.0)

	# «СПИЧКИ» matchbox
	var mb_top: StandardMaterial3D = StandardMaterial3D.new(); mb_top.albedo_color = Color(0.85, 0.76, 0.48); mb_top.roughness = 0.80
	var mb: MeshInstance3D = MeshInstance3D.new()
	var mbm: BoxMesh = BoxMesh.new(); mbm.size = Vector3(0.054, 0.016, 0.036)
	mb.mesh = mbm; mb.material_override = mb_top
	mb.position = Vector3(BENCH_POS.x - 0.28, BENCH_TOP_Y + 0.008, BENCH_POS.z + 0.37)
	mb.rotation_degrees = Vector3(0.0, -22.0, 0.0)
	add_child(mb)
	_add_plaque_text("СПИЧКИ", Vector3(BENCH_POS.x - 0.28, BENCH_TOP_Y + 0.017, BENCH_POS.z + 0.37), Vector3(-90.0, -22.0, 0.0), Color(0.56, 0.14, 0.10), 14)

	# Yellow 30 cm metric ruler
	var rul_mat: StandardMaterial3D = StandardMaterial3D.new()
	rul_mat.albedo_texture = ProceduralTextures.make_ruler_texture(512, 48); rul_mat.roughness = 0.44
	var rul: MeshInstance3D = MeshInstance3D.new()
	var rlm: BoxMesh = BoxMesh.new(); rlm.size = Vector3(0.32, 0.003, 0.032)
	rul.mesh = rlm; rul.material_override = rul_mat
	rul.position = Vector3(BENCH_POS.x + 0.10, BENCH_TOP_Y + 0.0018, BENCH_POS.z + 0.38)
	rul.rotation_degrees = Vector3(0.0, -5.0, 0.0)
	add_child(rul)

	# Red-strap safety goggles with translucent blue lenses
	var gx: float = BENCH_POS.x + 0.36; var gz: float = BENCH_POS.z + 0.36
	var lens_mat: StandardMaterial3D = StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.68, 0.88, 1.0, 0.36)
	lens_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lens_mat.roughness = 0.04; lens_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for dx: float in [-0.032, 0.032]:
		var gt: MeshInstance3D = MeshInstance3D.new()
		var gtm: TorusMesh = TorusMesh.new(); gtm.inner_radius = 0.022; gtm.outer_radius = 0.029
		gt.mesh = gtm; gt.material_override = black_mat
		gt.position = Vector3(gx + dx, BENCH_TOP_Y + 0.026, gz)
		gt.rotation_degrees = Vector3(90.0, -18.0, 0.0)
		add_child(gt)
		var gl: MeshInstance3D = _add_cyl_mesh("GoggleLens", 0.022, 0.003, Vector3(gx + dx, BENCH_TOP_Y + 0.026, gz), lens_mat)
		gl.rotation_degrees = Vector3(90.0, -18.0, 0.0)
	var red_strap: StandardMaterial3D = StandardMaterial3D.new(); red_strap.albedo_color = Color(0.68, 0.14, 0.12); red_strap.roughness = 0.72
	_add_seg(Vector3(gx - 0.056, BENCH_TOP_Y + 0.022, gz), Vector3(gx - 0.068, BENCH_TOP_Y + 0.012, gz - 0.068), 0.0045, red_strap)
	_add_seg(Vector3(gx - 0.068, BENCH_TOP_Y + 0.012, gz - 0.068), Vector3(gx + 0.064, BENCH_TOP_Y + 0.012, gz - 0.068), 0.0045, red_strap)
	_add_seg(Vector3(gx + 0.064, BENCH_TOP_Y + 0.012, gz - 0.068), Vector3(gx + 0.056, BENCH_TOP_Y + 0.022, gz), 0.0045, red_strap)

	# 6. Warm floating dust motes illuminated in the lamp cone
	var mote_mm: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 64
	var m_sp: SphereMesh = SphereMesh.new(); m_sp.radius = 0.0014; m_sp.height = 0.0028
	_dust_mat = StandardMaterial3D.new()
	var m_mat: StandardMaterial3D = _dust_mat
	m_mat.albedo_color = Color(1.0, 0.86, 0.62, 0.15)
	m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_mat.emission_enabled = true; m_mat.emission = Color(1.0, 0.82, 0.52); m_mat.emission_energy_multiplier = 0.45
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_sp.material = m_mat
	mm.mesh = m_sp
	var mrng: RandomNumberGenerator = RandomNumberGenerator.new(); mrng.seed = 777
	for mi: int in range(64):
		var p: Vector3 = Vector3(mrng.randf_range(-0.9, 0.9), mrng.randf_range(0.95, 2.05), mrng.randf_range(-2.1, -1.1))
		mm.set_instance_transform(mi, Transform3D(Basis.IDENTITY, p))
	mote_mm.multimesh = mm
	mote_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mote_mm)


func _build_benchtop_oscilloscope() -> void:
	# Detailed vintage benchtop CRT oscilloscope w/ recessed mitered bezel, handle, vents, BNC jacks & ticks
	var body_mat: StandardMaterial3D = _make_metal_mat(Color(0.20, 0.23, 0.26), 0.46, 0.46)
	var bezel_mat: StandardMaterial3D = _make_metal_mat(Color(0.09, 0.10, 0.11), 0.32, 0.54)
	var chrome_mat: StandardMaterial3D = _make_metal_mat(Color(0.80, 0.82, 0.84), 0.94, 0.22)
	var knob_mat: StandardMaterial3D = _make_metal_mat(Color(0.16, 0.17, 0.19), 0.28, 0.42)
	var cap_mat: StandardMaterial3D = _make_metal_mat(Color(0.76, 0.74, 0.70), 0.88, 0.28)
	_crt_led_mat = StandardMaterial3D.new()
	var led_mat: StandardMaterial3D = _crt_led_mat
	led_mat.albedo_color = Color(0.20, 0.95, 0.48)
	led_mat.emission_enabled = true; led_mat.emission = Color(0.18, 0.95, 0.45); led_mat.emission_energy_multiplier = 2.4

	var scope_node: Node3D = Node3D.new()
	scope_node.position = Vector3(BENCH_POS.x + 0.78, BENCH_TOP_Y + 0.115, BENCH_POS.z - 0.24)
	scope_node.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	add_child(scope_node)

	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new(); bm.size = Vector3(0.32, 0.21, 0.26)
	body.mesh = bm; body.material_override = body_mat; scope_node.add_child(body)

	# 4 rubber feet under chassis
	for fx: float in [-0.12, 0.12]:
		for fz: float in [-0.09, 0.09]:
			var ft: MeshInstance3D = MeshInstance3D.new()
			var ftm: CylinderMesh = CylinderMesh.new(); ftm.top_radius = 0.014; ftm.bottom_radius = 0.016; ftm.height = 0.014
			ft.mesh = ftm; ft.material_override = bezel_mat; ft.position = Vector3(fx, -0.110, fz); scope_node.add_child(ft)

	# Chrome top carrying handle w/ dual stanchions
	for hx: float in [-0.10, 0.10]:
		var st: MeshInstance3D = MeshInstance3D.new()
		var stm: BoxMesh = BoxMesh.new(); stm.size = Vector3(0.016, 0.032, 0.022)
		st.mesh = stm; st.material_override = chrome_mat; st.position = Vector3(hx, 0.118, 0.02); scope_node.add_child(st)
	var hbar: MeshInstance3D = MeshInstance3D.new()
	var hbm: CylinderMesh = CylinderMesh.new(); hbm.top_radius = 0.008; hbm.bottom_radius = 0.008; hbm.height = 0.22
	hbar.mesh = hbm; hbar.material_override = bezel_mat
	hbar.rotation_degrees = Vector3(0.0, 0.0, 90.0); hbar.position = Vector3(0.0, 0.132, 0.02); scope_node.add_child(hbar)

	# Recessed front aluminum faceplate panel
	var fplate: MeshInstance3D = MeshInstance3D.new()
	var fpm: BoxMesh = BoxMesh.new(); fpm.size = Vector3(0.305, 0.195, 0.008)
	fplate.mesh = fpm; fplate.material_override = _make_metal_mat(Color(0.28, 0.30, 0.32), 0.72, 0.42)
	fplate.position = Vector3(0.0, 0.0, 0.129); scope_node.add_child(fplate)

	# Recessed CRT screen + 4-piece deep hood bezel
	_crt_screen_mat = StandardMaterial3D.new()
	var screen_mat: StandardMaterial3D = _crt_screen_mat
	var crt_tex: ImageTexture = ProceduralTextures.make_crt_oscilloscope_texture(512, 320)
	screen_mat.albedo_texture = crt_tex
	screen_mat.emission_enabled = true; screen_mat.emission_texture = crt_tex; screen_mat.emission_energy_multiplier = 1.45
	screen_mat.roughness = 0.12; screen_mat.clearcoat_enabled = true; screen_mat.clearcoat = 0.9
	screen_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var crt: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new(); cm.size = Vector3(0.155, 0.105, 0.004)
	crt.mesh = cm; crt.material_override = screen_mat; crt.position = Vector3(-0.056, 0.018, 0.133); scope_node.add_child(crt)
	var hood_specs: Array[Array] = [
		[Vector3(0.175, 0.014, 0.024), Vector3(-0.056, 0.074, 0.141)],
		[Vector3(0.175, 0.014, 0.024), Vector3(-0.056, -0.038, 0.141)],
		[Vector3(0.014, 0.126, 0.024), Vector3(-0.136, 0.018, 0.141)],
		[Vector3(0.014, 0.126, 0.024), Vector3(0.024, 0.018, 0.141)],
	]
	for hs: Array in hood_specs:
		var hmi: MeshInstance3D = MeshInstance3D.new()
		var hbx: BoxMesh = BoxMesh.new(); hbx.size = hs[0]
		hmi.mesh = hbx; hmi.material_override = bezel_mat; hmi.position = hs[1]; scope_node.add_child(hmi)

	# Side ventilation louver slots
	for vi: int in range(5):
		var slot: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new(); sm.size = Vector3(0.004, 0.010, 0.15)
		slot.mesh = sm; slot.material_override = bezel_mat
		slot.position = Vector3(-0.161, 0.045 - float(vi) * 0.022, -0.01); scope_node.add_child(slot)

	# Green power LED + 2 BNC coaxial jacks under CRT
	var led: MeshInstance3D = MeshInstance3D.new()
	var lm: SphereMesh = SphereMesh.new(); lm.radius = 0.005; lm.height = 0.010
	led.mesh = lm; led.material_override = led_mat; led.position = Vector3(-0.118, -0.068, 0.136); scope_node.add_child(led)
	for bx: float in [-0.048, -0.002]:
		var bnc: MeshInstance3D = MeshInstance3D.new()
		var bncm: CylinderMesh = CylinderMesh.new(); bncm.top_radius = 0.009; bncm.bottom_radius = 0.010; bncm.height = 0.018
		bnc.mesh = bncm; bnc.material_override = chrome_mat
		bnc.rotation_degrees = Vector3(90.0, 0.0, 0.0); bnc.position = Vector3(bx, -0.068, 0.138); scope_node.add_child(bnc)

	# 6 dual-tier knurled knobs w/ bright aluminum center caps
	for ky: float in [0.052, 0.0, -0.052]:
		for kx: float in [0.072, 0.118]:
			var knob: MeshInstance3D = MeshInstance3D.new()
			var km: CylinderMesh = CylinderMesh.new(); km.top_radius = 0.013; km.bottom_radius = 0.015; km.height = 0.018; km.radial_segments = 16
			knob.mesh = km; knob.material_override = knob_mat
			knob.rotation_degrees = Vector3(90.0, 0.0, 0.0); knob.position = Vector3(kx, ky, 0.140); scope_node.add_child(knob)
			var kcap: MeshInstance3D = MeshInstance3D.new()
			var kcm: CylinderMesh = CylinderMesh.new(); kcm.top_radius = 0.008; kcm.bottom_radius = 0.008; kcm.height = 0.005; kcm.radial_segments = 16
			kcap.mesh = kcm; kcap.material_override = cap_mat
			kcap.rotation_degrees = Vector3(90.0, 0.0, 0.0); kcap.position = Vector3(kx, ky, 0.149); scope_node.add_child(kcap)


func _build_sunset_window() -> void:
	# Golden-hour industrial window on the LEFT wall casting warm amber rays across the bench (matches ref!)
	var frame_mat: StandardMaterial3D = _make_metal_mat(Color(0.16, 0.13, 0.11), 0.55, 0.62)
	_win_pane_mat = StandardMaterial3D.new()
	var pane_mat: StandardMaterial3D = _win_pane_mat
	pane_mat.albedo_color = Color(0.95, 0.68, 0.42)
	pane_mat.emission_enabled = true
	pane_mat.emission = Color(0.96, 0.66, 0.36)
	pane_mat.emission_energy_multiplier = 2.0
	pane_mat.roughness = 0.18

	_add_box_mesh("WinPane", Vector3(0.02, 1.18, 1.85), Vector3(-3.185, 1.88, -0.85), pane_mat)
	_add_box_mesh("WinTop", Vector3(0.08, 0.07, 1.96), Vector3(-3.16, 2.48, -0.85), frame_mat)
	_add_box_mesh("WinBot", Vector3(0.14, 0.07, 1.98), Vector3(-3.15, 1.28, -0.85), frame_mat)
	_add_box_mesh("WinMullionV", Vector3(0.06, 1.20, 0.045), Vector3(-3.16, 1.88, -0.85), frame_mat)
	_add_box_mesh("WinMullionH", Vector3(0.06, 0.045, 1.86), Vector3(-3.16, 1.96, -0.85), frame_mat)

	window_light = SpotLight3D.new()
	window_light.light_color = Color(1.0, 0.72, 0.42)
	window_light.light_energy = 2.8
	window_light.spot_range = 7.4
	window_light.spot_angle = 50.0
	window_light.light_volumetric_fog_energy = 2.4
	window_light.shadow_enabled = true
	window_light.shadow_blur = 2.2
	add_child(window_light)
	window_light.look_at_from_position(Vector3(-2.98, 1.92, -0.85), Vector3(0.15, 0.86, -1.60), Vector3.UP)


func _build_reagent_bottle(pos: Vector3, r: float, h: float, body_mat: Material, cap_mat: Material, lbl_mat: Material) -> void:
	var body_h: float = h * 0.64
	_add_cyl_mesh("BotBody", r, body_h, pos + Vector3(0.0, body_h * 0.5, 0.0), body_mat)
	var sh: MeshInstance3D = MeshInstance3D.new()
	var scm: CylinderMesh = CylinderMesh.new()
	scm.top_radius = r * 0.42
	scm.bottom_radius = r
	scm.height = h * 0.20
	scm.radial_segments = 24
	sh.mesh = scm
	sh.material_override = body_mat
	sh.position = pos + Vector3(0.0, body_h + h * 0.10, 0.0)
	add_child(sh)
	_add_cyl_mesh("BotNeck", r * 0.42, h * 0.12, pos + Vector3(0.0, body_h + h * 0.26, 0.0), body_mat)
	_add_cyl_mesh("BotCap", r * 0.48, h * 0.14, pos + Vector3(0.0, body_h + h * 0.34, 0.0), cap_mat)
	var lbl: MeshInstance3D = MeshInstance3D.new()
	var lcm: CylinderMesh = CylinderMesh.new()
	lcm.top_radius = r * 1.015
	lcm.bottom_radius = r * 1.015
	lcm.height = body_h * 0.56
	lcm.cap_top = false
	lcm.cap_bottom = false
	lcm.radial_segments = 24
	lbl.mesh = lcm
	lbl.material_override = lbl_mat
	lbl.position = pos + Vector3(0.0, body_h * 0.52, 0.0)
	add_child(lbl)


func _make_metal_mat(col: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = rough
	if _scratch_rough != null:
		m.roughness_texture = _scratch_rough
	m.normal_enabled = true
	m.normal_texture = ProceduralTextures.make_brushed_metal_normal(128)
	m.normal_scale = 0.20
	return m


func _add_plaque_text(txt: String, pos: Vector3, rot_deg: Vector3, col: Color, fsize: int) -> void:
	var l: Label3D = Label3D.new()
	l.text = txt
	l.font_size = fsize
	l.pixel_size = 0.0010
	l.modulate = col
	l.position = pos
	l.rotation_degrees = rot_deg
	add_child(l)


func _add_seg(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var dir: Vector3 = b - a
	var length: float = dir.length()
	if length < 0.001:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = length
	mi.mesh = cm
	mi.material_override = mat
	var y_axis: Vector3 = dir.normalized()
	var ref_up: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var x_axis: Vector3 = ref_up.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	mi.transform = Transform3D(Basis(x_axis, y_axis, z_axis), (a + b) * 0.5)
	add_child(mi)


func _add_box_mesh(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _add_cyl_mesh(node_name: String, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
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
	return mi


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
