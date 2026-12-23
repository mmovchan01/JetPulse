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


func build_workshop() -> void:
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


func _build_environment() -> void:
	env_resource = Environment.new()
	var sky_mat: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	sky_mat.panorama = ProceduralTextures.make_workshop_sky_texture(256, 128)
	sky_mat.energy_multiplier = 0.52
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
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
	floor_mat.uv1_scale = Vector3(3.4, 3.4, 1.0)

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
	brick_mat.normal_scale = 0.95
	brick_mat.roughness_texture = brick_pbr["roughness"]
	brick_mat.uv1_scale = Vector3(2.6, 1.8, 1.0)

	var ceil_mat: StandardMaterial3D = StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.11, 0.10, 0.095)
	ceil_mat.roughness = 0.94

	_add_static_box("Floor", Vector3(6.8, 0.2, 6.0), Vector3(0.0, -0.1, 0.1), floor_mat)
	_add_static_box("Ceiling", Vector3(6.8, 0.2, 6.0), Vector3(0.0, 3.2, 0.1), ceil_mat)
	_add_static_box("WallBack", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, -2.5), wall_mat)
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
	wood_mat.normal_scale = 0.65
	wood_mat.roughness_texture = wood_pbr["roughness"]
	wood_mat.clearcoat_enabled = false
	wood_mat.uv1_scale = Vector3(1.6, 1.0, 1.0)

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

	# 3-drawer timber tool cabinet under right half of bench
	_add_box_mesh("DrawerCabinet", Vector3(0.46, 0.50, 0.68), Vector3(BENCH_POS.x + 0.78, 0.50, BENCH_POS.z), dark_wood)
	for di: int in range(3):
		var dy: float = 0.64 - float(di) * 0.14
		_add_box_mesh("DrawerFace_%d" % di, Vector3(0.42, 0.11, 0.022), Vector3(BENCH_POS.x + 0.78, dy, BENCH_POS.z + 0.345), wood_mat)
		_add_box_mesh("DrawerPull_%d" % di, Vector3(0.10, 0.014, 0.022), Vector3(BENCH_POS.x + 0.78, dy, BENCH_POS.z + 0.365), trim_mat)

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

	# Matte green craft/cutting mat with crisp alignment markings (matches reference!)
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_texture = ProceduralTextures.make_green_mat_texture(256)
	gmat.roughness = 0.86
	gmat.metallic = 0.0
	_add_static_box("TestStandMat", Vector3(0.84, 0.008, 0.62), Vector3(BENCH_POS.x, BENCH_TOP_Y + 0.004, BENCH_POS.z), gmat)


func _build_pendant_lamp() -> void:
	var cord_mat: StandardMaterial3D = StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.06, 0.06, 0.06)
	var shade_mat: StandardMaterial3D = _make_metal_mat(Color(0.14, 0.20, 0.16), 0.65, 0.42)
	var shade_in_mat: StandardMaterial3D = StandardMaterial3D.new()
	shade_in_mat.albedo_color = Color(0.96, 0.90, 0.78)
	shade_in_mat.emission_enabled = true
	shade_in_mat.emission = Color(1.0, 0.78, 0.46)
	shade_in_mat.emission_energy_multiplier = 1.5
	shade_in_mat.cull_mode = BaseMaterial3D.CULL_FRONT

	var lamp_pos: Vector3 = Vector3(BENCH_POS.x - 0.15, 2.26, BENCH_POS.z + 0.16)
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

	var bulb_mat: StandardMaterial3D = StandardMaterial3D.new()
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
	desk_spot.light_energy = 1.5
	desk_spot.spot_range = 2.5
	desk_spot.spot_angle = 44.0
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
	peg_mat.uv1_scale = Vector3(9.5, 4.6, 1.0)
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

	# Contoured combination wrenches on steel peg hooks (left side)
	for i: int in range(6):
		var wx: float = -0.88 + float(i) * 0.072
		var wh: float = 0.29 - float(i) * 0.026
		var wy: float = 1.72 - float(i) * 0.013
		_add_cyl_mesh("WrenchPeg_%d" % i, 0.004, 0.028, Vector3(wx, wy + wh * 0.5 + 0.01, -2.356), chrome_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_add_box_mesh("WrenchShaft_%d" % i, Vector3(0.015, wh, 0.007), Vector3(wx, wy, -2.346), chrome_mat)
		_add_cyl_mesh("WrenchRing_%d" % i, 0.019 - float(i) * 0.001, 0.009, Vector3(wx, wy + wh * 0.5, -2.346), chrome_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_add_box_mesh("WrenchJawL_%d" % i, Vector3(0.008, 0.026, 0.008), Vector3(wx - 0.010, wy - wh * 0.5 - 0.008, -2.346), chrome_mat)
		_add_box_mesh("WrenchJawR_%d" % i, Vector3(0.008, 0.026, 0.008), Vector3(wx + 0.010, wy - wh * 0.5 - 0.008, -2.346), chrome_mat)

	# Tubular bow hacksaw with curved ergonomic handle
	_add_seg(Vector3(-0.85, 1.41, -2.345), Vector3(-0.50, 1.41, -2.345), 0.006, chrome_mat)
	_add_seg(Vector3(-0.50, 1.41, -2.345), Vector3(-0.50, 1.31, -2.345), 0.006, chrome_mat)
	_add_box_mesh("HacksawBlade", Vector3(0.35, 0.009, 0.003), Vector3(-0.675, 1.31, -2.345), chrome_mat)
	_add_seg(Vector3(-0.85, 1.41, -2.345), Vector3(-0.89, 1.29, -2.345), 0.014, red_handle)
	_add_seg(Vector3(-0.85, 1.31, -2.345), Vector3(-0.89, 1.29, -2.345), 0.009, red_handle)

	# Screwdriver rack (center-right) with rounded handles & bolster ferrules
	_add_box_mesh("SDRack", Vector3(0.42, 0.022, 0.044), Vector3(0.24, 1.74, -2.345), frame_mat)
	for j: int in range(5):
		var sx: float = 0.08 + float(j) * 0.078
		var hmat: StandardMaterial3D = red_handle if (j % 2 == 0) else yellow_handle
		_add_cyl_mesh("SDHandle_%d" % j, 0.013, 0.095, Vector3(sx, 1.78, -2.340), hmat)
		_add_cyl_mesh("SDBolster_%d" % j, 0.010, 0.014, Vector3(sx, 1.73, -2.340), chrome_mat)
		_add_cyl_mesh("SDShaft_%d" % j, 0.0035, 0.15, Vector3(sx, 1.65, -2.340), chrome_mat)

	# Crossed steel pliers with curved dipped handles + claw hammer
	_add_seg(Vector3(0.16, 1.24, -2.345), Vector3(0.20, 1.39, -2.345), 0.007, red_handle)
	_add_seg(Vector3(0.24, 1.24, -2.345), Vector3(0.20, 1.39, -2.345), 0.007, red_handle)
	_add_cyl_mesh("PliersPivot", 0.011, 0.012, Vector3(0.20, 1.39, -2.345), chrome_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_seg(Vector3(0.194, 1.39, -2.345), Vector3(0.198, 1.445, -2.345), 0.005, chrome_mat)
	_add_seg(Vector3(0.206, 1.39, -2.345), Vector3(0.202, 1.445, -2.345), 0.005, chrome_mat)
	_add_cyl_mesh("HammerShaft", 0.013, 0.28, Vector3(0.62, 1.38, -2.345), frame_mat)
	_add_box_mesh("HammerHead", Vector3(0.088, 0.032, 0.030), Vector3(0.62, 1.52, -2.345), chrome_mat)
	_add_cyl_mesh("HammerFace", 0.018, 0.022, Vector3(0.57, 1.52, -2.345), chrome_mat).rotation_degrees = Vector3(0.0, 0.0, 90.0)

	# Multi-winding coil of copper tubing/wire hanging cleanly from a steel wall hook
	var copper_mat: StandardMaterial3D = _make_metal_mat(Color(0.84, 0.44, 0.20), 0.92, 0.28)
	_add_cyl_mesh("CoilHook", 0.008, 0.055, Vector3(-1.46, 1.675, -2.365), chrome_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	for ci: int in range(3):
		var coil: MeshInstance3D = MeshInstance3D.new()
		var ct: TorusMesh = TorusMesh.new()
		ct.inner_radius = 0.095 + float(ci) * 0.009
		ct.outer_radius = 0.111 + float(ci) * 0.009
		coil.mesh = ct
		coil.material_override = copper_mat
		coil.rotation_degrees = Vector3(90.0, float(ci - 1) * 3.0, 0.0)
		coil.position = Vector3(-1.46 + float(ci - 1) * 0.006, 1.56 - float(ci) * 0.004, -2.355 + float(ci) * 0.008)
		add_child(coil)


func _build_overhead_shelf() -> void:
	# Warm timber shelf directly above pegboard stocked with tins, cans & jars
	var wood_pbr: Dictionary = ProceduralTextures.make_wood_pbr(256, 109)
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_texture = wood_pbr["albedo"]
	wood_mat.roughness = 0.80
	var iron_mat: StandardMaterial3D = _make_metal_mat(Color(0.14, 0.15, 0.16), 0.85, 0.45)

	_add_box_mesh("WallShelf", Vector3(2.02, 0.038, 0.26), Vector3(-0.08, 2.24, -2.26), wood_mat)
	_add_box_mesh("ShelfBracketL", Vector3(0.025, 0.16, 0.22), Vector3(-0.92, 2.16, -2.28), iron_mat)
	_add_box_mesh("ShelfBracketR", Vector3(0.025, 0.16, 0.22), Vector3(0.76, 2.16, -2.28), iron_mat)

	var tin_cols: Array[Color] = [
		Color(0.68, 0.70, 0.72), Color(0.62, 0.18, 0.14), Color(0.20, 0.34, 0.28),
		Color(0.56, 0.38, 0.20), Color(0.72, 0.42, 0.14), Color(0.54, 0.56, 0.58),
	]
	for i: int in range(tin_cols.size()):
		var tm: StandardMaterial3D = _make_metal_mat(tin_cols[i], 0.55 if i % 2 == 1 else 0.88, 0.42)
		var h: float = 0.15 + float(i % 3) * 0.045
		_add_cyl_mesh("ShelfTin_%d" % i, 0.052, h, Vector3(-0.80 + float(i) * 0.28, 2.26 + h * 0.5, -2.25), tm)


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
	# 1. Red industrial gas cylinder beside left leg of workbench
	var red_cyl: StandardMaterial3D = _make_metal_mat(Color(0.58, 0.14, 0.12), 0.38, 0.48)
	var brass_mat: StandardMaterial3D = _make_metal_mat(Color(0.82, 0.62, 0.24), 0.92, 0.28)
	_add_cyl_mesh("GasCylinder", 0.125, 0.72, Vector3(-1.42, 0.36, -1.62), red_cyl)
	var dome: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.125
	sm.height = 0.16
	dome.mesh = sm
	dome.material_override = red_cyl
	dome.position = Vector3(-1.42, 0.72, -1.62)
	add_child(dome)
	_add_cyl_mesh("GasValve", 0.025, 0.09, Vector3(-1.42, 0.83, -1.62), brass_mat)

	# 2. Detailed cast-iron bench vise (swivel base, anvil horn, hardened jaw plates, T-bar leadscrew)
	var vise_blue: StandardMaterial3D = _make_metal_mat(Color(0.14, 0.24, 0.44), 0.45, 0.46)
	var steel_mat: StandardMaterial3D = _make_metal_mat(Color(0.68, 0.70, 0.72), 0.92, 0.26)
	var vx: float = BENCH_POS.x - 1.06
	var vz: float = BENCH_POS.z + 0.30
	_add_cyl_mesh("ViseSwivelBase", 0.088, 0.022, Vector3(vx, BENCH_TOP_Y + 0.011, vz), vise_blue)
	_add_box_mesh("ViseBody", Vector3(0.105, 0.056, 0.155), Vector3(vx, BENCH_TOP_Y + 0.048, vz), vise_blue)
	_add_box_mesh("ViseAnvil", Vector3(0.068, 0.024, 0.058), Vector3(vx, BENCH_TOP_Y + 0.082, vz - 0.052), steel_mat)
	_add_box_mesh("ViseJawB", Vector3(0.115, 0.072, 0.032), Vector3(vx, BENCH_TOP_Y + 0.092, vz - 0.014), vise_blue)
	_add_box_mesh("ViseJawF", Vector3(0.115, 0.072, 0.028), Vector3(vx, BENCH_TOP_Y + 0.092, vz + 0.058), vise_blue)
	_add_box_mesh("VisePlateB", Vector3(0.118, 0.022, 0.009), Vector3(vx, BENCH_TOP_Y + 0.112, vz + 0.003), steel_mat)
	_add_box_mesh("VisePlateF", Vector3(0.118, 0.022, 0.009), Vector3(vx, BENCH_TOP_Y + 0.112, vz + 0.044), steel_mat)
	_add_cyl_mesh("ViseScrew", 0.013, 0.18, Vector3(vx, BENCH_TOP_Y + 0.052, vz + 0.115), steel_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_cyl_mesh("ViseKnob", 0.018, 0.028, Vector3(vx, BENCH_TOP_Y + 0.052, vz + 0.195), steel_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_cyl_mesh("ViseHandleBar", 0.0055, 0.16, Vector3(vx, BENCH_TOP_Y + 0.052, vz + 0.195), steel_mat).rotation_degrees = Vector3(0.0, 0.0, 90.0)

	# 3. Stamped metal fuel jerrycan with top grip bars, diagonal ribs, spout & brass cap
	var jerry_mat: StandardMaterial3D = _make_metal_mat(Color(0.56, 0.12, 0.10), 0.38, 0.42)
	var jx: float = BENCH_POS.x - 0.34
	var jz: float = BENCH_POS.z - 0.24
	_add_box_mesh("BenchJerrycan", Vector3(0.105, 0.132, 0.068), Vector3(jx, BENCH_TOP_Y + 0.066, jz), jerry_mat)
	_add_box_mesh("JerryTopBar", Vector3(0.072, 0.016, 0.020), Vector3(jx - 0.010, BENCH_TOP_Y + 0.148, jz), jerry_mat)
	_add_box_mesh("JerryPostL", Vector3(0.014, 0.022, 0.020), Vector3(jx - 0.039, BENCH_TOP_Y + 0.136, jz), jerry_mat)
	_add_box_mesh("JerryPostR", Vector3(0.014, 0.022, 0.020), Vector3(jx + 0.019, BENCH_TOP_Y + 0.136, jz), jerry_mat)
	var rib_a: MeshInstance3D = MeshInstance3D.new()
	var rbm: BoxMesh = BoxMesh.new()
	rbm.size = Vector3(0.062, 0.008, 0.072)
	rib_a.mesh = rbm; rib_a.material_override = jerry_mat
	rib_a.position = Vector3(jx, BENCH_TOP_Y + 0.066, jz); rib_a.rotation_degrees = Vector3(0.0, 0.0, 42.0)
	add_child(rib_a)
	var rib_b: MeshInstance3D = MeshInstance3D.new()
	rib_b.mesh = rbm; rib_b.material_override = jerry_mat
	rib_b.position = Vector3(jx, BENCH_TOP_Y + 0.066, jz); rib_b.rotation_degrees = Vector3(0.0, 0.0, -42.0)
	add_child(rib_b)
	_add_cyl_mesh("JerryNeck", 0.013, 0.028, Vector3(jx + 0.034, BENCH_TOP_Y + 0.142, jz), brass_mat)
	_add_cyl_mesh("JerryCap", 0.017, 0.012, Vector3(jx + 0.034, BENCH_TOP_Y + 0.158, jz), steel_mat)

	# 4. Contoured lathe-profiled reagent bottles with printed paper labels
	var amber: StandardMaterial3D = StandardMaterial3D.new()
	amber.albedo_color = Color(0.46, 0.21, 0.05, 0.88)
	amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber.roughness = 0.16
	var hdpe: StandardMaterial3D = StandardMaterial3D.new()
	hdpe.albedo_color = Color(0.82, 0.80, 0.76)
	hdpe.roughness = 0.62
	var cap_blk: StandardMaterial3D = StandardMaterial3D.new()
	cap_blk.albedo_color = Color(0.10, 0.10, 0.11)
	cap_blk.roughness = 0.52
	var lbl_a_mat: StandardMaterial3D = StandardMaterial3D.new()
	lbl_a_mat.albedo_texture = ProceduralTextures.make_reagent_label_texture(Color(0.68, 0.20, 0.14))
	lbl_a_mat.roughness = 0.78
	var lbl_w_mat: StandardMaterial3D = StandardMaterial3D.new()
	lbl_w_mat.albedo_texture = ProceduralTextures.make_reagent_label_texture(Color(0.18, 0.42, 0.66))
	lbl_w_mat.roughness = 0.78

	_build_reagent_bottle(Vector3(BENCH_POS.x + 0.94, BENCH_TOP_Y, BENCH_POS.z + 0.14), 0.033, 0.145, amber, cap_blk, lbl_a_mat)
	_build_reagent_bottle(Vector3(BENCH_POS.x + 1.03, BENCH_TOP_Y, BENCH_POS.z + 0.20), 0.030, 0.132, hdpe, cap_blk, lbl_w_mat)


func _build_benchtop_oscilloscope() -> void:
	# Compact vintage benchtop CRT oscilloscope tucked cleanly on back-right of bench
	var body_mat: StandardMaterial3D = _make_metal_mat(Color(0.20, 0.22, 0.24), 0.42, 0.52)
	var bezel_mat: StandardMaterial3D = _make_metal_mat(Color(0.10, 0.11, 0.12), 0.35, 0.55)
	var knob_mat: StandardMaterial3D = _make_metal_mat(Color(0.74, 0.72, 0.68), 0.85, 0.32)

	var scope_node: Node3D = Node3D.new()
	scope_node.position = Vector3(BENCH_POS.x + 0.78, BENCH_TOP_Y + 0.115, BENCH_POS.z - 0.24)
	scope_node.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	add_child(scope_node)

	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.30, 0.21, 0.25)
	body.mesh = bm
	body.material_override = body_mat
	scope_node.add_child(body)

	var screen_mat: StandardMaterial3D = StandardMaterial3D.new()
	var crt_tex: ImageTexture = ProceduralTextures.make_crt_oscilloscope_texture(256, 160)
	screen_mat.albedo_texture = crt_tex
	screen_mat.emission_enabled = true
	screen_mat.emission_texture = crt_tex
	screen_mat.emission_energy_multiplier = 1.35
	screen_mat.roughness = 0.14
	var crt: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.15, 0.105, 0.010)
	crt.mesh = cm
	crt.material_override = screen_mat
	crt.position = Vector3(-0.052, 0.014, 0.125)
	scope_node.add_child(crt)

	var bezel: MeshInstance3D = MeshInstance3D.new()
	var bzm: BoxMesh = BoxMesh.new()
	bzm.size = Vector3(0.17, 0.125, 0.008)
	bezel.mesh = bzm
	bezel.material_override = bezel_mat
	bezel.position = Vector3(-0.052, 0.014, 0.122)
	scope_node.add_child(bezel)

	for ky: float in [0.048, 0.0, -0.048]:
		for kx: float in [0.072, 0.114]:
			var knob: MeshInstance3D = MeshInstance3D.new()
			var km: CylinderMesh = CylinderMesh.new()
			km.top_radius = 0.012
			km.bottom_radius = 0.014
			km.height = 0.018
			knob.mesh = km
			knob.material_override = knob_mat
			knob.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			knob.position = Vector3(kx, ky, 0.130)
			scope_node.add_child(knob)


func _build_sunset_window() -> void:
	# Golden-hour industrial window on the LEFT wall casting warm amber rays across the bench (matches ref!)
	var frame_mat: StandardMaterial3D = _make_metal_mat(Color(0.16, 0.13, 0.11), 0.55, 0.62)
	var pane_mat: StandardMaterial3D = StandardMaterial3D.new()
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
	m.normal_enabled = true
	m.normal_texture = ProceduralTextures.make_brushed_metal_normal(128)
	m.normal_scale = 0.20
	return m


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


func _add_box_mesh(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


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
