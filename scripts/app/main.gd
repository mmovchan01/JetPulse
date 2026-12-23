class_name MainApp
extends Node3D

## Orchestrates Stage 1 (Level 1 — Playable Jam-Jar Slice):
## workshop, FP player (with head collision & head-bob), 3-part physical assembly
## (stand mount + 3 vessels + 3 lids/necks), Helmholtz simulation, procedural audio,
## cutaway, 1/10 & 1/100 slow motion, strobe, career (3 missions + locked Level 2), and Russian UI.

var workshop: WorkshopBuilder
var player: PlayerController
var stand_visual: JamJarVisual
var audio_synth: EngineAudioSynth
var hud: HudController

var sim: JamJarSim
var time_control: TimeControl
var evaluator: MissionEvaluator
var save_manager: SaveManager

var cutaway_enabled: bool = false
var skip_save_on_exit: bool = false
var _inspect_active: bool = false
var _inspect_label_ru: String = ""
var _loose_parts: Array[LoosePart] = []
var _save_timer_s: float = 0.0


func _ready() -> void:
	sim = JamJarSim.new()
	# Start Stage 1 ready to assemble (stand empty, all 3 vessels & 3 lids on the workbench)
	sim.set_assembly(false, false, false)

	time_control = TimeControl.new(SimConstants.DEFAULT_FIXED_DT_S)
	evaluator = MissionEvaluator.new()
	save_manager = SaveManager.new()
	save_manager.load_progress(evaluator)

	workshop = WorkshopBuilder.new()
	add_child(workshop)
	workshop.build_workshop()
	workshop.apply_quality_preset(save_manager.quality_preset)
	workshop.set_sdfgi_enabled(save_manager.sdfgi_enabled)

	stand_visual = JamJarVisual.new()
	stand_visual.position = Vector3(WorkshopBuilder.BENCH_POS.x, WorkshopBuilder.BENCH_TOP_Y, WorkshopBuilder.BENCH_POS.z)
	add_child(stand_visual)
	stand_visual.set_shimmer_enabled(save_manager.quality_preset >= 1)

	_spawn_workbench_parts()

	player = PlayerController.new()
	player.position = Vector3(0.0, 0.05, -0.35)
	add_child(player)
	player.set_inspect_anchor(stand_visual)
	player.interact_requested.connect(_on_player_interact)
	player.part_swap_requested.connect(_on_part_swap)
	player.inspect_state_changed.connect(_on_inspect_changed)

	audio_synth = EngineAudioSynth.new()
	audio_synth.volume = save_manager.master_volume
	add_child(audio_synth)
	audio_synth.reset_counters(sim.state)

	hud = HudController.new()
	add_child(hud)
	_connect_hud_signals()

	player.set_input_locked(true)
	time_control.paused = true
	hud.welcome_dismissed.connect(func() -> void:
		if not hud._overlay.visible and not hud._summary_modal.visible:
			player.set_input_locked(false)
			time_control.paused = false
			player.call_deferred("request_mouse_capture")
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if hud.is_welcome_open():
			hud.hide_welcome_screen()
			return
		if hud._summary_modal.visible:
			hud.hide_summary_screen()
			player.set_input_locked(false)
			time_control.paused = false
			return
		var open: bool = not hud.is_overlay_open()
		hud.set_overlay_open(open)
		player.set_input_locked(open)
		time_control.paused = open
	elif event.is_action_pressed("toggle_cursor"):
		if not player.input_locked:
			player.set_cursor_free(not player.cursor_free)
	elif event.is_action_pressed("cutaway"):
		cutaway_enabled = not cutaway_enabled
		hud.push_toast("Режим разреза: " + ("ВКЛ" if cutaway_enabled else "ВЫКЛ"))
	elif event.is_action_pressed("slow_motion"):
		var sc: float = time_control.cycle_slow_motion()
		var txt: String = "1×"
		if sc < 0.05:
			txt = "1/100"
		elif sc < 0.5:
			txt = "1/10"
		hud.push_toast("Скорость симуляции: " + txt)
	elif event.is_action_pressed("strobe"):
		time_control.set_strobe_enabled(not time_control.strobe_enabled)
		hud.push_toast("Стробоскоп: " + ("ВКЛ (%.0f°)" % time_control.strobe_phase_deg if time_control.strobe_enabled else "ВЫКЛ"))
	elif event.is_action_pressed("strobe_prev"):
		time_control.set_strobe_enabled(true)
		time_control.set_strobe_phase_deg(time_control.strobe_phase_deg - 15.0)
		hud.push_toast("Фаза строба: %.0f° (%s)" % [time_control.strobe_phase_deg, HudController._phase_name_ru(time_control.strobe_phase_deg)])
	elif event.is_action_pressed("strobe_next"):
		time_control.set_strobe_enabled(true)
		time_control.set_strobe_phase_deg(time_control.strobe_phase_deg + 15.0)
		hud.push_toast("Фаза строба: %.0f° (%s)" % [time_control.strobe_phase_deg, HudController._phase_name_ru(time_control.strobe_phase_deg)])
	elif event.is_action_pressed("reset_experiment"):
		_reset_experiment()


func _process(delta: float) -> void:
	var steps: int = time_control.advance(sim, delta)
	var sim_dt_advanced: float = float(steps) * SimConstants.DEFAULT_FIXED_DT_S
	if sim_dt_advanced > 0.0:
		evaluator.evaluate(sim.state, cutaway_enabled, sim_dt_advanced)
		for note: String in evaluator.drain_notifications():
			hud.push_toast(note)
		var new_entries: Array[Dictionary] = evaluator.drain_journal_entries()
		if not new_entries.is_empty():
			save_manager.append_journal(new_entries)
			save_manager.save_progress(evaluator)
		if evaluator.consume_all_complete_flag():
			hud.show_mission_complete_screen(evaluator)
			player.set_input_locked(true)
			time_control.paused = true

	var display_state: JamJarState = time_control.get_display_state(sim)
	var hov_id: String = ""
	if player.current_target_node != null and player.current_target_node.has_meta("interact_id"):
		hov_id = str(player.current_target_node.get_meta("interact_id"))
	stand_visual.set_hovered_interact(hov_id)
	stand_visual.update_from_state(display_state, cutaway_enabled)
	audio_synth.synthesize(sim.state, time_control.get_time_scale(), time_control.paused)

	hud.update_hud(
		display_state,
		time_control,
		evaluator,
		save_manager,
		player.current_prompt_ru,
		cutaway_enabled,
		_inspect_active,
		_inspect_label_ru,
		sim.get_osc_dp_history(),
		sim.get_osc_v_history(),
		sim.get_trend_thrust_history(),
		sim.get_trend_wall_c_history()
	)

	_save_timer_s += delta
	if _save_timer_s >= 10.0:
		_save_timer_s = 0.0
		save_manager.save_progress(evaluator)


func _exit_tree() -> void:
	if not skip_save_on_exit and save_manager != null and evaluator != null:
		save_manager.save_progress(evaluator)


func _spawn_workbench_parts() -> void:
	var norm_tex: ImageTexture = ProceduralTextures.make_brushed_metal_normal(128)
	var scratch_tex: ImageTexture = ProceduralTextures.make_scratch_roughness(256)
	# 3 detailed interchangeable vessels on left side of bench (actual hero lathe meshes!)
	var vessel_specs: Array[Dictionary] = [
		{"id": "v_al", "name": "Алюминиевая банка (0.5 л)", "preset": JamJarParams.VesselType.ALUMINUM_CAN, "x": -0.84, "r": 0.044, "h": 0.130, "col": Color(0.82, 0.85, 0.89), "accent": Color(0.18, 0.44, 0.72), "alpha": 1.0},
		{"id": "v_gl", "name": "Стеклянная банка (1.2 л)", "preset": JamJarParams.VesselType.GLASS_JAR, "x": -0.68, "r": 0.056, "h": 0.155, "col": Color(0.56, 0.80, 0.82), "accent": Color(0.56, 0.80, 0.82), "alpha": 0.22},
		{"id": "v_st", "name": "Стальная банка (1.8 л)", "preset": JamJarParams.VesselType.STEEL_CAN, "x": -0.50, "r": 0.064, "h": 0.175, "col": Color(0.46, 0.45, 0.43), "accent": Color(0.72, 0.36, 0.14), "alpha": 1.0},
	]
	for vs: Dictionary in vessel_specs:
		var part: LoosePart = LoosePart.new()
		var preset_v: int = int(vs["preset"])
		var vm: ArrayMesh = JamJarVisual.build_vessel_mesh(preset_v, float(vs["r"]), float(vs["h"]))
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		var c: Color = vs["col"]
		var a: float = float(vs["alpha"])
		if a < 1.0:
			mat.albedo_color = Color(c.r, c.g, c.b, a)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 0.06
			mat.metallic = 0.02
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.72
			mat.clearcoat_roughness = 0.06
		else:
			mat.albedo_texture = ProceduralTextures.make_can_band_texture(c, vs["accent"])
			mat.metallic = 0.86
			mat.roughness = 0.30 if preset_v == JamJarParams.VesselType.ALUMINUM_CAN else 0.42
			mat.roughness_texture = scratch_tex
			mat.cull_mode = BaseMaterial3D.CULL_BACK
			mat.normal_enabled = true
			mat.normal_texture = norm_tex
			mat.normal_scale = 0.10
		var vh: float = float(vs["h"])
		var pos: Vector3 = Vector3(WorkshopBuilder.BENCH_POS.x + float(vs["x"]), WorkshopBuilder.BENCH_TOP_Y + vh * 0.5 + 0.002, WorkshopBuilder.BENCH_POS.z + 0.08)
		part.setup(str(vs["id"]), str(vs["name"]), "vessel", preset_v, vm, mat, pos, vh)
		if a >= 1.0:
			# Bare brushed raw-metal inner lining so spare cans have real metallic texture inside (never painted stripes or hollow void!)
			var inner_mi: MeshInstance3D = MeshInstance3D.new()
			inner_mi.mesh = JamJarVisual.build_vessel_inner_mesh(preset_v, float(vs["r"]), vh)
			var in_mat: StandardMaterial3D = StandardMaterial3D.new()
			in_mat.albedo_color = Color(0.56, 0.58, 0.62) if preset_v == JamJarParams.VesselType.ALUMINUM_CAN else Color(0.32, 0.30, 0.28)
			in_mat.metallic = 0.88
			in_mat.roughness = 0.46
			in_mat.roughness_texture = scratch_tex
			in_mat.normal_enabled = true
			in_mat.normal_texture = norm_tex
			in_mat.normal_scale = 0.14
			in_mat.cull_mode = BaseMaterial3D.CULL_BACK
			inner_mi.material_override = in_mat
			part.add_child(inner_mi)
		else:
			for ch: Node in part.get_children():
				if ch is MeshInstance3D:
					(ch as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		_loose_parts.append(part)

	# 3 detailed hollow flanged lids/necks placed cleanly in front-right (unobstructing CRT oscilloscope!)
	var lid_specs: Array[Dictionary] = [
		{"id": "lid_std", "name": "Крышка А (стандартная)", "preset": JamJarParams.LidPreset.STANDARD, "x": 0.42, "in_r": 0.016, "h": 0.036, "col": Color(0.76, 0.58, 0.28)},
		{"id": "lid_wide", "name": "Крышка Б (широкая)", "preset": JamJarParams.LidPreset.WIDE_THROAT, "x": 0.56, "in_r": 0.022, "h": 0.032, "col": Color(0.68, 0.48, 0.24)},
		{"id": "lid_long", "name": "Крышка В (длинная узкая)", "preset": JamJarParams.LidPreset.LONG_NECK, "x": 0.70, "in_r": 0.012, "h": 0.056, "col": Color(0.46, 0.56, 0.64)},
	]
	for spec: Dictionary in lid_specs:
		var part: LoosePart = LoosePart.new()
		var lh: float = float(spec["h"])
		var lm: ArrayMesh = JamJarVisual.build_flanged_lid_mesh(float(spec["in_r"]), 0.048, lh)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = spec["col"]
		mat.metallic = 0.86
		mat.roughness = 0.34
		mat.roughness_texture = scratch_tex
		mat.normal_enabled = true
		mat.normal_texture = norm_tex
		mat.normal_scale = 0.12
		var pos: Vector3 = Vector3(WorkshopBuilder.BENCH_POS.x + float(spec["x"]), WorkshopBuilder.BENCH_TOP_Y + 0.020, WorkshopBuilder.BENCH_POS.z + 0.24)
		part.setup(str(spec["id"]), str(spec["name"]), "lid", int(spec["preset"]), lm, mat, pos, 0.036)
		add_child(part)
		_loose_parts.append(part)


func _on_player_interact(interact_id: String) -> void:
	match interact_id:
		"stand_mount":
			sim.set_assembly(true, sim.state.vessel_installed, sim.state.lid_installed)
			hud.push_toast("Крепление стенда установлено.")
		"toggle_igniter":
			sim.set_igniter_active(not sim.state.igniter_active)
			if sim.state.igniter_active:
				save_manager.total_runs += 1
		"bump_throttle":
			var next_thr: float = sim.state.throttle + 0.10
			if next_thr > 1.02:
				next_thr = 0.0
			sim.set_throttle(next_thr)
			hud.push_toast("Подача топлива: %.0f %%" % (sim.state.throttle * 100.0))


func _on_part_swap(part: LoosePart) -> void:
	if part.role == "vessel":
		sim.set_assembly(true, true, sim.state.lid_installed)
		sim.set_vessel_type(part.preset_id, true)
		hud.push_toast("Установлен сосуд: " + CareerData.get_vessel_short_ru(part.preset_id))
	elif part.role == "lid":
		sim.set_assembly(true, sim.state.vessel_installed, true)
		sim.set_lid_preset(part.preset_id, true)
		hud.push_toast("Установлена крышка: " + CareerData.get_lid_short_ru(part.preset_id))


func _on_inspect_changed(active: bool, label_ru: String) -> void:
	_inspect_active = active
	_inspect_label_ru = label_ru


func _reset_experiment() -> void:
	sim.reset(true)
	time_control.reset()
	stand_visual.reset_visual_counters()
	audio_synth.reset_counters(sim.state)
	for lp: LoosePart in _loose_parts:
		lp.reset_home()
	hud.push_toast("Эксперимент сброшен: стенка охлаждена, резервуар полон.")


func _connect_hud_signals() -> void:
	hud.resume_requested.connect(func() -> void:
		hud.set_overlay_open(false)
		player.set_input_locked(false)
		time_control.paused = false
	)
	hud.reset_requested.connect(_reset_experiment)
	hud.refuel_requested.connect(func() -> void:
		sim.refuel_only()
		hud.push_toast("Резервуар дозаправлен.")
	)
	hud.debrief_visibility_changed.connect(func(vis: bool) -> void:
		if not hud.is_overlay_open() and not hud.is_welcome_open() and not hud._summary_modal.visible:
			player.set_cursor_free(vis)
	)
	hud.stand_toggled.connect(func(on: bool) -> void:
		sim.set_assembly(on, sim.state.vessel_installed, sim.state.lid_installed)
	)
	hud.assemble_all_requested.connect(func() -> void:
		sim.set_assembly(true, true, true)
		hud.push_toast("Стенд полностью собран: можно открывать топливо и давать искру!")
	)
	hud.vessel_selected.connect(func(vt: int) -> void:
		sim.set_vessel_type(vt, true)
		hud.push_toast("Сосуд: " + CareerData.get_vessel_short_ru(vt))
	)
	hud.lid_selected.connect(func(lp: int) -> void:
		sim.set_lid_preset(lp, true)
		hud.push_toast("Крышка: " + CareerData.get_lid_short_ru(lp))
	)
	hud.fuel_charge_changed.connect(func(kg: float) -> void:
		sim.set_fuel_charge_kg(kg)
	)
	hud.throttle_changed.connect(func(v: float) -> void: sim.set_throttle(v))
	hud.igniter_toggled.connect(func(on: bool) -> void:
		sim.set_igniter_active(on)
		if on:
			save_manager.total_runs += 1
	)
	hud.sandbox_geometry_changed.connect(func(vol_l: float, diam_mm: float, len_mm: float) -> void:
		if evaluator.sandbox_unlocked:
			sim.set_custom_geometry(vol_l / 1000.0, diam_mm / 1000.0, len_mm / 1000.0)
	)
	hud.cutaway_toggled.connect(func(on: bool) -> void: cutaway_enabled = on)
	hud.slow_motion_selected.connect(func(idx: int) -> void: time_control.set_scale_index(idx))
	hud.strobe_toggled.connect(func(on: bool) -> void: time_control.set_strobe_enabled(on))
	hud.strobe_phase_changed.connect(func(deg: float) -> void: time_control.set_strobe_phase_deg(deg))
	hud.quality_selected.connect(func(q: int) -> void:
		save_manager.quality_preset = q
		workshop.apply_quality_preset(q)
		stand_visual.set_shimmer_enabled(q >= 1)
		save_manager.save_progress(evaluator)
	)
	hud.sdfgi_toggled.connect(func(on: bool) -> void:
		save_manager.sdfgi_enabled = on
		workshop.set_sdfgi_enabled(on)
		save_manager.save_progress(evaluator)
		hud.push_toast("SDFGI: " + ("ВКЛ" if on else "ВЫКЛ"))
	)
	hud.csv_export_requested.connect(func() -> void:
		var path: String = save_manager.export_csv(sim.get_csv_text())
		if path != "":
			hud.push_toast("CSV сохранён (%d строк): %s" % [sim.get_csv_row_count(), path.get_file()])
		else:
			hud.push_toast("Не удалось сохранить CSV.")
	)
	hud.volume_changed.connect(func(vol: float) -> void:
		save_manager.master_volume = vol
		audio_synth.volume = vol
	)
	hud.glass_explanation_confirmed.connect(func() -> void:
		evaluator.mark_glass_explanation_read(sim.state)
		for note: String in evaluator.drain_notifications():
			hud.push_toast(note)
		if evaluator.consume_all_complete_flag():
			hud.show_mission_complete_screen(evaluator)
			player.set_input_locked(true)
			time_control.paused = true
		save_manager.save_progress(evaluator)
	)
	hud.sandbox_start_requested.connect(func() -> void:
		if evaluator.sandbox_unlocked:
			sim.set_assembly(true, true, true)
			_reset_experiment()
			sim.refuel_only()
			hud.set_overlay_open(false)
			player.set_input_locked(false)
			time_control.paused = false
			hud.push_toast("Песочница Уровня 1 активна.")
	)
	hud.quit_requested.connect(func() -> void:
		save_manager.save_progress(evaluator)
		get_tree().quit()
	)
