class_name TurbojetVisual
extends Node3D

## Hero 3D Small Single-Spool Turbojet testbed (Level 5 — Career Finale).
## Distinct inline single-axis geometry mounted on a linear-rail thrust sled + load cell:
##   1. stand      — aluminum rail frame, linear slide carriage, orange load-cell transducer, LEDs
##   2. compressor — anodized bellmouth intake, guard ring, electric starter cone, 10-blade impeller
##   3. combustor  — inline annular combustor barrel + internal perforated glowing liner (metal_heat cutaway)
##   4. turbine    — Inconel axial turbine casing, 11-blade wheel, exhaust bullet cone
##   5. nozzle     — converging exhaust nozzle (NO afterburner, NO fake Mach diamonds!)
## Exposes layer-2 StaticBody3D hotspots: inspect_intake, toggle_starter, toggle_igniter, toggle_cutoff.

const CENTER_Y: float = 0.248
const INTAKE_X: float = -0.34
const COMP_X: float = -0.18
const COMB_X: float = 0.02
const TURB_X: float = 0.20
const NOZZLE_X: float = 0.34

var _stand_group: Node3D
var _comp_group: Node3D
var _comb_group: Node3D
var _turb_group: Node3D
var _nozzle_group: Node3D
var _ghost_comp: Node3D
var _ghost_comb: Node3D
var _ghost_turb: Node3D
var _ghost_nozzle: Node3D

var _impeller_pivot: Node3D
var _turbine_pivot: Node3D
var _sled_pivot: Node3D
var _cutaway_plane: MeshInstance3D
var _cutaway_mat: ShaderMaterial
var _field_img: Image
var _field_tex: ImageTexture

var _comb_mat: ShaderMaterial
var _turb_mat: ShaderMaterial
var _nozzle_mat: ShaderMaterial
var _liner_mat: StandardMaterial3D
var _exhaust_mesh: MeshInstance3D
var _exhaust_mat: ShaderMaterial
var _surge_puff_mesh: MeshInstance3D
var _surge_mat: ShaderMaterial
var _shimmer_mesh: MeshInstance3D
var _shimmer_mat: ShaderMaterial
var _flame_light: OmniLight3D
var _status_led_mat: StandardMaterial3D
var _gov_led_mat: StandardMaterial3D
var _cut_led_mat: StandardMaterial3D
var _crouch_ring_mat: StandardMaterial3D

var _particle_sys: FlowParticleSystem
var _labels: Array[Label3D] = []
var _label_group: Node3D
var _hotspots: Array[Node3D] = []

var _lights_off: bool = false
var _particle_density: int = 2
var _current_cutaway: bool = false
var _time_s: float = 0.0
var _sled_deflect_x: float = 0.0


func _ready() -> void:
	_init_materials()
	_build_stand_and_sled()
	_build_compressor_module()
	_build_combustor_module()
	_build_turbine_module()
	_build_nozzle_module()
	_build_cutaway_and_particles()
	_build_ghost_silhouettes()
	_build_station_labels()
	_build_hotspots()


func _init_materials() -> void:
	_field_img = Image.create(TurbojetState.PROFILE_LEN, 1, false, Image.FORMAT_RGBA8)
	_field_img.fill(Color(0.5, 0.0, 0.0, 1.0))
	_field_tex = ImageTexture.create_from_image(_field_img)

	_cutaway_mat = ShaderMaterial.new()
	_cutaway_mat.shader = preload("res://shaders/turbojet_cutaway.gdshader")
	_cutaway_mat.set_shader_parameter("u_field_tex", _field_tex)

	var metal_sh: Shader = preload("res://shaders/metal_heat.gdshader")
	_comb_mat = ShaderMaterial.new()
	_comb_mat.shader = metal_sh
	_comb_mat.set_shader_parameter("u_base_color", Color(0.52, 0.50, 0.48))
	_comb_mat.set_shader_parameter("u_base_roughness", 0.34)

	_turb_mat = ShaderMaterial.new()
	_turb_mat.shader = metal_sh
	_turb_mat.set_shader_parameter("u_base_color", Color(0.40, 0.38, 0.42))
	_turb_mat.set_shader_parameter("u_base_roughness", 0.38)

	_nozzle_mat = ShaderMaterial.new()
	_nozzle_mat.shader = metal_sh
	_nozzle_mat.set_shader_parameter("u_base_color", Color(0.32, 0.30, 0.34))
	_nozzle_mat.set_shader_parameter("u_base_roughness", 0.42)

	_liner_mat = StandardMaterial3D.new()
	_liner_mat.albedo_color = Color(0.28, 0.24, 0.22)
	_liner_mat.metallic = 0.7
	_liner_mat.roughness = 0.52
	_liner_mat.emission_enabled = true
	_liner_mat.emission = Color(1.0, 0.36, 0.06)
	_liner_mat.emission_energy_multiplier = 0.0

	var flame_sh: Shader = preload("res://shaders/pulse_flame.gdshader")
	_exhaust_mat = ShaderMaterial.new()
	_exhaust_mat.shader = flame_sh
	_exhaust_mat.set_shader_parameter("u_is_exhaust", 1.0)
	_exhaust_mat.set_shader_parameter("u_show_shock_diamonds", 0.0)

	_surge_mat = ShaderMaterial.new()
	_surge_mat.shader = flame_sh
	_surge_mat.set_shader_parameter("u_is_exhaust", 1.0)
	_surge_mat.set_shader_parameter("u_show_shock_diamonds", 0.0)

	_shimmer_mat = ShaderMaterial.new()
	_shimmer_mat.shader = preload("res://shaders/heat_shimmer.gdshader")

	_status_led_mat = _make_emissive_mat(Color(0.22, 0.85, 0.45), 0.0)
	_gov_led_mat = _make_emissive_mat(Color(0.95, 0.72, 0.16), 0.0)
	_cut_led_mat = _make_emissive_mat(Color(0.95, 0.22, 0.16), 0.0)
	_crouch_ring_mat = _make_emissive_mat(Color(0.28, 0.78, 1.0), 0.0)


func _make_emissive_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.35
	return m


func _make_metal_mat(col: Color, metallic: float = 0.88, rough: float = 0.28) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = rough
	return m


func _build_stand_and_sled() -> void:
	_stand_group = Node3D.new()
	_stand_group.name = "StandGroup"
	add_child(_stand_group)

	# Steel baseplate bolted flush to bench
	var base: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new(); bm.size = Vector3(0.84, 0.022, 0.32)
	base.mesh = bm; base.position = Vector3(0.0, 0.011, 0.0)
	base.material_override = _make_metal_mat(Color(0.18, 0.20, 0.23), 0.78, 0.45)
	_stand_group.add_child(base)

	# Twin chrome linear guide rails (visual hallmark of thrust measurement sled)
	for z_off: float in [-0.088, 0.088]:
		var rail: MeshInstance3D = MeshInstance3D.new()
		var rm: CylinderMesh = CylinderMesh.new(); rm.top_radius = 0.008; rm.bottom_radius = 0.008; rm.height = 0.74
		rail.mesh = rm; rail.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		rail.position = Vector3(0.0, 0.046, z_off)
		rail.material_override = _make_metal_mat(Color(0.76, 0.79, 0.82), 0.94, 0.16)
		_stand_group.add_child(rail)

	# Front strain-gauge load cell block (measures real axial thrust pulling forward!)
	var lc_blk: MeshInstance3D = MeshInstance3D.new()
	var lcm: BoxMesh = BoxMesh.new(); lcm.size = Vector3(0.046, 0.068, 0.095)
	lc_blk.mesh = lcm; lc_blk.position = Vector3(-0.37, 0.056, 0.0)
	lc_blk.material_override = _make_metal_mat(Color(0.88, 0.46, 0.12), 0.45, 0.40)
	_stand_group.add_child(lc_blk)

	# Sliding cradle pivot (deflects slightly along -X proportional to thrust_n!)
	_sled_pivot = Node3D.new()
	_sled_pivot.name = "ThrustSledPivot"
	_stand_group.add_child(_sled_pivot)

	var sled: MeshInstance3D = MeshInstance3D.new()
	var sm: BoxMesh = BoxMesh.new(); sm.size = Vector3(0.58, 0.018, 0.22)
	sled.mesh = sm; sled.position = Vector3(0.02, 0.062, 0.0)
	sled.material_override = _make_metal_mat(Color(0.32, 0.35, 0.40), 0.82, 0.34)
	_sled_pivot.add_child(sled)

	# Twin anodized saddle brackets supporting engine centerline
	for x_s: float in [-0.14, 0.18]:
		var br: MeshInstance3D = MeshInstance3D.new()
		var brm: BoxMesh = BoxMesh.new(); brm.size = Vector3(0.028, 0.14, 0.17)
		br.mesh = brm; br.position = Vector3(x_s, 0.14, 0.0)
		br.material_override = _make_metal_mat(Color(0.24, 0.27, 0.31), 0.80, 0.38)
		_sled_pivot.add_child(br)

	# Side fuel/ECU terminal panel with 3 diagnostic LEDs (RUN / ECU GOV / CUTOFF)
	var ecu: MeshInstance3D = MeshInstance3D.new()
	var em: BoxMesh = BoxMesh.new(); em.size = Vector3(0.20, 0.088, 0.056)
	ecu.mesh = em; ecu.position = Vector3(-0.04, 0.066, 0.145)
	ecu.material_override = _make_metal_mat(Color(0.14, 0.16, 0.19), 0.55, 0.48)
	_stand_group.add_child(ecu)

	var leds: Array = [
		[-0.10, _status_led_mat],
		[-0.04, _gov_led_mat],
		[0.02, _cut_led_mat],
	]
	for pair: Array in leds:
		var l: MeshInstance3D = MeshInstance3D.new()
		var lm: SphereMesh = SphereMesh.new(); lm.radius = 0.0085; lm.height = 0.017
		l.mesh = lm; l.position = Vector3(float(pair[0]), 0.095, 0.174)
		l.material_override = pair[1]
		_stand_group.add_child(l)


func _build_compressor_module() -> void:
	_comp_group = Node3D.new()
	_comp_group.name = "CompressorGroup"
	_sled_pivot.add_child(_comp_group)

	# Flared anodized bellmouth intake horn
	var bell: MeshInstance3D = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.096; bm.bottom_radius = 0.068; bm.height = 0.105; bm.radial_segments = 32
	bell.mesh = bm; bell.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	bell.position = Vector3(-0.29, CENTER_Y, 0.0)
	bell.material_override = _make_metal_mat(Color(0.20, 0.46, 0.72), 0.88, 0.24)
	_comp_group.add_child(bell)

	# Intake crouch proximity indicator ring
	var ring: MeshInstance3D = MeshInstance3D.new()
	var rtm: TorusMesh = TorusMesh.new(); rtm.inner_radius = 0.094; rtm.outer_radius = 0.104
	ring.mesh = rtm; ring.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	ring.position = Vector3(-0.34, CENTER_Y, 0.0)
	ring.material_override = _crouch_ring_mat
	_comp_group.add_child(ring)

	# Electric nose starter motor bullet pod inside bellmouth
	var pod: MeshInstance3D = MeshInstance3D.new()
	var pm: CylinderMesh = CylinderMesh.new()
	pm.top_radius = 0.022; pm.bottom_radius = 0.028; pm.height = 0.095; pm.radial_segments = 20
	pod.mesh = pm; pod.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	pod.position = Vector3(-0.27, CENTER_Y, 0.0)
	pod.material_override = _make_metal_mat(Color(0.84, 0.22, 0.16), 0.72, 0.30)
	_comp_group.add_child(pod)

	# Centrifugal compressor shroud
	var shr: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.072; sm.bottom_radius = 0.094; sm.height = 0.125; sm.radial_segments = 32
	shr.mesh = sm; shr.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	shr.position = Vector3(-0.18, CENTER_Y, 0.0)
	shr.material_override = _make_metal_mat(Color(0.70, 0.74, 0.78), 0.90, 0.26)
	_comp_group.add_child(shr)

	# Spinning 10-blade aluminum impeller (clearly visible looking into intake!)
	_impeller_pivot = Node3D.new()
	_impeller_pivot.position = Vector3(-0.215, CENTER_Y, 0.0)
	_comp_group.add_child(_impeller_pivot)

	var hub: MeshInstance3D = MeshInstance3D.new()
	var hm: CylinderMesh = CylinderMesh.new(); hm.top_radius = 0.020; hm.bottom_radius = 0.028; hm.height = 0.042
	hub.mesh = hm; hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	hub.material_override = _make_metal_mat(Color(0.86, 0.89, 0.92), 0.95, 0.18)
	_impeller_pivot.add_child(hub)

	for i: int in range(10):
		var ang: float = float(i) * TAU / 10.0
		var bl: MeshInstance3D = MeshInstance3D.new()
		var blm: BoxMesh = BoxMesh.new(); blm.size = Vector3(0.024, 0.056, 0.004)
		bl.mesh = blm
		bl.position = Vector3(0.0, cos(ang) * 0.042, sin(ang) * 0.042)
		bl.rotation = Vector3(ang + 0.42, 0.0, 0.25)
		bl.material_override = _make_metal_mat(Color(0.82, 0.86, 0.90), 0.94, 0.20)
		_impeller_pivot.add_child(bl)


func _build_combustor_module() -> void:
	_comb_group = Node3D.new()
	_comb_group.name = "CombustorGroup"
	_sled_pivot.add_child(_comb_group)

	# Inline annular combustor outer barrel (uses real metal_heat.gdshader cutaway!)
	var barrel: MeshInstance3D = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.098; bm.bottom_radius = 0.098; bm.height = 0.255; bm.radial_segments = 36
	barrel.mesh = bm; barrel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	barrel.position = Vector3(COMB_X, CENTER_Y, 0.0)
	barrel.material_override = _comb_mat
	_comb_group.add_child(barrel)

	# Internal perforated glowing flame liner (visible when cutaway slices barrel open!)
	var liner: MeshInstance3D = MeshInstance3D.new()
	var lm: CylinderMesh = CylinderMesh.new()
	lm.top_radius = 0.068; lm.bottom_radius = 0.068; lm.height = 0.21; lm.radial_segments = 24
	liner.mesh = lm; liner.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	liner.position = Vector3(COMB_X, CENTER_Y, 0.0)
	liner.material_override = _liner_mat
	_comb_group.add_child(liner)

	# Clamped stainless steel band rings + fuel manifold ring
	for xf: float in [-0.10, 0.14]:
		var fl: MeshInstance3D = MeshInstance3D.new()
		var fm: CylinderMesh = CylinderMesh.new()
		fm.top_radius = 0.106; fm.bottom_radius = 0.106; fm.height = 0.014; fm.radial_segments = 32
		fl.mesh = fm; fl.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		fl.position = Vector3(xf, CENTER_Y, 0.0)
		fl.material_override = _make_metal_mat(Color(0.68, 0.70, 0.74), 0.92, 0.28)
		_comb_group.add_child(fl)

	# Spark igniter ceramic boss on upper front combustor wall
	var ign: MeshInstance3D = MeshInstance3D.new()
	var im: CylinderMesh = CylinderMesh.new(); im.top_radius = 0.008; im.bottom_radius = 0.010; im.height = 0.052
	ign.mesh = im; ign.position = Vector3(-0.04, CENTER_Y + 0.118, 0.0)
	ign.material_override = _make_metal_mat(Color(0.92, 0.90, 0.86), 0.08, 0.35)
	_comb_group.add_child(ign)


func _build_turbine_module() -> void:
	_turb_group = Node3D.new()
	_turb_group.name = "TurbineGroup"
	_sled_pivot.add_child(_turb_group)

	var casing: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.095; cm.bottom_radius = 0.076; cm.height = 0.125; cm.radial_segments = 32
	casing.mesh = cm; casing.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	casing.position = Vector3(TURB_X, CENTER_Y, 0.0)
	casing.material_override = _turb_mat
	_turb_group.add_child(casing)

	_turbine_pivot = Node3D.new()
	_turbine_pivot.position = Vector3(TURB_X + 0.012, CENTER_Y, 0.0)
	_turb_group.add_child(_turbine_pivot)

	var thub: MeshInstance3D = MeshInstance3D.new()
	var hm: CylinderMesh = CylinderMesh.new(); hm.top_radius = 0.026; hm.bottom_radius = 0.026; hm.height = 0.036
	thub.mesh = hm; thub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	thub.material_override = _make_metal_mat(Color(0.45, 0.38, 0.36), 0.90, 0.36)
	_turbine_pivot.add_child(thub)

	for i: int in range(11):
		var ang: float = float(i) * TAU / 11.0
		var bl: MeshInstance3D = MeshInstance3D.new()
		var blm: BoxMesh = BoxMesh.new(); blm.size = Vector3(0.018, 0.056, 0.004)
		bl.mesh = blm
		bl.position = Vector3(0.0, cos(ang) * 0.044, sin(ang) * 0.044)
		bl.rotation = Vector3(ang - 0.38, 0.0, -0.22)
		bl.material_override = _make_metal_mat(Color(0.56, 0.44, 0.38), 0.88, 0.36)
		_turbine_pivot.add_child(bl)


func _build_nozzle_module() -> void:
	_nozzle_group = Node3D.new()
	_nozzle_group.name = "NozzleGroup"
	_sled_pivot.add_child(_nozzle_group)

	# Smooth converging exhaust nozzle (NO afterburner ring, NO fake diamonds!)
	var cone: MeshInstance3D = MeshInstance3D.new()
	var nm: CylinderMesh = CylinderMesh.new()
	nm.top_radius = 0.076; nm.bottom_radius = 0.048; nm.height = 0.145; nm.radial_segments = 32
	cone.mesh = nm; cone.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	cone.position = Vector3(NOZZLE_X - 0.01, CENTER_Y, 0.0)
	cone.material_override = _nozzle_mat
	_nozzle_group.add_child(cone)

	# Inner aerodynamic exhaust tail-cone bullet
	var bullet: MeshInstance3D = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.032; bm.bottom_radius = 0.004; bm.height = 0.125; bm.radial_segments = 24
	bullet.mesh = bm; bullet.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	bullet.position = Vector3(NOZZLE_X - 0.04, CENTER_Y, 0.0)
	bullet.material_override = _make_metal_mat(Color(0.28, 0.24, 0.26), 0.88, 0.42)
	_nozzle_group.add_child(bullet)

	# Continuous subsonic exhaust plume
	_exhaust_mesh = MeshInstance3D.new()
	var fm: CylinderMesh = CylinderMesh.new(); fm.top_radius = 0.022; fm.bottom_radius = 0.046; fm.height = 0.46; fm.radial_segments = 20
	_exhaust_mesh.mesh = fm; _exhaust_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	_exhaust_mesh.position = Vector3(NOZZLE_X + 0.28, CENTER_Y, 0.0)
	_exhaust_mesh.material_override = _exhaust_mat
	_exhaust_mesh.visible = false
	_nozzle_group.add_child(_exhaust_mesh)

	# Surge blowback puff at bellmouth intake
	_surge_puff_mesh = MeshInstance3D.new()
	var spm: CylinderMesh = CylinderMesh.new(); spm.top_radius = 0.018; spm.bottom_radius = 0.072; spm.height = 0.24; spm.radial_segments = 16
	_surge_puff_mesh.mesh = spm; _surge_puff_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_surge_puff_mesh.position = Vector3(INTAKE_X - 0.12, CENTER_Y, 0.0)
	_surge_puff_mesh.material_override = _surge_mat
	_surge_puff_mesh.visible = false
	_sled_pivot.add_child(_surge_puff_mesh)

	# Refractive heat shimmer cone downstream of nozzle
	_shimmer_mesh = MeshInstance3D.new()
	var shm: CylinderMesh = CylinderMesh.new(); shm.top_radius = 0.11; shm.bottom_radius = 0.055; shm.height = 0.52; shm.radial_segments = 16
	_shimmer_mesh.mesh = shm; _shimmer_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	_shimmer_mesh.position = Vector3(NOZZLE_X + 0.34, CENTER_Y, 0.0)
	_shimmer_mesh.material_override = _shimmer_mat
	_shimmer_mesh.visible = false
	_nozzle_group.add_child(_shimmer_mesh)

	# Co-located combustion/plume bounce proxy OmniLight3D
	_flame_light = OmniLight3D.new()
	_flame_light.position = Vector3(NOZZLE_X + 0.20, CENTER_Y, 0.08)
	_flame_light.light_color = Color(1.0, 0.56, 0.22)
	_flame_light.light_energy = 0.0
	_flame_light.omni_range = 1.8
	_nozzle_group.add_child(_flame_light)


func _build_cutaway_and_particles() -> void:
	_cutaway_plane = MeshInstance3D.new()
	var qm: QuadMesh = QuadMesh.new(); qm.size = Vector2(0.76, 0.22)
	_cutaway_plane.mesh = qm
	_cutaway_plane.position = Vector3(0.04, CENTER_Y, 0.008)
	_cutaway_plane.material_override = _cutaway_mat
	_cutaway_plane.visible = false
	_sled_pivot.add_child(_cutaway_plane)

	_particle_sys = FlowParticleSystem.new()
	_particle_sys.setup(2)
	_sled_pivot.add_child(_particle_sys)


func _build_ghost_silhouettes() -> void:
	_ghost_comp = _make_ghost(Vector3(-0.22, CENTER_Y, 0.0), Vector3(0.20, 0.17, 0.17))
	_ghost_comb = _make_ghost(Vector3(COMB_X, CENTER_Y, 0.0), Vector3(0.24, 0.19, 0.19))
	_ghost_turb = _make_ghost(Vector3(TURB_X, CENTER_Y, 0.0), Vector3(0.12, 0.18, 0.18))
	_ghost_nozzle = _make_ghost(Vector3(NOZZLE_X - 0.01, CENTER_Y, 0.0), Vector3(0.14, 0.13, 0.13))


func _make_ghost(pos: Vector3, sz: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.position = pos
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.72, 1.0, 0.16)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	n.add_child(mi)
	n.visible = false
	add_child(n)
	return n


func _build_station_labels() -> void:
	_label_group = Node3D.new()
	_label_group.visible = false
	add_child(_label_group)
	var entries: Array = [
		[Vector3(-0.34, CENTER_Y + 0.14, 0.02), "1 Впуск"],
		[Vector3(-0.18, CENTER_Y + 0.14, 0.02), "2 Компрессор"],
		[Vector3(0.02, CENTER_Y + 0.16, 0.02), "3 Камера"],
		[Vector3(0.20, CENTER_Y + 0.14, 0.02), "4–5 Турбина"],
		[Vector3(0.37, CENTER_Y + 0.13, 0.02), "8 Сопло"],
	]
	for e: Array in entries:
		var lbl: Label3D = Label3D.new()
		lbl.text = str(e[1])
		lbl.position = e[0]
		lbl.pixel_size = 0.0014
		lbl.font_size = 24
		lbl.outline_size = 5
		lbl.no_depth_test = true
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.92, 0.96, 1.0)
		_label_group.add_child(lbl)
		_labels.append(lbl)


func _build_hotspots() -> void:
	_add_hotspot("inspect_intake", Vector3(-0.32, CENTER_Y, 0.0), Vector3(0.14, 0.22, 0.22))
	_add_hotspot("toggle_starter", Vector3(-0.10, 0.095, 0.175), Vector3(0.06, 0.06, 0.05))
	_add_hotspot("toggle_igniter", Vector3(-0.04, 0.095, 0.175), Vector3(0.06, 0.06, 0.05))
	_add_hotspot("toggle_cutoff", Vector3(0.02, 0.095, 0.175), Vector3(0.06, 0.06, 0.05))


func _prompt_for_id(interact_id: String) -> String:
	var k_int: String = CareerData.get_action_key_label(&"interact")
	match interact_id:
		"inspect_intake": return "[%s] Осмотреть впуск и лопатки компрессора" % k_int
		"toggle_starter": return "[%s] Стартер / продувка (вкл./выкл.)" % k_int
		"toggle_igniter": return "[%s] Искра розжига (вкл./выкл.)" % k_int
		"toggle_cutoff": return "[%s] Стоп-кран топлива (отсечка / подача)" % k_int
		_: return "[%s] Взаимодействовать" % k_int


func _add_hotspot(interact_id: String, pos: Vector3, sz: Vector3) -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	sb.position = pos
	sb.set_meta("interact_id", interact_id)
	sb.set_meta("prompt_ru", _prompt_for_id(interact_id))
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new(); sh.size = sz
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	_hotspots.append(sb)


func set_lights_off(off: bool) -> void:
	_lights_off = off


func set_particle_density(preset_idx: int) -> void:
	_particle_density = clampi(preset_idx, 0, 2)
	if _particle_sys != null:
		_particle_sys.set_quality_preset(_particle_density)


func reset_particles() -> void:
	if _particle_sys != null:
		_particle_sys.reset()


func update_from_state(s: TurbojetState, p: TurbojetParams, cutaway_on: bool, dt: float) -> void:
	_time_s += dt
	_current_cutaway = cutaway_on

	_stand_group.visible = p.stand_installed
	_comp_group.visible = p.compressor_installed
	_comb_group.visible = p.combustor_installed
	_turb_group.visible = p.turbine_installed
	_nozzle_group.visible = p.nozzle_installed

	_ghost_comp.visible = not p.compressor_installed
	_ghost_comb.visible = not p.combustor_installed
	_ghost_turb.visible = not p.turbine_installed
	_ghost_nozzle.visible = not p.nozzle_installed

	# Smoothly scale axial thrust sled deflection proportional to real thrust_n (-10 mm at ~100 N)
	var target_dx: float = -clampf(s.thrust_n / 100.0, 0.0, 1.0) * 0.012
	_sled_deflect_x = lerpf(_sled_deflect_x, target_dx, minf(1.0, dt * 10.0))
	var vib: float = (s.surge_intensity * 0.004 * sin(_time_s * 72.0)) if s.in_surge else (s.n_norm * 0.0004 * sin(_time_s * 140.0))
	_sled_pivot.position = Vector3(_sled_deflect_x, vib, 0.0)

	# Spinning impeller & turbine wheel on shared shaft angle
	_impeller_pivot.rotation.x = s.rotor_angle_rad
	_turbine_pivot.rotation.x = s.rotor_angle_rad

	# Metal heat shaders with real u_cutaway flag
	var cut_f: float = 1.0 if cutaway_on else 0.0
	_comb_mat.set_shader_parameter("u_cutaway", cut_f)
	_turb_mat.set_shader_parameter("u_cutaway", cut_f)
	_nozzle_mat.set_shader_parameter("u_cutaway", cut_f)
	_comb_mat.set_shader_parameter("u_heat_norm", clampf((s.comb_metal_k - 320.0) / 860.0, 0.0, 1.0))
	_comb_mat.set_shader_parameter("u_soot_level", 0.10 if s.equivalence_ratio > 0.9 else 0.03)
	_turb_mat.set_shader_parameter("u_heat_norm", clampf((s.turb_metal_k - 320.0) / 820.0, 0.0, 1.0))
	_nozzle_mat.set_shader_parameter("u_heat_norm", clampf((lerpf(s.t5_egt_k, s.turb_metal_k, 0.45) - 320.0) / 820.0, 0.0, 1.0))

	_liner_mat.emission_energy_multiplier = clampf((s.t3_k - 460.0) / 560.0, 0.0, 1.8) if s.flame_lit else 0.0

	# Diagnostic LEDs
	_status_led_mat.emission_energy_multiplier = 2.6 if (s.flame_lit and not s.failed) else (1.0 if s.starter_active else 0.15)
	_gov_led_mat.emission_energy_multiplier = 3.2 if s.governor_limiting else (0.9 if s.governor_enabled else 0.08)
	_cut_led_mat.emission_energy_multiplier = 3.4 if (s.failed or s.fuel_cutoff) else 0.10
	_crouch_ring_mat.emission_energy_multiplier = clampf(s.intake_crouch_factor * 2.4, 0.0, 2.4)

	# Continuous subsonic exhaust plume (strictly gated show_shock_diamonds!)
	var show_plume: bool = s.flame_lit and s.exhaust_vel_m_s > 25.0
	_exhaust_mesh.visible = show_plume
	_shimmer_mesh.visible = (s.t5_egt_k > 430.0) and (s.exhaust_vel_m_s > 20.0)
	if show_plume:
		var scale_len: float = clampf(0.45 + s.exhaust_mach * 1.25, 0.45, 1.75)
		_exhaust_mesh.scale = Vector3(1.0, scale_len, 1.0)
		_exhaust_mesh.position = Vector3(NOZZLE_X + 0.06 + 0.22 * scale_len, CENTER_Y, 0.0)
		var fc: Dictionary = ThermoOptics.compute_flame_components(s.t5_egt_k, s.equivalence_ratio, s.combustion_intensity)
		_exhaust_mat.set_shader_parameter("u_intensity", clampf(s.combustion_intensity * (1.2 if _lights_off else 0.9), 0.12, 1.35))
		_exhaust_mat.set_shader_parameter("u_phi", clampf(s.equivalence_ratio, 0.0, 4.0))
		_exhaust_mat.set_shader_parameter("u_velocity_norm", clampf(s.exhaust_mach * 1.4, 0.0, 1.0))
		_exhaust_mat.set_shader_parameter("u_phase", s.cycle_phase_rad)
		_exhaust_mat.set_shader_parameter("u_soot", clampf(s.equivalence_ratio - 0.95, 0.0, 0.5))
		_exhaust_mat.set_shader_parameter("u_thermal_lum", float(fc.get("thermal_lum", 0.0)))
		_exhaust_mat.set_shader_parameter("u_chemi_lum", float(fc.get("chemi_lum", 0.0)))
		_exhaust_mat.set_shader_parameter("u_thermal_color", fc.get("thermal_color", Color(1.0, 0.48, 0.12)))
		_exhaust_mat.set_shader_parameter("u_chemi_color", fc.get("chemi_color", Color(0.16, 0.44, 1.0)))
		_exhaust_mat.set_shader_parameter("u_lights_off", 1.0 if _lights_off else 0.0)
		_exhaust_mat.set_shader_parameter("u_spark", 0.0)
		_exhaust_mat.set_shader_parameter("u_show_shock_diamonds", 1.0 if s.show_shock_diamonds else 0.0)
		_flame_light.light_energy = clampf((float(fc.get("thermal_lum", 0.0)) + float(fc.get("chemi_lum", 0.0))) * (1.1 if _lights_off else 0.35), 0.0, 1.6)
	else:
		_flame_light.light_energy = 0.0

	if _shimmer_mesh.visible:
		_shimmer_mat.set_shader_parameter("u_strength", ThermoOptics.compute_shimmer_strength(s.t5_egt_k, SimConstants.AMBIENT_TEMP_K, s.exhaust_vel_m_s))
		_shimmer_mat.set_shader_parameter("u_time", s.sim_time_s)

	# Surge blowback puff at bellmouth
	var show_surge: bool = s.surge_intensity > 0.10 and sin(s.surge_phase_rad) > 0.05
	_surge_puff_mesh.visible = show_surge
	if show_surge:
		_surge_mat.set_shader_parameter("u_intensity", clampf(s.surge_intensity * 1.15, 0.0, 1.25))
		_surge_mat.set_shader_parameter("u_phi", 1.8)
		_surge_mat.set_shader_parameter("u_velocity_norm", clampf(s.surge_intensity, 0.2, 1.0))
		_surge_mat.set_shader_parameter("u_phase", s.surge_phase_rad)
		_surge_mat.set_shader_parameter("u_soot", 0.50)
		_surge_mat.set_shader_parameter("u_thermal_lum", 1.6 * s.surge_intensity)
		_surge_mat.set_shader_parameter("u_chemi_lum", 0.04)
		_surge_mat.set_shader_parameter("u_thermal_color", Color(1.0, 0.34, 0.08))
		_surge_mat.set_shader_parameter("u_chemi_color", Color(0.18, 0.42, 0.96))
		_surge_mat.set_shader_parameter("u_lights_off", 1.0 if _lights_off else 0.0)
		_surge_mat.set_shader_parameter("u_spark", 0.0)
		_surge_mat.set_shader_parameter("u_show_shock_diamonds", 0.0)

	# Cutaway plane texture & station labels
	_cutaway_plane.visible = cutaway_on
	_label_group.visible = cutaway_on
	if cutaway_on:
		for i: int in range(TurbojetState.PROFILE_LEN):
			var u_enc: float = clampf(s.axial_u_profile[i] * 0.5 + 0.5, 0.0, 1.0)
			var t_enc: float = clampf(s.axial_t_profile[i], 0.0, 1.0)
			var p_enc: float = clampf(s.axial_p_profile[i], 0.0, 1.0)
			_field_img.set_pixel(i, 0, Color(u_enc, t_enc, p_enc, 1.0))
		_field_tex.update(_field_img)
		_cutaway_mat.set_shader_parameter("u_rpm_norm", clampf(s.n_norm, 0.0, 1.25))
		_cutaway_mat.set_shader_parameter("u_flame_lit", 1.0 if s.flame_lit else 0.0)
		_cutaway_mat.set_shader_parameter("u_surge_intensity", s.surge_intensity)
		_cutaway_mat.set_shader_parameter("u_surge_phase", s.surge_phase_rad)
		_cutaway_mat.set_shader_parameter("u_lights_off", 1.0 if _lights_off else 0.0)
		_cutaway_mat.set_shader_parameter("u_active", 1.0)

	# Physical micro-tracers driven directly by simulation state
	if _particle_sys != null:
		_particle_sys.visible = cutaway_on or s.n_norm > 0.04
		if _particle_sys.visible:
			_particle_sys.update_level5(
				dt, s.axial_u_profile, s.axial_t_profile, s.axial_p_profile,
				s.mdot_comp_eff_kg_s, s.n_norm, s.flame_lit, s.surge_intensity,
				s.surge_phase_rad, s.intake_crouch_factor, INTAKE_X, NOZZLE_X + 0.08,
				CENTER_Y, _lights_off
			)
