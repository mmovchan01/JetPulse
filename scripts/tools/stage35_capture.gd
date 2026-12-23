extends SceneTree

## Stage 3.5 GPU screenshot harness (captures all 10 required PNGs — refuses --headless!).
## Saves to user://screenshots/stage35_*.png using the proven PlayerController view-angle helper.

const SHOTS_DIR: String = "user://screenshots"
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")

var _app: MainApp
var _out_abs: String = ""


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("ERROR: stage35_capture.gd refuses --headless (requires Vulkan GPU).")
		quit(2)
		return
	call_deferred("_run")


func _run() -> void:
	_out_abs = ProjectSettings.globalize_path(SHOTS_DIR)
	DirAccess.make_dir_recursive_absolute(_out_abs)
	print("Stage 3.5 capture output -> " + _out_abs)

	_app = MAIN_SCENE.instantiate() as MainApp
	_app.skip_save_on_exit = true
	root.add_child(_app)
	await _wait_frames(8)

	_app.hud.hide_welcome_screen()
	_app.player.set_input_locked(true)
	_app.time_control.paused = true
	_app.evaluator.sandbox_unlocked = true
	_app.utube_evaluator.sandbox_unlocked = true
	_app.stand_visual.set_particle_density(2)
	_app.utube_visual.set_particle_density(2)

	# 1. Cutaway pre-ignition (cold subtle blue tracers, low opacity)
	_setup_l1(JamJarParams.VesselType.ALUMINUM_CAN, JamJarParams.LidPreset.STANDARD, 0.42)
	_app.cutaway_enabled = true
	_app.set_lights_on(true, true)
	_step_l1(0.35, false)
	_pump_l1_visuals(12, 0.016)
	await _snap("stage35_01_cutaway_pre_ignition.png", Vector3(0.02, 0.05, -0.96), Vector3(0.0, 0.99, -1.65), true)

	# 2. Cutaway stable cycle (hot orange-white tracers + propagating acoustic bands + live SI legend)
	_setup_l1(JamJarParams.VesselType.ALUMINUM_CAN, JamJarParams.LidPreset.STANDARD, 0.45)
	_app.cutaway_enabled = true
	_app.set_lights_on(true, true)
	_step_l1(2.2, true, 1.0)
	_pump_l1_visuals(24, 0.016)
	await _snap("stage35_02_cutaway_stable_cycle.png", Vector3(0.02, 0.05, -0.96), Vector3(0.0, 1.00, -1.65), true)

	# 3. Cutaway lean failure (lean phi < 0.55, low opacity, misfire debrief)
	_setup_l1(JamJarParams.VesselType.ALUMINUM_CAN, JamJarParams.LidPreset.STANDARD, 0.10)
	_app.cutaway_enabled = true
	_app.set_lights_on(true, true)
	_step_l1(1.8, true, 1.6)
	_pump_l1_visuals(16, 0.016)
	await _snap("stage35_03_cutaway_lean_failure.png", Vector3(0.04, 0.05, -0.90), Vector3(0.0, 1.01, -1.65), true)

	# 4. Lights ON flame (glass jar, lean/stoichiometric blue inner cone)
	_setup_l1(JamJarParams.VesselType.GLASS_JAR, JamJarParams.LidPreset.STANDARD, 0.34)
	_app.cutaway_enabled = false
	_app.set_lights_on(true, true)
	_step_l1(2.4, true, 1.1)
	_pump_l1_visuals(18, 0.016)
	await _snap("stage35_04_lights_on_flame.png", Vector3(0.18, 0.05, -0.92), Vector3(0.0, 1.03, -1.65), true)

	# 5. Lights OFF flame (workshop lights off, flame HDR emission illuminates dark stand!)
	_app.set_lights_on(false, true)
	_pump_l1_visuals(12, 0.016)
	await _snap("stage35_05_lights_off_flame.png", Vector3(0.18, 0.05, -0.92), Vector3(0.0, 1.03, -1.65), true)

	# 6. Lights OFF rich orange soot glow
	_setup_l1(JamJarParams.VesselType.GLASS_JAR, JamJarParams.LidPreset.WIDE_THROAT, 0.72)
	_app.cutaway_enabled = false
	_app.set_lights_on(false, true)
	_step_l1(2.4, true, 1.2)
	_pump_l1_visuals(18, 0.016)
	await _snap("stage35_06_lights_off_rich_orange.png", Vector3(0.18, 0.05, -0.92), Vector3(0.0, 1.03, -1.65), true)

	# 7. Small tin can (0.25 L, compact silhouette, higher Helmholtz frequency)
	_setup_l1(JamJarParams.VesselType.SMALL_TIN_CAN, JamJarParams.LidPreset.STANDARD, 0.45)
	_app.cutaway_enabled = true
	_app.set_lights_on(true, true)
	_step_l1(2.2, true, 1.0)
	_pump_l1_visuals(20, 0.016)
	await _snap("stage35_07_small_tin_can.png", Vector3(0.06, 0.05, -0.96), Vector3(0.0, 0.98, -1.65), true)

	# 8. Virtual 20 L container (sandbox-only, massive drum resting flush on stand plate)
	_setup_l1(JamJarParams.VesselType.VIRTUAL_20L, JamJarParams.LidPreset.STANDARD, 0.65)
	_app.sim.set_fuel_charge_kg(0.025)
	_app.cutaway_enabled = true
	_app.set_lights_on(true, true)
	_step_l1(5.1, true, 4.9)
	_pump_l1_visuals(16, 0.016)
	await _snap("stage35_08_virtual_20l_vessel.png", Vector3(0.28, 0.05, -0.58), Vector3(0.0, 1.08, -1.65), false)

	# 9. Level 2 U-tube X-ray particles & propagating pressure bands
	_app.switch_to_level(2, true)
	_app.utube_visual.reset_particles()
	_app.utube_sim.set_assembly(true, true, true)
	_app.utube_sim.set_material(UTubeParams.MaterialType.STAINLESS_STEEL, true)
	_app.utube_sim.set_throttle(0.48)
	_app.cutaway_enabled = true
	_app.set_lights_on(true, true)
	for i: int in range(12000): # 3.0 s
		_app.utube_sim.set_igniter_active(i >= 400 and i < 4000)
		_app.utube_sim.step(SimConstants.DEFAULT_FIXED_DT_S)
		_app.utube_evaluator.evaluate(_app.utube_sim.state, true, SimConstants.DEFAULT_FIXED_DT_S)
	for _k: int in range(28):
		for _s: int in range(32):
			_app.utube_sim.step(SimConstants.DEFAULT_FIXED_DT_S)
		_app.utube_visual.update_from_state(_app.utube_sim.state, true)
		_app.hud.update_utube_hud(
			_app.utube_sim.state, _app.time_control, _app.utube_evaluator, _app.evaluator,
			_app.save_manager, "", true, false, "",
			_app.utube_sim.get_osc_dp_history(), _app.utube_sim.get_osc_v_history(),
			_app.utube_sim.get_trend_thrust_history(), _app.utube_sim.get_trend_bend_c_history(),
			_app.lights_on
		)
	await _snap("stage35_09_l2_utube_particles.png", Vector3(-0.08, 0.05, -0.34), Vector3(0.0, 1.05, -1.65), false)

	# 10. Subsonic exhaust close-up (NO Mach shock diamonds!)
	_app.switch_to_level(1, true)
	_setup_l1(JamJarParams.VesselType.ALUMINUM_CAN, JamJarParams.LidPreset.WIDE_THROAT, 0.42)
	_app.cutaway_enabled = false
	_app.set_lights_on(false, true)
	_step_l1(2.6, true, 1.0)
	_pump_l1_visuals(16, 0.016)
	await _snap("stage35_10_subsonic_exhaust_closeup.png", Vector3(0.06, 0.05, -1.08), Vector3(0.0, 1.15, -1.65), true)

	print("Stage 3.5 capture complete: 10 PNGs saved in " + _out_abs)
	_app.queue_free()
	await _wait_frames(2)
	quit(0)


func _setup_l1(vt: int, lid: int, thr: float) -> void:
	_app.sim.reset(true)
	_app.sim.set_assembly(true, true, true)
	_app.sim.set_vessel_type(vt, true)
	_app.sim.set_lid_preset(lid, true)
	_app.sim.set_throttle(thr)
	_app.stand_visual.reset_particles()


func _step_l1(dur_s: float, use_ign: bool, ign_end_s: float = 1.0) -> void:
	var dt: float = SimConstants.DEFAULT_FIXED_DT_S
	var n_steps: int = int(round(dur_s / dt))
	var ign_start: int = int(round(0.25 / dt))
	var ign_end: int = int(round(ign_end_s / dt))
	for i: int in range(n_steps):
		_app.sim.set_igniter_active(use_ign and i >= ign_start and i < ign_end)
		_app.sim.step(dt)
		_app.evaluator.evaluate(_app.sim.state, _app.cutaway_enabled, dt)


func _pump_l1_visuals(frames: int, dt: float) -> void:
	var sub: int = maxi(1, int(round(dt / SimConstants.DEFAULT_FIXED_DT_S)))
	for _k: int in range(frames):
		for _s: int in range(sub):
			_app.sim.step(SimConstants.DEFAULT_FIXED_DT_S)
		_app.stand_visual.update_from_state(_app.sim.state, _app.cutaway_enabled)
		_app.workshop.update_exposure_and_glow(dt, _app.sim.state.flame_luminance, true)
		_app.hud.update_hud(
			_app.sim.state, _app.time_control, _app.evaluator, _app.save_manager,
			"", _app.cutaway_enabled, false, "",
			_app.sim.get_osc_dp_history(), _app.sim.get_osc_v_history(),
			_app.sim.get_trend_thrust_history(), _app.sim.get_trend_wall_c_history(),
			_app.lights_on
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
