extends SceneTree

## Automated representative Stage 1 run capturing displayed-window Forward+ screenshots:
##   artifacts/screenshots/stage1_01_ignition.png
##   artifacts/screenshots/stage1_02_stable_glass_pulses.png
##   artifacts/screenshots/stage1_03_metal_cutaway.png
##   artifacts/screenshots/stage1_04_glass_failure.png
##   artifacts/screenshots/stage1_05_mission_complete.png
## Refuses --headless dummy renderer with exit code 1.

const OUT_DIR: String = "res://artifacts/screenshots"


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("ERROR: stage1_capture.gd requires a real display/renderer (cannot run with --headless).")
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

	# Keep simulation driven deterministically by this script & never pollute player's save.json
	app.skip_save_on_exit = true
	app.evaluator = MissionEvaluator.new()
	app.save_manager.journal.clear()
	app.time_control.paused = true
	app.player.input_locked = true
	app.workshop.apply_quality_preset(2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# 0. Capture welcoming onboarding screen over live sunlit golden-hour workshop
	app.player.global_position = Vector3(-0.32, 0.05, -0.22)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(-0.22, -0.24)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage1_00_welcome.png")
	app.hud.hide_welcome_screen()
	await _wait_frames(1)
	app.player.set_input_locked(true)
	app.time_control.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# 1. Mission 1 representative run: assemble Aluminum Can -> run > 5.5 s (unlocks sandbox!)
	app.sim.set_assembly(true, true, true)
	app.sim.set_vessel_type(JamJarParams.VesselType.ALUMINUM_CAN, true)
	app.sim.set_lid_preset(JamJarParams.LidPreset.STANDARD, true)
	app.sim.set_throttle(0.45)
	_step_sim(app, 6.0, 0.7, 1.9, false)

	# Steel can cutaway view showing opaque metal made semi-transparent + live field
	app.sim.set_vessel_type(JamJarParams.VesselType.STEEL_CAN, true)
	app.sim.set_lid_preset(JamJarParams.LidPreset.WIDE_THROAT, true)
	app.sim.set_throttle(0.45)
	_step_sim(app, 3.6, 0.7, 1.9, true)
	app.cutaway_enabled = true
	app.player.global_position = Vector3(-0.18, 0.05, -0.60)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(-0.18, -0.26)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage1_03_metal_cutaway.png")

	# 2. Switch to Glass Jar: capture ignition spark moment (wide workbench framing)
	app.cutaway_enabled = false
	app.sim.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	app.sim.set_lid_preset(JamJarParams.LidPreset.STANDARD, true)
	app.sim.set_throttle(0.45)
	_step_sim(app, 0.85, 0.7, 1.9, false)
	app.player.global_position = Vector3(-0.24, 0.05, -0.35)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(-0.18, -0.30)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage1_01_ignition.png")

	# 3. Closer elevated view of Glass Jar during stable pulsing combustion
	_step_sim(app, 2.5, 0.0, 0.8, false)
	app.player.global_position = Vector3(0.06, 0.05, -0.68)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(0.06, -0.24)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage1_02_stable_glass_pulses.png")

	# 4. Continue running Glass Jar until thermal shock cracks & shatters with Russian debrief
	_step_sim(app, 7.0, -1.0, -1.0, false)
	app.player.global_position = Vector3(0.10, 0.05, -0.64)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(0.10, -0.28)
	await _wait_frames(10)
	_save_png(abs_dir + "/stage1_04_glass_failure.png")

	# 5. Acknowledge glass explanation -> triggers Level 1 mission-complete summary screen
	app.evaluator.mark_glass_explanation_read(app.sim.state)
	app.save_manager.append_journal(app.evaluator.drain_journal_entries())
	app.hud.show_mission_complete_screen(app.evaluator)
	await _wait_frames(8)
	_save_png(abs_dir + "/stage1_05_mission_complete.png")

	print("Saved 6 Stage 1 screenshots to " + abs_dir)
	app.queue_free()
	await _wait_frames(2)
	quit(0)


func _step_sim(app: MainApp, duration_s: float, ign_start_s: float, ign_end_s: float, cutaway_on: bool) -> void:
	var dt: float = SimConstants.DEFAULT_FIXED_DT_S
	var steps: int = int(round(duration_s / dt))
	for i: int in range(steps):
		var rel_t: float = float(i) * dt
		if ign_start_s >= 0.0:
			app.sim.set_igniter_active(rel_t >= ign_start_s and rel_t < ign_end_s)
		else:
			app.sim.set_igniter_active(false)
		app.sim.step(dt)
		app.evaluator.evaluate(app.sim.state, cutaway_on, dt)
	app.save_manager.append_journal(app.evaluator.drain_journal_entries())
	app.stand_visual.update_from_state(app.sim.state, cutaway_on)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame
	await RenderingServer.frame_post_draw


func _save_png(abs_path: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		printerr("ERROR: Failed to capture viewport image for " + abs_path)
		return
	var err: Error = img.save_png(abs_path)
	if err != OK:
		printerr("ERROR: save_png failed (%d) for %s" % [err, abs_path])
	else:
		print("Captured: " + abs_path)
