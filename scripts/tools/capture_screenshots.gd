extends SceneTree

## Displayed-window screenshot script for Stage 0.
## Requires a real display & Forward+ renderer (exits 1 under --headless dummy renderer).
## Saves:
##   artifacts/screenshots/01_standing_view.png
##   artifacts/screenshots/02_crouched_bench_view.png
##   artifacts/screenshots/03_inspection_view.png

const OUT_DIR: String = "res://artifacts/screenshots"


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("ERROR: capture_screenshots.gd requires a real display/renderer (cannot run with --headless).")
		quit(1)
		return
	call_deferred("_run_capture")


func _run_capture() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var scene_res: PackedScene = load("res://scenes/main.tscn")
	if scene_res == null:
		printerr("ERROR: Could not load res://scenes/main.tscn")
		quit(1)
		return

	var app: Stage0Main = scene_res.instantiate() as Stage0Main
	root.add_child(app)
	await _wait_frames(8)

	# Keep mouse cursor released for automated capture
	app.player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# 1. Standing view framing bench, test-stand socket, generic part, shelf, and warm lamp
	app.player.global_position = Vector3(0.45, 0.05, 0.25)
	app.player.force_crouch_state(false, true)
	app.player.set_view_angles(0.28, -0.22)
	await _wait_frames(6)
	_save_png(abs_dir + "/01_standing_view.png")

	# 2. Crouched close bench view looking at socket & generic part
	app.generic_part.snap_to_socket(app.workshop.bench_socket.global_position, 0.35)
	app.player.global_position = Vector3(0.0, 0.05, -0.92)
	app.player.force_crouch_state(true, true)
	app.player.set_view_angles(0.0, 0.08)
	await _wait_frames(6)
	_save_png(abs_dir + "/02_crouched_bench_view.png")

	# 3. Orbit inspection view close around the generic part
	app.player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	app.player.force_inspect_mode(true)
	await _wait_frames(8)
	_save_png(abs_dir + "/03_inspection_view.png")

	print("Saved 3 screenshots to " + abs_dir)
	quit(0)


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
