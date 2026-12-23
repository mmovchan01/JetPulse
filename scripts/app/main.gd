class_name MainApp
extends Node3D

## Orchestrates Stage 3 (Level 1 Jam-Jar + Level 2 Valveless U-Tube Lockwood-Hiller):
## workshop, FP player, 3-part assembly for both levels, Helmholtz & 1D U-tube wave sims,
## procedural audio, cutaway, 1/10 & 1/100 slow motion, strobe, career & Russian UI.

var workshop: WorkshopBuilder
var player: PlayerController
var stand_visual: JamJarVisual
var utube_visual: UTubeVisual
var valved_visual: ValvedVisual
var turbine_visual: TurbineVisual
var turbojet_visual: TurbojetVisual
var audio_synth: EngineAudioSynth
var hud: HudController

var active_level: int = 1
var sim: JamJarSim
var utube_sim: UTubeSim
var valved_sim: ValvedSim
var turbine_sim: TurbineSim
var turbojet_sim: TurbojetSim
var time_control: TimeControl
var evaluator: MissionEvaluator
var utube_evaluator: UTubeMissionEvaluator
var valved_evaluator: ValvedMissionEvaluator
var turbine_evaluator: TurbineMissionEvaluator
var turbojet_evaluator: TurbojetMissionEvaluator
var save_manager: SaveManager

var cutaway_enabled: bool = false
var lights_on: bool = true
var skip_save_on_exit: bool = false
var _inspect_active: bool = false
var _inspect_label_ru: String = ""
var _loose_parts: Array[LoosePart] = []
var _utube_parts: Array[LoosePart] = []
var _valved_parts: Array[LoosePart] = []
var _turbine_parts: Array[LoosePart] = []
var _turbojet_parts: Array[LoosePart] = []
var _save_timer_s: float = 0.0


func _ready() -> void:
	sim = JamJarSim.new()
	# Start Level 1 ready to assemble (stand empty, all 3 vessels & 3 lids on the workbench)
	sim.set_assembly(false, false, false)

	utube_sim = UTubeSim.new()
	utube_sim.set_assembly(false, false, false)

	var vp3: ValvedParams = ValvedParams.new()
	vp3.apply_valve_preset(ValvedParams.ValvePreset.SPRING_STEEL_WORN)
	valved_sim = ValvedSim.new(vp3)
	valved_sim.set_assembly(false, false, false, false)

	turbine_sim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	turbine_sim.params.stand_installed = false
	turbine_sim.params.compressor_installed = false
	turbine_sim.params.combustor_installed = false
	turbine_sim.params.turbine_installed = false
	turbine_sim.params.oil_system_installed = false
	turbine_sim.reset(true)

	turbojet_sim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	turbojet_sim.params.set_assembly(false, false, false, false, false)
	turbojet_sim.reset(false)

	time_control = TimeControl.new(SimConstants.DEFAULT_FIXED_DT_S)
	evaluator = MissionEvaluator.new()
	utube_evaluator = UTubeMissionEvaluator.new()
	valved_evaluator = ValvedMissionEvaluator.new()
	turbine_evaluator = TurbineMissionEvaluator.new()
	turbojet_evaluator = TurbojetMissionEvaluator.new()
	save_manager = SaveManager.new()
	save_manager.load_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)

	workshop = WorkshopBuilder.new()
	add_child(workshop)
	workshop.build_workshop()
	workshop.apply_quality_preset(save_manager.quality_preset)
	workshop.set_sdfgi_enabled(save_manager.sdfgi_enabled)

	stand_visual = JamJarVisual.new()
	stand_visual.position = Vector3(WorkshopBuilder.BENCH_POS.x, WorkshopBuilder.BENCH_TOP_Y, WorkshopBuilder.BENCH_POS.z)
	add_child(stand_visual)
	stand_visual.set_shimmer_enabled(save_manager.quality_preset >= 1)
	stand_visual.set_particle_density(save_manager.particle_density)

	utube_visual = UTubeVisual.new()
	utube_visual.position = Vector3(WorkshopBuilder.BENCH_POS.x, WorkshopBuilder.BENCH_TOP_Y, WorkshopBuilder.BENCH_POS.z)
	utube_visual.visible = false
	add_child(utube_visual)
	utube_visual.set_shimmer_enabled(save_manager.quality_preset >= 1)
	utube_visual.set_particle_density(save_manager.particle_density)

	valved_visual = ValvedVisual.new()
	valved_visual.position = Vector3(WorkshopBuilder.BENCH_POS.x, WorkshopBuilder.BENCH_TOP_Y, WorkshopBuilder.BENCH_POS.z)
	valved_visual.visible = false
	add_child(valved_visual)
	valved_visual.set_shimmer_enabled(save_manager.quality_preset >= 1)
	valved_visual.set_particle_density(save_manager.particle_density)

	turbine_visual = TurbineVisual.new()
	turbine_visual.position = Vector3(WorkshopBuilder.BENCH_POS.x, WorkshopBuilder.BENCH_TOP_Y, WorkshopBuilder.BENCH_POS.z)
	turbine_visual.visible = false
	add_child(turbine_visual)
	turbine_visual.set_particle_density(save_manager.particle_density)

	turbojet_visual = TurbojetVisual.new()
	turbojet_visual.position = Vector3(WorkshopBuilder.BENCH_POS.x, WorkshopBuilder.BENCH_TOP_Y, WorkshopBuilder.BENCH_POS.z)
	turbojet_visual.visible = false
	add_child(turbojet_visual)
	turbojet_visual.set_particle_density(save_manager.particle_density)

	_spawn_workbench_parts()
	_spawn_utube_parts()
	_spawn_valved_parts()
	_spawn_turbine_parts()
	_spawn_turbojet_parts()
	_set_stand_collision_enabled(stand_visual, true)
	_set_stand_collision_enabled(utube_visual, false)
	_set_stand_collision_enabled(valved_visual, false)
	_set_stand_collision_enabled(turbine_visual, false)
	_set_stand_collision_enabled(turbojet_visual, false)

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
	elif event.is_action_pressed("toggle_lights"):
		set_lights_on(not lights_on)
		hud.push_toast("Свет в мастерской: " + ("ВКЛ" if lights_on else "ВЫКЛ"))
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
	var hov_id: String = ""
	if player.current_target_node != null and player.current_target_node.has_meta("interact_id"):
		hov_id = str(player.current_target_node.get_meta("interact_id"))

	if active_level == 5:
		var intake_wp5: Vector3 = turbojet_visual.global_position + Vector3(TurbojetVisual.INTAKE_X, TurbojetVisual.CENTER_Y, 0.0)
		var dist_in5: float = player.camera.global_position.distance_to(intake_wp5)
		turbojet_sim.state.intake_crouch_factor = clampf((0.95 - dist_in5) / 0.55, 0.0, 1.0) if player.is_crouching else 0.0
		var steps5: int = time_control.advance_turbojet(turbojet_sim, delta)
		var dt5: float = float(steps5) * 0.002
		if dt5 > 0.0:
			var new5: Array[String] = turbojet_evaluator.evaluate(turbojet_sim.state, cutaway_enabled)
			for n5: String in new5:
				hud.push_toast(n5)
			var je5: Array[Dictionary] = turbojet_evaluator.pop_journal()
			if not je5.is_empty():
				save_manager.append_journal(je5)
				save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
			if turbojet_evaluator.is_level5_mastered() and not new5.is_empty():
				hud.show_career_finale_screen(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator, save_manager)
				player.set_input_locked(true)
				time_control.paused = true
		var ds5: TurbojetState = time_control.get_display_turbojet_state(turbojet_sim)
		turbojet_visual.update_from_state(ds5, turbojet_sim.params, cutaway_enabled, dt5 if dt5 > 0.0 else 0.016 * time_control.get_time_scale())
		workshop.update_exposure_and_glow(delta, ds5.combustion_intensity * 0.90 if ds5.flame_lit else 0.0)
		audio_synth.synthesize_turbojet(turbojet_sim.state, time_control.get_time_scale(), time_control.paused)
		hud.update_turbojet_hud(
			ds5, turbojet_sim.params, evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator,
			time_control, save_manager, player.current_prompt_ru, cutaway_enabled, lights_on,
			_inspect_label_ru if _inspect_active else "", player.cursor_free
		)
	elif active_level == 4:
		var intake_wp: Vector3 = turbine_visual.get_intake_world_pos()
		var dist_in: float = player.camera.global_position.distance_to(intake_wp)
		turbine_sim.state.intake_crouch_factor = clampf((0.95 - dist_in) / 0.55, 0.0, 1.0) if player.is_crouching else 0.0
		var steps4: int = time_control.advance_turbine(turbine_sim, delta)
		var dt4: float = float(steps4) * 0.002
		if dt4 > 0.0:
			var new4: Array[String] = turbine_evaluator.evaluate(turbine_sim.state, cutaway_enabled)
			for n4: String in new4:
				hud.push_toast(n4)
			var je4: Array[Dictionary] = turbine_evaluator.pop_journal()
			if not je4.is_empty():
				save_manager.append_journal(je4)
				save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
			if turbine_evaluator.is_level4_mastered() and not new4.is_empty():
				hud.show_level4_complete_screen(turbine_evaluator)
				player.set_input_locked(true)
				time_control.paused = true
		var ds4: TurbineState = time_control.get_display_turbine_state(turbine_sim)
		turbine_visual.update_from_state(ds4, turbine_sim.params, cutaway_enabled, not lights_on, dt4 if dt4 > 0.0 else 0.016 * time_control.get_time_scale())
		workshop.update_exposure_and_glow(delta, ds4.combustion_intensity * 0.85 if ds4.flame_lit else 0.0)
		audio_synth.synthesize_turbine(turbine_sim.state, time_control.get_time_scale(), time_control.paused)
		hud.update_turbine_hud(
			ds4, turbine_sim.params, evaluator, utube_evaluator, valved_evaluator, turbine_evaluator,
			time_control, save_manager, player.current_prompt_ru, cutaway_enabled, lights_on,
			_inspect_label_ru if _inspect_active else "", player.cursor_free
		)
	elif active_level == 3:
		var steps3: int = time_control.advance_valved(valved_sim, delta)
		var dt3: float = float(steps3) * SimConstants.DEFAULT_FIXED_DT_S
		if dt3 > 0.0:
			valved_evaluator.evaluate(valved_sim.state, cutaway_enabled, time_control.get_time_scale(), dt3)
			for note3: String in valved_evaluator.drain_notifications():
				hud.push_toast(note3)
			var ne3: Array[Dictionary] = valved_evaluator.drain_journal_entries()
			if not ne3.is_empty():
				save_manager.append_journal(ne3)
				save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
			if valved_evaluator.consume_all_complete_flag():
				hud.show_level3_complete_screen(valved_evaluator)
				player.set_input_locked(true)
				time_control.paused = true
		var ds3: ValvedState = time_control.get_display_valved_state(valved_sim)
		valved_visual.set_hovered_interact(hov_id)
		valved_visual.apply_state(ds3, valved_sim.params, cutaway_enabled, not lights_on, dt3 if dt3 > 0.0 else 0.016 * time_control.get_time_scale())
		workshop.update_exposure_and_glow(delta, ds3.flame_luminance)
		audio_synth.synthesize_valved(valved_sim.state, time_control.get_time_scale(), time_control.paused)
		hud.update_valved_hud(
			ds3, valved_sim.params, evaluator, utube_evaluator, valved_evaluator, time_control, save_manager,
			valved_sim.get_osc_dp_history(), PackedFloat32Array(), valved_sim.get_osc_valve_history(),
			valved_sim.get_trend_thrust_history(), valved_sim.get_trend_valve_c_history(),
			player.current_prompt_ru, cutaway_enabled, lights_on, _inspect_label_ru if _inspect_active else "",
			player.cursor_free
		)
	elif active_level == 2:
		var steps2: int = time_control.advance_utube(utube_sim, delta)
		var dt2: float = float(steps2) * SimConstants.DEFAULT_FIXED_DT_S
		if dt2 > 0.0:
			utube_evaluator.evaluate(utube_sim.state, cutaway_enabled, dt2)
			for note2: String in utube_evaluator.drain_notifications():
				hud.push_toast(note2)
			var ne2: Array[Dictionary] = utube_evaluator.drain_journal_entries()
			if not ne2.is_empty():
				save_manager.append_journal(ne2)
				save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
			if utube_evaluator.consume_all_complete_flag():
				hud.show_level2_complete_screen(utube_evaluator)
				player.set_input_locked(true)
				time_control.paused = true
		var ds2: UTubeState = time_control.get_display_utube_state(utube_sim)
		utube_visual.set_hovered_interact(hov_id)
		utube_visual.update_from_state(ds2, cutaway_enabled)
		workshop.update_exposure_and_glow(delta, ds2.flame_luminance)
		audio_synth.synthesize_utube(utube_sim.state, time_control.get_time_scale(), time_control.paused)
		hud.update_utube_hud(
			ds2, time_control, utube_evaluator, evaluator, save_manager,
			player.current_prompt_ru, cutaway_enabled, _inspect_active, _inspect_label_ru,
			utube_sim.get_osc_dp_history(), utube_sim.get_osc_v_history(),
			utube_sim.get_trend_thrust_history(), utube_sim.get_trend_bend_c_history(),
			lights_on
		)
	else:
		var steps: int = time_control.advance(sim, delta)
		var sim_dt_advanced: float = float(steps) * SimConstants.DEFAULT_FIXED_DT_S
		if sim_dt_advanced > 0.0:
			evaluator.evaluate(sim.state, cutaway_enabled, sim_dt_advanced)
			for note: String in evaluator.drain_notifications():
				hud.push_toast(note)
			var new_entries: Array[Dictionary] = evaluator.drain_journal_entries()
			if not new_entries.is_empty():
				save_manager.append_journal(new_entries)
				save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
			if evaluator.consume_all_complete_flag():
				hud.show_mission_complete_screen(evaluator)
				player.set_input_locked(true)
				time_control.paused = true

		var display_state: JamJarState = time_control.get_display_state(sim)
		stand_visual.set_hovered_interact(hov_id)
		stand_visual.update_from_state(display_state, cutaway_enabled)
		workshop.update_exposure_and_glow(delta, display_state.flame_luminance)
		audio_synth.synthesize(sim.state, time_control.get_time_scale(), time_control.paused)

		hud.update_hud(
			display_state, time_control, evaluator, save_manager,
			player.current_prompt_ru, cutaway_enabled, _inspect_active, _inspect_label_ru,
			sim.get_osc_dp_history(), sim.get_osc_v_history(),
			sim.get_trend_thrust_history(), sim.get_trend_wall_c_history(),
			lights_on
		)

	_save_timer_s += delta
	if _save_timer_s >= 10.0:
		_save_timer_s = 0.0
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)


func _exit_tree() -> void:
	if not skip_save_on_exit and save_manager != null and evaluator != null:
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)


func is_level_unlocked(level_id: int) -> bool:
	match level_id:
		1: return true
		2: return evaluator != null and evaluator.completed_missions.size() >= 3
		3: return utube_evaluator != null and utube_evaluator.is_level2_mastered()
		4: return valved_evaluator != null and valved_evaluator.is_level3_mastered()
		5: return turbine_evaluator != null and turbine_evaluator.is_level4_mastered()
		_: return false


func switch_to_level(level_id: int, dev_bypass: bool = false) -> void:
	var target: int = clampi(level_id, 1, 5)
	if not dev_bypass and not is_level_unlocked(target):
		hud.push_toast("Уровень %d заблокирован — сначала завершите все миссии Уровня %d." % [target, target - 1])
		return
	active_level = target
	cutaway_enabled = false
	player.exit_inspect()
	hud.hide_valve_inspection_modal()
	time_control.reset()
	var is_l1: bool = (target == 1)
	var is_l2: bool = (target == 2)
	var is_l3: bool = (target == 3)
	var is_l4: bool = (target == 4)
	var is_l5: bool = (target == 5)
	stand_visual.visible = is_l1
	utube_visual.visible = is_l2
	valved_visual.visible = is_l3
	turbine_visual.visible = is_l4
	turbojet_visual.visible = is_l5
	_set_stand_collision_enabled(stand_visual, is_l1)
	_set_stand_collision_enabled(utube_visual, is_l2)
	_set_stand_collision_enabled(valved_visual, is_l3)
	_set_stand_collision_enabled(turbine_visual, is_l4)
	_set_stand_collision_enabled(turbojet_visual, is_l5)
	for lp: LoosePart in _loose_parts:
		lp.visible = is_l1
		lp.set_collision_layer_value(2, is_l1)
	for up: LoosePart in _utube_parts:
		up.visible = is_l2
		up.set_collision_layer_value(2, is_l2)
	for vp: LoosePart in _valved_parts:
		vp.visible = is_l3
		vp.set_collision_layer_value(2, is_l3)
	for tp: LoosePart in _turbine_parts:
		tp.visible = is_l4
		tp.set_collision_layer_value(2, is_l4)
	for jp: LoosePart in _turbojet_parts:
		jp.visible = is_l5
		jp.set_collision_layer_value(2, is_l5)
	player.set_inspect_anchor(turbojet_visual if is_l5 else (turbine_visual if is_l4 else (valved_visual if is_l3 else (utube_visual if is_l2 else stand_visual))))
	hud.set_active_level(target)
	if is_l5:
		audio_synth.reset_turbojet_counters(turbojet_sim.state)
		turbojet_evaluator.reset_run_trackers(turbojet_sim.state)
		hud.push_toast("Уровень 5: Малый ТРД (финал карьеры — без форсажа и фальшивых скачков Маха)")
	elif is_l4:
		audio_synth.reset_turbine_counters(turbine_sim.state)
		turbine_evaluator.reset_run_trackers(turbine_sim.state)
		hud.push_toast("Уровень 4: Газовая турбина на базе ТКР (непрерывный цикл Брайтона)")
	elif is_l3:
		audio_synth.reset_valved_counters(valved_sim.state)
		hud.push_toast("Уровень 3: Клапанный ПуВРД (динамический лепестковый клапан + λ/4)")
	elif is_l2:
		audio_synth.reset_utube_counters(utube_sim.state)
		hud.push_toast("Уровень 2: U-труба Локвуда–Хиллера (1D стоячая волна λ/2)")
	else:
		audio_synth.reset_counters(sim.state)
		hud.push_toast("Уровень 1: Бесклапанная банка (резонатор Гельмгольца)")


func _set_stand_collision_enabled(root_node: Node, enabled: bool) -> void:
	for ch: Node in root_node.find_children("*", "StaticBody3D", true, false):
		var sb: StaticBody3D = ch as StaticBody3D
		if sb != null:
			sb.collision_layer = 2 if enabled else 0


func _spawn_utube_parts() -> void:
	var norm_tex: ImageTexture = ProceduralTextures.make_brushed_metal_normal(128)
	var scratch_tex: ImageTexture = ProceduralTextures.make_scratch_roughness(256)
	# Miniature Lockwood-Hiller spare models matching the real barrel + tight U-bend + long tailpipe!
	var mini_pts: Array[Vector3] = []
	var mini_rads: Array[float] = []
	var mn: int = 36
	for i: int in range(mn + 1):
		var s: float = float(i) / float(mn)
		var p: Vector3 = Vector3.ZERO
		if s < 0.44:
			p = Vector3(lerpf(0.048, -0.022, s / 0.44), 0.020, 0.0)
		elif s <= 0.60:
			var a: float = lerpf(PI * 0.5, PI * 1.5, (s - 0.44) / 0.16)
			p = Vector3(-0.022 + cos(a) * 0.020, sin(a) * 0.020, 0.0)
		else:
			p = Vector3(lerpf(-0.022, 0.068, (s - 0.60) / 0.40), -0.020, 0.0)
		mini_pts.append(p)
		var mr: float = 0.0085
		if s < 0.06:
			mr = 0.0115
		elif s < 0.16:
			mr = 0.0075
		elif s < 0.36:
			mr = 0.0145
		elif s < 0.44:
			mr = lerpf(0.0145, 0.0075, (s - 0.36) / 0.08)
		elif s < 0.60:
			mr = 0.0075
		else:
			mr = lerpf(0.0075, 0.0098, (s - 0.60) / 0.40)
		mini_rads.append(mr)
	var mini_u_mesh: ArrayMesh = UTubeVisual._build_swept_utube_mesh(mini_pts, mini_rads, 18, 0.0014)

	var mat_specs: Array[Dictionary] = [
		{"id": "ut_ss", "name": "U-труба: нержавейка (~920 °C)", "preset": UTubeParams.MaterialType.STAINLESS_STEEL, "x": -0.82, "col": Color(0.28, 0.30, 0.34), "rough": 0.24},
		{"id": "ut_ms", "name": "U-труба: констр. сталь (~590 °C)", "preset": UTubeParams.MaterialType.MILD_STEEL, "x": -0.66, "col": Color(0.18, 0.18, 0.20), "rough": 0.38},
		{"id": "ut_al", "name": "U-труба: тонкий Al (~410 °C)", "preset": UTubeParams.MaterialType.THIN_ALUMINUM, "x": -0.50, "col": Color(0.76, 0.79, 0.84), "rough": 0.20},
	]
	for ms: Dictionary in mat_specs:
		var part: LoosePart = LoosePart.new()
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = ms["col"]
		mat.metallic = 0.92; mat.roughness = float(ms["rough"])
		mat.normal_enabled = true; mat.normal_texture = norm_tex; mat.normal_scale = 0.45
		mat.roughness_texture = scratch_tex
		var pos: Vector3 = Vector3(WorkshopBuilder.BENCH_POS.x + float(ms["x"]), WorkshopBuilder.BENCH_TOP_Y + 0.032, WorkshopBuilder.BENCH_POS.z + 0.12)
		part.setup(str(ms["id"]), str(ms["name"]), "utube_material", int(ms["preset"]), mini_u_mesh, mat, pos, 0.066)
		part.rotation_degrees = Vector3(0.0, 32.0, 0.0)
		part.home_rotation = part.rotation
		# Mini welded gusset web between upper barrel and lower tailpipe
		var gw: MeshInstance3D = MeshInstance3D.new()
		var gbm: BoxMesh = BoxMesh.new()
		gbm.size = Vector3(0.034, 0.024, 0.005)
		gw.mesh = gbm
		var gw_mat: StandardMaterial3D = StandardMaterial3D.new()
		gw_mat.albedo_color = Color(0.16, 0.17, 0.19); gw_mat.metallic = 0.86; gw_mat.roughness = 0.38
		gw.material_override = gw_mat
		gw.position = Vector3(0.012, -0.002, 0.0)
		part.add_child(gw)
		part.visible = false
		part.set_collision_layer_value(2, false)
		add_child(part)
		_utube_parts.append(part)

	# Detailed spare brass fuel/spark manifold block with ceramic insulator sleeve
	var mani_part: LoosePart = LoosePart.new()
	var mcm: CylinderMesh = CylinderMesh.new()
	mcm.top_radius = 0.020; mcm.bottom_radius = 0.024; mcm.height = 0.044
	var mmat: StandardMaterial3D = StandardMaterial3D.new()
	mmat.albedo_color = Color(0.86, 0.66, 0.24)
	mmat.metallic = 0.94; mmat.roughness = 0.22
	mmat.normal_enabled = true; mmat.normal_texture = norm_tex; mmat.normal_scale = 0.35
	var mpos: Vector3 = Vector3(WorkshopBuilder.BENCH_POS.x + 0.62, WorkshopBuilder.BENCH_TOP_Y + 0.024, WorkshopBuilder.BENCH_POS.z + 0.24)
	mani_part.setup("ut_mani", "Топливно-искровой коллектор", "utube_manifold", 0, mcm, mmat, mpos, 0.048)
	var cer: MeshInstance3D = MeshInstance3D.new()
	var cm2: CylinderMesh = CylinderMesh.new()
	cm2.top_radius = 0.008; cm2.bottom_radius = 0.010; cm2.height = 0.046
	cer.mesh = cm2
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.albedo_color = Color(0.92, 0.90, 0.85); cmat.roughness = 0.26
	cer.material_override = cmat
	cer.position = Vector3(0.0, 0.036, 0.0)
	mani_part.add_child(cer)
	var nut: MeshInstance3D = MeshInstance3D.new()
	var nm: CylinderMesh = CylinderMesh.new()
	nm.top_radius = 0.015; nm.bottom_radius = 0.015; nm.height = 0.014; nm.radial_segments = 6
	nut.mesh = nm; nut.material_override = mmat
	nut.position = Vector3(0.0, 0.026, 0.0)
	mani_part.add_child(nut)
	mani_part.visible = false
	mani_part.set_collision_layer_value(2, false)
	add_child(mani_part)
	_utube_parts.append(mani_part)


func _spawn_valved_parts() -> void:
	var specs: Array[Dictionary] = [
		{"id": "vlv_new", "name": "Клапан: Spring Steel (новый)", "preset": ValvedParams.ValvePreset.SPRING_STEEL_NEW, "x": -0.78, "col": Color(0.76, 0.78, 0.84)},
		{"id": "vlv_worn", "name": "Клапан: изношенный (для сравнения)", "preset": ValvedParams.ValvePreset.SPRING_STEEL_WORN, "x": -0.62, "col": Color(0.56, 0.48, 0.40)},
		{"id": "vlv_ti", "name": "Клапан: Titanium Alloy", "preset": ValvedParams.ValvePreset.TITANIUM_ALLOY, "x": -0.46, "col": Color(0.60, 0.68, 0.80)},
		{"id": "vlv_shim", "name": "Клапан: Thin Shim (хрупкий)", "preset": ValvedParams.ValvePreset.THIN_SHIM_FRAGILE, "x": 0.56, "col": Color(0.84, 0.82, 0.70)},
	]
	for sp: Dictionary in specs:
		var part: LoosePart = LoosePart.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.044; cm.bottom_radius = 0.046; cm.height = 0.026
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = sp["col"]
		mat.metallic = 0.90; mat.roughness = 0.28
		var pos: Vector3 = Vector3(WorkshopBuilder.BENCH_POS.x + float(sp["x"]), WorkshopBuilder.BENCH_TOP_Y + 0.016, WorkshopBuilder.BENCH_POS.z + 0.22)
		part.setup(str(sp["id"]), str(sp["name"]), "valved_cassette", int(sp["preset"]), cm, mat, pos, 0.030)
		part.visible = false
		part.set_collision_layer_value(2, false)
		add_child(part)
		_valved_parts.append(part)


func _spawn_turbine_parts() -> void:
	var specs: Array[Dictionary] = [
		{"id": "tb_stand", "name": "Станина ТКР-стенда", "role": "turbine_stand", "x": -0.82, "col": Color(0.24, 0.26, 0.30)},
		{"id": "tb_comp", "name": "Компрессор (алюминиевая улитка)", "role": "turbine_comp", "x": -0.66, "col": Color(0.76, 0.80, 0.86)},
		{"id": "tb_comb", "name": "Камера сгорания (жаровая труба)", "role": "turbine_comb", "x": -0.50, "col": Color(0.62, 0.56, 0.50)},
		{"id": "tb_turb", "name": "Турбина и сопло", "role": "turbine_turb", "x": 0.48, "col": Color(0.32, 0.26, 0.25)},
		{"id": "tb_oil", "name": "Маслосистема и подшипники CHRA", "role": "turbine_oil", "x": 0.64, "col": Color(0.84, 0.52, 0.24)},
	]
	for sp: Dictionary in specs:
		var part: LoosePart = LoosePart.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.085, 0.068, 0.085)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = sp["col"]
		mat.metallic = 0.86; mat.roughness = 0.32
		var pos: Vector3 = Vector3(WorkshopBuilder.BENCH_POS.x + float(sp["x"]), WorkshopBuilder.BENCH_TOP_Y + 0.036, WorkshopBuilder.BENCH_POS.z + 0.20)
		part.setup(str(sp["id"]), str(sp["name"]), str(sp["role"]), 0, bm, mat, pos, 0.072)
		part.visible = false
		part.set_collision_layer_value(2, false)
		add_child(part)
		_turbine_parts.append(part)


func _spawn_turbojet_parts() -> void:
	var specs: Array[Dictionary] = [
		{"id": "tj_stand", "name": "Станина и тележка тяги ТРД", "role": "turbojet_stand", "x": -0.84, "col": Color(0.24, 0.27, 0.31)},
		{"id": "tj_comp", "name": "Компрессор и воздухозаборник", "role": "turbojet_comp", "x": -0.68, "col": Color(0.22, 0.48, 0.74)},
		{"id": "tj_comb", "name": "Кольцевая камера сгорания", "role": "turbojet_comb", "x": -0.52, "col": Color(0.56, 0.52, 0.48)},
		{"id": "tj_turb", "name": "Осевая турбина", "role": "turbojet_turb", "x": 0.48, "col": Color(0.42, 0.34, 0.32)},
		{"id": "tj_noz", "name": "Сужающееся сопло", "role": "turbojet_nozzle", "x": 0.64, "col": Color(0.30, 0.28, 0.32)},
	]
	for sp: Dictionary in specs:
		var part: LoosePart = LoosePart.new()
		var bm: BoxMesh = BoxMesh.new(); bm.size = Vector3(0.088, 0.068, 0.088)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = sp["col"]; mat.metallic = 0.86; mat.roughness = 0.30
		var pos: Vector3 = Vector3(WorkshopBuilder.BENCH_POS.x + float(sp["x"]), WorkshopBuilder.BENCH_TOP_Y + 0.036, WorkshopBuilder.BENCH_POS.z + 0.22)
		part.setup(str(sp["id"]), str(sp["name"]), str(sp["role"]), 0, bm, mat, pos, 0.072)
		part.visible = false
		part.set_collision_layer_value(2, false)
		add_child(part)
		_turbojet_parts.append(part)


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
	if active_level == 5:
		match interact_id:
			"inspect_intake":
				var iwp: Vector3 = turbojet_visual.global_position + Vector3(TurbojetVisual.INTAKE_X, TurbojetVisual.CENTER_Y, 0.0)
				player.focus_inspect_point(iwp, "Впуск ТРД (присядьте для проверки потока)", 0.38)
			"toggle_starter":
				turbojet_sim.params.starter_active = not turbojet_sim.params.starter_active
				hud.push_toast("Стартер / продувка ТРД: " + ("ВКЛ" if turbojet_sim.params.starter_active else "ВЫКЛ"))
			"toggle_igniter":
				turbojet_sim.params.igniter_active = not turbojet_sim.params.igniter_active
				if turbojet_sim.params.igniter_active:
					save_manager.total_runs += 1
				hud.push_toast("Искра ТРД: " + ("ВКЛ" if turbojet_sim.params.igniter_active else "ВЫКЛ"))
			"toggle_cutoff":
				turbojet_sim.params.fuel_cutoff = not turbojet_sim.params.fuel_cutoff
				hud.push_toast("Стоп-кран топлива ТРД: " + ("ЗАКРЫТ (отсечка)" if turbojet_sim.params.fuel_cutoff else "ОТКРЫТ"))
		return

	if active_level == 4:
		match interact_id:
			"inspect_intake":
				player.focus_inspect_point(turbine_visual.get_intake_world_pos(), "Впуск компрессора (присядьте для проверки потока)", 0.36)
			"inspect_bearing":
				turbine_sim.params.oil_pump_on = not turbine_sim.params.oil_pump_on
				hud.push_toast("Маслонасос CHRA: " + ("ВКЛ" if turbine_sim.params.oil_pump_on else "ВЫКЛ"))
			"toggle_starter":
				turbine_sim.params.starter_active = not turbine_sim.params.starter_active
				hud.push_toast("Стартер: " + ("ВКЛ" if turbine_sim.params.starter_active else "ВЫКЛ"))
			"toggle_igniter":
				turbine_sim.params.igniter_active = not turbine_sim.params.igniter_active
				if turbine_sim.params.igniter_active:
					save_manager.total_runs += 1
				hud.push_toast("Искра розжига L4: " + ("ВКЛ" if turbine_sim.params.igniter_active else "ВЫКЛ"))
		return

	if active_level == 3:
		match interact_id:
			"stand_mount":
				valved_sim.set_assembly(true, true, true, true)
				hud.push_toast("Клапанный стенд полностью собран (4 детали).")
			"inspect_valve":
				player.focus_inspect_point(valved_visual.get_valve_inspect_world_pos(), "Лепестковый клапан", 0.24)
				hud.show_valve_inspection_modal(valved_sim.state, valved_sim.params)
				valved_evaluator.mark_valve_inspected(valved_sim.state)
			"toggle_igniter":
				valved_sim.set_igniter_active(not valved_sim.state.igniter_active)
				if valved_sim.state.igniter_active:
					save_manager.total_runs += 1
			"bump_throttle":
				var next_t3: float = valved_sim.state.throttle + 0.14
				if next_t3 > 1.02:
					next_t3 = 0.0
				valved_sim.set_throttle(next_t3)
				hud.push_toast("Подача топлива L3: %.0f %%" % (valved_sim.state.throttle * 100.0))
		return

	if active_level == 2:
		match interact_id:
			"stand_mount":
				utube_sim.set_assembly(true, utube_sim.state.tube_installed, utube_sim.state.manifold_installed)
				hud.push_toast("Рама U-стенда установлена.")
			"toggle_igniter":
				utube_sim.set_igniter_active(not utube_sim.state.igniter_active)
				if utube_sim.state.igniter_active:
					save_manager.total_runs += 1
			"bump_throttle":
				var next_t2: float = utube_sim.state.throttle + 0.15
				if next_t2 > 1.02:
					next_t2 = 0.0
				utube_sim.set_throttle(next_t2)
				hud.push_toast("Подача топлива U-трубы: %.0f %%" % (utube_sim.state.throttle * 100.0))
		return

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
	elif part.role == "utube_material":
		utube_sim.set_assembly(true, true, utube_sim.state.manifold_installed)
		utube_sim.set_material(part.preset_id, true)
		hud.push_toast("Установлена U-труба: " + CareerData.get_utube_material_short_ru(part.preset_id))
	elif part.role == "utube_manifold":
		utube_sim.set_assembly(true, utube_sim.state.tube_installed, true)
		hud.push_toast("Установлен топливно-искровой коллектор.")
	elif part.role == "valved_cassette":
		_replace_valved_cartridge(part.preset_id)
	elif part.role == "turbine_stand":
		turbine_sim.params.stand_installed = true
		if turbine_sim.state.failure_reason == TurbineState.FailureReason.NOT_ASSEMBLED and turbine_sim.params.is_assembled():
			turbine_sim.reset_fault_only()
		hud.push_toast("Установлена станина ТКР-стенда.")
	elif part.role == "turbine_comp":
		turbine_sim.params.compressor_installed = true
		if turbine_sim.state.failure_reason == TurbineState.FailureReason.NOT_ASSEMBLED and turbine_sim.params.is_assembled():
			turbine_sim.reset_fault_only()
		hud.push_toast("Установлен компрессор (станция 1→2).")
	elif part.role == "turbine_comb":
		turbine_sim.params.combustor_installed = true
		if turbine_sim.state.failure_reason == TurbineState.FailureReason.NOT_ASSEMBLED and turbine_sim.params.is_assembled():
			turbine_sim.reset_fault_only()
		hud.push_toast("Установлена камера сгорания (станция 2→3).")
	elif part.role == "turbine_turb":
		turbine_sim.params.turbine_installed = true
		if turbine_sim.state.failure_reason == TurbineState.FailureReason.NOT_ASSEMBLED and turbine_sim.params.is_assembled():
			turbine_sim.reset_fault_only()
		hud.push_toast("Установлена турбина и сопло (станция 4→5).")
	elif part.role == "turbine_oil":
		turbine_sim.params.oil_system_installed = true
		if turbine_sim.state.failure_reason == TurbineState.FailureReason.NOT_ASSEMBLED and turbine_sim.params.is_assembled():
			turbine_sim.reset_fault_only()
		hud.push_toast("Установлена маслосистема и подшипники CHRA.")
	elif part.role == "turbojet_stand":
		turbojet_sim.params.stand_installed = true
		if turbojet_sim.state.failure_reason == TurbojetState.FailureReason.NOT_ASSEMBLED and turbojet_sim.params.is_assembled():
			turbojet_sim.reset(true)
		hud.push_toast("Установлена станина и линейная тележка тяги ТРД.")
	elif part.role == "turbojet_comp":
		turbojet_sim.params.compressor_installed = true
		if turbojet_sim.state.failure_reason == TurbojetState.FailureReason.NOT_ASSEMBLED and turbojet_sim.params.is_assembled():
			turbojet_sim.reset(true)
		hud.push_toast("Установлен компрессор (станции 1→2).")
	elif part.role == "turbojet_comb":
		turbojet_sim.params.combustor_installed = true
		if turbojet_sim.state.failure_reason == TurbojetState.FailureReason.NOT_ASSEMBLED and turbojet_sim.params.is_assembled():
			turbojet_sim.reset(true)
		hud.push_toast("Установлена кольцевая камера сгорания (станции 2→3).")
	elif part.role == "turbojet_turb":
		turbojet_sim.params.turbine_installed = true
		if turbojet_sim.state.failure_reason == TurbojetState.FailureReason.NOT_ASSEMBLED and turbojet_sim.params.is_assembled():
			turbojet_sim.reset(true)
		hud.push_toast("Установлена осевая турбина (станции 4→5).")
	elif part.role == "turbojet_nozzle":
		turbojet_sim.params.nozzle_installed = true
		if turbojet_sim.state.failure_reason == TurbojetState.FailureReason.NOT_ASSEMBLED and turbojet_sim.params.is_assembled():
			turbojet_sim.reset(true)
		hud.push_toast("Установлено сужающееся сопло (станция 8).")


func _replace_valved_cartridge(new_preset_id: int) -> void:
	var old_damaged: bool = valved_sim.state.valve_broken or valved_sim.state.valve_warped or valved_sim.state.valve_wear > 0.22 or valved_sim.state.valve_preset == ValvedParams.ValvePreset.SPRING_STEEL_WORN
	var new_damaged: bool = (new_preset_id == ValvedParams.ValvePreset.SPRING_STEEL_WORN)
	valved_evaluator.notify_valve_replaced(old_damaged, new_damaged, valved_sim.state)
	valved_sim.set_assembly(true, true, valved_sim.state.tube_installed, valved_sim.state.manifold_installed)
	valved_sim.replace_valve(new_preset_id, false)
	audio_synth.reset_valved_counters(valved_sim.state)
	if hud.is_valve_inspection_open():
		hud.show_valve_inspection_modal(valved_sim.state, valved_sim.params)
	hud.push_toast("Установлена кассета клапана: " + CareerData.get_valved_preset_short_ru(new_preset_id))


func _on_inspect_changed(active: bool, label_ru: String) -> void:
	_inspect_active = active
	_inspect_label_ru = label_ru


func set_lights_on(on: bool, snap_exposure: bool = false) -> void:
	lights_on = on
	if workshop != null:
		workshop.set_lights_on(on)
		var active_lum: float = valved_sim.state.flame_luminance if active_level == 3 else (utube_sim.state.flame_luminance if active_level == 2 else sim.state.flame_luminance)
		workshop.update_exposure_and_glow(0.016, active_lum, snap_exposure)
	if stand_visual != null:
		stand_visual.set_lights_off(not on)
	if utube_visual != null:
		utube_visual.set_lights_off(not on)
	if valved_visual != null:
		valved_visual.set_lights_off(not on)
	if turbine_visual != null:
		turbine_visual.set_lights_off(not on)
	if turbojet_visual != null:
		turbojet_visual.set_lights_off(not on)


func _reset_experiment() -> void:
	time_control.reset()
	if active_level == 5:
		turbojet_sim.reset(true)
		turbojet_visual.reset_particles()
		audio_synth.reset_turbojet_counters(turbojet_sim.state)
		turbojet_evaluator.reset_run_trackers(turbojet_sim.state)
		for jp: LoosePart in _turbojet_parts:
			jp.reset_home()
		hud.push_toast("Малый ТРД охлаждён, бак заправлен, аварии сброшены.")
		return
	if active_level == 4:
		turbine_sim.reset_fault_only()
		turbine_visual.reset_particles()
		audio_synth.reset_turbine_counters(turbine_sim.state)
		turbine_evaluator.reset_run_trackers(turbine_sim.state)
		for tp: LoosePart in _turbine_parts:
			tp.reset_home()
		hud.push_toast("Газовая турбина охлаждена, бак заправлен, аварии сброшены.")
		return
	if active_level == 3:
		valved_sim.reset(true)
		valved_visual.reset_particles()
		audio_synth.reset_valved_counters(valved_sim.state)
		for vp: LoosePart in _valved_parts:
			vp.reset_home()
		hud.push_toast("Клапанный стенд сброшен и охлаждён.")
		return
	if active_level == 2:
		utube_sim.reset(true)
		utube_visual.reset_particles()
		audio_synth.reset_utube_counters(utube_sim.state)
		for up: LoosePart in _utube_parts:
			up.reset_home()
		hud.push_toast("U-труба охлаждена и сброшена.")
		return
	sim.reset(true)
	stand_visual.reset_visual_counters()
	stand_visual.reset_particles()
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
		if active_level == 5:
			turbojet_sim.state.fuel_remaining_kg = turbojet_sim.params.fuel_tank_kg
		elif active_level == 4:
			turbine_sim.state.fuel_remaining_kg = turbine_sim.params.fuel_tank_kg
		elif active_level == 3:
			valved_sim.refuel_only()
		elif active_level == 2:
			utube_sim.refuel_only()
		else:
			sim.refuel_only()
		hud.push_toast("Резервуар дозаправлен.")
	)
	hud.debrief_visibility_changed.connect(func(vis: bool) -> void:
		if not hud.is_overlay_open() and not hud.is_welcome_open() and not hud._summary_modal.visible:
			player.set_cursor_free(vis)
	)
	hud.level_switch_requested.connect(func(lid: int) -> void:
		switch_to_level(lid, OS.is_debug_build())
	)
	hud.stand_toggled.connect(func(on: bool) -> void:
		if active_level == 5:
			turbojet_sim.params.stand_installed = on
		elif active_level == 4:
			turbine_sim.params.stand_installed = on
		elif active_level == 3:
			valved_sim.set_assembly(on, valved_sim.state.valve_installed, valved_sim.state.tube_installed, valved_sim.state.manifold_installed)
		elif active_level == 2:
			utube_sim.set_assembly(on, utube_sim.state.tube_installed, utube_sim.state.manifold_installed)
		else:
			sim.set_assembly(on, sim.state.vessel_installed, sim.state.lid_installed)
	)
	hud.assemble_all_requested.connect(func() -> void:
		if active_level == 5:
			turbojet_sim.params.set_assembly(true, true, true, true, true)
			turbojet_sim.reset(true)
			turbojet_evaluator.reset_run_trackers(turbojet_sim.state)
			hud.push_toast("ТРД собран (5 узлов): стартер → снять стоп-кран + искра + РУД 5 % → после 38k выкл. стартер!")
		elif active_level == 4:
			turbine_sim.params.stand_installed = true
			turbine_sim.params.compressor_installed = true
			turbine_sim.params.combustor_installed = true
			turbine_sim.params.turbine_installed = true
			turbine_sim.params.oil_system_installed = true
			turbine_sim.reset_fault_only()
			hud.push_toast("ТКР-стенд собран (5 узлов): масло ВКЛ → стартер → искра → плавно топливо 14–18 %!")
		elif active_level == 3:
			valved_sim.set_assembly(true, true, true, true)
			hud.push_toast("Клапанный стенд собран (4 детали): подача ~54 % и искра!")
		elif active_level == 2:
			utube_sim.set_assembly(true, true, true)
			hud.push_toast("U-стенд полностью собран: откройте топливо (~45 %) и дайте искру!")
		else:
			sim.set_assembly(true, true, true)
			hud.push_toast("Стенд полностью собран: можно открывать топливо и давать искру!")
	)
	hud.turbine_preset_selected.connect(func(pid: int) -> void:
		turbine_sim.set_preset(pid)
		audio_synth.reset_turbine_counters(turbine_sim.state)
		turbine_evaluator.reset_run_trackers(turbine_sim.state)
		hud.push_toast("Конфигурация ТКР: " + CareerData.get_turbine_preset_short_ru(pid))
	)
	hud.turbine_starter_toggled.connect(func(on: bool) -> void:
		turbine_sim.params.starter_active = on
	)
	hud.turbine_oil_pump_toggled.connect(func(on: bool) -> void:
		turbine_sim.params.oil_pump_on = on
	)
	hud.turbine_fuel_changed.connect(func(val: float) -> void:
		turbine_sim.params.fuel_valve = val
	)
	hud.turbine_intake_throttle_changed.connect(func(val: float) -> void:
		turbine_sim.params.intake_throttle = val
	)
	hud.turbine_load_demand_changed.connect(func(val: float) -> void:
		turbine_sim.params.load_demand = val
	)
	hud.turbine_lesson_confirmed.connect(func() -> void:
		var new_m: Array[String] = turbine_evaluator.acknowledge_failure(turbine_sim.state.failure_reason)
		for nm: String in new_m:
			hud.push_toast(nm)
		if turbine_evaluator.is_level4_mastered() and not new_m.is_empty():
			hud.show_level4_complete_screen(turbine_evaluator)
			player.set_input_locked(true)
			time_control.paused = true
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
	)
	hud.turbine_surge_acknowledged.connect(func() -> void:
		var new_m: Array[String] = turbine_evaluator.acknowledge_surge_observation()
		for nm: String in new_m:
			hud.push_toast(nm)
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
	)
	hud.turbojet_preset_selected.connect(func(pid: int) -> void:
		turbojet_sim.set_preset(pid)
		audio_synth.reset_turbojet_counters(turbojet_sim.state)
		turbojet_evaluator.reset_run_trackers(turbojet_sim.state)
		hud.push_toast("Конфигурация ТРД: " + CareerData.get_turbojet_preset_short_ru(pid))
	)
	hud.turbojet_starter_toggled.connect(func(on: bool) -> void:
		turbojet_sim.params.starter_active = on
	)
	hud.turbojet_cutoff_toggled.connect(func(cut: bool) -> void:
		turbojet_sim.params.fuel_cutoff = cut
	)
	hud.turbojet_throttle_changed.connect(func(val: float) -> void:
		turbojet_sim.params.throttle = val
	)
	hud.turbojet_intake_throttle_changed.connect(func(val: float) -> void:
		turbojet_sim.params.intake_throttle = val
	)
	hud.turbojet_governor_toggled.connect(func(on: bool) -> void:
		turbojet_sim.params.governor_enabled = on
		hud.push_toast("Регулятор ECU ТРД: " + ("ВКЛ (защита RPM/TIT)" if on else "ВЫКЛ (риск перегрева/разноса!)"))
	)
	hud.turbojet_hot_start_clear_requested.connect(func() -> void:
		if turbojet_sim.clear_hot_start_for_restart():
			hud.push_toast("Блокировка горячего пуска снята! Можно выполнять чистый повторный запуск.")
			turbojet_evaluator.reset_run_trackers(turbojet_sim.state)
		else:
			hud.push_toast("Сначала охладите турбину продувкой ниже 250 °C при закрытой отсечке.")
	)
	hud.turbojet_sandbox_changed.connect(func(active: bool, noz_a: float, pr_m: float, iner_m: float) -> void:
		if turbojet_evaluator.is_sandbox_unlocked():
			turbojet_sim.params.sandbox_active = active
			turbojet_sim.params.sandbox_nozzle_area_m2 = noz_a
			turbojet_sim.params.sandbox_pr_mult = pr_m
			turbojet_sim.params.sandbox_inertia_mult = iner_m
	)
	hud.turbojet_lesson_confirmed.connect(func() -> void:
		var new_m5: Array[String] = turbojet_evaluator.acknowledge_failure(turbojet_sim.state.failure_reason)
		for nm5: String in new_m5:
			hud.push_toast(nm5)
		if turbojet_evaluator.is_level5_mastered() and not new_m5.is_empty():
			hud.show_career_finale_screen(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator, save_manager)
			player.set_input_locked(true)
			time_control.paused = true
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
	)
	hud.valved_preset_selected.connect(func(pr: int) -> void:
		_replace_valved_cartridge(pr)
	)
	hud.valved_replace_requested.connect(func(pr: int) -> void:
		_replace_valved_cartridge(pr)
	)
	hud.valved_inspect_requested.connect(func() -> void:
		hud.set_overlay_open(false)
		player.set_input_locked(false)
		time_control.paused = false
		player.focus_inspect_point(valved_visual.get_valve_inspect_world_pos(), "Лепестковый клапан", 0.24)
		hud.show_valve_inspection_modal(valved_sim.state, valved_sim.params)
		valved_evaluator.mark_valve_inspected(valved_sim.state)
	)
	hud.valved_geometry_changed.connect(func(len_m: float, stiff_m: float, area_m: float) -> void:
		if valved_evaluator.sandbox_unlocked:
			valved_sim.set_custom_geometry(len_m, stiff_m, area_m)
	)
	hud.valved_lesson_confirmed.connect(func() -> void:
		valved_evaluator.mark_lesson_read(valved_sim.state)
		for note3: String in valved_evaluator.drain_notifications():
			hud.push_toast(note3)
		if valved_evaluator.consume_all_complete_flag():
			hud.show_level3_complete_screen(valved_evaluator)
			player.set_input_locked(true)
			time_control.paused = true
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
	)
	hud.utube_material_selected.connect(func(mt: int) -> void:
		utube_sim.set_material(mt, true)
		hud.push_toast("Материал U-трубы: " + CareerData.get_utube_material_short_ru(mt))
	)
	hud.utube_length_selected.connect(func(lp: int) -> void:
		utube_sim.set_length_preset(lp, true)
		hud.push_toast("Длина U-трубы: " + CareerData.get_utube_length_short_ru(lp))
	)
	hud.utube_geometry_changed.connect(func(len_m: float, ratio: float, diam_mm: float) -> void:
		if utube_evaluator.sandbox_unlocked:
			utube_sim.set_custom_geometry(len_m, ratio, diam_mm / 1000.0)
	)
	hud.utube_lesson_confirmed.connect(func() -> void:
		utube_evaluator.mark_lesson_read(utube_sim.state)
		for note2: String in utube_evaluator.drain_notifications():
			hud.push_toast(note2)
		if utube_evaluator.consume_all_complete_flag():
			hud.show_level2_complete_screen(utube_evaluator)
			player.set_input_locked(true)
			time_control.paused = true
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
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
	hud.throttle_changed.connect(func(v: float) -> void:
		if active_level == 5:
			turbojet_sim.params.throttle = v
		elif active_level == 4:
			turbine_sim.params.fuel_valve = v
		elif active_level == 3:
			valved_sim.set_throttle(v)
		elif active_level == 2:
			utube_sim.set_throttle(v)
		else:
			sim.set_throttle(v)
	)
	hud.igniter_toggled.connect(func(on: bool) -> void:
		if active_level == 5:
			turbojet_sim.params.igniter_active = on
		elif active_level == 4:
			turbine_sim.params.igniter_active = on
		elif active_level == 3:
			valved_sim.set_igniter_active(on)
		elif active_level == 2:
			utube_sim.set_igniter_active(on)
		else:
			sim.set_igniter_active(on)
		if on:
			save_manager.total_runs += 1
	)
	hud.sandbox_geometry_changed.connect(func(vol_l: float, diam_mm: float, len_mm: float) -> void:
		if evaluator.sandbox_unlocked:
			sim.set_custom_geometry(vol_l / 1000.0, diam_mm / 1000.0, len_mm / 1000.0)
	)
	hud.cutaway_toggled.connect(func(on: bool) -> void: cutaway_enabled = on)
	hud.lights_toggled.connect(func(on: bool) -> void: set_lights_on(on))
	hud.particle_density_selected.connect(func(pd: int) -> void:
		save_manager.particle_density = pd
		stand_visual.set_particle_density(pd)
		utube_visual.set_particle_density(pd)
		valved_visual.set_particle_density(pd)
		turbine_visual.set_particle_density(pd)
		turbojet_visual.set_particle_density(pd)
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
	)
	hud.slow_motion_selected.connect(func(idx: int) -> void: time_control.set_scale_index(idx))
	hud.strobe_toggled.connect(func(on: bool) -> void: time_control.set_strobe_enabled(on))
	hud.strobe_phase_changed.connect(func(deg: float) -> void: time_control.set_strobe_phase_deg(deg))
	hud.quality_selected.connect(func(q: int) -> void:
		save_manager.quality_preset = q
		workshop.apply_quality_preset(q)
		stand_visual.set_shimmer_enabled(q >= 1)
		utube_visual.set_shimmer_enabled(q >= 1)
		valved_visual.set_shimmer_enabled(q >= 1)
		save_manager.particle_density = q
		stand_visual.set_particle_density(q)
		utube_visual.set_particle_density(q)
		valved_visual.set_particle_density(q)
		turbine_visual.set_particle_density(q)
		turbojet_visual.set_particle_density(q)
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
	)
	hud.sdfgi_toggled.connect(func(on: bool) -> void:
		save_manager.sdfgi_enabled = on
		workshop.set_sdfgi_enabled(on)
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
		hud.push_toast("SDFGI: " + ("ВКЛ" if on else "ВЫКЛ"))
	)
	hud.csv_export_requested.connect(func() -> void:
		var csv_txt: String = turbojet_sim.get_csv_text() if active_level == 5 else (turbine_sim.get_csv_text() if active_level == 4 else (valved_sim.get_csv_text() if active_level == 3 else (utube_sim.get_csv_text() if active_level == 2 else sim.get_csv_text())))
		var rows_cnt: int = turbojet_sim.get_csv_row_count() if active_level == 5 else (turbine_sim.get_csv_row_count() if active_level == 4 else (valved_sim.get_csv_row_count() if active_level == 3 else (utube_sim.get_csv_row_count() if active_level == 2 else sim.get_csv_row_count())))
		var path: String = save_manager.export_csv(csv_txt)
		if path != "":
			hud.push_toast("CSV сохранён (%d строк): %s" % [rows_cnt, path.get_file()])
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
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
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
		save_manager.save_progress(evaluator, utube_evaluator, valved_evaluator, turbine_evaluator, turbojet_evaluator)
		get_tree().quit()
	)
