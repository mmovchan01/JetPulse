class_name Stage0Main
extends Node3D

## Stage 0 entry scene orchestrator: greybox workshop, FP player, one generic part,
## fixed-timestep simulation stub (SimShell), and Russian HUD/debug/pause/career UI.

var workshop: Stage0Workshop
var player: Stage0Player
var generic_part: GenericPart
var hud: Stage0Hud
var sim_shell: SimShell

var cutaway_stub_enabled: bool = false
var quality_preset: int = 1
var _inspect_active: bool = false
var _inspect_label_ru: String = ""
var _socket_occupied: bool = false


func _ready() -> void:
	sim_shell = SimShell.new(20260)

	workshop = Stage0Workshop.new()
	add_child(workshop)
	workshop.build_workshop()
	workshop.apply_quality_preset(quality_preset)

	generic_part = GenericPart.new()
	add_child(generic_part)
	generic_part.setup(Vector3(
		Stage0Workshop.BENCH_POS.x + 0.42,
		Stage0Workshop.BENCH_TOP_Y + 0.10,
		Stage0Workshop.BENCH_POS.z + 0.08
	))

	player = Stage0Player.new()
	player.position = Vector3(0.0, 0.05, -0.15)
	add_child(player)
	player.configure_stage0(workshop.bench_socket, generic_part)
	player.inspect_state_changed.connect(_on_inspect_changed)
	player.socket_changed.connect(_on_socket_changed)

	hud = Stage0Hud.new()
	add_child(hud)
	_connect_hud()

	player.set_input_locked(false)
	hud.push_toast("Этап 0: подойдите к верстаку. [%s] — пауза и карьера." % hud.get_action_key_label(&"pause"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		var open: bool = not hud.is_overlay_open()
		hud.set_overlay_open(open)
		player.set_input_locked(open)
		sim_shell.paused = open
	elif event.is_action_pressed("cutaway"):
		cutaway_stub_enabled = not cutaway_stub_enabled
		hud.push_toast("Флаг разреза (заглушка): " + ("ВКЛ" if cutaway_stub_enabled else "ВЫКЛ"))
	elif event.is_action_pressed("slow_motion"):
		var sc: float = sim_shell.cycle_slow_motion()
		var lbl: String = "1×"
		if sc < 0.05:
			lbl = "1/100"
		elif sc < 0.5:
			lbl = "1/10"
		hud.push_toast("Скорость заглушки: " + lbl)
	elif event.is_action_pressed("strobe"):
		sim_shell.set_strobe_enabled(not sim_shell.strobe_enabled)
		hud.push_toast("Стробоскоп заглушки: " + ("ВКЛ" if sim_shell.strobe_enabled else "ВЫКЛ"))
	elif event.is_action_pressed("reset_experiment"):
		_reset_scene()


func _process(delta: float) -> void:
	sim_shell.advance(delta)
	var snap: Dictionary = sim_shell.get_snapshot()
	workshop.update_stub_indicator(
		float(snap.get("stub_phase_rad", 0.0)),
		_socket_occupied,
		player.socket_highlighted
	)
	var fps: float = Engine.get_frames_per_second()
	var frame_ms: float = delta * 1000.0
	hud.update_hud(
		snap,
		fps,
		frame_ms,
		player.get_eye_height_m(),
		player.get_capsule_height_m(),
		player.global_position,
		player.current_prompt_ru,
		cutaway_stub_enabled,
		_inspect_active,
		_inspect_label_ru,
		player.is_crouching,
		quality_preset
	)


func _reset_scene() -> void:
	sim_shell.reset()
	if player.held_part != null:
		player.held_part = null
	if player.is_inspecting:
		player.force_inspect_mode(false)
	generic_part.reset_home()
	_socket_occupied = false
	player.position = Vector3(0.0, 0.05, -0.15)
	player.set_view_angles(0.0, -0.22)
	player.force_crouch_state(false, true)
	hud.push_toast("Сцена Этапа 0 и заглушка симуляции сброшены.")


func _on_inspect_changed(active: bool, label_ru: String) -> void:
	_inspect_active = active
	_inspect_label_ru = label_ru


func _on_socket_changed(occupied: bool) -> void:
	_socket_occupied = occupied
	hud.push_toast("Модуль установлен в гнездо стенда." if occupied else "Модуль снят с гнезда.")


func _connect_hud() -> void:
	hud.resume_requested.connect(func() -> void:
		hud.set_overlay_open(false)
		player.set_input_locked(false)
		sim_shell.paused = false
	)
	hud.reset_requested.connect(_reset_scene)
	hud.cutaway_toggled.connect(func(on: bool) -> void: cutaway_stub_enabled = on)
	hud.slow_motion_selected.connect(func(idx: int) -> void: sim_shell.set_scale_index(idx))
	hud.strobe_toggled.connect(func(on: bool) -> void: sim_shell.set_strobe_enabled(on))
	hud.quality_selected.connect(func(q: int) -> void:
		quality_preset = q
		workshop.apply_quality_preset(q)
	)
	hud.quit_requested.connect(func() -> void: get_tree().quit())
