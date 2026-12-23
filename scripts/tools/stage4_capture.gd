extends SceneTree

## Stage 4 GPU screenshot harness (10 Forward+ PNGs covering L1/L2 regression + Level 3 Valved Pulsejet).
## Refuses --headless (requires Vulkan GPU). Output -> user://screenshots/stage4_*.png

const SHOTS_DIR: String = "user://screenshots"
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")

var _app: MainApp
var _out_abs: String = ""


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("ERROR: stage4_capture.gd refuses --headless (requires Vulkan GPU).")
		quit(2)
		return
	call_deferred("_run")


func _run() -> void:
	_out_abs = ProjectSettings.globalize_path(SHOTS_DIR)
	DirAccess.make_dir_recursive_absolute(_out_abs)
	print("Stage 4 capture output -> " + _out_abs)

	_app = MAIN_SCENE.instantiate() as MainApp
	_app.skip_save_on_exit = true
	root.add_child(_app)
	await _wait_frames(8)

	_app.hud.hide_welcome_screen()
	_app.player.set_input_locked(true)
	_app.time_control.paused = true
	_app.evaluator.sandbox_unlocked = true
	_app.utube_evaluator.sandbox_unlocked = true
	_app.valved_evaluator.sandbox_unlocked = true

	# 1. Level 1 regression (aluminum running, cutaway)
	_app.switch_to_level(1, true)
	_app.sim.reset(true)
	_app.sim.set_assembly(true, true, true)
	_app.sim.set_vessel_type(JamJarParams.VesselType.ALUMINUM_CAN, true)
	_app.sim.set_lid_preset(JamJarParams.LidPreset.STANDARD, true)
	_app.sim.set_throttle(0.45)
	_app.cutaway_enabled = true
	_app.set_lights_on(true, true)
	_step_l1(2.2, true, 1.0)
	_pump_l1(18)
	await _snap("stage4_01_l1_regression.png", Vector3(0.02, 0.05, -0.96), Vector3(0.0, 1.00, -1.65), true)

	# 2. Level 2 regression (stainless U-tube running, cutaway)
	_app.switch_to_level(2, true)
	_app.utube_sim.reset(true)
	_app.utube_sim.set_assembly(true, true, true)
	_app.utube_sim.set_material(UTubeParams.MaterialType.STAINLESS_STEEL, true)
	_app.utube_sim.set_throttle(0.48)
	_app.cutaway_enabled = true
	_app.set_lights_on(true, true)
	_step_l2(3.0, true, 1.0)
	_pump_l2(20)
	await _snap("stage4_02_l2_regression.png", Vector3(-0.08, 0.05, -0.34), Vector3(0.0, 1.05, -1.65), false)

	# 3. Level 3 assembled stand overview (4-part assembly + spare cassettes on bench)
	_app.switch_to_level(3, true)
	_app.valved_sim.set_assembly(true, true, true, true)
	_app.valved_sim.replace_valve(ValvedParams.ValvePreset.SPRING_STEEL_NEW, false)
	_app.cutaway_enabled = false
	_app.set_lights_on(true, true)
	_pump_l3(6)
	await _snap("stage4_03_l3_assembled_stand.png", Vector3(-0.18, 0.05, -0.36), Vector3(0.05, 1.02, -1.65), false)

	# 4. Level 3 cutaway pre-ignition (clean λ/4 geometry & 4 articulated reed petals)
	_app.cutaway_enabled = true
	_app.valved_sim.set_throttle(0.54)
	_pump_l3(10)
	await _snap("stage4_04_l3_cutaway_idle.png", Vector3(-0.08, 0.05, -0.82), Vector3(-0.02, 1.04, -1.65), true)

	# 5. Level 3 cutaway stable running (NEW spring steel, λ/4 antinode at valve, live reed opening)
	_step_l3(3.2, true, 1.2)
	_pump_l3(28)
	await _snap("stage4_05_l3_cutaway_running.png", Vector3(-0.08, 0.05, -0.80), Vector3(0.00, 1.04, -1.65), true)

	# 6. Level 3 worn valve reverse blowback puff (lights OFF highlights hot leakage out front intake!)
	_app.valved_sim.replace_valve(ValvedParams.ValvePreset.SPRING_STEEL_WORN, false)
	_app.valved_sim.set_throttle(0.54)
	_app.cutaway_enabled = true
	_app.set_lights_on(false, true)
	_step_l3(3.2, true, 1.2)
	_pump_l3(24)
	await _snap("stage4_06_l3_worn_blowback.png", Vector3(-0.24, 0.05, -0.88), Vector3(-0.18, 1.06, -1.65), true)

	# 7. Level 3 slow-motion 1/10x close-up + Valve Inspection Modal
	_app.time_control.set_scale_index(1)
	_app.set_lights_on(true, true)
	_app.hud.show_valve_inspection_modal(_app.valved_sim.state, _app.valved_sim.params)
	_app.valved_evaluator.mark_valve_inspected(_app.valved_sim.state)
	_pump_l3(6)
	await _snap("stage4_07_l3_slowmo_inspect_modal.png", Vector3(-0.34, 0.05, -1.06), Vector3(-0.22, 1.06, -1.65), true)
	_app.hud.hide_valve_inspection_modal()

	# 8. Level 3 Before/After swap comparison (swap WORN -> NEW and run >5 s!)
	_app.valved_evaluator.notify_valve_replaced(true, false, _app.valved_sim.state)
	_app.valved_sim.replace_valve(ValvedParams.ValvePreset.SPRING_STEEL_NEW, false)
	_app.valved_sim.set_throttle(0.54)
	_app.time_control.set_scale_index(0)
	_app.cutaway_enabled = true
	_step_l3(5.6, true, 1.2)
	_pump_l3(20)
	await _snap("stage4_08_l3_compare_before_after.png", Vector3(-0.08, 0.05, -0.80), Vector3(0.00, 1.04, -1.65), true)

	# 9. Level 3 fragile thin-shim fatigue/fracture debrief card
	_app.valved_sim.replace_valve(ValvedParams.ValvePreset.THIN_SHIM_FRAGILE, false)
	_app.valved_sim.set_throttle(0.70)
	_app.cutaway_enabled = true
	_step_l3(9.5, true, 1.4)
	_pump_l3(12)
	await _snap("stage4_09_l3_shim_failure_debrief.png", Vector3(-0.18, 0.05, -0.84), Vector3(-0.14, 1.05, -1.65), true)

	# 10. Level 3 complete summary modal (Level 4 unlocked!)
	_app.valved_evaluator.mark_lesson_read(_app.valved_sim.state)
	_app.hud.show_level3_complete_screen(_app.valved_evaluator)
	await _wait_frames(6)
	var img10: Image = root.get_viewport().get_texture().get_image()
	if img10 != null:
		var p10: String = _out_abs.path_join("stage4_10_l3_complete_l4_unlocked.png")
		img10.save_png(p10)
		print("Captured: " + p10)

	print("Stage 4 capture complete: 10 PNGs saved in " + _out_abs)
	_app.queue_free()
	await _wait_frames(2)
	quit(0)


func _step_l1(dur_s: float, use_ign: bool, ign_end_s: float) -> void:
	var dt: float = SimConstants.DEFAULT_FIXED_DT_S
	for i: int in range(int(round(dur_s / dt))):
		_app.sim.set_igniter_active(use_ign and i >= 1000 and i < int(round(ign_end_s / dt)))
		_app.sim.step(dt)


func _pump_l1(frames: int) -> void:
	for _k: int in range(frames):
		for _s: int in range(24):
			_app.sim.step(SimConstants.DEFAULT_FIXED_DT_S)
		_app.stand_visual.update_from_state(_app.sim.state, _app.cutaway_enabled)
		_app.hud.update_hud(_app.sim.state, _app.time_control, _app.evaluator, _app.save_manager, "", _app.cutaway_enabled, false, "", _app.sim.get_osc_dp_history(), _app.sim.get_osc_v_history(), _app.sim.get_trend_thrust_history(), _app.sim.get_trend_wall_c_history(), _app.lights_on)


func _step_l2(dur_s: float, use_ign: bool, ign_end_s: float) -> void:
	var dt: float = SimConstants.DEFAULT_FIXED_DT_S
	for i: int in range(int(round(dur_s / dt))):
		_app.utube_sim.set_igniter_active(use_ign and i >= 400 and i < int(round(ign_end_s / dt)))
		_app.utube_sim.step(dt)


func _pump_l2(frames: int) -> void:
	for _k: int in range(frames):
		for _s: int in range(24):
			_app.utube_sim.step(SimConstants.DEFAULT_FIXED_DT_S)
		_app.utube_visual.update_from_state(_app.utube_sim.state, _app.cutaway_enabled)
		_app.hud.update_utube_hud(_app.utube_sim.state, _app.time_control, _app.utube_evaluator, _app.evaluator, _app.save_manager, "", _app.cutaway_enabled, false, "", _app.utube_sim.get_osc_dp_history(), _app.utube_sim.get_osc_v_history(), _app.utube_sim.get_trend_thrust_history(), _app.utube_sim.get_trend_bend_c_history(), _app.lights_on)


func _step_l3(dur_s: float, use_ign: bool, ign_end_s: float) -> void:
	var dt: float = SimConstants.DEFAULT_FIXED_DT_S
	for i: int in range(int(round(dur_s / dt))):
		_app.valved_sim.set_igniter_active(use_ign and i >= 400 and i < int(round(ign_end_s / dt)))
		_app.valved_sim.step(dt)
		_app.valved_evaluator.evaluate(_app.valved_sim.state, _app.cutaway_enabled, _app.time_control.get_time_scale(), dt)


func _pump_l3(frames: int) -> void:
	for _k: int in range(frames):
		for _s: int in range(24):
			_app.valved_sim.step(SimConstants.DEFAULT_FIXED_DT_S)
		_app.valved_visual.apply_state(_app.valved_sim.state, _app.valved_sim.params, _app.cutaway_enabled, not _app.lights_on, 0.016)
		_app.workshop.update_exposure_and_glow(0.016, _app.valved_sim.state.flame_luminance, true)
		_app.hud.update_valved_hud(
			_app.valved_sim.state, _app.valved_sim.params, _app.evaluator, _app.utube_evaluator, _app.valved_evaluator,
			_app.time_control, _app.save_manager,
			_app.valved_sim.get_osc_dp_history(), PackedFloat32Array(), _app.valved_sim.get_osc_valve_history(),
			_app.valved_sim.get_trend_thrust_history(), _app.valved_sim.get_trend_valve_c_history(),
			"", _app.cutaway_enabled, _app.lights_on, "", false
		)


func _snap(filename: String, player_pos: Vector3, look_at_pt: Vector3, crouch: bool) -> void:
	_app.player.global_position = player_pos
	_app.player.force_crouch_state(crouch, true)
	await _wait_frames(2)
	var eye_pos: Vector3 = _app.player.camera.global_position
	var delta_v: Vector3 = look_at_pt - eye_pos
	var yaw: float = atan2(-delta_v.x, -delta_v.z)
	var horiz: float = sqrt(delta_v.x * delta_v.x + delta_v.z * delta_v.z)
	var pitch: float = atan2(delta_v.y, maxf(horiz, 0.001))
	_app.player.set_view_angles(yaw, pitch)
	await _wait_frames(6)
	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		var full_p: String = _out_abs.path_join(filename)
		img.save_png(full_p)
		print("Captured: " + full_p)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame
