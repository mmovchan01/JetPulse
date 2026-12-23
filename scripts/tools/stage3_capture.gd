extends SceneTree

## Automated Stage 3 capture proving Level 1 regression + opaque metal fix AND Level 2
## Lockwood-Hiller U-tube dynamics (standing wave cutaway, crouched twin exhaust plumes,
## slow-mo/strobe, short vs long frequency shift, overheat lesson, Level 3 unlock).
## Refuses --headless dummy renderer with exit code 1.

const OUT_DIR: String = "res://artifacts/screenshots"


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("ERROR: stage3_capture.gd requires a real display/renderer (cannot run with --headless).")
		quit(1)
		return
	call_deferred("_run_sequence")


func _run_sequence() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var scene_res: PackedScene = load("res://scenes/main.tscn")
	if scene_res == null:
		printerr("ERROR: Could not load res://scenes/main.tscn")
		quit(1)
		return

	var app: MainApp = scene_res.instantiate() as MainApp
	root.add_child(app)
	await _wait_frames(8)

	app.skip_save_on_exit = true
	app.evaluator = MissionEvaluator.new()
	app.utube_evaluator = UTubeMissionEvaluator.new()
	app.save_manager.journal.clear()
	app.hud.hide_welcome_screen()
	app.time_control.paused = true
	app.player.input_locked = true
	app.workshop.apply_quality_preset(2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# 1. Level 1 regression check (proves opaque lid/throat fix 7c13f85 + glass jar still works!)
	app.cutaway_enabled = false
	app.sim.set_assembly(true, true, true)
	app.sim.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	app.sim.set_lid_preset(JamJarParams.LidPreset.STANDARD, true)
	app.sim.set_throttle(0.45)
	_step_l1(app, 2.2, 0.2, 1.0, false)
	app.player.global_position = Vector3(0.08, 0.05, -0.78)
	app.player.force_crouch_state(true, true)
	app.player.set_view_angles(0.08, -0.20)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_01_l1_regression.png")

	# 2. Switch to Level 2 (Lockwood-Hiller U-tube) — assembled bench framing
	app.switch_to_level(2, true)
	app.utube_sim.set_assembly(true, true, true)
	app.utube_sim.set_material(UTubeParams.MaterialType.STAINLESS_STEEL, true)
	app.utube_sim.set_length_preset(UTubeParams.LengthPreset.STANDARD, true)
	app.utube_sim.set_throttle(0.0)
	app.utube_visual.update_from_state(app.utube_sim.state, false)
	app.player.global_position = Vector3(-0.08, 0.05, -0.32)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(-0.08, -0.22)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_02_l2_assembled.png")

	# 3. Ignition spark & initial combustion pulse
	app.utube_sim.set_throttle(0.50)
	_step_l2(app, 0.65, 0.1, 1.2, false)
	app.player.global_position = Vector3(-0.18, 0.05, -0.45)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(-0.14, -0.22)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_03_l2_ignition.png")

	# 4. Cutaway standing wave (lambda/2 antinode in bend, nodes at open ends, Russian legend)
	app.utube_sim.set_length_preset(UTubeParams.LengthPreset.SHORT, true)
	_step_l2(app, 5.4, 0.0, 0.8, true)
	app.cutaway_enabled = true
	app.player.global_position = Vector3(0.0, 0.05, -0.46)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(0.0, -0.18)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_04_l2_cutaway_wave.png")

	# 5. Crouched right at BOTH open ends during operation -> pulsating twin exhaust plumes!
	app.cutaway_enabled = false
	app.player.global_position = Vector3(0.72, 0.05, -0.86)
	app.player.force_crouch_state(true, true)
	app.player.set_view_angles(0.46, -0.02)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_05_l2_crouched_exhaust.png")

	# 6. Slow-motion 1/100x + strobe @ 90° + cutaway standing-wave cursor
	app.cutaway_enabled = true
	app.time_control.set_scale_index(2)
	app.time_control.set_strobe_enabled(true)
	app.time_control.set_strobe_phase_deg(90.0)
	app.player.global_position = Vector3(-0.04, 0.05, -0.58)
	app.player.force_crouch_state(true, true)
	app.player.set_view_angles(-0.02, -0.12)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_06_l2_slowmo_strobe.png")

	# 7. Long U-tube (1.55 m) visibly stretched along brass ruler -> lower frequency reading!
	app.time_control.set_scale_index(0)
	app.time_control.set_strobe_enabled(false)
	app.utube_sim.set_length_preset(UTubeParams.LengthPreset.LONG, true)
	_step_l2(app, 3.2, -1.0, -1.0, true)
	app.player.global_position = Vector3(0.04, 0.05, -0.34)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(0.02, -0.20)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_07_l2_long_tube.png")

	# 8. Thin aluminum overheat glow + causal Russian jar-vs-tube comparison debrief card
	app.cutaway_enabled = false
	app.utube_sim.set_material(UTubeParams.MaterialType.THIN_ALUMINUM, true)
	app.utube_sim.set_throttle(0.68)
	_step_l2(app, 14.5, 0.1, 1.3, false)
	app.player.global_position = Vector3(-0.14, 0.05, -0.46)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(-0.10, -0.20)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_08_l2_overheat_debrief.png")

	# 9. Level 2 completed -> Level 3 unlocked summary modal
	app.utube_evaluator.mark_lesson_read(app.utube_sim.state)
	app.hud.show_level2_complete_screen(app.utube_evaluator)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage3_09_l2_complete.png")

	print("Saved 9 Stage 3 screenshots to " + abs_dir)
	app.queue_free()
	await _wait_frames(2)
	quit(0)


func _step_l1(app: MainApp, duration_s: float, ign_s: float, ign_e: float, cut_on: bool) -> void:
	var dt: float = SimConstants.DEFAULT_FIXED_DT_S
	for i: int in range(int(round(duration_s / dt))):
		var t: float = float(i) * dt
		if ign_s >= 0.0:
			app.sim.set_igniter_active(t >= ign_s and t < ign_e)
		app.sim.step(dt)
		app.evaluator.evaluate(app.sim.state, cut_on, dt)
	app.stand_visual.update_from_state(app.sim.state, cut_on)


func _step_l2(app: MainApp, duration_s: float, ign_s: float, ign_e: float, cut_on: bool) -> void:
	var dt: float = SimConstants.DEFAULT_FIXED_DT_S
	for i: int in range(int(round(duration_s / dt))):
		var t: float = float(i) * dt
		if ign_s >= 0.0:
			app.utube_sim.set_igniter_active(t >= ign_s and t < ign_e)
		app.utube_sim.step(dt)
		app.utube_evaluator.evaluate(app.utube_sim.state, cut_on, dt)
	app.utube_visual.update_from_state(app.utube_sim.state, cut_on)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _save_png(path: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(path)
		print("Captured: " + path)
