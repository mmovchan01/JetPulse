class_name ValvedVisual
extends Node3D

## 3D Argus/Dynajet-style horizontal valved pulsejet test stand (Level 3).
## Features a 4-petal articulated reed-valve cartridge seated inside a forward-facing
## intake cage, opaque heat-tinted combustor + tapered tailpipe, lambda/4 standing-wave
## cutaway overlay, live reverse-flow blowback flame/smoke puff out the intake (-X),
## and clickable inspect_valve hotspot for close-up wear/fatigue/fracture inspection.
## Driven strictly by ValvedState — zero fixed-frequency animation.

const VISUAL_SCALE: float = 0.72
const CENTER_Y: float = 0.245
const VALVE_X: float = -0.220
const COMB_END_X_NORM: float = 0.24
const CONE_END_X_NORM: float = 0.40

var stand_group: Node3D
var valve_group: Node3D
var tube_group: Node3D
var manifold_group: Node3D
var ghost_valve_mesh: MeshInstance3D
var ghost_tube_mesh: MeshInstance3D
var ghost_manifold_mesh: MeshInstance3D
var valve_seat_mesh: MeshInstance3D
var tube_mesh: MeshInstance3D
var cutaway_ribbon: MeshInstance3D
var tail_flame_mesh: MeshInstance3D
var blowback_flame_mesh: MeshInstance3D
var inner_flame_mesh: MeshInstance3D
var tail_shimmer_mesh: MeshInstance3D
var spark_mesh: MeshInstance3D
var spark_light: OmniLight3D
var chamber_glow_light: OmniLight3D
var valve_wheel: Node3D
var fuel_bottle_liquid: MeshInstance3D
var ignition_led: MeshInstance3D
var flow_particles: FlowParticleSystem
var inspect_valve_area: Area3D

var lbl_stand: Label3D
var lbl_valve: Label3D
var lbl_fuel: Label3D
var lbl_spark: Label3D
var lbl_intake_end: Label3D
var lbl_tail_end: Label3D

var _petal_pivots: Array[Node3D] = []
var _petal_mats: Array[StandardMaterial3D] = []
var _petal_meshes: Array[MeshInstance3D] = []
var _crack_lines: Array[MeshInstance3D] = []
var _seat_mat: StandardMaterial3D
var _tube_mat: ShaderMaterial
var _cutaway_mat: ShaderMaterial
var _cutaway_tex: ImageTexture
var _cutaway_img: Image
var _tail_flame_mat: ShaderMaterial
var _blowback_flame_mat: ShaderMaterial
var _inner_flame_mat: ShaderMaterial
var _tail_shimmer_mat: ShaderMaterial
var _intake_shroud_mat: ShaderMaterial
var _brass_mat: StandardMaterial3D
var _steel_mat: StandardMaterial3D
var _dark_steel_mat: StandardMaterial3D
var _led_mat: StandardMaterial3D
var _built_length_m: float = -1.0
var _built_preset: int = -1
var _tail_x: float = 0.399
var _comb_r: float = 0.056
var _tail_r: float = 0.029
var _cutaway_active: bool = false
var _last_lights_off: bool = false


func _ready() -> void:
	_brass_mat = _make_metal(Color(0.78, 0.62, 0.28), 0.28, 0.88)
	_steel_mat = _make_metal(Color(0.68, 0.70, 0.74), 0.26, 0.86)
	_dark_steel_mat = _make_metal(Color(0.18, 0.20, 0.23), 0.44, 0.78)
	_seat_mat = _make_metal(Color(0.72, 0.56, 0.24), 0.32, 0.84)
	_intake_shroud_mat = _make_metal(Color(0.54, 0.56, 0.60), 0.30, 0.82)

	var metal_sh: Shader = load("res://shaders/metal_heat.gdshader") as Shader
	_tube_mat = ShaderMaterial.new()
	_tube_mat.shader = metal_sh
	_tube_mat.set_shader_parameter("u_base_color", Color(0.64, 0.65, 0.68))
	_tube_mat.set_shader_parameter("u_base_roughness", 0.32)

	var cut_sh: Shader = load("res://shaders/valved_cutaway.gdshader") as Shader
	_cutaway_mat = ShaderMaterial.new()
	_cutaway_mat.shader = cut_sh
	_cutaway_img = Image.create(ValvedParams.CELL_COUNT, 1, false, Image.FORMAT_RGB8)
	_cutaway_img.fill(Color(0.5, 0.0, 0.0))
	_cutaway_tex = ImageTexture.create_from_image(_cutaway_img)
	_cutaway_mat.set_shader_parameter("u_wave_tex", _cutaway_tex)

	var flame_sh: Shader = load("res://shaders/pulse_flame.gdshader") as Shader
	_tail_flame_mat = ShaderMaterial.new()
	_tail_flame_mat.shader = flame_sh
	_tail_flame_mat.set_shader_parameter("u_is_exhaust", 1.0)
	_blowback_flame_mat = ShaderMaterial.new()
	_blowback_flame_mat.shader = flame_sh
	_blowback_flame_mat.set_shader_parameter("u_is_exhaust", 1.0)
	_inner_flame_mat = ShaderMaterial.new()
	_inner_flame_mat.shader = flame_sh
	_inner_flame_mat.set_shader_parameter("u_is_exhaust", 0.0)

	var shim_sh: Shader = load("res://shaders/heat_shimmer.gdshader") as Shader
	_tail_shimmer_mat = ShaderMaterial.new()
	_tail_shimmer_mat.shader = shim_sh

	_build_baseplate_and_stand()
	_build_valve_cartridge()
	_build_tube_group()
	_build_manifold_group()
	_build_ghost_guides()
	_build_flames_and_lights()
	_build_labels()

	flow_particles = FlowParticleSystem.new()
	flow_particles.name = "L3FlowParticles"
	flow_particles.visible = false
	add_child(flow_particles)

	rebuild_geometry(0.86, ValvedParams.ValvePreset.SPRING_STEEL_NEW)


func _build_baseplate_and_stand() -> void:
	stand_group = Node3D.new()
	stand_group.name = "StandGroup"
	add_child(stand_group)

	# Heavy brushed aluminum rail baseplate
	var plate: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(1.10, 0.024, 0.34)
	plate.mesh = pm
	plate.material_override = _make_metal(Color(0.28, 0.30, 0.33), 0.38, 0.72)
	plate.position = Vector3(0.10, 0.012, 0.0)
	stand_group.add_child(plate)

	# Rubber isolation feet
	var rubber_mat: StandardMaterial3D = _make_metal(Color(0.08, 0.08, 0.09), 0.85, 0.05)
	for fx: float in [-0.40, 0.60]:
		for fz: float in [-0.14, 0.14]:
			var ft: MeshInstance3D = MeshInstance3D.new()
			var fm: CylinderMesh = CylinderMesh.new()
			fm.top_radius = 0.022; fm.bottom_radius = 0.024; fm.height = 0.012
			ft.mesh = fm; ft.material_override = rubber_mat
			ft.position = Vector3(fx, 0.004, fz)
			stand_group.add_child(ft)

	# Thrust load-cell rail carriage supporting the horizontal barrel
	for sx: float in [-0.14, 0.20]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var pst_m: BoxMesh = BoxMesh.new()
		pst_m.size = Vector3(0.024, 0.190, 0.044)
		post.mesh = pst_m; post.material_override = _dark_steel_mat
		post.position = Vector3(sx, 0.112, 0.0)
		stand_group.add_child(post)

		var saddle: MeshInstance3D = MeshInstance3D.new()
		var sm: CylinderMesh = CylinderMesh.new()
		sm.top_radius = 0.058 if sx < 0.0 else 0.036
		sm.bottom_radius = sm.top_radius
		sm.height = 0.026
		saddle.mesh = sm; saddle.material_override = _steel_mat
		saddle.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		saddle.position = Vector3(sx, CENTER_Y - 0.016, 0.0)
		stand_group.add_child(saddle)

	# Horizontal brass scale ruler + spring thrust gauge housing on left front
	var gauge_box: MeshInstance3D = MeshInstance3D.new()
	var gm: BoxMesh = BoxMesh.new()
	gm.size = Vector3(0.095, 0.068, 0.058)
	gauge_box.mesh = gm; gauge_box.material_override = _dark_steel_mat
	gauge_box.position = Vector3(-0.38, 0.056, 0.105)
	stand_group.add_child(gauge_box)

	var dial: MeshInstance3D = MeshInstance3D.new()
	var dm: CylinderMesh = CylinderMesh.new()
	dm.top_radius = 0.024; dm.bottom_radius = 0.024; dm.height = 0.008
	dial.mesh = dm; dial.material_override = _brass_mat
	dial.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	dial.position = Vector3(-0.38, 0.062, 0.136)
	stand_group.add_child(dial)

	# Clickable stand_mount collider on rail baseplate
	var sb_stand: StaticBody3D = StaticBody3D.new()
	sb_stand.collision_layer = 2
	sb_stand.set_meta("interact_id", "stand_mount")
	sb_stand.set_meta("prompt_ru", "Установить / собрать клапанную кассету [%s]" % CareerData.get_action_key_label(&"interact"))
	var scs: CollisionShape3D = CollisionShape3D.new()
	var sbox: BoxShape3D = BoxShape3D.new()
	sbox.size = Vector3(0.45, 0.14, 0.24)
	scs.shape = sbox
	sb_stand.add_child(scs)
	sb_stand.position = Vector3(0.05, 0.07, 0.0)
	stand_group.add_child(sb_stand)


func _build_valve_cartridge() -> void:
	valve_group = Node3D.new()
	valve_group.name = "ValveCartridgeGroup"
	valve_group.position = Vector3(VALVE_X, CENTER_Y, 0.0)
	add_child(valve_group)

	# Conical brass valve seat spider ring (open rear flange toward combustor)
	valve_seat_mesh = MeshInstance3D.new()
	var seat_m: CylinderMesh = CylinderMesh.new()
	seat_m.top_radius = 0.048
	seat_m.bottom_radius = 0.054
	seat_m.height = 0.032
	valve_seat_mesh.mesh = seat_m
	valve_seat_mesh.material_override = _seat_mat
	valve_seat_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	valve_seat_mesh.position = Vector3(-0.012, 0.0, 0.0)
	valve_group.add_child(valve_seat_mesh)

	# Front open intake guard cage (slotted vertical struts so reeds stay clearly visible!)
	var front_ring: MeshInstance3D = MeshInstance3D.new()
	var fr_m: TorusMesh = TorusMesh.new()
	fr_m.inner_radius = 0.040; fr_m.outer_radius = 0.050
	front_ring.mesh = fr_m; front_ring.material_override = _intake_shroud_mat
	front_ring.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	front_ring.position = Vector3(-0.068, 0.0, 0.0)
	valve_group.add_child(front_ring)

	for bi: int in range(6):
		var ang: float = float(bi) / 6.0 * TAU + 0.25
		# Leave front viewing window slightly wider on +Z side so petals read crisp
		if sin(ang) > 0.72:
			continue
		var bar: MeshInstance3D = MeshInstance3D.new()
		var bm: CylinderMesh = CylinderMesh.new()
		bm.top_radius = 0.0038; bm.bottom_radius = 0.0038; bm.height = 0.072
		bar.mesh = bm; bar.material_override = _intake_shroud_mat
		bar.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		bar.position = Vector3(-0.036, cos(ang) * 0.048, sin(ang) * 0.048)
		valve_group.add_child(bar)

	# Central machined brass hub screw holding the 4 spring reed petals
	var hub: MeshInstance3D = MeshInstance3D.new()
	var hm: CylinderMesh = CylinderMesh.new()
	hm.top_radius = 0.011; hm.bottom_radius = 0.014; hm.height = 0.024
	hub.mesh = hm; hub.material_override = _brass_mat
	hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	hub.position = Vector3(0.004, 0.0, 0.0)
	valve_group.add_child(hub)

	# Four individually articulated 3D reed petals hinged around the +X combustion side
	# Opening sweeps petal tips downstream (+X / radially inward/outward clearly visible in cutaway & close-up!)
	_petal_pivots.clear()
	_petal_mats.clear()
	_petal_meshes.clear()
	_crack_lines.clear()

	for pi: int in range(4):
		var ang: float = float(pi) * PI * 0.5 + PI * 0.25
		var pivot: Node3D = Node3D.new()
		pivot.name = "ReedPetal_%d" % pi
		var hinge_pos: Vector3 = Vector3(0.002, cos(ang) * 0.011, sin(ang) * 0.011)
		pivot.position = hinge_pos
		pivot.rotation = Vector3(ang, 0.0, 0.0)
		valve_group.add_child(pivot)

		var swing: Node3D = Node3D.new()
		swing.name = "Swing"
		pivot.add_child(swing)

		var pmat: StandardMaterial3D = _make_metal(Color(0.76, 0.78, 0.84), 0.24, 0.90)
		var pmesh: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.0032, 0.036, 0.020)
		pmesh.mesh = pm; pmesh.material_override = pmat
		pmesh.position = Vector3(0.0, 0.018, 0.0)
		swing.add_child(pmesh)

		# Subtle fatigue hairline crack decal visible only once petal fatigue rises
		var cmesh: MeshInstance3D = MeshInstance3D.new()
		var cm: BoxMesh = BoxMesh.new()
		cm.size = Vector3(0.0038, 0.0018, 0.016)
		cmesh.mesh = cm
		var cmat: StandardMaterial3D = StandardMaterial3D.new()
		cmat.albedo_color = Color(0.06, 0.02, 0.01)
		cmat.roughness = 0.95
		cmesh.material_override = cmat
		cmesh.position = Vector3(0.0, 0.012, 0.0)
		cmesh.rotation_degrees = Vector3(0.0, 0.0, 14.0)
		cmesh.visible = false
		swing.add_child(cmesh)

		_petal_pivots.append(swing)
		_petal_mats.append(pmat)
		_petal_meshes.append(pmesh)
		_crack_lines.append(cmesh)

	# Clickable inspection hotspot on the valve cage!
	inspect_valve_area = Area3D.new()
	inspect_valve_area.name = "InspectValveArea"
	inspect_valve_area.set_meta("interact_id", "inspect_valve")
	inspect_valve_area.set_meta("interact_label", "Осмотреть лепестковый клапан [%s]" % CareerData.get_action_key_label(&"interact"))
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sp: SphereShape3D = SphereShape3D.new()
	sp.radius = 0.090
	cs.shape = sp
	inspect_valve_area.add_child(cs)
	inspect_valve_area.position = Vector3(-0.020, 0.0, 0.0)
	valve_group.add_child(inspect_valve_area)

	# StaticBody3D click target for PlayerController raycast (layer 2)
	var sb_valve: StaticBody3D = StaticBody3D.new()
	sb_valve.collision_layer = 2
	sb_valve.set_meta("interact_id", "inspect_valve")
	sb_valve.set_meta("prompt_ru", "Осмотреть клапан [%s]" % CareerData.get_action_key_label(&"interact"))
	var cs_sb: CollisionShape3D = CollisionShape3D.new()
	var sp_sb: SphereShape3D = SphereShape3D.new()
	sp_sb.radius = 0.088
	cs_sb.shape = sp_sb
	sb_valve.add_child(cs_sb)
	sb_valve.position = Vector3(-0.020, 0.0, 0.0)
	valve_group.add_child(sb_valve)


func _build_tube_group() -> void:
	tube_group = Node3D.new()
	tube_group.name = "TubeGroup"
	add_child(tube_group)

	tube_mesh = MeshInstance3D.new()
	tube_mesh.name = "ValvedBarrelMesh"
	tube_mesh.material_override = _tube_mat
	tube_group.add_child(tube_mesh)

	cutaway_ribbon = MeshInstance3D.new()
	cutaway_ribbon.name = "ValvedCutawayRibbon"
	cutaway_ribbon.material_override = _cutaway_mat
	cutaway_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cutaway_ribbon.visible = false
	tube_group.add_child(cutaway_ribbon)


func _build_manifold_group() -> void:
	manifold_group = Node3D.new()
	manifold_group.name = "ManifoldGroup"
	add_child(manifold_group)

	# Fuel bottle + valve block on front-left of baseplate
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.albedo_color = Color(0.84, 0.90, 0.94, 0.24)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.06
	var bottle: MeshInstance3D = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.036; bm.bottom_radius = 0.036; bm.height = 0.125
	bottle.mesh = bm; bottle.material_override = glass
	bottle.position = Vector3(-0.46, 0.072, -0.09)
	bottle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	manifold_group.add_child(bottle)

	var liq_mat: StandardMaterial3D = StandardMaterial3D.new()
	liq_mat.albedo_color = Color(0.86, 0.56, 0.18, 0.80)
	liq_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fuel_bottle_liquid = MeshInstance3D.new()
	var lm: CylinderMesh = CylinderMesh.new()
	lm.top_radius = 0.032; lm.bottom_radius = 0.032; lm.height = 0.092
	fuel_bottle_liquid.mesh = lm; fuel_bottle_liquid.material_override = liq_mat
	fuel_bottle_liquid.position = Vector3(-0.46, 0.056, -0.09)
	manifold_group.add_child(fuel_bottle_liquid)

	var fuel_line: MeshInstance3D = MeshInstance3D.new()
	var flm: CylinderMesh = CylinderMesh.new()
	flm.top_radius = 0.0045; flm.bottom_radius = 0.0045; flm.height = 0.34
	fuel_line.mesh = flm; fuel_line.material_override = _brass_mat
	fuel_line.rotation_degrees = Vector3(0.0, 0.0, -52.0)
	fuel_line.position = Vector3(-0.33, 0.160, -0.055)
	manifold_group.add_child(fuel_line)

	# Red fuel needle valve wheel
	valve_wheel = Node3D.new()
	valve_wheel.position = Vector3(-0.36, 0.088, 0.155)
	manifold_group.add_child(valve_wheel)
	var vw_mat: StandardMaterial3D = _make_metal(Color(0.78, 0.16, 0.14), 0.38, 0.38)
	var vw_mesh: MeshInstance3D = MeshInstance3D.new()
	var vwt: TorusMesh = TorusMesh.new()
	vwt.inner_radius = 0.020; vwt.outer_radius = 0.028
	vw_mesh.mesh = vwt; vw_mesh.material_override = vw_mat
	vw_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	valve_wheel.add_child(vw_mesh)

	# Spark plug boss perched atop combustion zone just downstream of reed seat
	var plug: MeshInstance3D = MeshInstance3D.new()
	var pgm: CylinderMesh = CylinderMesh.new()
	pgm.top_radius = 0.007; pgm.bottom_radius = 0.009; pgm.height = 0.044
	plug.mesh = pgm
	plug.material_override = _make_metal(Color(0.90, 0.90, 0.92), 0.25, 0.10)
	plug.position = Vector3(VALVE_X + 0.075, CENTER_Y + _comb_r + 0.018, 0.0)
	manifold_group.add_child(plug)

	# Ignition LED beacon on right front corner of plate
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.20, 0.24, 0.28)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.10, 0.85, 0.30)
	_led_mat.emission_energy_multiplier = 0.2
	ignition_led = MeshInstance3D.new()
	var ld_m: SphereMesh = SphereMesh.new()
	ld_m.radius = 0.009
	ignition_led.mesh = ld_m; ignition_led.material_override = _led_mat
	ignition_led.position = Vector3(-0.24, 0.040, 0.155)
	manifold_group.add_child(ignition_led)

	# Clickable throttle valve & ignition button colliders
	var sb_thr: StaticBody3D = StaticBody3D.new()
	sb_thr.collision_layer = 2
	sb_thr.set_meta("interact_id", "bump_throttle")
	sb_thr.set_meta("prompt_ru", "Добавить подачу топлива [%s]" % CareerData.get_action_key_label(&"interact"))
	var tcs: CollisionShape3D = CollisionShape3D.new()
	var tsp: SphereShape3D = SphereShape3D.new()
	tsp.radius = 0.045
	tcs.shape = tsp
	sb_thr.add_child(tcs)
	sb_thr.position = valve_wheel.position
	manifold_group.add_child(sb_thr)

	var sb_ign: StaticBody3D = StaticBody3D.new()
	sb_ign.collision_layer = 2
	sb_ign.set_meta("interact_id", "toggle_igniter")
	sb_ign.set_meta("prompt_ru", "Вкл/выкл искру зажигания [%s]" % CareerData.get_action_key_label(&"interact"))
	var ics: CollisionShape3D = CollisionShape3D.new()
	var isp: SphereShape3D = SphereShape3D.new()
	isp.radius = 0.042
	ics.shape = isp
	sb_ign.add_child(ics)
	sb_ign.position = ignition_led.position
	manifold_group.add_child(sb_ign)


func _build_ghost_guides() -> void:
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_color = Color(0.24, 0.72, 1.0, 0.16)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	ghost_valve_mesh = MeshInstance3D.new()
	var gv: CylinderMesh = CylinderMesh.new()
	gv.top_radius = 0.056; gv.bottom_radius = 0.056; gv.height = 0.078
	ghost_valve_mesh.mesh = gv; ghost_valve_mesh.material_override = gmat
	ghost_valve_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	ghost_valve_mesh.position = Vector3(VALVE_X - 0.025, CENTER_Y, 0.0)
	ghost_valve_mesh.visible = false
	add_child(ghost_valve_mesh)

	ghost_tube_mesh = MeshInstance3D.new()
	var gt: CylinderMesh = CylinderMesh.new()
	gt.top_radius = 0.045; gt.bottom_radius = 0.045; gt.height = 0.60
	ghost_tube_mesh.mesh = gt; ghost_tube_mesh.material_override = gmat
	ghost_tube_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	ghost_tube_mesh.position = Vector3(VALVE_X + 0.30, CENTER_Y, 0.0)
	ghost_tube_mesh.visible = false
	add_child(ghost_tube_mesh)

	ghost_manifold_mesh = MeshInstance3D.new()
	var gm: CylinderMesh = CylinderMesh.new()
	gm.top_radius = 0.015; gm.bottom_radius = 0.015; gm.height = 0.06
	ghost_manifold_mesh.mesh = gm; ghost_manifold_mesh.material_override = gmat
	ghost_manifold_mesh.position = Vector3(VALVE_X + 0.075, CENTER_Y + 0.08, 0.0)
	ghost_manifold_mesh.visible = false
	add_child(ghost_manifold_mesh)


func _build_flames_and_lights() -> void:
	# Tailpipe pulsating exhaust plume (+X)
	tail_flame_mesh = MeshInstance3D.new()
	var tfm: CylinderMesh = CylinderMesh.new()
	tfm.top_radius = 0.004; tfm.bottom_radius = 0.032; tfm.height = 0.42
	tfm.radial_segments = 24; tfm.rings = 14
	tail_flame_mesh.mesh = tfm
	tail_flame_mesh.material_override = _tail_flame_mat
	tail_flame_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	tail_flame_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail_flame_mesh.visible = false
	add_child(tail_flame_mesh)

	# Reverse-flow intake blowback puff (-X out front reed cage!)
	blowback_flame_mesh = MeshInstance3D.new()
	var bfm: CylinderMesh = CylinderMesh.new()
	bfm.top_radius = 0.006; bfm.bottom_radius = 0.044; bfm.height = 0.22
	bfm.radial_segments = 20; bfm.rings = 10
	blowback_flame_mesh.mesh = bfm
	blowback_flame_mesh.material_override = _blowback_flame_mat
	blowback_flame_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	blowback_flame_mesh.position = Vector3(VALVE_X - 0.16, CENTER_Y, 0.0)
	blowback_flame_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blowback_flame_mesh.visible = false
	add_child(blowback_flame_mesh)

	# Inner combustion core flame (shown when cutaway active!)
	inner_flame_mesh = MeshInstance3D.new()
	var ifm: SphereMesh = SphereMesh.new()
	ifm.radius = 0.044; ifm.height = 0.14
	inner_flame_mesh.mesh = ifm
	inner_flame_mesh.material_override = _inner_flame_mat
	inner_flame_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	inner_flame_mesh.position = Vector3(VALVE_X + 0.088, CENTER_Y, 0.0)
	inner_flame_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner_flame_mesh.visible = false
	add_child(inner_flame_mesh)

	# Subtle refraction heat shimmer off tailpipe exit
	tail_shimmer_mesh = MeshInstance3D.new()
	var shm: CylinderMesh = CylinderMesh.new()
	shm.top_radius = 0.068; shm.bottom_radius = 0.042; shm.height = 0.44
	tail_shimmer_mesh.mesh = shm
	tail_shimmer_mesh.material_override = _tail_shimmer_mat
	tail_shimmer_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	tail_shimmer_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail_shimmer_mesh.visible = false
	add_child(tail_shimmer_mesh)

	# Spark arc sprite + flash light
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.albedo_color = Color(0.55, 0.85, 1.0)
	smat.emission_enabled = true
	smat.emission = Color(0.45, 0.82, 1.0)
	smat.emission_energy_multiplier = 6.0
	spark_mesh = MeshInstance3D.new()
	var spm: SphereMesh = SphereMesh.new()
	spm.radius = 0.011
	spark_mesh.mesh = spm; spark_mesh.material_override = smat
	spark_mesh.position = Vector3(VALVE_X + 0.075, CENTER_Y + 0.032, 0.0)
	spark_mesh.visible = false
	add_child(spark_mesh)

	spark_light = OmniLight3D.new()
	spark_light.light_color = Color(0.55, 0.85, 1.0)
	spark_light.omni_range = 0.55
	spark_light.light_energy = 0.0
	spark_light.position = Vector3(VALVE_X + 0.075, CENTER_Y + 0.032, 0.06)
	add_child(spark_light)

	chamber_glow_light = OmniLight3D.new()
	chamber_glow_light.light_color = Color(1.0, 0.48, 0.14)
	chamber_glow_light.omni_range = 0.85
	chamber_glow_light.light_energy = 0.0
	chamber_glow_light.position = Vector3(VALVE_X + 0.08, CENTER_Y, 0.10)
	add_child(chamber_glow_light)


func _build_labels() -> void:
	lbl_stand = _make_label("СИЛОВОЙ СТЕНД L3", Vector3(-0.38, 0.115, 0.14), 0.00075)
	lbl_valve = _make_label("ЛЕПЕСТКОВЫЙ КЛАПАН", Vector3(VALVE_X - 0.02, CENTER_Y + 0.105, 0.05), 0.00078)
	lbl_fuel = _make_label("ТОПЛИВНЫЙ КРАН", Vector3(-0.36, 0.145, 0.16), 0.00068)
	lbl_spark = _make_label("СВЕЧА", Vector3(VALVE_X + 0.075, CENTER_Y + 0.100, 0.02), 0.00066)
	lbl_intake_end = _make_label("ВПУСК / УТЕЧКА", Vector3(VALVE_X - 0.13, CENTER_Y - 0.092, 0.03), 0.00070)
	lbl_tail_end = _make_label("СОПЛО (УЗЕЛ λ/4)", Vector3(0.42, CENTER_Y - 0.092, 0.03), 0.00070)


func rebuild_geometry(length_m: float, preset: int) -> void:
	if absf(length_m - _built_length_m) < 0.002 and preset == _built_preset:
		return
	_built_length_m = length_m
	_built_preset = preset

	var visual_len: float = clampf(length_m * VISUAL_SCALE, 0.42, 0.90)
	_tail_x = VALVE_X + visual_len
	_comb_r = 0.056
	_tail_r = 0.029

	# Build double-walled lathe profile: combustor cylinder -> smooth cone -> tailpipe
	var n_x: int = 28
	var segs: int = 28
	var xs: Array[float] = []
	var rs: Array[float] = []
	for i: int in range(n_x):
		var s: float = float(i) / float(n_x - 1)
		xs.append(VALVE_X + s * visual_len)
		var r_here: float = _comb_r
		if s >= CONE_END_X_NORM:
			r_here = _tail_r
		elif s > COMB_END_X_NORM:
			var t: float = (s - COMB_END_X_NORM) / (CONE_END_X_NORM - COMB_END_X_NORM)
			r_here = lerpf(_comb_r, _tail_r, t * t * (3.0 - 2.0 * t))
		rs.append(r_here)

	tube_mesh.mesh = _build_hollow_lathe(xs, rs, 0.0040, segs)
	cutaway_ribbon.mesh = _build_ribbon(xs, rs)
	tail_flame_mesh.position = Vector3(_tail_x + 0.19, CENTER_Y, 0.0)
	tail_shimmer_mesh.position = Vector3(_tail_x + 0.21, CENTER_Y, 0.0)
	lbl_tail_end.position = Vector3(_tail_x - 0.02, CENTER_Y - 0.092, 0.03)

	# Tint reed valve alloy visually
	var base_c: Color = Color(0.76, 0.78, 0.84)
	match preset:
		ValvedParams.ValvePreset.SPRING_STEEL_WORN:
			base_c = Color(0.56, 0.50, 0.44)
		ValvedParams.ValvePreset.TITANIUM_ALLOY:
			base_c = Color(0.64, 0.68, 0.78)
		ValvedParams.ValvePreset.THIN_SHIM_FRAGILE:
			base_c = Color(0.84, 0.82, 0.72)
	for m: StandardMaterial3D in _petal_mats:
		m.albedo_color = base_c


func apply_state(state: ValvedState, params: ValvedParams, cutaway: bool, lights_off: bool, dt_s: float) -> void:
	_cutaway_active = cutaway
	_last_lights_off = lights_off

	rebuild_geometry(params.total_length_m, params.valve_preset)

	stand_group.visible = state.stand_installed
	valve_group.visible = state.valve_installed
	tube_group.visible = state.tube_installed
	manifold_group.visible = state.manifold_installed

	ghost_valve_mesh.visible = state.stand_installed and not state.valve_installed
	ghost_tube_mesh.visible = state.valve_installed and not state.tube_installed
	ghost_manifold_mesh.visible = state.tube_installed and not state.manifold_installed

	_tube_mat.set_shader_parameter("u_cutaway", 1.0 if cutaway else 0.0)
	var wall_heat: float = clampf((state.max_wall_temp_k - 340.0) / 760.0, 0.0, 1.0)
	_tube_mat.set_shader_parameter("u_heat_norm", wall_heat)
	_tube_mat.set_shader_parameter("u_soot_level", clampf(state.soot_level, 0.0, 1.0))

	# --- Drive all 4 reed petals dynamically from live coupled FSI state! ---
	var open_f: float = clampf(state.valve_open_frac, 0.0, 1.0)
	var v_heat: float = clampf((state.valve_temp_k - 330.0) / 560.0, 0.0, 1.0)
	for pi: int in range(_petal_pivots.size()):
		var wear_off: float = state.valve_wear * 0.14 + (0.28 if state.valve_warped else 0.0)
		var petal_open: float = clampf(open_f + wear_off * (0.65 + 0.35 * sin(float(pi) * 1.9)), 0.0, 1.15)
		var deg: float = petal_open * 34.0
		if state.valve_broken and pi == 0:
			# Snapped petal bent permanently wide downstream!
			deg = 62.0
			_petal_meshes[pi].scale = Vector3(1.0, 0.62, 1.0)
		else:
			_petal_meshes[pi].scale = Vector3.ONE
		# Hinge opens into the combustor (+X) cleanly away from the brass spider seat!
		_petal_pivots[pi].rotation_degrees = Vector3(0.0, 0.0, -deg)

		var p_tint: Color = Color(0.76, 0.78, 0.84)
		match params.valve_preset:
			ValvedParams.ValvePreset.SPRING_STEEL_WORN:
				p_tint = Color(0.56, 0.50, 0.44)
			ValvedParams.ValvePreset.TITANIUM_ALLOY:
				p_tint = Color(0.64, 0.68, 0.78)
			ValvedParams.ValvePreset.THIN_SHIM_FRAGILE:
				p_tint = Color(0.84, 0.82, 0.72)
		# Heat temper blue/straw discoloration + glowing hot seat on reverse leakage!
		var temper: Color = Color(0.46, 0.36, 0.24).lerp(Color(0.28, 0.22, 0.38), clampf(v_heat * 0.85, 0.0, 1.0))
		_petal_mats[pi].albedo_color = p_tint.lerp(temper, clampf(v_heat * 0.72 + state.valve_wear * 0.35, 0.0, 0.90))
		if v_heat > 0.42:
			_petal_mats[pi].emission_enabled = true
			_petal_mats[pi].emission = Color(1.0, 0.32, 0.08)
			_petal_mats[pi].emission_energy_multiplier = (v_heat - 0.42) * 3.2
		else:
			_petal_mats[pi].emission_enabled = false

		_crack_lines[pi].visible = (state.valve_fatigue > 0.35) or state.valve_broken

	# Cutaway quarter-wave texture update
	cutaway_ribbon.visible = cutaway and state.tube_installed
	if cutaway_ribbon.visible:
		var n_c: int = mini(ValvedParams.CELL_COUNT, state.p_profile.size())
		for i: int in range(n_c):
			var r_b: float = clampf(state.p_profile[i] * 0.5 + 0.5, 0.0, 1.0)
			var g_b: float = clampf(state.t_profile[i], 0.0, 1.0)
			var b_b: float = clampf(state.u_profile[i] * 0.5 + 0.5, 0.0, 1.0)
			_cutaway_img.set_pixel(i, 0, Color(r_b, g_b, b_b))
		_cutaway_tex.update(_cutaway_img)
		_cutaway_mat.set_shader_parameter("u_wave_phase", state.wave_travel_phase_rad)
		_cutaway_mat.set_shader_parameter("u_combustion_intensity", state.combustion_intensity)
		_cutaway_mat.set_shader_parameter("u_reverse_puff", state.reverse_puff_intensity)
		_cutaway_mat.set_shader_parameter("u_valve_open", state.valve_open_frac)
		_cutaway_mat.set_shader_parameter("u_lights_off", 1.0 if lights_off else 0.0)
		_cutaway_mat.set_shader_parameter("u_active", 1.0)

	# Valve wheel & fuel level & LED
	valve_wheel.rotation_degrees = Vector3(0.0, 0.0, state.throttle * 180.0)
	fuel_bottle_liquid.scale = Vector3(1.0, maxf(0.05, state.fuel_level_frac), 1.0)
	_led_mat.emission = Color(1.0, 0.42, 0.14) if state.failed else (Color(0.20, 1.0, 0.36) if state.running else Color(0.18, 0.45, 0.65))
	_led_mat.emission_energy_multiplier = 3.2 if (state.running or state.failed) else 0.45

	# Spark plug arc
	spark_mesh.visible = state.igniter_active and state.manifold_installed
	spark_light.light_energy = 2.6 if spark_mesh.visible else 0.0

	# Physically colored flames (tailpipe exhaust + reverse intake blowback + cutaway core)
	var therm_c: Color = Color(state.flame_color_r, state.flame_color_g, state.flame_color_b)
	var chemi_c: Color = Color(0.20, 0.56, 1.0)
	var dark_f: float = 1.0 if lights_off else 0.0

	var show_tail: bool = state.running and state.exit_velocity_m_s > 6.0 and state.tube_installed
	tail_flame_mesh.visible = show_tail
	if show_tail:
		var vel_n: float = clampf(state.exit_velocity_m_s / 135.0, 0.05, 1.0)
		var l_sc: float = clampf(0.45 + 1.05 * vel_n * (0.45 + 0.55 * state.combustion_intensity), 0.35, 1.55)
		tail_flame_mesh.scale = Vector3(0.85 + 0.25 * vel_n, l_sc, 0.85 + 0.25 * vel_n)
		tail_flame_mesh.position = Vector3(_tail_x + 0.18 * l_sc, CENTER_Y, 0.0)
		_apply_flame_uniforms(_tail_flame_mat, state.combustion_intensity, state.equivalence_ratio, vel_n, state.wave_travel_phase_rad, state.soot_level, state.flame_thermal_lum, state.flame_chemi_lum, therm_c, chemi_c, dark_f)

	var show_blowback: bool = state.valve_installed and state.reverse_puff_intensity > 0.05 and (state.running or state.valve_broken)
	blowback_flame_mesh.visible = show_blowback
	if show_blowback:
		var b_amp: float = clampf(state.reverse_puff_intensity, 0.05, 1.0)
		blowback_flame_mesh.scale = Vector3(0.65 + 0.70 * b_amp, 0.45 + 1.25 * b_amp, 0.65 + 0.70 * b_amp)
		blowback_flame_mesh.position = Vector3(VALVE_X - 0.08 - 0.08 * b_amp, CENTER_Y, 0.0)
		_apply_flame_uniforms(_blowback_flame_mat, b_amp * 0.95, maxf(1.2, state.equivalence_ratio), b_amp, state.wave_travel_phase_rad + 1.5, minf(1.0, state.soot_level + 0.25), state.flame_thermal_lum * b_amp, state.flame_chemi_lum * 0.45, therm_c, chemi_c, dark_f)

	inner_flame_mesh.visible = cutaway and state.running and state.tube_installed
	if inner_flame_mesh.visible:
		_apply_flame_uniforms(_inner_flame_mat, state.combustion_intensity * 0.92, state.equivalence_ratio, clampf(state.exit_velocity_m_s / 135.0, 0.0, 1.0), state.wave_travel_phase_rad, state.soot_level, state.flame_thermal_lum * 0.9, state.flame_chemi_lum, therm_c, chemi_c, dark_f)

	tail_shimmer_mesh.visible = show_tail
	if show_tail:
		_tail_shimmer_mat.set_shader_parameter("u_strength", clampf(state.combustion_intensity * 0.65, 0.0, 0.75))

	chamber_glow_light.light_energy = clampf((0.6 + 0.7 * state.combustion_intensity) * (1.25 if lights_off else 0.72), 0.0, 1.38) if (state.running and cutaway) else (clampf(state.reverse_puff_intensity * 0.85, 0.0, 0.95) if show_blowback else 0.0)

	# Flow tracer micro-streaks visible in cutaway or whenever running with blowback
	flow_particles.visible = cutaway and state.tube_installed
	if flow_particles.visible:
		flow_particles.update_level3(
			dt_s,
			state.u_profile,
			state.t_profile,
			state.p_profile,
			state.valve_flow_m_s,
			state.valve_open_frac,
			state.reverse_puff_intensity,
			state.mass_flow_kg_s,
			state.running,
			VALVE_X,
			_tail_x,
			CENTER_Y,
			_comb_r,
			_tail_r,
			lights_off
		)


func reset_particles() -> void:
	if flow_particles != null:
		flow_particles.reset()


func set_particle_density(preset: int) -> void:
	if flow_particles != null:
		flow_particles.set_density_preset(preset)


func set_shimmer_enabled(enabled: bool) -> void:
	if tail_shimmer_mesh != null:
		tail_shimmer_mesh.visible = enabled and tail_flame_mesh.visible


func set_lights_off(off: bool) -> void:
	_last_lights_off = off


func set_hovered_interact(_hov_id: String) -> void:
	pass


func get_valve_inspect_world_pos() -> Vector3:
	return global_position + Vector3(VALVE_X - 0.02, CENTER_Y, 0.0)


func set_labels_visible(vis: bool) -> void:
	lbl_stand.visible = vis
	lbl_valve.visible = vis
	lbl_fuel.visible = vis
	lbl_spark.visible = vis
	lbl_intake_end.visible = vis
	lbl_tail_end.visible = vis


static func _apply_flame_uniforms(
	mat: ShaderMaterial,
	intensity: float,
	phi: float,
	vel_n: float,
	phase: float,
	soot: float,
	t_lum: float,
	c_lum: float,
	t_col: Color,
	c_col: Color,
	dark_f: float
) -> void:
	mat.set_shader_parameter("u_intensity", clampf(intensity, 0.0, 1.45))
	mat.set_shader_parameter("u_phi", phi)
	mat.set_shader_parameter("u_velocity_norm", vel_n)
	mat.set_shader_parameter("u_phase", phase)
	mat.set_shader_parameter("u_soot", soot)
	mat.set_shader_parameter("u_thermal_lum", clampf(t_lum, 0.0, 4.5))
	mat.set_shader_parameter("u_chemi_lum", clampf(c_lum, 0.0, 1.8))
	mat.set_shader_parameter("u_thermal_color", t_col)
	mat.set_shader_parameter("u_chemi_color", c_col)
	mat.set_shader_parameter("u_lights_off", dark_f)
	mat.set_shader_parameter("u_show_shock_diamonds", 0.0)


static func _build_hollow_lathe(xs: Array[float], rs: Array[float], wall_t: float, segs: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = xs.size()
	for i: int in range(n - 1):
		var u0: float = float(i) / float(n - 1)
		var u1: float = float(i + 1) / float(n - 1)
		for s: int in range(segs):
			var a0: float = float(s) / float(segs) * TAU
			var a1: float = float(s + 1) / float(segs) * TAU
			var v0: float = float(s) / float(segs)
			var v1: float = float(s + 1) / float(segs)
			var d0: Vector3 = Vector3(0.0, cos(a0), sin(a0))
			var d1: Vector3 = Vector3(0.0, cos(a1), sin(a1))
			var p00: Vector3 = Vector3(xs[i], CENTER_Y, 0.0) + d0 * rs[i]
			var p10: Vector3 = Vector3(xs[i + 1], CENTER_Y, 0.0) + d0 * rs[i + 1]
			var p01: Vector3 = Vector3(xs[i], CENTER_Y, 0.0) + d1 * rs[i]
			var p11: Vector3 = Vector3(xs[i + 1], CENTER_Y, 0.0) + d1 * rs[i + 1]
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

			var ri0: float = maxf(0.008, rs[i] - wall_t)
			var ri1: float = maxf(0.008, rs[i + 1] - wall_t)
			var q00: Vector3 = Vector3(xs[i], CENTER_Y, 0.0) + d0 * ri0
			var q10: Vector3 = Vector3(xs[i + 1], CENTER_Y, 0.0) + d0 * ri1
			var q01: Vector3 = Vector3(xs[i], CENTER_Y, 0.0) + d1 * ri0
			var q11: Vector3 = Vector3(xs[i + 1], CENTER_Y, 0.0) + d1 * ri1
			st.set_uv(Vector2(u0, v0)); st.add_vertex(q00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(q11)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(q10)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(q00)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(q01)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(q11)

	# Rolled lip caps at valve flange and open tailpipe
	for end_i: int in [0, n - 1]:
		var ro: float = rs[end_i]
		var ri: float = maxf(0.008, ro - wall_t)
		for s: int in range(segs):
			var a0: float = float(s) / float(segs) * TAU
			var a1: float = float(s + 1) / float(segs) * TAU
			var d0: Vector3 = Vector3(0.0, cos(a0), sin(a0))
			var d1: Vector3 = Vector3(0.0, cos(a1), sin(a1))
			var o0: Vector3 = Vector3(xs[end_i], CENTER_Y, 0.0) + d0 * ro
			var o1: Vector3 = Vector3(xs[end_i], CENTER_Y, 0.0) + d1 * ro
			var i0: Vector3 = Vector3(xs[end_i], CENTER_Y, 0.0) + d0 * ri
			var i1: Vector3 = Vector3(xs[end_i], CENTER_Y, 0.0) + d1 * ri
			if end_i == 0:
				st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(o0)
				st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(o1)
				st.set_uv(Vector2(0.02, 1.0)); st.add_vertex(i1)
				st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(o0)
				st.set_uv(Vector2(0.02, 1.0)); st.add_vertex(i1)
				st.set_uv(Vector2(0.02, 0.0)); st.add_vertex(i0)
			else:
				st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(o0)
				st.set_uv(Vector2(0.98, 1.0)); st.add_vertex(i1)
				st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(o1)
				st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(o0)
				st.set_uv(Vector2(0.98, 0.0)); st.add_vertex(i0)
				st.set_uv(Vector2(0.98, 1.0)); st.add_vertex(i1)
	st.generate_normals()
	return st.commit()


static func _build_ribbon(xs: Array[float], rs: Array[float]) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = xs.size()
	for i: int in range(n - 1):
		var u0: float = float(i) / float(n - 1)
		var u1: float = float(i + 1) / float(n - 1)
		var r0: float = maxf(0.010, rs[i] - 0.005)
		var r1: float = maxf(0.010, rs[i + 1] - 0.005)
		var b0: Vector3 = Vector3(xs[i], CENTER_Y - r0, 0.002)
		var t0: Vector3 = Vector3(xs[i], CENTER_Y + r0, 0.002)
		var b1: Vector3 = Vector3(xs[i + 1], CENTER_Y - r1, 0.002)
		var t1: Vector3 = Vector3(xs[i + 1], CENTER_Y + r1, 0.002)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(b0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(b1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(t1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(b0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(t1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(t0)
	st.generate_normals()
	return st.commit()


func _make_metal(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _make_label(txt: String, pos: Vector3, px_size: float) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = txt
	l.position = pos
	l.pixel_size = px_size
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(0.92, 0.94, 0.98)
	l.outline_size = 6
	l.outline_modulate = Color(0.06, 0.08, 0.12)
	add_child(l)
	return l
