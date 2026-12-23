extends SceneTree

## Stage 6 Forward+ visual verification capture script (Level 5 Small Turbojet — 10 PNGs).
## Refuses --headless / Dummy rendering! Run on GPU with:
##   godot4 --path . --script res://scripts/tools/stage6_capture.gd

const OUT_DIR: String = "res://captures/stage6"


func _init() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_video_adapter_name() == "":
		push_error("stage6_capture.gd requires Forward+ GPU rendering — refusing --headless.")
		quit(2)
		return
	call_deferred("_run")


func _save(tag: String) -> void:
	for _i: int in range(6):
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png("%s/%s.png" % [OUT_DIR, tag])
		print("Saved %s/%s.png" % [OUT_DIR, tag])


func _place_cam(main_app: MainApp, pos: Vector3, look_at_pt: Vector3) -> void:
	main_app.player.global_position = Vector3(pos.x, pos.y - 1.55, pos.z)
	main_app.player.camera.global_position = pos
	main_app.player.camera.look_at(look_at_pt, Vector3.UP)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main_app: MainApp = packed.instantiate() as MainApp
	main_app.skip_save_on_exit = true
	root.add_child(main_app)
	await process_frame
	main_app.hud.hide_welcome_screen()
	main_app.switch_to_level(5, true)
	main_app.player.set_input_locked(false)
	main_app.time_control.paused = false
	var bp: Vector3 = Vector3(WorkshopBuilder.BENCH_POS.x, WorkshopBuilder.BENCH_TOP_Y + TurbojetVisual.CENTER_Y, WorkshopBuilder.BENCH_POS.z)

	# 1. Disassembled ghost silhouettes + bench parts
	_place_cam(main_app, bp + Vector3(-0.35, 0.42, 1.38), bp)
	await _save("01_disassembled")

	# 2. Assembled hero 3/4 view (inline sled + load cell)
	main_app.turbojet_sim.params.set_assembly(true, true, true, true, true)
	main_app.turbojet_sim.reset(true)
	await _save("02_assembled_hero")

	# 3. Clean idle steady state
	main_app.turbojet_sim.params.starter_active = true
	for _a: int in range(800): main_app.turbojet_sim.step(0.002)
	main_app.turbojet_sim.params.fuel_cutoff = false
	main_app.turbojet_sim.params.igniter_active = true
	main_app.turbojet_sim.params.throttle = 0.05
	for _b: int in range(1900): main_app.turbojet_sim.step(0.002)
	main_app.turbojet_sim.params.starter_active = false
	main_app.turbojet_sim.params.igniter_active = false
	for _c: int in range(1000): main_app.turbojet_sim.step(0.002)
	await _save("03_idle_steady")

	# 4. Full thrust cutaway (stations 1-5, NO fake Mach diamonds)
	main_app.cutaway_enabled = true
	main_app.turbojet_sim.params.throttle = 1.0
	for _d: int in range(3600): main_app.turbojet_sim.step(0.002)
	_place_cam(main_app, bp + Vector3(0.0, 0.14, 1.08), bp)
	await _save("04_full_thrust_cutaway")

	# 5. Lights-off dark-room exhaust glow (clean converging plume, no diamonds)
	main_app.set_lights_on(false)
	_place_cam(main_app, bp + Vector3(0.75, 0.20, 0.92), bp + Vector3(0.32, 0.0, 0.0))
	await _save("05_lights_off_exhaust")
	main_app.set_lights_on(true)

	# 6. Intake crouch close-up
	main_app.cutaway_enabled = false
	main_app.player.is_crouching = true
	_place_cam(main_app, bp + Vector3(-0.92, 0.02, 0.28), bp + Vector3(-0.34, 0.0, 0.0))
	await _save("06_intake_crouch")
	main_app.player.is_crouching = false

	# 7. Surge cutaway crimson oscillation
	main_app.turbojet_sim.set_preset(TurbojetParams.RigPreset.TIGHT_NOZZLE_SURGE)
	main_app.turbojet_sim.params.intake_throttle = 0.50
	main_app.turbojet_sim.params.starter_active = true
	for _e: int in range(800): main_app.turbojet_sim.step(0.002)
	main_app.turbojet_sim.params.fuel_cutoff = false
	main_app.turbojet_sim.params.igniter_active = true
	main_app.turbojet_sim.params.throttle = 0.08
	for _f: int in range(1900): main_app.turbojet_sim.step(0.002)
	main_app.turbojet_sim.params.starter_active = false
	main_app.turbojet_sim.params.igniter_active = false
	main_app.turbojet_sim.params.throttle = 0.58
	for _g: int in range(2500): main_app.turbojet_sim.step(0.002)
	main_app.cutaway_enabled = true
	_place_cam(main_app, bp + Vector3(0.0, 0.14, 1.08), bp)
	await _save("07_surge_cutaway")

	# 8. Hot-start debrief & dry-crank cooldown modal
	main_app.turbojet_sim.set_preset(TurbojetParams.RigPreset.STANDARD_KJ80)
	main_app.turbojet_sim.params.starter_active = true
	for _h: int in range(400): main_app.turbojet_sim.step(0.002)
	main_app.turbojet_sim.params.fuel_cutoff = false
	main_app.turbojet_sim.params.igniter_active = true
	main_app.turbojet_sim.params.throttle = 0.72
	for _k: int in range(2000): main_app.turbojet_sim.step(0.002)
	await _save("08_hot_start_debrief")

	# 9. Esc bench & sandbox drawer
	main_app.hud.set_overlay_open(true)
	await _save("09_bench_sandbox_ui")

	# 10. Career finale summary screen (real accumulated stats L1..L5)
	main_app.hud.set_overlay_open(false)
	main_app.hud.show_career_finale_screen(
		main_app.evaluator, main_app.utube_evaluator, main_app.valved_evaluator,
		main_app.turbine_evaluator, main_app.turbojet_evaluator, main_app.save_manager
	)
	await _save("10_career_finale")

	quit(0)
