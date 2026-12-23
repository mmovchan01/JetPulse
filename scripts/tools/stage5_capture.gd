extends SceneTree

## Stage 5 (Level 4: Turbocharger-Based Gas Turbine) visual screenshot capture tool.
## Captures 9 Forward+ GPU PNGs into user://screenshots/stage5/ and REFUSES --headless.

const OUT_DIR: String = "user://screenshots/stage5"


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("stage5_capture.gd requires Forward+ GPU rendering (do NOT pass --headless).")
		quit(2)
		return
	call_deferred("_run")


func _run() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: MainApp = packed.instantiate() as MainApp
	main.skip_save_on_exit = true
	root.add_child(main)
	await _wait_frames(8)

	main.hud.hide_welcome_screen()
	main.switch_to_level(4, true)
	main.player.set_input_locked(false)
	main.time_control.paused = false
	await _wait_frames(4)

	# 01: Disassembled 5-part workbench view
	_aim_cam(main, Vector3(-0.35, 1.38, 1.32), Vector3(0.0, 0.92, -1.65))
	await _save_shot("stage5_01_disassembled.png")

	# 02: Assembled Standard T3 Bench ready for start
	main.turbine_sim.params.stand_installed = true
	main.turbine_sim.params.compressor_installed = true
	main.turbine_sim.params.combustor_installed = true
	main.turbine_sim.params.turbine_installed = true
	main.turbine_sim.params.oil_system_installed = true
	main.turbine_sim.reset_fault_only()
	await _wait_frames(6)
	_aim_cam(main, Vector3(0.0, 1.24, -0.58), Vector3(0.0, 1.02, -1.65))
	await _save_shot("stage5_02_assembled.png")

	# 03: Clean Brayton cruise (lights ON)
	_drive_to_cruise(main.turbine_sim, 22.0)
	main.cutaway_enabled = false
	main.set_lights_on(true, true)
	await _wait_frames(8)
	await _save_shot("stage5_03_cruise_lights_on.png")

	# 04: Cutaway distinguishing Compressor | Combustor | Turbine zones (lights ON)
	main.cutaway_enabled = true
	await _wait_frames(12)
	await _save_shot("stage5_04_cutaway_zones.png")

	# 05: Cutaway continuous glow (lights OFF)
	main.set_lights_on(false, true)
	await _wait_frames(12)
	await _save_shot("stage5_05_cutaway_dark.png")

	# 06: Crouch at intake bellmouth showing airflow response cue
	main.set_lights_on(true, true)
	main.player.force_crouch_state(true, true)
	main.turbine_sim.state.intake_crouch_factor = 0.95
	_aim_cam(main, Vector3(-0.78, 1.06, -1.02), Vector3(-0.34, 1.05, -1.65))
	await _wait_frames(10)
	await _save_shot("stage5_06_crouch_intake.png")
	main.player.force_crouch_state(false, true)
	main.turbine_sim.state.intake_crouch_factor = 0.0

	# 07: Compressor surge blowback puff & negative margin
	main.turbine_sim.set_preset(TurbineParams.RigPreset.RESTRICTED_SURGE_RIG)
	main.turbine_sim.params.stand_installed = true
	main.turbine_sim.params.compressor_installed = true
	main.turbine_sim.params.combustor_installed = true
	main.turbine_sim.params.turbine_installed = true
	main.turbine_sim.params.oil_system_installed = true
	main.turbine_sim.reset_fault_only()
	_drive_to_surge(main.turbine_sim)
	_aim_cam(main, Vector3(-0.12, 1.24, -0.58), Vector3(-0.08, 1.04, -1.65))
	await _wait_frames(10)
	await _save_shot("stage5_07_surge_blowback.png")

	# 08: Hot start causal failure & Russian debrief modal
	main.turbine_sim.set_preset(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	main.turbine_sim.reset_fault_only()
	main.cutaway_enabled = false
	for i: int in range(2500):
		var t: float = float(i) * 0.002
		main.turbine_sim.params.starter_active = true
		main.turbine_sim.params.igniter_active = t >= 0.8
		main.turbine_sim.params.fuel_valve = 0.62 if t >= 0.8 else 0.0
		main.turbine_sim.step(0.002)
	await _wait_frames(8)
	await _save_shot("stage5_08_hot_start_debrief.png")

	# 09: [Esc] Level 4 Bench Controls & Career Node 4
	main.hud.set_overlay_open(true)
	await _wait_frames(6)
	await _save_shot("stage5_09_esc_drawer.png")

	print("Stage 5 captures written to: " + abs_dir)
	quit(0)


func _drive_to_cruise(sim: TurbineSim, dur_s: float) -> void:
	for i: int in range(int(round(dur_s / 0.002))):
		var t: float = float(i) * 0.002
		if t < 1.5:
			sim.params.starter_active = true; sim.params.igniter_active = false; sim.params.fuel_valve = 0.0; sim.params.oil_pump_on = true; sim.params.load_demand = 0.0
		elif sim.state.rpm < 36000.0 and t < 8.5:
			sim.params.starter_active = true; sim.params.igniter_active = true; sim.params.fuel_valve = 0.16; sim.params.load_demand = 0.0
		elif t < 11.5:
			sim.params.starter_active = false; sim.params.igniter_active = false; sim.params.fuel_valve = 0.24; sim.params.load_demand = 0.0
		elif t < 14.5:
			sim.params.fuel_valve = 0.34; sim.params.load_demand = 0.15
		else:
			sim.params.fuel_valve = 0.44; sim.params.load_demand = 0.45
		sim.step(0.002)


func _drive_to_surge(sim: TurbineSim) -> void:
	for i: int in range(9500):
		var t: float = float(i) * 0.002
		if t < 1.5:
			sim.params.starter_active = true; sim.params.igniter_active = false; sim.params.fuel_valve = 0.0; sim.params.intake_throttle = 1.0
		elif sim.state.rpm < 36000.0 and t < 8.5:
			sim.params.starter_active = true; sim.params.igniter_active = true; sim.params.fuel_valve = 0.16; sim.params.intake_throttle = 1.0
		elif t < 11.5:
			sim.params.starter_active = false; sim.params.igniter_active = false; sim.params.fuel_valve = 0.24; sim.params.intake_throttle = 1.0
		elif t < 14.5:
			sim.params.fuel_valve = 0.34; sim.params.load_demand = 0.15; sim.params.intake_throttle = 1.0
		else:
			sim.params.fuel_valve = 0.28; sim.params.load_demand = 0.90; sim.params.intake_throttle = 0.68
		sim.step(0.002)
		if sim.state.in_surge and sim.state.surge_intensity > 0.65:
			break


func _aim_cam(main: MainApp, pos: Vector3, look_at_pt: Vector3) -> void:
	main.player.camera_pivot.global_position = pos
	main.player.camera_pivot.look_at(look_at_pt, Vector3.UP)


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _save_shot(fname: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR.path_join(fname))
		print("Saved " + fname)
