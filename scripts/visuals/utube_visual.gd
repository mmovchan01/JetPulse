class_name UTubeVisual
extends Node3D

## 3D Lockwood-Hiller valveless U-tube test stand (Level 2).
## Mounted horizontally in the XY plane facing the player so the iconic U-bend silhouette,
## standing-wave cutaway (lambda/2), and twin rearward open-end exhaust plumes read clearly
## from both standing workbench view and crouched close-ups at either open end!
## Driven strictly by UTubeState — zero baked animations, opaque metal shader (no fake X-ray).

const VISUAL_SCALE: float = 0.72    # 1.15 m physical centerline -> compact tabletop showcase
const LEG_OFFSET_Y: float = 0.076   # tight iconic Lockwood-Hiller U-bend spacing!
const BEND_CENTER_X: float = -0.23  # U-bend apex on the left; both open ends discharge to +X!
const TUBE_CENTER_Y: float = 0.220  # lower tailpipe sits flush on cradle saddles above baseplate

var cradle_group: Node3D
var tube_mesh: MeshInstance3D
var tube_hardware_group: Node3D
var manifold_group: Node3D
var cutaway_ribbon_mesh: MeshInstance3D
var intake_flame_mesh: MeshInstance3D
var tail_flame_mesh: MeshInstance3D
var intake_shimmer_mesh: MeshInstance3D
var tail_shimmer_mesh: MeshInstance3D
var spark_mesh: MeshInstance3D
var spark_light: OmniLight3D
var bend_glow_light: OmniLight3D
var valve_wheel: Node3D
var fuel_bottle_liquid: MeshInstance3D
var ignition_led: MeshInstance3D
var ghost_tube_mesh: MeshInstance3D
var ghost_manifold_mesh: MeshInstance3D
var length_marker_mesh: MeshInstance3D
var lbl_stand: Label3D
var lbl_fuel: Label3D
var lbl_spark: Label3D
var lbl_intake_end: Label3D
var lbl_tail_end: Label3D

var _tube_metal_mat: ShaderMaterial
var _weld_dark_mat: StandardMaterial3D
var _boss_node: MeshInstance3D
var _plug_node: MeshInstance3D
var _fline_node: MeshInstance3D
var _wire_node: MeshInstance3D
var _cutaway_mat: ShaderMaterial
var _intake_flame_mat: ShaderMaterial
var _tail_flame_mat: ShaderMaterial
var _intake_shimmer_mat: ShaderMaterial
var _tail_shimmer_mat: ShaderMaterial
var flow_particles: FlowParticleSystem
var _lights_off: bool = false
var _last_sim_t: float = 0.0
var _cached_pts: Array[Vector3] = []
var _cached_radii: Array[float] = []
var _led_mat: StandardMaterial3D
var _valve_mat: StandardMaterial3D
var _ign_box_mat: StandardMaterial3D
var _wave_img: Image
var _wave_tex: ImageTexture
var _shimmer_allowed: bool = true
var _hovered_interact_id: String = ""
var _active_geo_sig: String = ""
var _intake_tip_pos: Vector3 = Vector3(0.24, 0.31, 0.0)
var _tail_tip_pos: Vector3 = Vector3(0.32, 0.08, 0.0)


func _ready() -> void:
	_init_materials()
	_build_base_and_cradle()
	_build_tube_assembly()
	_build_controls_and_ruler()
	apply_geometry(UTubeParams.MaterialType.STAINLESS_STEEL, 1.15, 0.62, 0.072)


func _init_materials() -> void:
	var metal_sh: Shader = load("res://shaders/metal_heat.gdshader")
	_tube_metal_mat = ShaderMaterial.new()
	_tube_metal_mat.shader = metal_sh
	_tube_metal_mat.set_shader_parameter("u_base_color", Color(0.68, 0.70, 0.73))
	_tube_metal_mat.set_shader_parameter("u_base_roughness", 0.28)

	_wave_img = Image.create_empty(UTubeParams.CELL_COUNT, 1, false, Image.FORMAT_RGB8)
	_wave_img.fill(Color(0.5, 0.0, 0.5))
	_wave_tex = ImageTexture.create_from_image(_wave_img)

	_cutaway_mat = ShaderMaterial.new()
	_cutaway_mat.shader = load("res://shaders/utube_cutaway.gdshader")
	_cutaway_mat.set_shader_parameter("u_wave_tex", _wave_tex)

	var flame_sh: Shader = load("res://shaders/pulse_flame.gdshader")
	_intake_flame_mat = ShaderMaterial.new()
	_intake_flame_mat.shader = flame_sh
	_tail_flame_mat = ShaderMaterial.new()
	_tail_flame_mat.shader = flame_sh

	var sh_sh: Shader = load("res://shaders/heat_shimmer.gdshader")
	_intake_shimmer_mat = ShaderMaterial.new()
	_intake_shimmer_mat.shader = sh_sh
	_tail_shimmer_mat = ShaderMaterial.new()
	_tail_shimmer_mat.shader = sh_sh


var _brushed_norm_tex: Texture2D = null
var _scratch_rough_tex: Texture2D = null


func _make_metal(col: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	if _brushed_norm_tex == null:
		_brushed_norm_tex = ProceduralTextures.make_brushed_metal_normal(128)
		_scratch_rough_tex = ProceduralTextures.make_scratch_roughness(256)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	if metallic > 0.35:
		m.normal_enabled = true
		m.normal_texture = _brushed_norm_tex
		m.normal_scale = 0.32
		m.roughness_texture = _scratch_rough_tex
	return m


func _build_base_and_cradle() -> void:
	var cast_iron: StandardMaterial3D = _make_metal(Color(0.14, 0.15, 0.17), 0.78, 0.48)
	var steel_br: StandardMaterial3D = _make_metal(Color(0.42, 0.44, 0.46), 0.88, 0.30)
	var brass_mat: StandardMaterial3D = _make_metal(Color(0.84, 0.64, 0.24), 0.94, 0.24)
	var rubber_mat: StandardMaterial3D = _make_metal(Color(0.08, 0.08, 0.09), 0.06, 0.88)
	_weld_dark_mat = _make_metal(Color(0.17, 0.18, 0.20), 0.88, 0.36)

	# Heavy rectangular steel testbed plate
	var plate: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(0.86, 0.020, 0.34)
	plate.mesh = pm
	plate.material_override = cast_iron
	plate.position = Vector3(0.06, 0.014, 0.0)
	add_child(plate)

	for sx: float in [-0.34, 0.46]:
		for sz: float in [-0.13, 0.13]:
			var foot: MeshInstance3D = MeshInstance3D.new()
			var fm: CylinderMesh = CylinderMesh.new()
			fm.top_radius = 0.018; fm.bottom_radius = 0.020; fm.height = 0.008
			foot.mesh = fm; foot.material_override = rubber_mat
			foot.position = Vector3(sx, 0.004, sz)
			add_child(foot)

	# Removable twin-rail steel cradle mount seated cleanly under lower tailpipe (zero exhaust blocking!)
	cradle_group = Node3D.new()
	cradle_group.name = "UTubeCradleMount"
	add_child(cradle_group)
	for cx: float in [-0.16, 0.02]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var pbm: BoxMesh = BoxMesh.new()
		pbm.size = Vector3(0.024, 0.090, 0.072)
		post.mesh = pbm; post.material_override = cast_iron
		post.position = Vector3(cx, 0.068, -0.020)
		cradle_group.add_child(post)

		var saddle: MeshInstance3D = MeshInstance3D.new()
		var sdm: BoxMesh = BoxMesh.new()
		sdm.size = Vector3(0.036, 0.016, 0.078)
		saddle.mesh = sdm; saddle.material_override = brass_mat
		saddle.position = Vector3(cx, 0.114, -0.004)
		cradle_group.add_child(saddle)

	var crossbar: MeshInstance3D = MeshInstance3D.new()
	var cbm: BoxMesh = BoxMesh.new()
	cbm.size = Vector3(0.22, 0.016, 0.022)
	crossbar.mesh = cbm; crossbar.material_override = steel_br
	crossbar.position = Vector3(-0.07, 0.056, -0.020)
	cradle_group.add_child(crossbar)

	# Broad raycast target for cradle / U-tube / manifold bench assembly
	var stand_body: StaticBody3D = StaticBody3D.new()
	stand_body.collision_layer = 2
	stand_body.collision_mask = 0
	stand_body.set_meta("interact_id", "stand_mount")
	stand_body.set_meta("prompt_ru", "Установить раму U-стенда / деталь")
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.76, 0.36, 0.24)
	col.shape = shape
	col.position = Vector3(0.05, 0.20, 0.0)
	stand_body.add_child(col)
	add_child(stand_body)


func _build_tube_assembly() -> void:
	tube_mesh = MeshInstance3D.new()
	tube_mesh.material_override = _tube_metal_mat
	add_child(tube_mesh)

	# Dynamic welded collars, bolted clamps, and inter-leg slotted steel gusset web (rebuilt with tube length!)
	tube_hardware_group = Node3D.new()
	add_child(tube_hardware_group)

	cutaway_ribbon_mesh = MeshInstance3D.new()
	cutaway_ribbon_mesh.material_override = _cutaway_mat
	cutaway_ribbon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cutaway_ribbon_mesh.visible = false
	add_child(cutaway_ribbon_mesh)
	flow_particles = FlowParticleSystem.new(9002)
	add_child(flow_particles)

	# Removable fuel injector + ceramic spark-plug manifold collar on upper intake/barrel neck (Part 3)
	manifold_group = Node3D.new()
	add_child(manifold_group)
	var brass_mat: StandardMaterial3D = _make_metal(Color(0.86, 0.66, 0.24), 0.94, 0.24)
	var copper_mat: StandardMaterial3D = _make_metal(Color(0.84, 0.46, 0.24), 0.92, 0.26)
	var ceramic_mat: StandardMaterial3D = StandardMaterial3D.new()
	ceramic_mat.albedo_color = Color(0.92, 0.90, 0.85)
	ceramic_mat.roughness = 0.28

	_boss_node = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.011; bm.bottom_radius = 0.014; bm.height = 0.032
	_boss_node.mesh = bm; _boss_node.material_override = brass_mat
	_boss_node.position = Vector3(-0.02, TUBE_CENTER_Y + LEG_OFFSET_Y + 0.044, 0.0)
	manifold_group.add_child(_boss_node)

	_plug_node = MeshInstance3D.new()
	var plm: CylinderMesh = CylinderMesh.new()
	plm.top_radius = 0.006; plm.bottom_radius = 0.008; plm.height = 0.034
	_plug_node.mesh = plm; _plug_node.material_override = ceramic_mat
	_plug_node.position = Vector3(-0.02, TUBE_CENTER_Y + LEG_OFFSET_Y + 0.070, 0.0)
	manifold_group.add_child(_plug_node)

	# Copper fuel line tucked neatly up to the upper chamber injector boss
	_fline_node = MeshInstance3D.new()
	var flm: CylinderMesh = CylinderMesh.new()
	flm.top_radius = 0.0038; flm.bottom_radius = 0.0038; flm.height = 0.27
	_fline_node.mesh = flm; _fline_node.material_override = copper_mat
	_fline_node.position = Vector3(-0.18, 0.19, -0.048)
	manifold_group.add_child(_fline_node)

	# Translucent amber assembly ghosts when parts are missing
	var g_mat: StandardMaterial3D = StandardMaterial3D.new()
	g_mat.albedo_color = Color(0.96, 0.68, 0.24, 0.18)
	g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g_mat.emission_enabled = true
	g_mat.emission = Color(0.96, 0.68, 0.22)
	g_mat.emission_energy_multiplier = 0.55
	g_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ghost_tube_mesh = MeshInstance3D.new()
	ghost_tube_mesh.material_override = g_mat
	ghost_tube_mesh.visible = false
	add_child(ghost_tube_mesh)

	ghost_manifold_mesh = MeshInstance3D.new()
	var gm: CylinderMesh = CylinderMesh.new()
	gm.top_radius = 0.015; gm.bottom_radius = 0.017; gm.height = 0.056
	ghost_manifold_mesh.mesh = gm; ghost_manifold_mesh.material_override = g_mat
	ghost_manifold_mesh.position = Vector3(-0.02, TUBE_CENTER_Y + LEG_OFFSET_Y + 0.056, 0.0)
	ghost_manifold_mesh.visible = false
	add_child(ghost_manifold_mesh)

	# Twin open-end exhaust flame plumes pointing RIGHT (+X) so crouching there shows BOTH jets!
	intake_flame_mesh = _make_plume_mesh(_intake_flame_mat, 0.028, 0.19)
	intake_flame_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	intake_flame_mesh.visible = false
	add_child(intake_flame_mesh)

	tail_flame_mesh = _make_plume_mesh(_tail_flame_mat, 0.036, 0.26)
	tail_flame_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	tail_flame_mesh.visible = false
	add_child(tail_flame_mesh)

	intake_shimmer_mesh = _make_plume_mesh(_intake_shimmer_mat, 0.046, 0.24)
	intake_shimmer_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	intake_shimmer_mesh.visible = false
	add_child(intake_shimmer_mesh)

	tail_shimmer_mesh = _make_plume_mesh(_tail_shimmer_mat, 0.056, 0.30)
	tail_shimmer_mesh.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	tail_shimmer_mesh.visible = false
	add_child(tail_shimmer_mesh)

	# Spark arc & bend thermal light
	var sp_mat: StandardMaterial3D = StandardMaterial3D.new()
	sp_mat.albedo_color = Color(0.55, 0.88, 1.0)
	sp_mat.emission_enabled = true; sp_mat.emission = Color(0.45, 0.84, 1.0); sp_mat.emission_energy_multiplier = 7.0
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mesh = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.012; sm.height = 0.024
	spark_mesh.mesh = sm; spark_mesh.material_override = sp_mat
	spark_mesh.position = Vector3(BEND_CENTER_X - 0.115, TUBE_CENTER_Y, 0.02)
	spark_mesh.visible = false
	add_child(spark_mesh)

	spark_light = OmniLight3D.new()
	spark_light.light_color = Color(0.46, 0.84, 1.0)
	spark_light.omni_range = 0.65; spark_light.light_energy = 0.0
	spark_light.position = Vector3(BEND_CENTER_X - 0.12, TUBE_CENTER_Y, 0.08)
	add_child(spark_light)

	bend_glow_light = OmniLight3D.new()
	bend_glow_light.light_color = Color(1.0, 0.44, 0.12)
	bend_glow_light.omni_range = 0.90; bend_glow_light.light_energy = 0.0
	bend_glow_light.position = Vector3(BEND_CENTER_X - 0.05, TUBE_CENTER_Y, 0.09)
	add_child(bend_glow_light)


func _build_controls_and_ruler() -> void:
	var brass_mat: StandardMaterial3D = _make_metal(Color(0.86, 0.66, 0.26), 0.94, 0.24)
	var copper_mat: StandardMaterial3D = _make_metal(Color(0.84, 0.48, 0.26), 0.94, 0.24)

	# Visual engraved brass-ticked length scale ruler directly beneath U-tube legs!
	var ruler_mat: StandardMaterial3D = StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/ruler_30cm.png"):
		ruler_mat.albedo_texture = load("res://assets/textures/ruler_30cm.png")
		ruler_mat.albedo_color = Color(0.96, 0.84, 0.56)
	else:
		ruler_mat.albedo_color = Color(0.86, 0.66, 0.26)
	ruler_mat.metallic = 0.72
	ruler_mat.roughness = 0.30
	var ruler: MeshInstance3D = MeshInstance3D.new()
	var rm: BoxMesh = BoxMesh.new()
	rm.size = Vector3(0.76, 0.008, 0.036)
	ruler.mesh = rm; ruler.material_override = ruler_mat
	ruler.position = Vector3(0.08, 0.028, 0.135)
	add_child(ruler)

	# Engraved tick bars marking 0.85 m, 1.15 m, and 1.55 m presets along the ruler
	var tick_mat: StandardMaterial3D = _make_metal(Color(0.14, 0.10, 0.06), 0.20, 0.70)
	for tx: float in [0.230, 0.283, 0.462]:
		var tk: MeshInstance3D = MeshInstance3D.new()
		var tkm: BoxMesh = BoxMesh.new()
		tkm.size = Vector3(0.004, 0.011, 0.040)
		tk.mesh = tkm; tk.material_override = tick_mat
		tk.position = Vector3(tx, 0.031, 0.135)
		add_child(tk)

	length_marker_mesh = MeshInstance3D.new()
	var mm: BoxMesh = BoxMesh.new()
	mm.size = Vector3(0.010, 0.022, 0.038)
	length_marker_mesh.mesh = mm
	length_marker_mesh.material_override = _make_metal(Color(0.95, 0.34, 0.18), 0.40, 0.36)
	length_marker_mesh.position = Vector3(0.28, 0.038, 0.135)
	add_child(length_marker_mesh)

	# Fuel bottle + valve block on front-left of baseplate
	var bottle_glass: StandardMaterial3D = StandardMaterial3D.new()
	bottle_glass.albedo_color = Color(0.82, 0.90, 0.92, 0.24)
	bottle_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bottle_glass.roughness = 0.06
	var bottle: MeshInstance3D = MeshInstance3D.new()
	var btm: CylinderMesh = CylinderMesh.new()
	btm.top_radius = 0.036; btm.bottom_radius = 0.036; btm.height = 0.125
	bottle.mesh = btm; bottle.material_override = bottle_glass
	bottle.position = Vector3(-0.44, 0.065, 0.11)
	bottle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bottle)

	var liq_mat: StandardMaterial3D = StandardMaterial3D.new()
	liq_mat.albedo_color = Color(0.84, 0.56, 0.18, 0.78)
	liq_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fuel_bottle_liquid = MeshInstance3D.new()
	var lm: CylinderMesh = CylinderMesh.new()
	lm.top_radius = 0.032; lm.bottom_radius = 0.032; lm.height = 0.092
	fuel_bottle_liquid.mesh = lm; fuel_bottle_liquid.material_override = liq_mat
	fuel_bottle_liquid.position = Vector3(-0.44, 0.052, 0.11)
	add_child(fuel_bottle_liquid)

	var v_block: MeshInstance3D = MeshInstance3D.new()
	var vbm: BoxMesh = BoxMesh.new()
	vbm.size = Vector3(0.038, 0.044, 0.034)
	v_block.mesh = vbm; v_block.material_override = brass_mat
	v_block.position = Vector3(-0.34, 0.060, 0.12)
	add_child(v_block)

	_valve_mat = _make_metal(Color(0.76, 0.16, 0.14), 0.42, 0.34)
	valve_wheel = Node3D.new()
	valve_wheel.position = Vector3(-0.34, 0.060, 0.165)
	add_child(valve_wheel)
	var vw_mesh: MeshInstance3D = MeshInstance3D.new()
	var vwt: TorusMesh = TorusMesh.new()
	vwt.inner_radius = 0.020; vwt.outer_radius = 0.029
	vw_mesh.mesh = vwt; vw_mesh.material_override = _valve_mat
	vw_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	valve_wheel.add_child(vw_mesh)
	for sp_ang: float in [0.0, 90.0]:
		var sp: MeshInstance3D = MeshInstance3D.new()
		var spm: BoxMesh = BoxMesh.new()
		spm.size = Vector3(0.048, 0.006, 0.006)
		sp.mesh = spm; sp.material_override = _valve_mat
		sp.rotation_degrees = Vector3(0.0, 0.0, sp_ang)
		valve_wheel.add_child(sp)

	var v_body: StaticBody3D = StaticBody3D.new()
	v_body.collision_layer = 2; v_body.collision_mask = 0
	v_body.set_meta("interact_id", "bump_throttle")
	v_body.set_meta("prompt_ru", "Повернуть вентиль топлива (+10 %)")
	var vc: CollisionShape3D = CollisionShape3D.new()
	var vs: SphereShape3D = SphereShape3D.new()
	vs.radius = 0.056
	vc.shape = vs; v_body.add_child(vc)
	valve_wheel.add_child(v_body)

	# Steel ignition controller box on front-center-left
	_ign_box_mat = _make_metal(Color(0.16, 0.18, 0.20), 0.72, 0.42)
	var ign_box: MeshInstance3D = MeshInstance3D.new()
	var ibm: BoxMesh = BoxMesh.new()
	ibm.size = Vector3(0.105, 0.058, 0.102)
	ign_box.mesh = ibm; ign_box.material_override = _ign_box_mat
	ign_box.position = Vector3(-0.22, 0.055, 0.165)
	add_child(ign_box)

	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.18, 0.22, 0.24)
	_led_mat.emission_enabled = true; _led_mat.emission = Color(0.25, 0.88, 1.0); _led_mat.emission_energy_multiplier = 0.0
	ignition_led = MeshInstance3D.new()
	var ldm: SphereMesh = SphereMesh.new()
	ldm.radius = 0.008; ldm.height = 0.016
	ignition_led.mesh = ldm; ignition_led.material_override = _led_mat
	ignition_led.position = Vector3(-0.22, 0.088, 0.19)
	add_child(ignition_led)

	var ign_body: StaticBody3D = StaticBody3D.new()
	ign_body.collision_layer = 2; ign_body.collision_mask = 0
	ign_body.set_meta("interact_id", "toggle_igniter")
	ign_body.set_meta("prompt_ru", "Вкл/выкл искру зажигания")
	var ic: CollisionShape3D = CollisionShape3D.new()
	var ishp: BoxShape3D = BoxShape3D.new()
	ishp.size = Vector3(0.13, 0.09, 0.13)
	ic.shape = ishp; ign_body.add_child(ic)
	ign_box.add_child(ign_body)

	# HV wire routed neatly behind the U-bend from ignition box to spark plug (ZERO obscuring of barrel/cutaway!)
	_wire_node = MeshInstance3D.new()
	var wm: CylinderMesh = CylinderMesh.new()
	wm.top_radius = 0.0028; wm.bottom_radius = 0.0028; wm.height = 1.0
	_wire_node.mesh = wm; _wire_node.material_override = _make_metal(Color(0.84, 0.18, 0.12), 0.18, 0.56)
	_wire_node.position = Vector3(-0.34, 0.22, -0.05)
	add_child(_wire_node)

	# Subtle copper supply bridge
	var br: MeshInstance3D = MeshInstance3D.new()
	var brm: CylinderMesh = CylinderMesh.new()
	brm.top_radius = 0.004; brm.bottom_radius = 0.004; brm.height = 0.10
	br.mesh = brm; br.material_override = copper_mat
	br.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	br.position = Vector3(-0.39, 0.060, 0.12)
	add_child(br)

	# Clean floating billboard callouts (only shown when needed or hovered!)
	lbl_stand = _make_floating_tag("Соберите U-стенд", Vector3(0.04, 0.42, 0.0), Color(0.98, 0.72, 0.28))
	lbl_fuel = _make_floating_tag("Топливо 0%", Vector3(-0.37, 0.175, 0.185), Color(0.98, 0.72, 0.28))
	lbl_spark = _make_floating_tag("Искра", Vector3(-0.22, 0.155, 0.190), Color(0.98, 0.72, 0.28))
	lbl_intake_end = _make_floating_tag("Впуск / обр. импульс", Vector3(0.28, 0.43, 0.0), Color(0.32, 0.88, 1.0))
	lbl_tail_end = _make_floating_tag("Выхлопная труба", Vector3(0.36, 0.06, 0.0), Color(0.98, 0.76, 0.32))


func _make_plume_mesh(mat: ShaderMaterial, radius: float, length: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = radius * 0.20
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 24
	cm.cap_top = false; cm.cap_bottom = false
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_floating_tag(txt: String, pos: Vector3, col: Color) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = txt
	l.font_size = 18
	l.pixel_size = 0.00090
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = col
	l.outline_modulate = Color(0.03, 0.04, 0.05, 0.95)
	l.outline_size = 6
	l.no_depth_test = true
	l.position = pos
	l.visible = false
	add_child(l)
	return l


func apply_geometry(mat_type: int, length_m: float, area_ratio: float, comb_diam_m: float) -> void:
	var sig: String = "%d_%.3f_%.3f_%.3f" % [mat_type, length_m, area_ratio, comb_diam_m]
	if sig == _active_geo_sig:
		return
	_active_geo_sig = sig

	var m_entry: Dictionary = UTubeParams.get_variant_entry(mat_type)
	var cr: Variant = m_entry.get("color_rgb", [0.38, 0.40, 0.44])
	if typeof(cr) == TYPE_ARRAY and (cr as Array).size() >= 3:
		_tube_metal_mat.set_shader_parameter("u_base_color", Color(float(cr[0]), float(cr[1]), float(cr[2])))
	_tube_metal_mat.set_shader_parameter("u_base_roughness", float(m_entry.get("roughness", 0.24)))

	# Build authentic Lockwood-Hiller silhouette (matching reference photo):
	#   s 0.00..0.06  flared intake bellmouth horn (+X upper, shorter leg!)
	#   s 0.06..0.14  straight intake neck + clamp/injector collar
	#   s 0.14..0.20  steep conical expansion shoulder -> barrel combustion chamber
	#   s 0.20..0.36  wide barrel-shaped combustion chamber on UPPER straight leg!
	#   s 0.36..0.44  smooth conical contraction shoulder -> narrow bend elbow
	#   s 0.44..0.60  tight sleek uniform-diameter 180 deg U-bend elbow (-X)
	#   s 0.60..1.00  long straight gently-flaring tailpipe extending past the intake (+X lower!)
	var half_l: float = length_m * VISUAL_SCALE * 0.5
	var bend_r: float = LEG_OFFSET_Y
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var r_tail: float = 0.025
	var r_in: float = clampf(r_tail * sqrt(clampf(area_ratio, 0.36, 1.05)) * 0.90, 0.015, 0.025)
	var r_bend: float = clampf(r_tail * 0.84, 0.019, 0.024)
	var r_comb: float = clampf(comb_diam_m * 0.58, 0.036, 0.052)

	var leg_in_len: float = maxf(0.30, half_l * 0.86)
	var leg_tail_len: float = maxf(0.46, half_l * 1.24)
	var chamber_center_x: float = BEND_CENTER_X + leg_in_len * 0.46
	var chamber_half_len: float = maxf(0.068, leg_in_len * 0.22)
	var collar_x: float = minf(BEND_CENTER_X + leg_in_len - 0.052, chamber_center_x + chamber_half_len + 0.034)

	var samples: int = 64
	for i: int in range(samples + 1):
		var s: float = float(i) / float(samples)
		var pos: Vector3 = Vector3.ZERO
		if s < 0.44:
			var t_in: float = s / 0.44
			pos = Vector3(BEND_CENTER_X + lerpf(leg_in_len, 0.0, t_in), TUBE_CENTER_Y + bend_r, 0.0)
		elif s <= 0.60:
			var t_b: float = (s - 0.44) / 0.16
			var ang: float = lerpf(PI * 0.5, PI * 1.5, t_b)
			pos = Vector3(BEND_CENTER_X + cos(ang) * bend_r, TUBE_CENTER_Y + sin(ang) * bend_r, 0.0)
		else:
			var t_tl: float = (s - 0.60) / 0.40
			pos = Vector3(BEND_CENTER_X + lerpf(0.0, leg_tail_len, t_tl), TUBE_CENTER_Y - bend_r, 0.0)
		pts.append(pos)

		var rad: float = r_tail
		if s < 0.055:
			# Flared intake bellmouth horn
			var fb: float = 1.0 - (s / 0.055)
			rad = r_in + (r_in * 0.44) * fb * fb
		elif s < 0.14:
			rad = r_in
		elif s < 0.20:
			var a1: float = (s - 0.14) / 0.06
			rad = lerpf(r_in, r_comb, a1 * a1 * (3.0 - 2.0 * a1))
		elif s < 0.35:
			rad = r_comb
		elif s < 0.43:
			var a2: float = (s - 0.35) / 0.08
			rad = lerpf(r_comb, r_bend, a2 * a2 * (3.0 - 2.0 * a2))
		elif s <= 0.60:
			rad = r_bend
		elif s < 0.94:
			var a3: float = (s - 0.60) / 0.34
			rad = lerpf(r_bend, r_tail * 1.12, a3)
		else:
			# Thickened exhaust nozzle rim band
			var a4: float = (s - 0.94) / 0.06
			rad = r_tail * (1.12 + 0.07 * sin(a4 * PI * 0.7))
		radii.append(rad)

	_cached_pts = pts.duplicate()
	_cached_radii = radii.duplicate()
	var built_tube: ArrayMesh = _build_swept_utube_mesh(pts, radii, 36, 0.0032)
	tube_mesh.mesh = built_tube
	ghost_tube_mesh.mesh = built_tube

	cutaway_ribbon_mesh.mesh = _build_cutaway_ribbon_mesh(pts, radii)

	# Rebuild welded collars, bolted intake strap, and signature inter-leg gusset web!
	for ch: Node in tube_hardware_group.get_children():
		ch.queue_free()

	# Welded circumferential seam bands around combustor barrel, bend transition & tailpipe (using _tube_metal_mat so cutaway slices them cleanly!)
	var band_specs: Array[Dictionary] = [
		{"x": collar_x, "y": TUBE_CENTER_Y + bend_r, "r": r_in + 0.0045, "w": 0.016},
		{"x": chamber_center_x + chamber_half_len * 0.92, "y": TUBE_CENTER_Y + bend_r, "r": r_comb + 0.0025, "w": 0.010},
		{"x": chamber_center_x - chamber_half_len * 0.92, "y": TUBE_CENTER_Y + bend_r, "r": r_comb + 0.0025, "w": 0.010},
		{"x": BEND_CENTER_X + 0.028, "y": TUBE_CENTER_Y - bend_r, "r": r_bend + 0.0035, "w": 0.016},
		{"x": BEND_CENTER_X + leg_tail_len * 0.46, "y": TUBE_CENTER_Y - bend_r, "r": lerpf(r_bend, r_tail * 1.12, 0.46) + 0.0030, "w": 0.014},
		{"x": BEND_CENTER_X + leg_tail_len * 0.88, "y": TUBE_CENTER_Y - bend_r, "r": r_tail * 1.12 + 0.0035, "w": 0.022},
	]
	for bs: Dictionary in band_specs:
		var ring: MeshInstance3D = MeshInstance3D.new()
		var rm: CylinderMesh = CylinderMesh.new()
		rm.top_radius = float(bs["r"]); rm.bottom_radius = float(bs["r"]); rm.height = float(bs["w"]); rm.radial_segments = 32
		ring.mesh = rm; ring.material_override = _tube_metal_mat
		ring.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		ring.position = Vector3(float(bs["x"]), float(bs["y"]), 0.0)
		tube_hardware_group.add_child(ring)

	# Sleek inter-leg welded steel strap gusset recessed cleanly behind the XY cutaway plane
	var gusset: MeshInstance3D = MeshInstance3D.new()
	var gm_box: BoxMesh = BoxMesh.new()
	var gus_w: float = maxf(0.082, chamber_half_len * 1.15)
	var gus_h: float = maxf(0.056, bend_r * 2.0 - r_comb * 0.88 - r_tail * 0.80)
	gm_box.size = Vector3(gus_w, gus_h, 0.008)
	gusset.mesh = gm_box; gusset.material_override = _weld_dark_mat
	gusset.position = Vector3(chamber_center_x + 0.025, TUBE_CENTER_Y - 0.006, -0.012)
	tube_hardware_group.add_child(gusset)

	# Twin sleek side stiffening flange ribs along the gusset web
	for rx_off: float in [-gus_w * 0.38, gus_w * 0.38]:
		var rib: MeshInstance3D = MeshInstance3D.new()
		var rbm: BoxMesh = BoxMesh.new()
		rbm.size = Vector3(0.009, gus_h + 0.018, 0.016)
		rib.mesh = rbm; rib.material_override = _weld_dark_mat
		rib.position = Vector3(chamber_center_x + 0.025 + rx_off, TUBE_CENTER_Y - 0.006, -0.012)
		tube_hardware_group.add_child(rib)

	# Side mounting tab & bolt bosses on intake clamp collar (iconic detail from reference!)
	var clamp_ear: MeshInstance3D = MeshInstance3D.new()
	var cem: BoxMesh = BoxMesh.new()
	cem.size = Vector3(0.018, 0.016, 0.036)
	clamp_ear.mesh = cem; clamp_ear.material_override = _weld_dark_mat
	clamp_ear.position = Vector3(collar_x, TUBE_CENTER_Y + bend_r - r_in - 0.008, -0.006)
	tube_hardware_group.add_child(clamp_ear)

	# Reposition fuel injector, spark plug & routed rear lines (ZERO cables blocking the front silhouette/cutaway!)
	var inj_pos: Vector3 = Vector3(collar_x - 0.006, TUBE_CENTER_Y + bend_r + r_in + 0.016, -0.004)
	if _boss_node != null:
		_boss_node.position = inj_pos
	if _plug_node != null:
		_plug_node.position = inj_pos + Vector3(0.0, 0.026, 0.0)
	if ghost_manifold_mesh != null:
		ghost_manifold_mesh.position = inj_pos + Vector3(0.0, 0.012, 0.0)
	if spark_mesh != null:
		spark_mesh.position = Vector3(chamber_center_x, TUBE_CENTER_Y + bend_r, 0.018)
	if spark_light != null:
		spark_light.position = Vector3(chamber_center_x, TUBE_CENTER_Y + bend_r, 0.085)
	if bend_glow_light != null:
		bend_glow_light.position = Vector3(chamber_center_x - 0.04, TUBE_CENTER_Y + bend_r * 0.5, 0.09)
	if _fline_node != null:
		_position_strut(_fline_node, Vector3(-0.34, 0.072, -0.045), inj_pos + Vector3(-0.022, -0.012, -0.045))
	if _wire_node != null:
		var rear_post: Vector3 = Vector3(BEND_CENTER_X - 0.135, 0.068, -0.065)
		_position_strut(_wire_node, rear_post, inj_pos + Vector3(0.0, 0.036, -0.010))
		var loom: MeshInstance3D = MeshInstance3D.new()
		var lm_box: CylinderMesh = CylinderMesh.new()
		lm_box.top_radius = 0.0028; lm_box.bottom_radius = 0.0028; lm_box.height = 1.0
		loom.mesh = lm_box; loom.material_override = _wire_node.material_override
		_position_strut(loom, Vector3(-0.26, 0.064, 0.145), rear_post)
		tube_hardware_group.add_child(loom)

	_intake_tip_pos = pts[0]
	_tail_tip_pos = pts[pts.size() - 1]
	intake_flame_mesh.position = _intake_tip_pos + Vector3(0.106, 0.0, 0.0)
	tail_flame_mesh.position = _tail_tip_pos + Vector3(0.132, 0.0, 0.0)
	intake_shimmer_mesh.position = _intake_tip_pos + Vector3(0.128, 0.0, 0.0)
	tail_shimmer_mesh.position = _tail_tip_pos + Vector3(0.155, 0.0, 0.0)
	length_marker_mesh.position.x = clampf(_tail_tip_pos.x, -0.25, 0.45)
	lbl_intake_end.position = _intake_tip_pos + Vector3(0.075, 0.072, 0.02)
	lbl_tail_end.position = _tail_tip_pos + Vector3(0.025, -0.068, 0.02)


func set_lights_off(off: bool) -> void:
	_lights_off = off


func set_particle_density(preset: int) -> void:
	if flow_particles != null:
		flow_particles.set_quality_preset(preset)


func reset_particles() -> void:
	if flow_particles != null:
		flow_particles.reset()


func update_from_state(s: UTubeState, cutaway_enabled: bool) -> void:
	apply_geometry(s.material_type, s.total_length_m, s.area_ratio, s.comb_diameter_m)

	cradle_group.visible = s.stand_installed
	tube_mesh.visible = s.tube_installed
	tube_hardware_group.visible = s.tube_installed
	manifold_group.visible = s.manifold_installed
	ghost_tube_mesh.visible = not s.tube_installed
	ghost_manifold_mesh.visible = s.tube_installed and not s.manifold_installed

	var cut_val: float = 1.0 if cutaway_enabled else 0.0
	_tube_metal_mat.set_shader_parameter("u_heat_norm", clampf(s.wall_heat_norm, 0.0, 1.0))
	_tube_metal_mat.set_shader_parameter("u_soot_level", clampf(s.soot_level, 0.0, 1.0))
	_tube_metal_mat.set_shader_parameter("u_cutaway", cut_val)

	# Upload live 1D standing-wave profile into 20x1 RGB ImageTexture
	if cutaway_enabled and s.tube_installed:
		for i: int in range(UTubeParams.CELL_COUNT):
			var rp: float = clampf(0.5 + 0.5 * s.p_profile[i], 0.0, 1.0)
			var gt: float = clampf(s.t_profile[i], 0.0, 1.0)
			var bu: float = clampf(0.5 + 0.5 * s.u_profile[i], 0.0, 1.0)
			_wave_img.set_pixel(i, 0, Color(rp, gt, bu))
		_wave_tex.update(_wave_img)
	var dt_vis: float = clampf(s.time_s - _last_sim_t, 0.0, 0.05)
	_last_sim_t = s.time_s
	var l_off_f: float = 1.0 if _lights_off else 0.0
	var show_cut: bool = cutaway_enabled and s.tube_installed
	cutaway_ribbon_mesh.visible = show_cut
	_cutaway_mat.set_shader_parameter("u_active", cut_val)
	_cutaway_mat.set_shader_parameter("u_wave_phase", s.wave_travel_phase_rad)
	_cutaway_mat.set_shader_parameter("u_combustion_intensity", s.combustion_intensity)
	_cutaway_mat.set_shader_parameter("u_lights_off", l_off_f)
	if flow_particles != null:
		flow_particles.visible = show_cut
		if show_cut:
			flow_particles.update_level2(dt_vis if dt_vis > 0.0 else 0.016, s.u_profile, s.t_profile, s.p_profile, s.mass_flow_kg_s, s.running, _cached_pts, _cached_radii, _lights_off)

	# Twin open-end exhaust plumes driven by real PDE velocities (u_in < 0 discharges rearward, u_tail > 0 discharges rearward!)
	var active_jet: bool = s.running and s.assembly_complete and not s.overheated and not s.overpressured
	var in_jet: float = clampf(maxf(0.0, -s.u_intake_m_s) / 28.0, 0.0, 1.2)
	var tl_jet: float = clampf(maxf(0.0, s.u_tail_m_s) / 28.0, 0.0, 1.2)
	intake_flame_mesh.visible = active_jet and in_jet > 0.04
	tail_flame_mesh.visible = active_jet and tl_jet > 0.04
	intake_shimmer_mesh.visible = _shimmer_allowed and active_jet and in_jet > 0.08
	tail_shimmer_mesh.visible = _shimmer_allowed and active_jet and tl_jet > 0.08

	if active_jet:
		var intens: float = clampf(s.combustion_intensity * 1.05, 0.0, 1.15)
		var th_comp: Dictionary = ThermoOptics.compute_flame_components(s.bend_temp_k, s.equivalence_ratio, s.combustion_intensity)
		var th_col: Color = th_comp["thermal_color"]
		var ch_col: Color = th_comp["chemi_color"]
		var shock_f: float = 1.0 if s.show_shock_diamonds else 0.0
		for pair: Array in [[_intake_flame_mat, maxf(0.25, in_jet), in_jet], [_tail_flame_mat, maxf(0.30, tl_jet), tl_jet]]:
			var fm: ShaderMaterial = pair[0]
			var sc: float = float(pair[1])
			var vn: float = float(pair[2])
			fm.set_shader_parameter("u_is_exhaust", 1.0)
			fm.set_shader_parameter("u_intensity", intens * sc)
			fm.set_shader_parameter("u_phase", s.cycle_phase_rad)
			fm.set_shader_parameter("u_velocity_norm", vn)
			fm.set_shader_parameter("u_phi", clampf(s.equivalence_ratio, 0.0, 4.0))
			fm.set_shader_parameter("u_thermal_lum", s.flame_thermal_lum)
			fm.set_shader_parameter("u_chemi_lum", s.flame_chemi_lum)
			fm.set_shader_parameter("u_thermal_color", th_col)
			fm.set_shader_parameter("u_chemi_color", ch_col)
			fm.set_shader_parameter("u_lights_off", l_off_f)
			fm.set_shader_parameter("u_soot", s.soot_level)
			fm.set_shader_parameter("u_spark", s.spark_flash)
			fm.set_shader_parameter("u_show_shock_diamonds", shock_f)

		_intake_shimmer_mat.set_shader_parameter("u_strength", s.shimmer_strength * clampf(in_jet, 0.0, 1.0))
		_intake_shimmer_mat.set_shader_parameter("u_phase", s.cycle_phase_rad)
		_intake_shimmer_mat.set_shader_parameter("u_time", s.time_s)
		_tail_shimmer_mat.set_shader_parameter("u_strength", s.shimmer_strength * clampf(tl_jet, 0.0, 1.0))
		_tail_shimmer_mat.set_shader_parameter("u_phase", s.cycle_phase_rad)
		_tail_shimmer_mat.set_shader_parameter("u_time", s.time_s)

		intake_flame_mesh.scale = Vector3(0.85 + 0.30 * in_jet, 0.65 + 0.65 * in_jet, 0.85 + 0.30 * in_jet)
		tail_flame_mesh.scale = Vector3(0.90 + 0.30 * tl_jet, 0.70 + 0.70 * tl_jet, 0.90 + 0.30 * tl_jet)
		bend_glow_light.light_color = Color(s.flame_color_r, s.flame_color_g, s.flame_color_b)
		var dark_gain: float = 1.35 if _lights_off else 0.38
		bend_glow_light.light_energy = clampf(s.flame_luminance * 0.25 * dark_gain + maxf(0.0, s.wall_heat_norm - 0.35) * 0.85, 0.0, 1.45)
	else:
		bend_glow_light.light_energy = lerpf(bend_glow_light.light_energy, 0.0, 0.15)

	spark_mesh.visible = s.spark_flash > 0.15 and s.assembly_complete and not s.overheated
	spark_light.light_energy = s.spark_flash * 0.70 if spark_mesh.visible else 0.0

	valve_wheel.rotation_degrees = Vector3(0.0, 0.0, -s.throttle * 270.0)
	fuel_bottle_liquid.scale = Vector3(1.0, maxf(0.02, s.fuel_level_frac), 1.0)
	fuel_bottle_liquid.position.y = 0.015 + 0.044 * maxf(0.02, s.fuel_level_frac)

	if s.igniter_active and s.assembly_complete and not s.overheated:
		_led_mat.emission = Color(0.25, 0.88, 1.0); _led_mat.emission_energy_multiplier = 3.6
	elif s.failed:
		_led_mat.emission = Color(1.0, 0.22, 0.14); _led_mat.emission_energy_multiplier = 2.8
	else:
		_led_mat.emission_energy_multiplier = 0.0

	# Guided pulsing highlights & clean floating billboard tags
	var pulse_h: float = 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.006)
	var need_asm: bool = not s.assembly_complete
	var need_fuel: bool = s.assembly_complete and not s.ignited and s.throttle < 0.18 and not s.overheated
	var need_spark: bool = s.assembly_complete and not s.ignited and s.throttle >= 0.18 and not s.overheated
	var hov_stand: bool = _hovered_interact_id == "stand_mount"
	var hov_fuel: bool = _hovered_interact_id == "bump_throttle"
	var hov_spark: bool = _hovered_interact_id == "toggle_igniter"

	lbl_stand.visible = need_asm or hov_stand
	lbl_fuel.visible = need_fuel or hov_fuel
	lbl_fuel.text = "Топливо %.0f%%" % (s.throttle * 100.0)
	lbl_spark.visible = need_spark or hov_spark
	lbl_spark.text = "Искра ВКЛ" if s.igniter_active else "Искра"
	lbl_intake_end.visible = cutaway_enabled and s.tube_installed
	lbl_tail_end.visible = cutaway_enabled and s.tube_installed

	_valve_mat.emission_enabled = need_fuel or hov_fuel
	_valve_mat.emission = Color(0.98, 0.62, 0.18)
	_valve_mat.emission_energy_multiplier = (0.75 if hov_fuel else 0.48 * pulse_h) if (need_fuel or hov_fuel) else 0.0
	_ign_box_mat.emission_enabled = need_spark or hov_spark
	_ign_box_mat.emission = Color(0.32, 0.84, 1.0) if s.igniter_active else Color(0.98, 0.68, 0.22)
	_ign_box_mat.emission_energy_multiplier = (0.62 if hov_spark else 0.36 * pulse_h) if (need_spark or hov_spark) else 0.0


func set_hovered_interact(interact_id: String) -> void:
	_hovered_interact_id = interact_id


func set_shimmer_enabled(enabled: bool) -> void:
	_shimmer_allowed = enabled
	if not enabled:
		if intake_shimmer_mesh != null: intake_shimmer_mesh.visible = false
		if tail_shimmer_mesh != null: tail_shimmer_mesh.visible = false


static func _position_strut(node: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var diff: Vector3 = b - a
	var dist: float = diff.length()
	if dist < 0.001:
		return
	node.position = (a + b) * 0.5
	var up: Vector3 = diff / dist
	var ref: Vector3 = Vector3.FORWARD if absf(up.z) < 0.92 else Vector3.RIGHT
	var right: Vector3 = up.cross(ref).normalized()
	var fwd: Vector3 = right.cross(up).normalized()
	node.basis = Basis(right, up, fwd)
	node.scale = Vector3(1.0, dist, 1.0)


static func _build_swept_utube_mesh(pts: Array[Vector3], radii: Array[float], segs: int, wall_t: float = 0.0) -> ArrayMesh:
	# Sweeps a smooth double-walled metal tube along the XY centerline using Godot CW outward winding.
	# When wall_t > 0, adds rolled open-end rim caps and an inner hollow bore sleeve!
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_pts: int = pts.size()
	for i: int in range(n_pts - 1):
		var t0: Vector3 = (pts[mini(i + 1, n_pts - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var t1: Vector3 = (pts[mini(i + 2, n_pts - 1)] - pts[i]).normalized()
		var side0: Vector3 = Vector3(-t0.y, t0.x, 0.0).normalized()
		var side1: Vector3 = Vector3(-t1.y, t1.x, 0.0).normalized()
		var r0: float = radii[i]
		var r1: float = radii[i + 1]
		var u0: float = float(i) / float(n_pts - 1)
		var u1: float = float(i + 1) / float(n_pts - 1)

		for s: int in range(segs):
			var a0: float = float(s) / float(segs) * TAU
			var a1: float = float(s + 1) / float(segs) * TAU
			var v0: float = float(s) / float(segs)
			var v1: float = float(s + 1) / float(segs)
			var d00: Vector3 = side0 * cos(a0) + Vector3.BACK * sin(a0)
			var d10: Vector3 = side1 * cos(a0) + Vector3.BACK * sin(a0)
			var d01: Vector3 = side0 * cos(a1) + Vector3.BACK * sin(a1)
			var d11: Vector3 = side1 * cos(a1) + Vector3.BACK * sin(a1)
			var c00: Vector3 = pts[i] + d00 * r0
			var c10: Vector3 = pts[i + 1] + d10 * r1
			var c01: Vector3 = pts[i] + d01 * r0
			var c11: Vector3 = pts[i + 1] + d11 * r1
			st.set_uv(Vector2(u0, v0)); st.add_vertex(c00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(c10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(c11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(c00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(c11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(c01)

			# Inner hollow wall (opposite winding) for real cutaway & open-end thickness!
			if wall_t > 0.0:
				var ri0: float = maxf(0.004, r0 - wall_t)
				var ri1: float = maxf(0.004, r1 - wall_t)
				var k00: Vector3 = pts[i] + d00 * ri0
				var k10: Vector3 = pts[i + 1] + d10 * ri1
				var k01: Vector3 = pts[i] + d01 * ri0
				var k11: Vector3 = pts[i + 1] + d11 * ri1
				st.set_uv(Vector2(u0, v0)); st.add_vertex(k00)
				st.set_uv(Vector2(u1, v1)); st.add_vertex(k11)
				st.set_uv(Vector2(u1, v0)); st.add_vertex(k10)
				st.set_uv(Vector2(u0, v0)); st.add_vertex(k00)
				st.set_uv(Vector2(u0, v1)); st.add_vertex(k01)
				st.set_uv(Vector2(u1, v1)); st.add_vertex(k11)

	# Rolled lip annulus caps on both open ends so looking straight into nozzles shows genuine wall thickness
	if wall_t > 0.0:
		for end_idx: int in [0, n_pts - 1]:
			var te: Vector3 = (pts[1] - pts[0]).normalized() if end_idx == 0 else (pts[n_pts - 1] - pts[n_pts - 2]).normalized()
			var se: Vector3 = Vector3(-te.y, te.x, 0.0).normalized()
			var ro: float = radii[end_idx]
			var ri: float = maxf(0.004, ro - wall_t)
			for s: int in range(segs):
				var a0: float = float(s) / float(segs) * TAU
				var a1: float = float(s + 1) / float(segs) * TAU
				var dir0: Vector3 = se * cos(a0) + Vector3.BACK * sin(a0)
				var dir1: Vector3 = se * cos(a1) + Vector3.BACK * sin(a1)
				var o0: Vector3 = pts[end_idx] + dir0 * ro
				var o1: Vector3 = pts[end_idx] + dir1 * ro
				var i0: Vector3 = pts[end_idx] + dir0 * ri
				var i1: Vector3 = pts[end_idx] + dir1 * ri
				if end_idx == 0:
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


static func _build_cutaway_ribbon_mesh(pts: Array[Vector3], radii: Array[float]) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_pts: int = pts.size()
	for i: int in range(n_pts - 1):
		var t0: Vector3 = (pts[mini(i + 1, n_pts - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var t1: Vector3 = (pts[mini(i + 2, n_pts - 1)] - pts[i]).normalized()
		var n0: Vector3 = Vector3(-t0.y, t0.x, 0.0).normalized() * maxf(0.006, radii[i] - 0.0045)
		var n1: Vector3 = Vector3(-t1.y, t1.x, 0.0).normalized() * maxf(0.006, radii[i + 1] - 0.0045)
		var u0: float = float(i) / float(n_pts - 1)
		var u1: float = float(i + 1) / float(n_pts - 1)
		var p00: Vector3 = pts[i] - n0 + Vector3(0.0, 0.0, 0.002)
		var p01: Vector3 = pts[i] + n0 + Vector3(0.0, 0.0, 0.002)
		var p10: Vector3 = pts[i + 1] - n1 + Vector3(0.0, 0.0, 0.002)
		var p11: Vector3 = pts[i + 1] + n1 + Vector3(0.0, 0.0, 0.002)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()
