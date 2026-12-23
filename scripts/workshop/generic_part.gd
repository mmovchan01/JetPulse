class_name GenericPart
extends RigidBody3D

## Single generic Stage 0 workshop part that supports highlight, pickup, rotation,
## safe drop, snap into the bench socket, detach, and orbital inspection.

@export var part_id: String = "stage0_module"
@export var display_name_ru: String = "Тестовый модуль (этап 0)"

var home_position: Vector3 = Vector3.ZERO
var home_rotation: Vector3 = Vector3.ZERO
var is_held: bool = false
var is_snapped: bool = false
var is_highlighted: bool = false

var _body_mat: StandardMaterial3D
var _band_mat: StandardMaterial3D
var _base_albedo: Color = Color(0.58, 0.62, 0.66)
var _base_band: Color = Color(0.86, 0.48, 0.16)
var _marker_mesh: MeshInstance3D


func setup(start_pos: Vector3) -> void:
	home_position = start_pos
	global_position = start_pos
	mass = 0.65
	set_meta("part_id", part_id)
	set_meta("prompt_ru", "Взять: " + display_name_ru)

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = _base_albedo
	_body_mat.metallic = 0.72
	_body_mat.roughness = 0.36
	_body_mat.emission_enabled = true
	_body_mat.emission = Color(1.0, 0.76, 0.34)
	_body_mat.emission_energy_multiplier = 0.0

	_band_mat = StandardMaterial3D.new()
	_band_mat.albedo_color = _base_band
	_band_mat.metallic = 0.35
	_band_mat.roughness = 0.42

	# Main cylindrical housing (greybox prototype test module)
	var body_mi: MeshInstance3D = MeshInstance3D.new()
	var body_cyl: CylinderMesh = CylinderMesh.new()
	body_cyl.top_radius = 0.068
	body_cyl.bottom_radius = 0.072
	body_cyl.height = 0.165
	body_cyl.radial_segments = 28
	body_mi.mesh = body_cyl
	body_mi.material_override = _body_mat
	add_child(body_mi)

	# Upper flange ring
	var flange_mi: MeshInstance3D = MeshInstance3D.new()
	var flange_cyl: CylinderMesh = CylinderMesh.new()
	flange_cyl.top_radius = 0.082
	flange_cyl.bottom_radius = 0.082
	flange_cyl.height = 0.022
	flange_mi.mesh = flange_cyl
	flange_mi.position = Vector3(0.0, 0.068, 0.0)
	flange_mi.material_override = _body_mat
	add_child(flange_mi)

	# Orientation key stripe so rotation and orbit inspection read clearly
	_marker_mesh = MeshInstance3D.new()
	var stripe: BoxMesh = BoxMesh.new()
	stripe.size = Vector3(0.028, 0.11, 0.022)
	_marker_mesh.mesh = stripe
	_marker_mesh.position = Vector3(0.0, 0.0, 0.068)
	_marker_mesh.material_override = _band_mat
	add_child(_marker_mesh)

	# Top recessed cap indicating hollow/socket orientation
	var cap_mi: MeshInstance3D = MeshInstance3D.new()
	var cap_torus: TorusMesh = TorusMesh.new()
	cap_torus.inner_radius = 0.036
	cap_torus.outer_radius = 0.056
	cap_mi.mesh = cap_torus
	cap_mi.position = Vector3(0.0, 0.086, 0.0)
	cap_mi.material_override = _band_mat
	add_child(cap_mi)

	# Simple cylinder collision shape
	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: CylinderShape3D = CylinderShape3D.new()
	sh.radius = 0.078
	sh.height = 0.175
	col.shape = sh
	add_child(col)


func set_highlighted(active: bool) -> void:
	if is_highlighted == active or _body_mat == null:
		return
	is_highlighted = active
	_body_mat.emission_energy_multiplier = 0.42 if active else 0.0


func set_held(held: bool) -> void:
	is_held = held
	if held:
		is_snapped = false
	freeze = held or is_snapped
	collision_layer = 0 if held else 1
	collision_mask = 0 if held else 1
	if held:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		set_highlighted(false)


func snap_to_socket(socket_global_pos: Vector3, yaw_rad: float) -> void:
	is_held = false
	is_snapped = true
	freeze = true
	collision_layer = 1
	collision_mask = 1
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = socket_global_pos + Vector3(0.0, 0.088, 0.0)
	rotation = Vector3(0.0, yaw_rad, 0.0)
	set_meta("prompt_ru", "Снять с гнезда: " + display_name_ru)


func release_from_socket() -> void:
	is_snapped = false
	set_meta("prompt_ru", "Взять: " + display_name_ru)


func reset_home() -> void:
	is_snapped = false
	is_held = false
	freeze = false
	collision_layer = 1
	collision_mask = 1
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = home_position
	rotation = home_rotation
	set_meta("prompt_ru", "Взять: " + display_name_ru)
	set_highlighted(false)
