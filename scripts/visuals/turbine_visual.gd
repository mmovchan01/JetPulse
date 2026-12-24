class_name TurbineVisual
extends Node3D

## 3D articulated Turbocharger-Based Gas Turbine test stand (Level 4).
## 5-part assembly: stand, compressor (+ impeller & starter), combustor (+ igniter & fuel injector),
## turbine (+ wheel & exhaust nozzle), and oil_system (CHRA center bearing housing + pump + oil lines).
## Cutaway clearly separates Compressor | Combustor | Turbine zones with MultiMesh continuous tracers.
## Driven strictly by TurbineState.

const CENTER_Y: float = 0.255
const COMP_X: float = -0.220
const COMB_X: float = 0.000
const TURB_X: float = 0.220
const NOZZLE_X: float = 0.335
const INTAKE_X: float = -0.345

var stand_group: Node3D
var compressor_group: Node3D
var combustor_group: Node3D
var turbine_group: Node3D
var oil_group: Node3D
var ghost_comp: MeshInstance3D
var ghost_comb: MeshInstance3D
var ghost_turb: MeshInstance3D
var ghost_oil: MeshInstance3D

var impeller_pivot: Node3D
var turbine_wheel_pivot: Node3D
var central_shaft_mesh: MeshInstance3D
var comp_housing_mesh: MeshInstance3D
var comb_drum_mesh: MeshInstance3D
var turb_housing_mesh: MeshInstance3D
var nozzle_mesh: MeshInstance3D
var chra_mesh: MeshInstance3D
var oil_line_feed_mesh: MeshInstance3D
var oil_led_mesh: MeshInstance3D
var starter_led_mesh: MeshInstance3D
var igniter_spark_mesh: MeshInstance3D
var igniter_light: OmniLight3D
var combustor_light: OmniLight3D
var exhaust_flame_mesh: MeshInstance3D
var surge_puff_mesh: MeshInstance3D
var exhaust_shimmer_mesh: MeshInstance3D
var cutaway_plane: MeshInstance3D
var flow_particles: FlowParticleSystem
var intake_marker: MeshInstance3D
var intake_area: Area3D
var chra_inspect_area: Area3D

var lbl_comp: Label3D
var lbl_comb: Label3D
var lbl_turb: Label3D
var lbl_oil: Label3D
var lbl_intake: Label3D
var lbl_exhaust: Label3D

var _alu_mat: StandardMaterial3D
var _steel_mat: StandardMaterial3D
var _dark_steel_mat: StandardMaterial3D
var _copper_mat: StandardMaterial3D
var _comb_mat: ShaderMaterial
var _turb_mat: ShaderMaterial
var _nozzle_mat: ShaderMaterial
var _cutaway_mat: ShaderMaterial
var _cutaway_img: Image
var _cutaway_tex: ImageTexture
var _exhaust_mat: ShaderMaterial
var _surge_mat: ShaderMaterial
var _shimmer_mat: ShaderMaterial
var _oil_led_mat: StandardMaterial3D
var _starter_led_mat: StandardMaterial3D
var _intake_ring_mat: StandardMaterial3D
var _cutaway_active: bool = false
var _last_lights_off: bool = false
var _base_pos: Vector3 = Vector3.ZERO
var _rng_v: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng_v.seed = 4401
	_alu_mat = _make_metal(Color(0.76, 0.79, 0.84), 0.24, 0.88)
	_steel_mat = _make_metal(Color(0.56, 0.59, 0.64), 0.30, 0.84)
	_dark_steel_mat = _make_metal(Color(0.18, 0.20, 0.24), 0.46, 0.76)
	_copper_mat = _make_metal(Color(0.84, 0.50, 0.24), 0.26, 0.90)

	var metal_sh: Shader = load("res://shaders/metal_heat.gdshader") as Shader
	_comb_mat = ShaderMaterial.new()
	_comb_mat.shader = metal_sh
	_comb_mat.set_shader_parameter("u_base_color", Color(0.60, 0.58, 0.55))
	_comb_mat.set_shader_parameter("u_base_roughness", 0.34)
	_turb_mat = ShaderMaterial.new()
	_turb_mat.shader = metal_sh
	_turb_mat.set_shader_parameter("u_base_color", Color(0.28, 0.25, 0.24))
	_turb_mat.set_shader_parameter("u_base_roughness", 0.48)
	_nozzle_mat = ShaderMaterial.new()
	_nozzle_mat.shader = metal_sh
	_nozzle_mat.set_shader_parameter("u_base_color", Color(0.42, 0.41, 0.40))
	_nozzle_mat.set_shader_parameter("u_base_roughness", 0.38)

	var cut_sh: Shader = load("res://shaders/turbine_cutaway.gdshader") as Shader
	_cutaway_mat = ShaderMaterial.new()
	_cutaway_mat.shader = cut_sh
	_cutaway_img = Image.create(TurbineState.PROFILE_CELLS, 1, false, Image.FORMAT_RGB8)
	_cutaway_img.fill(Color(0.0, 0.0, 0.5))
	_cutaway_tex = ImageTexture.create_from_image(_cutaway_img)
	_cutaway_mat.set_shader_parameter("u_field_tex", _cutaway_tex)

	var flame_sh: Shader = load("res://shaders/pulse_flame.gdshader") as Shader
	_exhaust_mat = ShaderMaterial.new()
	_exhaust_mat.shader = flame_sh
	_exhaust_mat.set_shader_parameter("u_is_exhaust", 1.0)
	_surge_mat = ShaderMaterial.new()
	_surge_mat.shader = flame_sh
	_surge_mat.set_shader_parameter("u_is_exhaust", 1.0)

	var shim_sh: Shader = load("res://shaders/heat_shimmer.gdshader") as Shader
	_shimmer_mat = ShaderMaterial.new()
	_shimmer_mat.shader = shim_sh

	_build_stand()
	_build_compressor()
	_build_combustor()
	_build_turbine()
	_build_oil_system()
	_build_ghosts()
	_build_cutaway_and_particles()
	_build_labels()
	_base_pos = position


func _build_stand() -> void:
	stand_group = Node3D.new()
	stand_group.name = "StandGroup"
	add_child(stand_group)

	# Heavy steel baseplate
	var base: MeshInstance3D = _add_box(stand_group, Vector3(0.84, 0.028, 0.36), Vector3(0.0, 0.014, 0.0), _dark_steel_mat)
	base.name = "Baseplate"
	# Four vertical mounting struts
	_add_box(stand_group, Vector3(0.028, 0.215, 0.16), Vector3(COMP_X, 0.125, 0.0), _steel_mat)
	_add_box(stand_group, Vector3(0.032, 0.215, 0.18), Vector3(COMB_X, 0.125, 0.0), _steel_mat)
	_add_box(stand_group, Vector3(0.028, 0.215, 0.16), Vector3(TURB_X, 0.125, 0.0), _steel_mat)
	# Rail bed connecting supports
	_add_box(stand_group, Vector3(0.68, 0.020, 0.22), Vector3(0.0, 0.042, 0.0), _steel_mat)


func _build_compressor() -> void:
	compressor_group = Node3D.new()
	compressor_group.name = "CompressorGroup"
	add_child(compressor_group)

	# Cast-aluminum compressor volute housing (axis along X)
	comp_housing_mesh = _add_cyl(compressor_group, 0.095, 0.092, 0.085, Vector3(COMP_X, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), _alu_mat)
	comp_housing_mesh.name = "CompressorVolute"
	# Bellmouth intake shroud facing -X
	_add_cyl(compressor_group, 0.068, 0.084, 0.090, Vector3(COMP_X - 0.082, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), _alu_mat)
	# Air-flow ring cue at intake (subtle cyan glow when player crouches close!)
	_intake_ring_mat = StandardMaterial3D.new()
	_intake_ring_mat.albedo_color = Color(0.28, 0.80, 1.0, 0.35)
	_intake_ring_mat.emission_enabled = true
	_intake_ring_mat.emission = Color(0.20, 0.78, 1.0)
	_intake_ring_mat.emission_energy_multiplier = 0.25
	_intake_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	intake_marker = _add_torus(compressor_group, 0.068, 0.078, Vector3(INTAKE_X + 0.015, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), _intake_ring_mat)

	# Spinning 8-blade radial impeller visible inside intake bellmouth
	impeller_pivot = Node3D.new()
	impeller_pivot.name = "ImpellerPivot"
	impeller_pivot.position = Vector3(COMP_X - 0.048, CENTER_Y, 0.0)
	compressor_group.add_child(impeller_pivot)
	_add_cyl(impeller_pivot, 0.016, 0.022, 0.048, Vector3.ZERO, Vector3(0, 0, PI * 0.5), _steel_mat)
	for i: int in range(8):
		var ang: float = float(i) * TAU / 8.0
		var blade: MeshInstance3D = _add_box(impeller_pivot, Vector3(0.032, 0.004, 0.048), Vector3(0.0, sin(ang) * 0.034, cos(ang) * 0.034), _alu_mat)
		blade.rotation = Vector3(ang + 0.42, 0.0, 0.0)

	# Electric starter motor pod under intake nose
	_add_cyl(compressor_group, 0.026, 0.026, 0.082, Vector3(COMP_X - 0.045, CENTER_Y - 0.115, 0.085), Vector3(0, 0, PI * 0.5), _dark_steel_mat)
	_starter_led_mat = StandardMaterial3D.new()
	_starter_led_mat.albedo_color = Color(0.18, 0.25, 0.20)
	_starter_led_mat.emission_enabled = true
	_starter_led_mat.emission = Color(0.20, 1.0, 0.55)
	_starter_led_mat.emission_energy_multiplier = 0.0
	starter_led_mesh = _add_sphere(compressor_group, 0.011, Vector3(COMP_X - 0.090, CENTER_Y - 0.115, 0.105), _starter_led_mat)

	# Compressor discharge duct into combustor plenum
	_add_cyl(compressor_group, 0.034, 0.034, 0.145, Vector3(-0.112, CENTER_Y + 0.068, 0.0), Vector3(0, 0, PI * 0.5 + 0.18), _alu_mat)

	# Surge blowback puff mesh facing -X out of intake bellmouth
	var s_cone: CylinderMesh = CylinderMesh.new()
	s_cone.top_radius = 0.012
	s_cone.bottom_radius = 0.095
	s_cone.height = 0.30
	s_cone.radial_segments = 24
	s_cone.height_segments = 12
	surge_puff_mesh = MeshInstance3D.new()
	surge_puff_mesh.mesh = s_cone
	surge_puff_mesh.position = Vector3(INTAKE_X - 0.14, CENTER_Y, 0.0)
	surge_puff_mesh.rotation = Vector3(0, 0, -PI * 0.5)
	surge_puff_mesh.material_override = _surge_mat
	surge_puff_mesh.visible = false
	compressor_group.add_child(surge_puff_mesh)

	# Raycast hotspot for crouch/intake inspection
	intake_area = _add_hotspot("inspect_intake", Vector3(INTAKE_X, CENTER_Y, 0.0), Vector3(0.18, 0.18, 0.18), compressor_group)


func _build_combustor() -> void:
	combustor_group = Node3D.new()
	combustor_group.name = "CombustorGroup"
	add_child(combustor_group)

	# Annular stainless combustor chamber drum (central zone between compressor and turbine)
	comb_drum_mesh = _add_cyl(combustor_group, 0.072, 0.072, 0.195, Vector3(COMB_X, CENTER_Y + 0.088, 0.0), Vector3(0, 0, PI * 0.5), _comb_mat)
	comb_drum_mesh.name = "CombustorDrum"
	# Flange rings marking combustor entry (Station 2->3) and exit (Station 3->4)
	_add_cyl(combustor_group, 0.080, 0.080, 0.014, Vector3(-0.095, CENTER_Y + 0.088, 0.0), Vector3(0, 0, PI * 0.5), _steel_mat)
	_add_cyl(combustor_group, 0.080, 0.080, 0.014, Vector3(0.095, CENTER_Y + 0.088, 0.0), Vector3(0, 0, PI * 0.5), _steel_mat)
	# Fuel rail + brass injector nozzle entering top of combustor
	_add_cyl(combustor_group, 0.012, 0.012, 0.085, Vector3(-0.032, CENTER_Y + 0.175, 0.0), Vector3.ZERO, _copper_mat)
	# Spark igniter ceramic plug & live spark arc
	_add_cyl(combustor_group, 0.009, 0.009, 0.068, Vector3(0.028, CENTER_Y + 0.172, 0.036), Vector3(0.45, 0, 0), _steel_mat)
	var sp_mat: StandardMaterial3D = StandardMaterial3D.new()
	sp_mat.albedo_color = Color(0.75, 0.90, 1.0)
	sp_mat.emission_enabled = true
	sp_mat.emission = Color(0.60, 0.88, 1.0)
	sp_mat.emission_energy_multiplier = 6.0
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	igniter_spark_mesh = _add_sphere(combustor_group, 0.016, Vector3(0.028, CENTER_Y + 0.118, 0.056), sp_mat)
	igniter_spark_mesh.visible = false
	igniter_light = OmniLight3D.new()
	igniter_light.position = Vector3(0.028, CENTER_Y + 0.125, 0.075)
	igniter_light.light_color = Color(0.55, 0.84, 1.0)
	igniter_light.light_energy = 0.0
	igniter_light.omni_range = 0.48
	combustor_group.add_child(igniter_light)

	# Continuous combustion glow light (illuminates cutaway & bench realistically!)
	combustor_light = OmniLight3D.new()
	combustor_light.position = Vector3(COMB_X, CENTER_Y + 0.095, 0.06)
	combustor_light.light_color = Color(1.0, 0.56, 0.16)
	combustor_light.light_energy = 0.0
	combustor_light.omni_range = 1.65
	combustor_group.add_child(combustor_light)


func _build_turbine() -> void:
	turbine_group = Node3D.new()
	turbine_group.name = "TurbineGroup"
	add_child(turbine_group)

	# Hot-gas transfer elbow from combustor exit down into turbine volute
	_add_cyl(turbine_group, 0.036, 0.036, 0.140, Vector3(0.118, CENTER_Y + 0.068, 0.0), Vector3(0, 0, PI * 0.5 - 0.18), _turb_mat)
	# Cast-iron / heat-tinted turbine scroll housing
	turb_housing_mesh = _add_cyl(turbine_group, 0.094, 0.090, 0.088, Vector3(TURB_X, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), _turb_mat)
	turb_housing_mesh.name = "TurbineVolute"
	# Converging exhaust nozzle facing +X
	nozzle_mesh = _add_cyl(turbine_group, 0.070, 0.044, 0.118, Vector3(TURB_X + 0.096, CENTER_Y, 0.0), Vector3(0, 0, -PI * 0.5), _nozzle_mat)

	# Spinning turbine wheel visible inside nozzle exit
	turbine_wheel_pivot = Node3D.new()
	turbine_wheel_pivot.name = "TurbineWheelPivot"
	turbine_wheel_pivot.position = Vector3(TURB_X + 0.056, CENTER_Y, 0.0)
	turbine_group.add_child(turbine_wheel_pivot)
	_add_cyl(turbine_wheel_pivot, 0.015, 0.020, 0.042, Vector3.ZERO, Vector3(0, 0, PI * 0.5), _turb_mat)
	for i: int in range(9):
		var ang: float = float(i) * TAU / 9.0
		var b: MeshInstance3D = _add_box(turbine_wheel_pivot, Vector3(0.026, 0.004, 0.040), Vector3(0.0, sin(ang) * 0.030, cos(ang) * 0.030), _turb_mat)
		b.rotation = Vector3(ang - 0.45, 0.0, 0.0)

	# Continuous Brayton exhaust plume mesh (cone pointing +X)
	var f_cone: CylinderMesh = CylinderMesh.new()
	f_cone.top_radius = 0.010
	f_cone.bottom_radius = 0.048
	f_cone.height = 0.52
	f_cone.radial_segments = 24
	f_cone.height_segments = 16
	exhaust_flame_mesh = MeshInstance3D.new()
	exhaust_flame_mesh.mesh = f_cone
	exhaust_flame_mesh.position = Vector3(NOZZLE_X + 0.255, CENTER_Y, 0.0)
	exhaust_flame_mesh.rotation = Vector3(0, 0, PI * 0.5)
	exhaust_flame_mesh.material_override = _exhaust_mat
	exhaust_flame_mesh.visible = false
	turbine_group.add_child(exhaust_flame_mesh)

	# Refractive heat-shimmer cone behind exhaust
	var sh_cyl: CylinderMesh = CylinderMesh.new()
	sh_cyl.top_radius = 0.095
	sh_cyl.bottom_radius = 0.055
	sh_cyl.height = 0.62
	exhaust_shimmer_mesh = MeshInstance3D.new()
	exhaust_shimmer_mesh.mesh = sh_cyl
	exhaust_shimmer_mesh.position = Vector3(NOZZLE_X + 0.34, CENTER_Y, 0.0)
	exhaust_shimmer_mesh.rotation = Vector3(0, 0, PI * 0.5)
	exhaust_shimmer_mesh.material_override = _shimmer_mat
	exhaust_shimmer_mesh.visible = false
	turbine_group.add_child(exhaust_shimmer_mesh)


func _build_oil_system() -> void:
	oil_group = Node3D.new()
	oil_group.name = "OilSystemGroup"
	add_child(oil_group)

	# Center Housing Rotating Assembly (CHRA) bridging compressor & turbine along the main shaft!
	chra_mesh = _add_cyl(oil_group, 0.044, 0.044, 0.285, Vector3(0.0, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), _steel_mat)
	chra_mesh.name = "CHRA"
	# Visible spinning central shaft bar inside cutaway strip
	central_shaft_mesh = _add_cyl(oil_group, 0.014, 0.014, 0.440, Vector3(0.0, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), _alu_mat)
	# Copper oil supply line (pump -> top of CHRA) & drain return line
	oil_line_feed_mesh = _add_cyl(oil_group, 0.008, 0.008, 0.165, Vector3(-0.025, CENTER_Y - 0.088, 0.090), Vector3(0.32, 0.0, 0.0), _copper_mat)
	_add_box(oil_group, Vector3(0.088, 0.068, 0.072), Vector3(-0.025, 0.076, 0.118), _dark_steel_mat)
	_oil_led_mat = StandardMaterial3D.new()
	_oil_led_mat.albedo_color = Color(0.18, 0.85, 0.35)
	_oil_led_mat.emission_enabled = true
	_oil_led_mat.emission = Color(0.18, 0.90, 0.38)
	_oil_led_mat.emission_energy_multiplier = 1.6
	oil_led_mesh = _add_sphere(oil_group, 0.011, Vector3(-0.025, 0.082, 0.158), _oil_led_mat)

	chra_inspect_area = _add_hotspot("inspect_bearing", Vector3(0.0, CENTER_Y, 0.05), Vector3(0.20, 0.14, 0.14), oil_group)


func _build_ghosts() -> void:
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_color = Color(0.25, 0.72, 1.0, 0.22)
	gmat.emission_enabled = true
	gmat.emission = Color(0.15, 0.58, 0.96)
	gmat.emission_energy_multiplier = 0.7
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_comp = _add_cyl(self, 0.096, 0.096, 0.11, Vector3(COMP_X, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), gmat)
	ghost_comb = _add_cyl(self, 0.074, 0.074, 0.19, Vector3(COMB_X, CENTER_Y + 0.088, 0.0), Vector3(0, 0, PI * 0.5), gmat)
	ghost_turb = _add_cyl(self, 0.095, 0.095, 0.11, Vector3(TURB_X, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), gmat)
	ghost_oil = _add_cyl(self, 0.045, 0.045, 0.26, Vector3(0.0, CENTER_Y, 0.0), Vector3(0, 0, PI * 0.5), gmat)


func _build_cutaway_and_particles() -> void:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.72, 0.24)
	cutaway_plane = MeshInstance3D.new()
	cutaway_plane.name = "TurbineCutawayPlane"
	cutaway_plane.mesh = q
	cutaway_plane.position = Vector3(0.0, CENTER_Y + 0.042, 0.125)
	cutaway_plane.material_override = _cutaway_mat
	cutaway_plane.visible = false
	add_child(cutaway_plane)

	flow_particles = FlowParticleSystem.new(4401)
	flow_particles.name = "TurbineFlowParticles"
	flow_particles.visible = false
	add_child(flow_particles)


func _build_labels() -> void:
	lbl_comp = _make_label("КОМПРЕССОР\n(сжатие)", Vector3(COMP_X, CENTER_Y + 0.145, 0.0), Color(0.55, 0.88, 1.0))
	lbl_comb = _make_label("КАМЕРА СГОРАНИЯ\n(непрер. горение)", Vector3(COMB_X, CENTER_Y + 0.235, 0.0), Color(1.0, 0.84, 0.45))
	lbl_turb = _make_label("ТУРБИНА\n(расширение)", Vector3(TURB_X, CENTER_Y + 0.145, 0.0), Color(1.0, 0.62, 0.42))
	lbl_oil = _make_label("МАСЛО / ПОДШ.\n(CHRA)", Vector3(0.0, CENTER_Y - 0.105, 0.13), Color(0.56, 0.96, 0.65))
	lbl_intake = _make_label("ВПУСК", Vector3(INTAKE_X, CENTER_Y + 0.10, 0.0), Color(0.45, 0.85, 1.0))
	lbl_exhaust = _make_label("ВЫХЛОП / СОПЛО", Vector3(NOZZLE_X + 0.06, CENTER_Y + 0.10, 0.0), Color(1.0, 0.72, 0.45))


func update_from_state(s: TurbineState, params: TurbineParams, cutaway_on: bool, lights_off: bool, dt_s: float) -> void:
	_cutaway_active = cutaway_on
	_last_lights_off = lights_off

	# 5-part assembly visibility & ghost indicators
	stand_group.visible = params.stand_installed
	compressor_group.visible = params.compressor_installed
	combustor_group.visible = params.combustor_installed
	turbine_group.visible = params.turbine_installed
	oil_group.visible = params.oil_system_installed
	ghost_comp.visible = not params.compressor_installed
	ghost_comb.visible = not params.combustor_installed
	ghost_turb.visible = not params.turbine_installed
	ghost_oil.visible = not params.oil_system_installed

	# Cutaway slices metal shells open cleanly using metal_heat.gdshader's real u_cutaway flag
	var cut_f: float = 1.0 if cutaway_on else 0.0
	_comb_mat.set_shader_parameter("u_cutaway", cut_f)
	_turb_mat.set_shader_parameter("u_cutaway", cut_f)
	_nozzle_mat.set_shader_parameter("u_cutaway", cut_f)

	# Physically driven metal heat glow & temper oxidation (normalized [0..1] above 300 K)
	_comb_mat.set_shader_parameter("u_heat_norm", clampf((s.comb_metal_k - 320.0) / 860.0, 0.0, 1.0))
	_comb_mat.set_shader_parameter("u_soot_level", 0.14 if s.equivalence_ratio > 0.9 else 0.04)
	_turb_mat.set_shader_parameter("u_heat_norm", clampf((s.turb_metal_k - 320.0) / 820.0, 0.0, 1.0))
	_nozzle_mat.set_shader_parameter("u_heat_norm", clampf((lerpf(s.t5_egt_k, s.turb_metal_k, 0.5) - 320.0) / 820.0, 0.0, 1.0))

	# Spinning impeller & turbine wheel (visually scaled from real omega)
	if impeller_pivot != null:
		impeller_pivot.rotation = Vector3(s.rotor_angle_rad, 0.0, 0.0)
	if turbine_wheel_pivot != null:
		turbine_wheel_pivot.rotation = Vector3(s.rotor_angle_rad, 0.0, 0.0)
	if central_shaft_mesh != null:
		central_shaft_mesh.rotation = Vector3(s.rotor_angle_rad, 0.0, PI * 0.5)

	# Starter & oil indicator LEDs
	_starter_led_mat.emission_energy_multiplier = 3.2 if s.starter_active else 0.0
	if s.oil_starved or s.oil_pressure_kpa < 45.0 and s.rpm > 12000.0:
		_oil_led_mat.albedo_color = Color(1.0, 0.22, 0.16)
		_oil_led_mat.emission = Color(1.0, 0.18, 0.12)
		_oil_led_mat.emission_energy_multiplier = 4.2
	elif s.oil_pump_on:
		_oil_led_mat.albedo_color = Color(0.20, 0.92, 0.40)
		_oil_led_mat.emission = Color(0.18, 0.94, 0.36)
		_oil_led_mat.emission_energy_multiplier = 2.0
	else:
		_oil_led_mat.albedo_color = Color(0.32, 0.28, 0.18)
		_oil_led_mat.emission_energy_multiplier = 0.0

	# Intake crouch airflow visual cue ring
	var cf: float = clampf(s.intake_crouch_factor, 0.0, 1.0)
	_intake_ring_mat.albedo_color = Color(0.28, 0.85, 1.0, lerpf(0.16, 0.72, maxf(cf, s.n_norm * 0.45)))
	_intake_ring_mat.emission_energy_multiplier = lerpf(0.2, 2.8, cf) * (0.4 + 0.8 * clampf(s.n_norm, 0.0, 1.0))

	# Igniter spark flash
	var show_spark: bool = s.igniter_active and not s.failed and params.is_assembled()
	igniter_spark_mesh.visible = show_spark and (_rng_v.randf() < 0.65)
	igniter_light.light_energy = 2.4 if igniter_spark_mesh.visible else 0.0

	# Continuous combustor glow light
	combustor_light.light_energy = (s.combustion_intensity * (4.6 if lights_off else 2.2)) if s.flame_lit else 0.0
	combustor_light.light_color = ThermoOptics.blackbody_rgb(maxf(s.t3_k, 1000.0))

	# Exhaust jet plume (strict show_shock_diamonds gate!)
	var show_plume: bool = s.flame_lit and s.thrust_gf > 8.0 and not s.failed
	exhaust_flame_mesh.visible = show_plume
	exhaust_shimmer_mesh.visible = s.n_norm > 0.25 and s.t5_egt_k > 380.0
	if show_plume:
		var scale_len: float = clampf(0.45 + s.exhaust_mach * 1.15, 0.45, 1.65)
		exhaust_flame_mesh.scale = Vector3(1.0, scale_len, 1.0)
		exhaust_flame_mesh.position = Vector3(NOZZLE_X + 0.24 * scale_len, CENTER_Y, 0.0)
		var fc: Dictionary = ThermoOptics.compute_flame_components(s.t5_egt_k, s.equivalence_ratio, s.combustion_intensity)
		_exhaust_mat.set_shader_parameter("u_intensity", clampf(s.combustion_intensity * (1.2 if lights_off else 0.9), 0.1, 1.35))
		_exhaust_mat.set_shader_parameter("u_phi", clampf(s.equivalence_ratio, 0.0, 4.0))
		_exhaust_mat.set_shader_parameter("u_velocity_norm", clampf(s.exhaust_mach * 1.6, 0.0, 1.0))
		_exhaust_mat.set_shader_parameter("u_phase", s.cycle_phase_rad)
		_exhaust_mat.set_shader_parameter("u_soot", clampf(s.equivalence_ratio - 0.95, 0.0, 0.5))
		_exhaust_mat.set_shader_parameter("u_thermal_lum", float(fc.get("thermal_lum", 0.0)))
		_exhaust_mat.set_shader_parameter("u_chemi_lum", float(fc.get("chemi_lum", 0.0)))
		_exhaust_mat.set_shader_parameter("u_thermal_color", fc.get("thermal_color", Color(1.0, 0.48, 0.12)))
		_exhaust_mat.set_shader_parameter("u_chemi_color", fc.get("chemi_color", Color(0.16, 0.44, 1.0)))
		_exhaust_mat.set_shader_parameter("u_lights_off", 1.0 if lights_off else 0.0)
		_exhaust_mat.set_shader_parameter("u_spark", 0.0)
		_exhaust_mat.set_shader_parameter("u_show_shock_diamonds", 1.0 if s.show_shock_diamonds else 0.0)
	if exhaust_shimmer_mesh.visible:
		_shimmer_mat.set_shader_parameter("u_strength", ThermoOptics.compute_shimmer_strength(s.t5_egt_k, s.exhaust_vel_m_s))
		_shimmer_mat.set_shader_parameter("u_time", s.sim_time_s)

	# Reverse blowback puff out intake during compressor surge!
	var show_surge: bool = s.surge_intensity > 0.10 and sin(s.surge_phase_rad) > 0.05
	surge_puff_mesh.visible = show_surge
	if show_surge:
		_surge_mat.set_shader_parameter("u_intensity", clampf(s.surge_intensity * 1.15, 0.0, 1.25))
		_surge_mat.set_shader_parameter("u_phi", 1.8)
		_surge_mat.set_shader_parameter("u_velocity_norm", clampf(s.surge_intensity, 0.2, 1.0))
		_surge_mat.set_shader_parameter("u_phase", s.surge_phase_rad)
		_surge_mat.set_shader_parameter("u_soot", 0.55)
		_surge_mat.set_shader_parameter("u_thermal_lum", 1.6 * s.surge_intensity)
		_surge_mat.set_shader_parameter("u_chemi_lum", 0.05)
		_surge_mat.set_shader_parameter("u_thermal_color", Color(1.0, 0.34, 0.08))
		_surge_mat.set_shader_parameter("u_chemi_color", Color(0.18, 0.42, 0.96))
		_surge_mat.set_shader_parameter("u_lights_off", 1.0 if lights_off else 0.0)
		_surge_mat.set_shader_parameter("u_spark", 0.0)
		_surge_mat.set_shader_parameter("u_show_shock_diamonds", 0.0)

	# Physical chassis micro-shake during compressor surge
	if s.surge_intensity > 0.05:
		var amp: float = 0.0055 * s.surge_intensity
		position = _base_pos + Vector3(sin(s.surge_phase_rad * 2.0) * amp, cos(s.surge_phase_rad * 3.0) * amp * 0.6, 0.0)
	else:
		position = _base_pos

	# Cutaway zone field texture & MultiMesh continuous tracer particles
	cutaway_plane.visible = cutaway_on
	flow_particles.visible = cutaway_on
	if cutaway_on:
		var n_cells: int = TurbineState.PROFILE_CELLS
		for i: int in range(n_cells):
			var p_val: float = clampf(s.axial_p_profile[i], 0.0, 1.0)
			var t_val: float = clampf(s.axial_t_profile[i], 0.0, 1.0)
			var u_val: float = clampf(s.axial_u_profile[i] * 0.5 + 0.5, 0.0, 1.0)
			_cutaway_img.set_pixel(i, 0, Color(p_val, t_val, u_val))
		_cutaway_tex.update(_cutaway_img)
		_cutaway_mat.set_shader_parameter("u_rpm_norm", clampf(s.n_norm, 0.0, 1.2))
		_cutaway_mat.set_shader_parameter("u_flame_lit", 1.0 if s.flame_lit else 0.0)
		_cutaway_mat.set_shader_parameter("u_surge_intensity", s.surge_intensity)
		_cutaway_mat.set_shader_parameter("u_surge_phase", s.surge_phase_rad)
		_cutaway_mat.set_shader_parameter("u_lights_off", 1.0 if lights_off else 0.0)
		_cutaway_mat.set_shader_parameter("u_active", 1.0)
		flow_particles.update_level4(
			dt_s, s.axial_u_profile, s.axial_t_profile, s.axial_p_profile,
			s.mdot_comp_eff_kg_s, s.n_norm, s.flame_lit, s.surge_intensity, s.surge_phase_rad,
			s.intake_crouch_factor, INTAKE_X, NOZZLE_X, CENTER_Y, lights_off
		)

	var show_lbl: bool = cutaway_on or not params.is_assembled()
	lbl_comp.visible = show_lbl
	lbl_comb.visible = show_lbl
	lbl_turb.visible = show_lbl
	lbl_oil.visible = show_lbl
	lbl_intake.visible = show_lbl or cf > 0.2
	lbl_exhaust.visible = show_lbl


func set_particle_quality(q: int) -> void:
	if flow_particles != null:
		flow_particles.set_quality_preset(q)


func get_intake_world_pos() -> Vector3:
	return global_position + Vector3(INTAKE_X, CENTER_Y, 0.0)


func _make_metal(col: Color, rough: float, met: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	return m


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 24
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = tm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_hotspot(interact_id: String, pos: Vector3, sz: Vector3, parent: Node3D) -> Area3D:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = 2
	sb.set_meta("interact_id", interact_id)
	sb.set_meta("prompt_ru", _prompt_for_id(interact_id))
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	sb.add_child(cs)
	parent.add_child(sb)
	var a: Area3D = Area3D.new()
	a.position = pos
	a.set_meta("interact_id", interact_id)
	parent.add_child(a)
	return a


func _prompt_for_id(iid: String) -> String:
	var k_int: String = CareerData.get_action_key_label(&"interact")
	match iid:
		"inspect_intake": return "[%s] Осмотр впуска · присядьте для проверки потока" % k_int
		"inspect_bearing": return "[%s] Маслосистема / подшипники CHRA (вкл/выкл насос)" % k_int
		"toggle_starter": return "[%s] Стартер (вкл/выкл)" % k_int
		"toggle_igniter": return "[%s] Искра розжига (вкл/выкл)" % k_int
		_: return "[%s] Осмотр" % k_int


func set_lights_off(off: bool) -> void:
	_last_lights_off = off


func set_particle_density(preset: int) -> void:
	set_particle_quality(preset)


func reset_particles() -> void:
	if flow_particles != null:
		flow_particles.reset()


func _make_label(txt: String, pos: Vector3, col: Color) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = txt
	l.position = pos
	l.font_size = 24
	l.pixel_size = 0.0018
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = col
	l.outline_size = 6
	l.outline_modulate = Color(0.05, 0.07, 0.10, 0.92)
	l.visible = false
	add_child(l)
	return l
