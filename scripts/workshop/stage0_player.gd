class_name Stage0Player
extends CharacterBody3D

## Stage 0 CharacterBody3D first-person controller:
## mouse look (pointer capture), WASD, jump, smooth crouch (half standing height),
## body-independent lean with head collision check, subtle head-bob,
## generic-part highlight/pickup/rotate/drop/socket-snap, and orbital inspection.
## All bindings come exclusively from Godot's Input Map.

signal inspect_state_changed(active: bool, label_ru: String)
signal socket_changed(occupied: bool)

const STAND_HEIGHT: float = 1.80
const CROUCH_HEIGHT: float = 0.96
const STAND_EYE_Y: float = 1.66
const CROUCH_EYE_Y: float = 0.83
const CAPSULE_RADIUS: float = 0.26
const HEAD_RADIUS: float = 0.14

const WALK_SPEED: float = 2.85
const CROUCH_SPEED: float = 1.50
const JUMP_VELOCITY: float = 3.4
const MOUSE_SENS: float = 0.0022
const LEAN_OFFSET_X: float = 0.20
const LEAN_ROLL_DEG: float = 11.5

var camera_pivot: Node3D
var camera: Camera3D
var hold_point: Node3D
var collision_shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _head_sphere: SphereShape3D

var input_locked: bool = false
var is_crouching: bool = false
var is_inspecting: bool = false
var held_part: GenericPart = null
var current_prompt_ru: String = ""
var current_target_node: Node = null
var socket_highlighted: bool = false

var _yaw: float = 0.0
var _pitch: float = -0.22
var _current_eye_y: float = STAND_EYE_Y
var _current_height: float = STAND_HEIGHT
var _current_lean: float = 0.0
var _bob_time: float = 0.0
var _bob_offset: Vector2 = Vector2.ZERO
var _gravity: float = 9.8

var _inspect_target_pos: Vector3 = Vector3.ZERO
var _inspect_yaw: float = 0.45
var _inspect_pitch: float = -0.28
var _inspect_dist: float = 0.42
var _socket_node: Node3D = null
var _default_part: GenericPart = null
var _hovered_part: GenericPart = null
var _held_yaw_offset: float = 0.0


func _ready() -> void:
	collision_shape = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = CAPSULE_RADIUS
	_capsule.height = STAND_HEIGHT
	collision_shape.shape = _capsule
	collision_shape.position = Vector3(0.0, STAND_HEIGHT * 0.5, 0.0)
	add_child(collision_shape)

	_head_sphere = SphereShape3D.new()
	_head_sphere.radius = HEAD_RADIUS

	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0.0, STAND_EYE_Y, 0.0)
	add_child(camera_pivot)

	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.03
	camera_pivot.add_child(camera)

	hold_point = Node3D.new()
	hold_point.position = Vector3(0.24, -0.15, -0.48)
	camera.add_child(hold_point)


func configure_stage0(socket: Node3D, part: GenericPart) -> void:
	_socket_node = socket
	_default_part = part


func get_eye_height_m() -> float:
	return _current_eye_y


func get_capsule_height_m() -> float:
	return _current_height


func set_input_locked(locked: bool) -> void:
	input_locked = locked
	if locked:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_view_angles(yaw_rad: float, pitch_rad: float) -> void:
	_yaw = yaw_rad
	_pitch = clampf(pitch_rad, -1.42, 1.42)
	rotation.y = _yaw
	camera_pivot.rotation = Vector3(_pitch, 0.0, 0.0)


func force_crouch_state(crouched: bool, instant: bool = false) -> void:
	is_crouching = crouched
	if instant:
		_current_height = CROUCH_HEIGHT if crouched else STAND_HEIGHT
		_current_eye_y = CROUCH_EYE_Y if crouched else STAND_EYE_Y
		_capsule.height = _current_height
		collision_shape.position.y = _current_height * 0.5
		camera_pivot.position = Vector3(0.0, _current_eye_y, 0.0)


func force_inspect_mode(active: bool) -> void:
	if active != is_inspecting:
		_toggle_inspect()
	if active:
		_apply_inspect_transform(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if is_inspecting:
			_inspect_yaw -= mm.relative.x * MOUSE_SENS * 1.4
			_inspect_pitch = clampf(_inspect_pitch - mm.relative.y * MOUSE_SENS * 1.4, -1.25, 1.15)
		else:
			_yaw -= mm.relative.x * MOUSE_SENS
			_pitch = clampf(_pitch - mm.relative.y * MOUSE_SENS, -1.42, 1.42)
			rotation.y = _yaw

	if event is InputEventMouseButton and is_inspecting:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_inspect_dist = clampf(_inspect_dist - 0.04, 0.24, 0.85)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_inspect_dist = clampf(_inspect_dist + 0.04, 0.24, 0.85)

	if event.is_action_pressed("inspect"):
		_toggle_inspect()
	elif event.is_action_pressed("interact") and not is_inspecting:
		_try_interact_or_snap()
	elif event.is_action_pressed("pickup") and not is_inspecting:
		_try_pickup_or_place()


func _physics_process(delta: float) -> void:
	if input_locked:
		return

	if held_part != null:
		if Input.is_action_pressed("rotate_part"):
			_held_yaw_offset += delta * 2.2
			held_part.rotation = Vector3(0.0, _yaw + _held_yaw_offset, 0.0)
		if not is_inspecting:
			held_part.global_position = held_part.global_position.lerp(
				hold_point.global_position,
				minf(1.0, delta * 18.0)
			)

	if is_inspecting:
		_apply_inspect_transform(minf(1.0, delta * 10.0))
		return

	camera.position = camera.position.lerp(Vector3.ZERO, minf(1.0, delta * 14.0))
	camera.rotation = camera.rotation.lerp(Vector3.ZERO, minf(1.0, delta * 14.0))

	# Smooth crouch with ceiling clearance check
	var wants_crouch: bool = Input.is_action_pressed("crouch")
	if wants_crouch:
		is_crouching = true
	elif is_crouching and _can_stand_up():
		is_crouching = false

	var target_h: float = CROUCH_HEIGHT if is_crouching else STAND_HEIGHT
	var target_eye: float = CROUCH_EYE_Y if is_crouching else STAND_EYE_Y
	_current_height = lerpf(_current_height, target_h, minf(1.0, delta * 10.0))
	_current_eye_y = lerpf(_current_eye_y, target_eye, minf(1.0, delta * 10.0))
	_capsule.height = _current_height
	collision_shape.position.y = _current_height * 0.5

	# Movement
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump") and not is_crouching:
		velocity.y = JUMP_VELOCITY

	var move_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_dir: Vector3 = (transform.basis * Vector3(move_vec.x, 0.0, move_vec.y)).normalized()
	var speed: float = CROUCH_SPEED if is_crouching else WALK_SPEED
	if basis_dir.length_squared() > 0.001:
		velocity.x = lerpf(velocity.x, basis_dir.x * speed, minf(1.0, delta * 12.0))
		velocity.z = lerpf(velocity.z, basis_dir.z * speed, minf(1.0, delta * 12.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 12.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 12.0))

	move_and_slide()

	# Subtle head-bob when walking on floor
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.25:
		var bob_freq: float = 6.2 if is_crouching else 9.0
		var bob_amp_y: float = 0.012 if is_crouching else 0.022
		var bob_amp_x: float = 0.008 if is_crouching else 0.014
		var weight: float = clampf(horiz_speed / WALK_SPEED, 0.0, 1.0)
		_bob_time += delta * bob_freq * (0.65 + 0.35 * weight)
		_bob_offset.x = sin(_bob_time * 0.5) * bob_amp_x * weight
		_bob_offset.y = sin(_bob_time) * bob_amp_y * weight
	else:
		_bob_offset = _bob_offset.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	# Body-independent lean clamped by head sphere collision check
	var lean_dir: float = Input.get_axis("lean_left", "lean_right")
	_current_lean = lerpf(_current_lean, lean_dir, minf(1.0, delta * 10.0))
	var safe_lean_x: float = _compute_safe_head_offset_x(_current_lean * LEAN_OFFSET_X)
	camera_pivot.position = Vector3(
		safe_lean_x + _bob_offset.x,
		_current_eye_y + _bob_offset.y,
		0.0
	)
	camera_pivot.rotation = Vector3(_pitch, 0.0, -_current_lean * deg_to_rad(LEAN_ROLL_DEG))

	_update_look_ray()


func _can_stand_up() -> bool:
	var delta_h: float = STAND_HEIGHT - _current_height
	if delta_h <= 0.02:
		return true
	return not test_move(global_transform, Vector3(0.0, delta_h, 0.0))


func _compute_safe_head_offset_x(desired_local_x: float) -> float:
	if absf(desired_local_x) < 0.005:
		return 0.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return desired_local_x
	var origin: Vector3 = global_position + Vector3(0.0, _current_eye_y, 0.0)
	var right_world: Vector3 = global_transform.basis.x
	var motion: Vector3 = right_world * desired_local_x
	var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	params.shape = _head_sphere
	params.transform = Transform3D(Basis.IDENTITY, origin)
	params.motion = motion
	params.exclude = [get_rid()]
	if held_part != null:
		params.exclude.append(held_part.get_rid())
	var frac: PackedFloat32Array = space.cast_motion(params)
	if frac.size() > 0:
		return desired_local_x * clampf(frac[0], 0.0, 1.0)
	return desired_local_x


func _update_look_ray() -> void:
	current_prompt_ru = ""
	current_target_node = null
	socket_highlighted = false
	var new_hover: GenericPart = null

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space != null:
		var origin: Vector3 = camera.global_position
		var forward: Vector3 = -camera.global_transform.basis.z
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin,
			origin + forward * 2.6
		)
		query.exclude = [get_rid()]
		if held_part != null:
			query.exclude.append(held_part.get_rid())
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			var col: Object = hit.get("collider")
			if col is Node:
				var node: Node = col
				current_target_node = node
				if node is GenericPart:
					new_hover = node
					current_prompt_ru = str(node.get_meta("prompt_ru"))
				elif node.has_meta("interact_id") and str(node.get_meta("interact_id")) == "bench_socket":
					socket_highlighted = held_part != null
					if held_part != null:
						current_prompt_ru = "Установить «%s» в гнездо стенда" % held_part.display_name_ru
					else:
						current_prompt_ru = "Гнездо стенда (возьмите модуль и нажмите F/G)"

	if new_hover != _hovered_part:
		if _hovered_part != null:
			_hovered_part.set_highlighted(false)
		_hovered_part = new_hover
		if _hovered_part != null:
			_hovered_part.set_highlighted(true)


func _try_interact_or_snap() -> void:
	if held_part != null and _is_targeting_socket():
		_snap_held_to_socket()
	elif current_target_node is GenericPart:
		_pick_up_part(current_target_node as GenericPart)


func _try_pickup_or_place() -> void:
	if held_part != null:
		if _is_targeting_socket():
			_snap_held_to_socket()
			return
		# Safe drop with raycast pullback so part never spawns inside bench or wall
		var origin: Vector3 = camera.global_position
		var fwd: Vector3 = -camera.global_transform.basis.z
		var drop_pos: Vector3 = origin + fwd * 0.68
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		if space != null:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, drop_pos)
			q.exclude = [get_rid(), held_part.get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit.get("position", drop_pos)
				drop_pos = hp - fwd * 0.12
		held_part.set_held(false)
		held_part.global_position = drop_pos
		held_part = null
		return

	if current_target_node is GenericPart:
		_pick_up_part(current_target_node as GenericPart)


func _is_targeting_socket() -> bool:
	return (
		current_target_node != null
		and current_target_node.has_meta("interact_id")
		and str(current_target_node.get_meta("interact_id")) == "bench_socket"
	)


func _pick_up_part(part: GenericPart) -> void:
	if part.is_snapped:
		part.release_from_socket()
		socket_changed.emit(false)
	held_part = part
	_held_yaw_offset = 0.0
	part.set_held(true)


func _snap_held_to_socket() -> void:
	if held_part == null or _socket_node == null:
		return
	held_part.snap_to_socket(_socket_node.global_position, _held_yaw_offset)
	held_part = null
	socket_highlighted = false
	socket_changed.emit(true)


func _toggle_inspect() -> void:
	if is_inspecting:
		is_inspecting = false
		inspect_state_changed.emit(false, "")
		return
	var target: GenericPart = held_part if held_part != null else _default_part
	if target == null:
		return
	_inspect_target_pos = target.global_position
	_inspect_dist = 0.42
	_inspect_yaw = 0.48
	_inspect_pitch = -0.25
	is_inspecting = true
	inspect_state_changed.emit(true, target.display_name_ru)


func _apply_inspect_transform(weight: float) -> void:
	var target: GenericPart = held_part if held_part != null else _default_part
	if target != null:
		_inspect_target_pos = target.global_position
	var offset: Vector3 = Vector3(
		sin(_inspect_yaw) * cos(_inspect_pitch),
		-sin(_inspect_pitch),
		cos(_inspect_yaw) * cos(_inspect_pitch)
	) * _inspect_dist
	var target_global: Vector3 = _inspect_target_pos + offset
	camera.global_position = camera.global_position.lerp(target_global, weight)
	camera.look_at(_inspect_target_pos, Vector3.UP)
