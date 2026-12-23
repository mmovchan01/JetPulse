class_name LoosePart
extends RigidBody3D

## Physical loose workshop part (vessel or lid/neck) with hover highlight, pickup,
## rotation, safe drop, and snap/install onto the test stand.

@export var part_id: String = ""
@export var display_name_ru: String = "Деталь"
@export var role: String = "lid" # "lid" | "vessel" | "stand"
@export var preset_id: int = 0

var home_position: Vector3 = Vector3.ZERO
var home_rotation: Vector3 = Vector3.ZERO
var is_held: bool = false
var is_highlighted: bool = false
var _mat_copy: StandardMaterial3D = null


func setup(id: String, name_ru: String, part_role: String, preset: int, mesh: Mesh, mat: StandardMaterial3D, pos: Vector3) -> void:
	part_id = id
	display_name_ru = name_ru
	role = part_role
	preset_id = preset
	home_position = pos
	position = pos
	mass = 0.25 if part_role == "lid" else 0.45
	set_meta("part_id", id)
	set_meta("prompt_ru", "Взять: " + name_ru)

	_mat_copy = mat.duplicate() as StandardMaterial3D
	_mat_copy.emission_enabled = true
	_mat_copy.emission = Color(1.0, 0.78, 0.36)
	_mat_copy.emission_energy_multiplier = 0.0

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat_copy
	add_child(mi)

	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: CylinderShape3D = CylinderShape3D.new()
	sh.radius = 0.052 if part_role == "lid" else 0.058
	sh.height = 0.048 if part_role == "lid" else 0.14
	col.shape = sh
	add_child(col)


func set_highlighted(active: bool) -> void:
	if is_highlighted == active or _mat_copy == null:
		return
	is_highlighted = active
	_mat_copy.emission_energy_multiplier = 0.45 if active else 0.0


func set_held(held: bool) -> void:
	is_held = held
	freeze = held
	collision_layer = 0 if held else 1
	collision_mask = 0 if held else 1
	if held:
		set_highlighted(false)


func reset_home() -> void:
	set_held(false)
	set_highlighted(false)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = home_position
	rotation = home_rotation
