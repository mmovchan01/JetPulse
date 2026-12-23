class_name WorkshopBuilder
extends Node3D

## Builds the enclosed warm-lit workshop room, solid workbench, props, and lighting in code.

const BENCH_TOP_Y: float = 0.86
const BENCH_POS: Vector3 = Vector3(0.0, 0.0, -1.65)
const BENCH_SIZE: Vector3 = Vector3(2.2, 0.07, 0.92)

var main_spot: SpotLight3D
var fill_light: OmniLight3D
var world_env: WorldEnvironment
var env_resource: Environment


func build_workshop() -> void:
	_build_environment()
	_build_room_shell()
	_build_workbench()
	_build_pendant_lamp()
	_build_wall_signage()


func apply_quality_preset(preset: int) -> void:
	if world_env == null or env_resource == null:
		return
	var vp: Viewport = get_viewport()
	match preset:
		0: # Низкое
			if main_spot != null:
				main_spot.shadow_enabled = false
			env_resource.ssao_enabled = false
			env_resource.glow_enabled = false
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_DISABLED
		1: # Среднее
			if main_spot != null:
				main_spot.shadow_enabled = true
			env_resource.ssao_enabled = false
			env_resource.glow_enabled = true
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_2X
		2: # Высокое
			if main_spot != null:
				main_spot.shadow_enabled = true
			env_resource.ssao_enabled = true
			env_resource.glow_enabled = true
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_4X


func _build_environment() -> void:
	env_resource = Environment.new()
	env_resource.background_mode = Environment.BG_COLOR
	env_resource.background_color = Color(0.04, 0.045, 0.055)
	env_resource.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_resource.ambient_light_color = Color(0.24, 0.28, 0.36)
	env_resource.ambient_light_energy = 0.28
	env_resource.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_resource.tonemap_exposure = 1.08
	env_resource.glow_enabled = true
	env_resource.glow_intensity = 0.45
	env_resource.glow_bloom = 0.14
	env_resource.glow_hdr_threshold = 1.0

	world_env = WorldEnvironment.new()
	world_env.environment = env_resource
	add_child(world_env)


func _build_room_shell() -> void:
	var floor_tex: ImageTexture = ProceduralTextures.make_concrete_texture(256, 202)
	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_texture = floor_tex
	floor_mat.uv1_scale = Vector3(4.0, 4.0, 1.0)
	floor_mat.roughness = 0.86

	var wall_tex: ImageTexture = ProceduralTextures.make_wall_texture(256, 303)
	var wall_mat: StandardMaterial3D = StandardMaterial3D.new()
	wall_mat.albedo_texture = wall_tex
	wall_mat.uv1_scale = Vector3(3.0, 1.0, 1.0)
	wall_mat.roughness = 0.90

	var ceil_mat: StandardMaterial3D = StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.14, 0.145, 0.155)
	ceil_mat.roughness = 0.95

	# Room interior: X in [-3.2, 3.2], Y in [0, 3.1], Z in [-2.6, 2.8]
	_add_static_box("Floor", Vector3(6.8, 0.2, 6.0), Vector3(0.0, -0.1, 0.1), floor_mat)
	_add_static_box("Ceiling", Vector3(6.8, 0.2, 6.0), Vector3(0.0, 3.2, 0.1), ceil_mat)
	_add_static_box("WallBack", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, -2.5), wall_mat)
	_add_static_box("WallFront", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, 2.8), wall_mat)
	_add_static_box("WallLeft", Vector3(0.2, 3.4, 6.0), Vector3(-3.3, 1.55, 0.1), wall_mat)
	_add_static_box("WallRight", Vector3(0.2, 3.4, 6.0), Vector3(3.3, 1.55, 0.1), wall_mat)

	# Pegboard behind the workbench
	var peg_mat: StandardMaterial3D = StandardMaterial3D.new()
	peg_mat.albedo_texture = ProceduralTextures.make_pegboard_texture(256)
	peg_mat.uv1_scale = Vector3(2.8, 1.5, 1.0)
	peg_mat.roughness = 0.78
	var peg: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(2.4, 1.15, 0.03)
	peg.mesh = pm
	peg.material_override = peg_mat
	peg.position = Vector3(0.0, 1.62, -2.38)
	add_child(peg)

	# Side storage shelf (decorative + solid collision)
	var steel_mat: StandardMaterial3D = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.22, 0.23, 0.25)
	steel_mat.metallic = 0.7
	steel_mat.roughness = 0.55
	_add_static_box("SideShelfBody", Vector3(1.1, 1.55, 0.45), Vector3(-2.35, 0.775, -1.9), steel_mat)


func _build_workbench() -> void:
	var wood_tex: ImageTexture = ProceduralTextures.make_wood_texture(256, 101)
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_texture = wood_tex
	wood_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)
	wood_mat.roughness = 0.62

	var leg_mat: StandardMaterial3D = StandardMaterial3D.new()
	leg_mat.albedo_color = Color(0.18, 0.19, 0.21)
	leg_mat.metallic = 0.72
	leg_mat.roughness = 0.48

	# Solid tabletop with collision so player head/body never clips through
	_add_static_box(
		"WorkbenchTop",
		BENCH_SIZE,
		Vector3(BENCH_POS.x, BENCH_TOP_Y - BENCH_SIZE.y * 0.5, BENCH_POS.z),
		wood_mat
	)
	# Steel frame legs & front kick shield (so you cannot crawl straight through bench volume)
	var leg_offsets: Array[Vector3] = [
		Vector3(-1.02, 0.395, -0.38),
		Vector3(1.02, 0.395, -0.38),
		Vector3(-1.02, 0.395, 0.38),
		Vector3(1.02, 0.395, 0.38),
	]
	for i: int in range(leg_offsets.size()):
		_add_static_box("BenchLeg_%d" % i, Vector3(0.065, 0.79, 0.065), BENCH_POS + leg_offsets[i], leg_mat)

	# Solid lower blocker shelf under workbench
	_add_static_box("BenchLowerShelf", Vector3(2.04, 0.04, 0.78), Vector3(BENCH_POS.x, 0.22, BENCH_POS.z), leg_mat)

	# Heat-resistant dark slate test mat under the stand (solid collision)
	var mat_m: StandardMaterial3D = StandardMaterial3D.new()
	mat_m.albedo_color = Color(0.13, 0.135, 0.145)
	mat_m.roughness = 0.88
	_add_static_box("TestStandMat", Vector3(0.76, 0.012, 0.56), Vector3(BENCH_POS.x, BENCH_TOP_Y + 0.006, BENCH_POS.z), mat_m)


func _build_pendant_lamp() -> void:
	var cord_mat: StandardMaterial3D = StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.08, 0.08, 0.09)
	var shade_mat: StandardMaterial3D = StandardMaterial3D.new()
	shade_mat.albedo_color = Color(0.18, 0.22, 0.20)
	shade_mat.metallic = 0.65
	shade_mat.roughness = 0.42

	var lamp_pos: Vector3 = Vector3(BENCH_POS.x, 2.28, BENCH_POS.z + 0.05)
	var cord: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.008
	cm.height = 0.82
	cord.mesh = cm
	cord.material_override = cord_mat
	cord.position = Vector3(lamp_pos.x, 2.69, lamp_pos.z)
	add_child(cord)

	var shade: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.06
	sm.bottom_radius = 0.26
	sm.height = 0.16
	sm.cap_bottom = false
	shade.mesh = sm
	shade.material_override = shade_mat
	shade.position = lamp_pos
	add_child(shade)

	var bulb_mat: StandardMaterial3D = StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.90, 0.72)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.82, 0.56)
	bulb_mat.emission_energy_multiplier = 4.2
	var bulb: MeshInstance3D = MeshInstance3D.new()
	var bm: SphereMesh = SphereMesh.new()
	bm.radius = 0.04
	bm.height = 0.08
	bulb.mesh = bm
	bulb.material_override = bulb_mat
	bulb.position = lamp_pos + Vector3(0.0, -0.04, 0.0)
	add_child(bulb)

	# Primary readable warm workshop light focused on the workbench
	main_spot = SpotLight3D.new()
	main_spot.light_color = Color(1.0, 0.86, 0.66)
	main_spot.light_energy = 7.5
	main_spot.spot_range = 6.5
	main_spot.spot_angle = 54.0
	main_spot.spot_angle_attenuation = 1.25
	main_spot.shadow_enabled = true
	main_spot.shadow_bias = 0.03
	main_spot.position = lamp_pos + Vector3(0.0, -0.08, 0.0)
	main_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(main_spot)

	# Gentle cool rear fill so silhouettes remain legible without flattening contrast
	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(0.62, 0.74, 0.95)
	fill_light.light_energy = 0.85
	fill_light.omni_range = 7.0
	fill_light.position = Vector3(1.8, 2.5, 1.4)
	add_child(fill_light)


func _build_wall_signage() -> void:
	var sign_lbl: Label3D = Label3D.new()
	sign_lbl.text = "СТЕНД 1: РЕЗОНАТОР ГЕЛЬМГОЛЬЦА\nОПАСНОСТЬ: ТЕРМОШОК СТЕКЛА"
	sign_lbl.font_size = 26
	sign_lbl.pixel_size = 0.0022
	sign_lbl.modulate = Color(0.95, 0.78, 0.42)
	sign_lbl.outline_modulate = Color(0.05, 0.05, 0.05)
	sign_lbl.outline_size = 6
	sign_lbl.position = Vector3(0.0, 1.92, -2.35)
	add_child(sign_lbl)

	var bench_lbl: Label3D = Label3D.new()
	bench_lbl.text = "ИСПОЛЬЗУЙТЕ ПРИСЕД И РАЗРЕЗ\nДЛЯ ОСМОТРА ВНУТРЕННЕГО ПОТОКА"
	bench_lbl.font_size = 18
	bench_lbl.pixel_size = 0.0018
	bench_lbl.modulate = Color(0.76, 0.84, 0.92)
	bench_lbl.position = Vector3(0.0, 1.48, -2.35)
	add_child(bench_lbl)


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
