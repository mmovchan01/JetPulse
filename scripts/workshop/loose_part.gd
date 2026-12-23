class_name LoosePart
extends RigidBody3D

## Physical loose workshop part (vessel or lid/neck) with hover highlight, pickup,
## rotation, safe drop, and snap/install onto the test stand.
## Frozen cleanly on its bench home spot until picked up — zero physics micro-jitter!

@export var part_id: String = ""
@export var display_name_ru: String = "Деталь"
@export var role: String = "lid" # "lid" | "vessel" | "stand"
@export var preset_id: int = 0

var home_position: Vector3 = Vector3.ZERO
var home_rotation: Vector3 = Vector3.ZERO
var col_height_val: float = 0.044
var is_held: bool = false
var is_highlighted: bool = false
var _mat_copy: StandardMaterial3D = null
var _home_ring: MeshInstance3D = null


func setup(id: String, name_ru: String, part_role: String, preset: int, mesh: Mesh, mat: StandardMaterial3D, pos: Vector3, col_height: float = -1.0) -> void:
	part_id = id
	display_name_ru = name_ru
	role = part_role
	preset_id = preset
	home_position = pos
	position = pos
	col_height_val = col_height if col_height > 0.0 else (0.044 if part_role == "lid" else 0.14)
	mass = 0.25 if part_role == "lid" else 0.45
	linear_damp = 4.0
	angular_damp = 6.0
	can_sleep = true
	var pmat: PhysicsMaterial = PhysicsMaterial.new()
	pmat.bounce = 0.0
	pmat.friction = 0.92
	physics_material_override = pmat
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
	sh.radius = 0.050 if part_role == "lid" else 0.056
	if col_height > 0.0:
		sh.height = col_height
	else:
		sh.height = 0.044 if part_role == "lid" else 0.14
	col.shape = sh
	add_child(col)

	# Keep resting parts rock-steady on the workbench (zero collider tremble)
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true

	# Subtle glowing amber home-slot guide ring (shown while player holds this part so returning it is obvious!)
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.96, 0.68, 0.24, 0.62)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.96, 0.68, 0.24)
	ring_mat.emission_energy_multiplier = 1.2
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_home_ring = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	var rr: float = 0.054 if part_role == "lid" else 0.062
	tm.inner_radius = rr
	tm.outer_radius = rr + 0.005
	_home_ring.mesh = tm
	_home_ring.material_override = ring_mat
	_home_ring.top_level = true
	_home_ring.global_position = Vector3(home_position.x, home_position.y - col_height_val * 0.5 + 0.003, home_position.z)
	_home_ring.visible = false
	add_child(_home_ring)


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
	if _home_ring != null:
		_home_ring.visible = held
		if held:
			_home_ring.global_position = Vector3(home_position.x, home_position.y - col_height_val * 0.5 + 0.003, home_position.z)
	if not held:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	if held:
		set_highlighted(false)


func reset_home() -> void:
	is_held = false
	set_highlighted(false)
	if _home_ring != null:
		_home_ring.visible = false
	collision_layer = 1
	collision_mask = 1
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = home_position
	rotation = home_rotation
	freeze = true
