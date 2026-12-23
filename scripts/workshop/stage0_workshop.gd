class_name Stage0Workshop
extends Node3D

## Greybox Stage 0 workshop: floor, walls, ceiling, workbench, test-stand area,
## bench socket, parts shelf, and one readable warm pendant lamp.

const BENCH_TOP_Y: float = 0.86
const BENCH_POS: Vector3 = Vector3(0.0, 0.0, -1.65)
const BENCH_SIZE: Vector3 = Vector3(2.2, 0.07, 0.92)

var main_spot: SpotLight3D
var fill_light: OmniLight3D
var world_env: WorldEnvironment
var env_resource: Environment
var bench_socket: Node3D
var socket_ring_mat: StandardMaterial3D
var stub_indicator_mat: StandardMaterial3D
var stub_indicator_mesh: MeshInstance3D


func build_workshop() -> void:
	_build_environment()
	_build_room_shell()
	_build_workbench_and_socket()
	_build_parts_shelf()
	_build_warm_lamp()
	_build_zone_labels()


func update_stub_indicator(phase_rad: float, socket_occupied: bool, socket_highlighted: bool) -> void:
	if socket_ring_mat != null:
		if socket_highlighted:
			socket_ring_mat.emission = Color(1.0, 0.82, 0.30)
			socket_ring_mat.emission_energy_multiplier = 1.8
		elif socket_occupied:
			socket_ring_mat.emission = Color(0.30, 0.92, 0.56)
			socket_ring_mat.emission_energy_multiplier = 1.1
		else:
			socket_ring_mat.emission = Color(0.28, 0.64, 0.92)
			socket_ring_mat.emission_energy_multiplier = 0.65
	if stub_indicator_mat != null:
		var pulse: float = 0.5 + 0.5 * sin(phase_rad)
		stub_indicator_mat.emission_energy_multiplier = 0.25 + 1.15 * pulse


func apply_quality_preset(preset: int) -> void:
	if world_env == null or env_resource == null:
		return
	var vp: Viewport = get_viewport()
	match preset:
		0:
			if main_spot != null:
				main_spot.shadow_enabled = false
			env_resource.ssao_enabled = false
			env_resource.glow_enabled = false
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_DISABLED
		1:
			if main_spot != null:
				main_spot.shadow_enabled = true
			env_resource.ssao_enabled = false
			env_resource.glow_enabled = true
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_2X
		2:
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
	env_resource.ambient_light_color = Color(0.24, 0.28, 0.35)
	env_resource.ambient_light_energy = 0.26
	env_resource.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_resource.tonemap_exposure = 1.06
	env_resource.glow_enabled = true
	env_resource.glow_intensity = 0.38
	env_resource.glow_bloom = 0.12
	env_resource.glow_hdr_threshold = 1.0

	world_env = WorldEnvironment.new()
	world_env.environment = env_resource
	add_child(world_env)


func _build_room_shell() -> void:
	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_texture = ProceduralTextures.make_concrete_texture(256, 202)
	floor_mat.uv1_scale = Vector3(4.0, 4.0, 1.0)
	floor_mat.roughness = 0.88

	var wall_mat: StandardMaterial3D = StandardMaterial3D.new()
	wall_mat.albedo_texture = ProceduralTextures.make_wall_texture(256, 303)
	wall_mat.uv1_scale = Vector3(3.0, 1.0, 1.0)
	wall_mat.roughness = 0.90

	var ceil_mat: StandardMaterial3D = StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.14, 0.145, 0.155)
	ceil_mat.roughness = 0.95

	_add_static_box("Floor", Vector3(6.8, 0.2, 6.0), Vector3(0.0, -0.1, 0.1), floor_mat)
	_add_static_box("Ceiling", Vector3(6.8, 0.2, 6.0), Vector3(0.0, 3.2, 0.1), ceil_mat)
	_add_static_box("WallBack", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, -2.5), wall_mat)
	_add_static_box("WallFront", Vector3(6.8, 3.4, 0.2), Vector3(0.0, 1.55, 2.8), wall_mat)
	_add_static_box("WallLeft", Vector3(0.2, 3.4, 6.0), Vector3(-3.3, 1.55, 0.1), wall_mat)
	_add_static_box("WallRight", Vector3(0.2, 3.4, 6.0), Vector3(3.3, 1.55, 0.1), wall_mat)

	# Overhead beam slightly above bench side to test crouch / head clearance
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


func _build_workbench_and_socket() -> void:
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_texture = ProceduralTextures.make_wood_texture(256, 101)
	wood_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)
	wood_mat.roughness = 0.64

	var leg_mat: StandardMaterial3D = StandardMaterial3D.new()
	leg_mat.albedo_color = Color(0.18, 0.19, 0.21)
	leg_mat.metallic = 0.72
	leg_mat.roughness = 0.50

	_add_static_box(
		"WorkbenchTop",
		BENCH_SIZE,
		Vector3(BENCH_POS.x, BENCH_TOP_Y - BENCH_SIZE.y * 0.5, BENCH_POS.z),
		wood_mat
	)
	var leg_offsets: Array[Vector3] = [
		Vector3(-1.02, 0.395, -0.38),
		Vector3(1.02, 0.395, -0.38),
		Vector3(-1.02, 0.395, 0.38),
		Vector3(1.02, 0.395, 0.38),
	]
	for i: int in range(leg_offsets.size()):
		_add_static_box("BenchLeg_%d" % i, Vector3(0.065, 0.79, 0.065), BENCH_POS + leg_offsets[i], leg_mat)
	_add_static_box("BenchLowerShelf", Vector3(2.04, 0.04, 0.78), Vector3(BENCH_POS.x, 0.22, BENCH_POS.z), leg_mat)

	# Marked greybox test-stand zone plate on the workbench (with solid collision)
	var pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.14, 0.15, 0.17)
	pad_mat.roughness = 0.85
	_add_static_box(
		"TestStandPad",
		Vector3(0.76, 0.016, 0.58),
		Vector3(BENCH_POS.x, BENCH_TOP_Y + 0.008, BENCH_POS.z - 0.02),
		pad_mat
	)

	# Test-stand safety frame border rails (low greybox silhouette)
	var rail_mat: StandardMaterial3D = StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.72, 0.56, 0.18)
	rail_mat.roughness = 0.60
	var rail_back: MeshInstance3D = MeshInstance3D.new()
	var rbm: BoxMesh = BoxMesh.new()
	rbm.size = Vector3(0.76, 0.022, 0.022)
	rail_back.mesh = rbm
	rail_back.material_override = rail_mat
	rail_back.position = Vector3(BENCH_POS.x, BENCH_TOP_Y + 0.015, BENCH_POS.z - 0.30)
	add_child(rail_back)

	# Bench socket anchor where the generic part snaps in
	bench_socket = Node3D.new()
	bench_socket.name = "BenchSocket"
	bench_socket.position = Vector3(BENCH_POS.x, BENCH_TOP_Y + 0.016, BENCH_POS.z - 0.02)
	add_child(bench_socket)

	socket_ring_mat = StandardMaterial3D.new()
	socket_ring_mat.albedo_color = Color(0.32, 0.64, 0.88)
	socket_ring_mat.metallic = 0.65
	socket_ring_mat.roughness = 0.32
	socket_ring_mat.emission_enabled = true
	socket_ring_mat.emission = Color(0.28, 0.64, 0.92)
	socket_ring_mat.emission_energy_multiplier = 0.65

	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.072
	torus.outer_radius = 0.094
	ring.mesh = torus
	ring.material_override = socket_ring_mat
	ring.position = Vector3(0.0, 0.012, 0.0)
	bench_socket.add_child(ring)

	# Clickable/interactable socket target collider
	var sock_body: StaticBody3D = StaticBody3D.new()
	sock_body.name = "BenchSocketCollider"
	sock_body.set_meta("interact_id", "bench_socket")
	sock_body.set_meta("prompt_ru", "Гнездо стенда (установить удерживаемую деталь)")
	var scol: CollisionShape3D = CollisionShape3D.new()
	var ssh: CylinderShape3D = CylinderShape3D.new()
	ssh.radius = 0.11
	ssh.height = 0.05
	scol.shape = ssh
	scol.position = Vector3(0.0, 0.025, 0.0)
	sock_body.add_child(scol)
	bench_socket.add_child(sock_body)

	# Visual heartbeat indicator tied strictly to the Stage 0 fixed-timestep SimShell stub
	stub_indicator_mat = StandardMaterial3D.new()
	stub_indicator_mat.albedo_color = Color(0.26, 0.78, 0.96)
	stub_indicator_mat.emission_enabled = true
	stub_indicator_mat.emission = Color(0.26, 0.78, 0.96)
	stub_indicator_mat.emission_energy_multiplier = 0.5
	stub_indicator_mesh = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.018
	sph.height = 0.036
	stub_indicator_mesh.mesh = sph
	stub_indicator_mesh.material_override = stub_indicator_mat
	stub_indicator_mesh.position = Vector3(BENCH_POS.x - 0.30, BENCH_TOP_Y + 0.034, BENCH_POS.z - 0.22)
	add_child(stub_indicator_mesh)


func _build_parts_shelf() -> void:
	var frame_mat: StandardMaterial3D = StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.24, 0.26, 0.28)
	frame_mat.metallic = 0.74
	frame_mat.roughness = 0.48

	var plank_mat: StandardMaterial3D = StandardMaterial3D.new()
	plank_mat.albedo_color = Color(0.32, 0.27, 0.21)
	plank_mat.roughness = 0.78

	var sx: float = -2.25
	var sz: float = -1.35
	# Four vertical posts
	for dx: float in [-0.55, 0.55]:
		for dz: float in [-0.20, 0.20]:
			_add_static_box("ShelfPost", Vector3(0.04, 1.72, 0.04), Vector3(sx + dx, 0.86, sz + dz), frame_mat)
	# Three horizontal shelf levels
	for sy: float in [0.22, 0.82, 1.42]:
		_add_static_box("ShelfPlank", Vector3(1.16, 0.035, 0.46), Vector3(sx, sy, sz), plank_mat)

	# Placeholder greybox storage bins on upper/lower shelves
	var bin_mat: StandardMaterial3D = StandardMaterial3D.new()
	bin_mat.albedo_color = Color(0.22, 0.32, 0.44)
	bin_mat.roughness = 0.65
	_add_static_box("BinA", Vector3(0.28, 0.16, 0.32), Vector3(sx - 0.26, 0.92, sz), bin_mat)
	_add_static_box("BinB", Vector3(0.28, 0.16, 0.32), Vector3(sx + 0.18, 0.92, sz), bin_mat)
	_add_static_box("BinC", Vector3(0.34, 0.18, 0.34), Vector3(sx - 0.12, 1.53, sz), bin_mat)


func _build_warm_lamp() -> void:
	var cord_mat: StandardMaterial3D = StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.08, 0.08, 0.09)
	var shade_mat: StandardMaterial3D = StandardMaterial3D.new()
	shade_mat.albedo_color = Color(0.20, 0.24, 0.21)
	shade_mat.metallic = 0.62
	shade_mat.roughness = 0.44

	var lamp_pos: Vector3 = Vector3(BENCH_POS.x, 2.26, BENCH_POS.z + 0.04)
	var cord: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.008
	cm.height = 0.84
	cord.mesh = cm
	cord.material_override = cord_mat
	cord.position = Vector3(lamp_pos.x, 2.68, lamp_pos.z)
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
	bulb_mat.emission = Color(1.0, 0.80, 0.50)
	bulb_mat.emission_energy_multiplier = 4.0
	var bulb: MeshInstance3D = MeshInstance3D.new()
	var bm: SphereMesh = SphereMesh.new()
	bm.radius = 0.04
	bm.height = 0.08
	bulb.mesh = bm
	bulb.material_override = bulb_mat
	bulb.position = lamp_pos + Vector3(0.0, -0.04, 0.0)
	add_child(bulb)

	# Single readable warm workshop light over the workbench
	main_spot = SpotLight3D.new()
	main_spot.light_color = Color(1.0, 0.84, 0.62)
	main_spot.light_energy = 8.0
	main_spot.spot_range = 7.0
	main_spot.spot_angle = 58.0
	main_spot.spot_angle_attenuation = 1.2
	main_spot.shadow_enabled = true
	main_spot.shadow_bias = 0.03
	main_spot.position = lamp_pos + Vector3(0.0, -0.08, 0.0)
	main_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(main_spot)

	# Very subtle cool fill so the shelf and room edges remain readable
	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(0.58, 0.72, 0.95)
	fill_light.light_energy = 0.75
	fill_light.omni_range = 7.5
	fill_light.position = Vector3(1.6, 2.5, 1.4)
	add_child(fill_light)


func _build_zone_labels() -> void:
	_add_label("ЭТАП 0 — КАРКАС МАСТЕРСКОЙ\nДВИГАТЕЛИ НЕ СОБРАНЫ (ЗАГЛУШКА СИМУЛЯЦИИ)", Vector3(0.0, 1.94, -2.34), 22, Color(0.95, 0.78, 0.42))
	_add_label("ЗОНА СТЕНДА И ГНЕЗДО КРЕПЛЕНИЯ", Vector3(0.0, 1.42, -2.34), 17, Color(0.76, 0.86, 0.96))
	_add_label("СТЕЛЛАЖ ДЕТАЛЕЙ", Vector3(-2.25, 1.88, -1.35), 18, Color(0.84, 0.88, 0.92), 35.0)


func _add_label(txt: String, pos: Vector3, font_px: int, col: Color, yaw_deg: float = 0.0) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.text = txt
	lbl.font_size = font_px
	lbl.pixel_size = 0.0022
	lbl.modulate = col
	lbl.outline_modulate = Color(0.05, 0.05, 0.05)
	lbl.outline_size = 5
	lbl.position = pos
	lbl.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	add_child(lbl)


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
