class_name PlayerController
extends CharacterBody3D

## First-person controller preserving ALL Stage 0 foundation capabilities:
## pointer capture, smooth crouch (half standing height), lean clamped by head-sphere collision,
## subtle head-bob, part hover highlight, raycast-safe drop, bench interactions, and orbit inspect.
## Reads controls ONLY from Godot's Input Map — zero hardcoded keys.

signal interact_requested(interact_id: String)
signal part_swap_requested(part: LoosePart)
signal inspect_state_changed(active: bool, label_ru: String)

const STAND_HEIGHT: float = 1.80
const CROUCH_HEIGHT: float = 1.32
const STAND_EYE_Y: float = 1.66
const CROUCH_EYE_Y: float = 1.18 # Natural bent-over workbench eye height
const BASE_FOV: float = 66.0
const ZOOM_FOV: float = 30.0
const CAPSULE_RADIUS: float = 0.26
const HEAD_RADIUS: float = 0.14

const WALK_SPEED: float = 2.85
const CROUCH_SPEED: float = 1.55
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
var cursor_free: bool = false
var is_crouching: bool = false
var is_zooming: bool = false
var is_inspecting: bool = false
var held_part: LoosePart = null
var current_prompt_ru: String = ""
var current_target_node: Node = null

var _yaw: float = 0.0
var _pitch: float = -0.20
var _target_yaw: float = 0.0
var _target_pitch: float = -0.20
var _prev_phys_pos: Vector3 = Vector3.ZERO
var _curr_phys_pos: Vector3 = Vector3.ZERO
var _current_eye_y: float = STAND_EYE_Y
var _current_height: float = STAND_HEIGHT
var _current_lean: float = 0.0
var _target_lean: float = 0.0
var _bob_time: float = 0.0
var _bob_offset: Vector2 = Vector2.ZERO
var _inspect_target_pos: Vector3 = Vector3.ZERO
var _inspect_yaw: float = 0.35
var _inspect_target_yaw: float = 0.35
var _inspect_pitch: float = -0.22
var _inspect_target_pitch: float = -0.22
var _inspect_dist: float = 0.44
var _inspect_target_dist: float = 0.44
var _gravity: float = 9.8
var _inspect_anchor_node: Node3D = null
var _hovered_part: LoosePart = null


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
	camera_pivot.top_level = true
	camera_pivot.position = global_position + Vector3(0.0, STAND_EYE_Y, 0.0)
	add_child(camera_pivot)

	camera = Camera3D.new()
	camera.fov = 66.0
	camera.near = 0.03
	camera_pivot.add_child(camera)

	hold_point = Node3D.new()
	hold_point.position = Vector3(0.24, -0.16, -0.46)
	camera.add_child(hold_point)

	_prev_phys_pos = global_position
	_curr_phys_pos = global_position


func set_inspect_anchor(anchor: Node3D) -> void:
	_inspect_anchor_node = anchor


func set_input_locked(locked: bool) -> void:
	input_locked = locked
	if locked:
		is_zooming = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not cursor_free and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_cursor_free(free: bool) -> void:
	cursor_free = free
	if free:
		is_zooming = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not input_locked and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func request_mouse_capture() -> void:
	if not input_locked and not cursor_free and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_view_angles(yaw_rad: float, pitch_rad: float) -> void:
	_yaw = yaw_rad
	_target_yaw = yaw_rad
	_pitch = clampf(pitch_rad, -1.42, 1.42)
	_target_pitch = _pitch
	_prev_phys_pos = global_position
	_curr_phys_pos = global_position
	rotation.y = _yaw
	camera_pivot.global_position = global_position + Vector3(0.0, _current_eye_y, 0.0)
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func force_crouch_state(crouched: bool, instant: bool = false) -> void:
	is_crouching = crouched
	if instant:
		_current_height = CROUCH_HEIGHT if crouched else STAND_HEIGHT
		_current_eye_y = CROUCH_EYE_Y if crouched else STAND_EYE_Y
		_capsule.height = _current_height
		collision_shape.position.y = _current_height * 0.5
		camera_pivot.global_position = global_position + Vector3(0.0, _current_eye_y, 0.0)


func force_inspect_mode(active: bool) -> void:
	if active != is_inspecting:
		_toggle_inspect()
	if active:
		_inspect_yaw = _inspect_target_yaw
		_inspect_pitch = _inspect_target_pitch
		_inspect_dist = _inspect_target_dist
		_update_inspect_camera(1.0)


func _input(event: InputEvent) -> void:
	if input_locked:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			var hovered: Control = get_viewport().gui_get_hovered_control()
			var over_button: bool = hovered is BaseButton or hovered is HSlider or hovered is OptionButton
			if mb.button_index == MOUSE_BUTTON_LEFT and not over_button and not cursor_free:
				if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
					get_viewport().set_input_as_handled()
					return
				if not is_inspecting:
					_try_interact()
					get_viewport().set_input_as_handled()
					return
			elif is_inspecting:
				if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					_inspect_target_dist = clampf(_inspect_target_dist - 0.04, 0.22, 0.85)
					get_viewport().set_input_as_handled()
					return
				elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					_inspect_target_dist = clampf(_inspect_target_dist + 0.04, 0.22, 0.85)
					get_viewport().set_input_as_handled()
					return

	if event is InputEventMouseMotion:
		var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		var rmb_drag: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not cursor_free
		if captured or rmb_drag:
			var mm: InputEventMouseMotion = event
			var rx: float = clampf(mm.relative.x, -160.0, 160.0)
			var ry: float = clampf(mm.relative.y, -160.0, 160.0)
			var sens_scale: float = clampf(camera.fov / BASE_FOV, 0.35, 1.0)
			if is_inspecting:
				_inspect_target_yaw -= rx * MOUSE_SENS * 1.4
				_inspect_target_pitch = clampf(_inspect_target_pitch - ry * MOUSE_SENS * 1.4, -1.25, 1.15)
			else:
				_target_yaw -= rx * MOUSE_SENS * sens_scale
				_target_pitch = clampf(_target_pitch - ry * MOUSE_SENS * sens_scale, -1.42, 1.42)


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return

	if event.is_action_pressed("inspect"):
		_toggle_inspect()
	elif event.is_action_pressed("interact") and not is_inspecting:
		_try_interact()
	elif event.is_action_pressed("pickup") and not is_inspecting:
		_try_pickup_or_place()


func _process(delta: float) -> void:
	# Render-frame silky smoothing (decoupled from 60 Hz physics ticks — eliminates 144 Hz jitter!)
	var smooth_look: float = 1.0 - exp(-26.0 * delta)
	if is_inspecting:
		_inspect_yaw = lerpf(_inspect_yaw, _inspect_target_yaw, smooth_look)
		_inspect_pitch = lerpf(_inspect_pitch, _inspect_target_pitch, smooth_look)
		_inspect_dist = lerpf(_inspect_dist, _inspect_target_dist, smooth_look)
		_update_inspect_camera(minf(1.0, delta * 14.0))
		return

	if not input_locked:
		if not cursor_free:
			_yaw = lerpf(_yaw, _target_yaw, smooth_look)
			_pitch = lerpf(_pitch, _target_pitch, smooth_look)
			is_zooming = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not is_inspecting
		else:
			is_zooming = false
		_current_lean = lerpf(_current_lean, _target_lean, 1.0 - exp(-12.0 * delta))
		rotation.y = _yaw

	var target_fov: float = ZOOM_FOV if is_zooming else BASE_FOV
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-14.0 * delta))

	var frac: float = Engine.get_physics_interpolation_fraction()
	var interp_pos: Vector3 = _prev_phys_pos.lerp(_curr_phys_pos, clampf(frac, 0.0, 1.0))
	var safe_lean_x: float = _compute_safe_head_offset_x(_current_lean * LEAN_OFFSET_X)
	var world_offset: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(safe_lean_x + _bob_offset.x, _current_eye_y + _bob_offset.y, 0.0)
	camera_pivot.global_position = interp_pos + world_offset
	camera_pivot.rotation = Vector3(_pitch, _yaw, -_current_lean * deg_to_rad(LEAN_ROLL_DEG))
	camera.position = camera.position.lerp(Vector3.ZERO, 1.0 - exp(-18.0 * delta))
	camera.rotation = camera.rotation.lerp(Vector3.ZERO, 1.0 - exp(-18.0 * delta))

	if held_part != null and not is_inspecting:
		held_part.global_position = held_part.global_position.lerp(hold_point.global_position, 1.0 - exp(-20.0 * delta))


func _physics_process(delta: float) -> void:
	if input_locked:
		_prev_phys_pos = global_position
		_curr_phys_pos = global_position
		return

	if held_part != null and Input.is_action_pressed("rotate_part"):
		held_part.rotate_y(delta * 2.2)

	if is_inspecting:
		_prev_phys_pos = global_position
		_curr_phys_pos = global_position
		return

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

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump") and not is_crouching:
		velocity.y = JUMP_VELOCITY

	var move_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_dir: Vector3 = (Basis(Vector3.UP, _target_yaw) * Vector3(move_vec.x, 0.0, move_vec.y)).normalized()
	var speed: float = CROUCH_SPEED if is_crouching else WALK_SPEED
	if basis_dir.length_squared() > 0.001:
		velocity.x = lerpf(velocity.x, basis_dir.x * speed, minf(1.0, delta * 12.0))
		velocity.z = lerpf(velocity.z, basis_dir.z * speed, minf(1.0, delta * 12.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 12.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 12.0))

	_prev_phys_pos = global_position
	move_and_slide()
	_curr_phys_pos = global_position

	# Subtle velocity-scaled head-bob
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.25:
		var bob_freq: float = 6.2 if is_crouching else 9.0
		var bob_amp_y: float = 0.010 if is_crouching else 0.018
		var bob_amp_x: float = 0.006 if is_crouching else 0.012
		var weight: float = clampf(horiz_speed / WALK_SPEED, 0.0, 1.0)
		_bob_time += delta * bob_freq * (0.65 + 0.35 * weight)
		_bob_offset.x = sin(_bob_time * 0.5) * bob_amp_x * weight
		_bob_offset.y = sin(_bob_time) * bob_amp_y * weight
	else:
		_bob_offset = _bob_offset.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	# Body-independent lean target (applied smoothly at render rate in _process)
	_target_lean = Input.get_axis("lean_left", "lean_right")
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
	var motion: Vector3 = global_transform.basis.x * desired_local_x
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
	var new_hover: LoosePart = null
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space != null:
		var origin: Vector3 = camera.global_position
		var forward: Vector3 = -camera.global_transform.basis.z
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + forward * 2.6)
		query.collision_mask = 3
		query.exclude = [get_rid()]
		if held_part != null:
			query.exclude.append(held_part.get_rid())
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			var col: Object = hit.get("collider")
			if col is Node:
				var node: Node = col
				current_target_node = node
				if node is LoosePart:
					new_hover = node
				if held_part != null:
					if node.has_meta("interact_id") and str(node.get_meta("interact_id")) == "stand_mount":
						current_prompt_ru = "Установить «%s» на стенд  ·  [%s] Вернуть" % [held_part.display_name_ru, CareerData.get_action_key_label(&"pickup")]
					else:
						current_prompt_ru = "[ЛКМ / F / G] Поставить «%s» обратно" % held_part.display_name_ru
				elif node.has_meta("prompt_ru"):
					current_prompt_ru = str(node.get_meta("prompt_ru"))
		elif held_part != null:
			current_prompt_ru = "[ЛКМ / F / G] Поставить «%s» обратно" % held_part.display_name_ru

	if new_hover != _hovered_part:
		if _hovered_part != null:
			_hovered_part.set_highlighted(false)
		_hovered_part = new_hover
		if _hovered_part != null:
			_hovered_part.set_highlighted(true)


func _try_interact() -> void:
	if held_part != null:
		if current_target_node != null and current_target_node.has_meta("interact_id") and str(current_target_node.get_meta("interact_id")) == "stand_mount":
			part_swap_requested.emit(held_part)
			held_part.reset_home()
			held_part = null
			return
		# Clicking anywhere else while holding puts the part cleanly right back on its bench slot!
		held_part.reset_home()
		held_part = null
		return
	if current_target_node is LoosePart:
		var lp: LoosePart = current_target_node
		held_part = lp
		lp.set_held(true)
		return
	if current_target_node != null and current_target_node.has_meta("interact_id"):
		interact_requested.emit(str(current_target_node.get_meta("interact_id")))


func _try_pickup_or_place() -> void:
	if held_part != null:
		if current_target_node != null and current_target_node.has_meta("interact_id") and str(current_target_node.get_meta("interact_id")) == "stand_mount":
			part_swap_requested.emit(held_part)
			held_part.reset_home()
			held_part = null
			return
		var origin: Vector3 = camera.global_position
		var fwd: Vector3 = -camera.global_transform.basis.z
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var placed: bool = false
		if space != null:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + fwd * 2.4)
			q.collision_mask = 1
			q.exclude = [get_rid(), held_part.get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit.get("position", held_part.home_position)
				var hn: Vector3 = hit.get("normal", Vector3.ZERO)
				# Flat tabletop inside bench bounds & away from home slot -> set neatly on tabletop; otherwise snap straight back home!
				var on_bench_top: bool = hn.y > 0.72 and hp.y >= WorkshopBuilder.BENCH_TOP_Y - 0.02 and hp.y <= WorkshopBuilder.BENCH_TOP_Y + 0.06
				var far_from_home: bool = Vector2(hp.x - held_part.home_position.x, hp.z - held_part.home_position.z).length() > 0.36
				if on_bench_top and far_from_home:
					held_part.set_held(false)
					held_part.global_position = Vector3(hp.x, hp.y + held_part.col_height_val * 0.5 + 0.002, hp.z)
					held_part.rotation = held_part.home_rotation
					held_part.freeze = true
					placed = true
		if not placed:
			held_part.reset_home()
		held_part = null
		return

	if current_target_node is LoosePart:
		var lp: LoosePart = current_target_node
		held_part = lp
		lp.set_held(true)


func _toggle_inspect() -> void:
	if is_inspecting:
		is_inspecting = false
		_inspect_anchor_node = _inspect_anchor_node
		_inspect_override_active = false
		inspect_state_changed.emit(false, "")
		return
	if held_part != null:
		_inspect_override_active = false
		_inspect_target_pos = held_part.global_position
		_inspect_dist = 0.34
		_inspect_target_dist = 0.34
		is_inspecting = true
		inspect_state_changed.emit(true, held_part.display_name_ru)
	elif _inspect_anchor_node != null:
		_inspect_override_active = false
		_inspect_target_pos = _inspect_anchor_node.global_position + Vector3(0.0, 0.14, 0.0)
		_inspect_dist = 0.44
		_inspect_target_dist = 0.44
		_inspect_yaw = 0.35
		_inspect_target_yaw = 0.35
		_inspect_pitch = -0.22
		_inspect_target_pitch = -0.22
		is_inspecting = true
		inspect_state_changed.emit(true, "Стенд Уровня 1")


var _inspect_override_active: bool = false


func focus_inspect_point(world_pos: Vector3, label_ru: String, dist: float = 0.24) -> void:
	_inspect_override_active = true
	_inspect_target_pos = world_pos
	_inspect_dist = dist
	_inspect_target_dist = dist
	_inspect_yaw = -0.52
	_inspect_target_yaw = -0.52
	_inspect_pitch = -0.10
	_inspect_target_pitch = -0.10
	is_inspecting = true
	inspect_state_changed.emit(true, label_ru)


func exit_inspect() -> void:
	if is_inspecting:
		is_inspecting = false
		_inspect_override_active = false
		inspect_state_changed.emit(false, "")


func _update_inspect_camera(weight: float) -> void:
	if _inspect_override_active:
		pass
	elif held_part != null:
		_inspect_target_pos = held_part.global_position
	elif _inspect_anchor_node != null:
		_inspect_target_pos = _inspect_anchor_node.global_position + Vector3(0.0, 0.14, 0.0)
	var offset: Vector3 = Vector3(
		sin(_inspect_yaw) * cos(_inspect_pitch),
		-sin(_inspect_pitch),
		cos(_inspect_yaw) * cos(_inspect_pitch)
	) * _inspect_dist
	var target_global: Vector3 = _inspect_target_pos + offset
	camera.global_position = camera.global_position.lerp(target_global, weight)
	camera.look_at(_inspect_target_pos, Vector3.UP)
