class_name TestValvedSim
extends RefCounted

## Comprehensive headless unit & regression suite for Stage 4 (Level 3: Valved Reed Pulsejet).
## Verifies JSON presets, 4-part assembly interlock, dynamic pressure-coupled reed FSI motion
## (NOT predetermined sine), lambda/4 antinode vs tailpipe node, worn vs new before/after swap,
## fatigue/warp failure on THIN_SHIM_FRAGILE, slow-mo accumulator, 4 missions unlocking L4,
## SaveManager JSON v3 round-trip, and L1/L2/L3 educational comparisons.

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_errors.append("[Level3] " + label)


func run_all() -> Dictionary:
	_passed = 0
	_failed = 0
	_errors.clear()

	_test_presets_json()
	_test_assembly_interlock()
	_test_dynamic_reed_fsi_and_lambda4()
	_test_worn_vs_new_comparison()
	_test_fragile_shim_failure()
	_test_titanium_durability()
	_test_slow_motion_time_control()
	_test_missions_and_level4_unlock()
	_test_save_v3_round_trip()
	_test_career_comparison_and_no_hardcoded_keys()

	return {"passed": _passed, "failed": _failed, "errors": _errors}


func _step_sim(sim: ValvedSim, seconds: float, dt: float = 0.00025) -> Dictionary:
	var n: int = int(round(seconds / dt))
	var min_open: float = 1.0
	var max_open: float = 0.0
	var saw_rev: bool = false
	var saw_fwd: bool = false
	var max_pv: float = 0.0
	var max_pt: float = 0.0
	for _i: int in range(n):
		sim.step(dt)
		var o: float = sim.state.valve_open_frac
		if o < min_open: min_open = o
		if o > max_open: max_open = o
		if sim.state.valve_flow_m_s < -5.0: saw_rev = true
		if sim.state.valve_flow_m_s > 5.0: saw_fwd = true
		if absf(sim.state.p_valve_pa) > max_pv: max_pv = absf(sim.state.p_valve_pa)
		if absf(sim.state.p_tail_end_pa) > max_pt: max_pt = absf(sim.state.p_tail_end_pa)
	return {
		"min_open": min_open, "max_open": max_open,
		"saw_rev": saw_rev, "saw_fwd": saw_fwd,
		"max_pv": max_pv, "max_pt": max_pt,
	}


func _test_presets_json() -> void:
	var cat: Array[Dictionary] = ValvedParams.get_preset_catalog()
	_check(cat.size() == 4, "valved_presets.json loads 4 presets")
	var p: ValvedParams = ValvedParams.new()
	p.apply_valve_preset(ValvedParams.ValvePreset.SPRING_STEEL_WORN)
	_check(p.init_leak_frac > 0.05 and p.init_wear > 0.25 and p.init_fatigue > 0.30, "WORN preset starts pre-damaged")
	p.apply_valve_preset(ValvedParams.ValvePreset.THIN_SHIM_FRAGILE)
	_check(p.fatigue_cycles_ref < 1500.0 and p.seat_temp_limit_k < 650.0, "SHIM preset has lower thermal/fatigue limits")
	var f_short: float = 0.0
	var f_long: float = 0.0
	p.apply_length_preset(ValvedParams.LengthPreset.SHORT)
	f_short = p.compute_quarter_wave_freq_hz(650.0)
	p.apply_length_preset(ValvedParams.LengthPreset.LONG)
	f_long = p.compute_quarter_wave_freq_hz(650.0)
	_check(f_short > f_long * 1.45, "Theoretical lambda/4 freq decreases with pipe length (short=%.1f > long=%.1f)" % [f_short, f_long])


func _test_assembly_interlock() -> void:
	var sim: ValvedSim = ValvedSim.new()
	sim.set_assembly(true, true, true, false)
	sim.set_throttle(0.54)
	sim.set_igniter_active(true)
	_step_sim(sim, 0.2)
	_check(not sim.state.running and sim.state.failure_reason == ValvedState.FailureReason.NOT_ASSEMBLED, "Missing 4th part blocks ignition with NOT_ASSEMBLED")
	sim.set_assembly(true, true, true, true)
	sim.set_igniter_active(true)
	_step_sim(sim, 1.0)
	_check(sim.state.running, "Complete 4-part valved stand starts cleanly")


func _test_dynamic_reed_fsi_and_lambda4() -> void:
	var vp: ValvedParams = ValvedParams.new()
	vp.apply_valve_preset(ValvedParams.ValvePreset.SPRING_STEEL_NEW)
	var sim: ValvedSim = ValvedSim.new(vp)
	sim.set_assembly(true, true, true, true)
	sim.set_throttle(0.54)
	sim.set_igniter_active(true)
	var res: Dictionary = _step_sim(sim, 4.5)
	_check(sim.state.running, "NEW spring steel runs stably to 4.5 s")
	_check(float(res["max_open"]) - float(res["min_open"]) > 0.35, "Reed valve physically opens & closes during combustion cycles (span=%.2f)" % (float(res["max_open"]) - float(res["min_open"])))
	_check(bool(res["saw_fwd"]), "Forward intake flow occurs across open reed valve")
	_check(sim.state.valve_impact_count > 100, "Reed valve records physical seat impacts (>100, got %d)" % sim.state.valve_impact_count)
	_check(sim.state.pulse_freq_hz > 50.0 and sim.state.pulse_freq_hz < 220.0, "Coupled FSI frequency is physical (%.1f Hz)" % sim.state.pulse_freq_hz)
	_check(float(res["max_pv"]) > float(res["max_pt"]) * 4.0, "Lambda/4 pressure antinode at reed valve >> node at tailpipe (%.0f vs %.0f Pa)" % [float(res["max_pv"]), float(res["max_pt"])])
	_check(sim.state.nozzle_is_choked == false and sim.state.show_shock_diamonds == false, "Subsonic valved tailpipe shows zero Mach diamonds")

	# Confirm changing valve stiffness changes dynamics (NOT a hardcoded timer!)
	var vp_stiff: ValvedParams = ValvedParams.new()
	vp_stiff.apply_valve_preset(ValvedParams.ValvePreset.SPRING_STEEL_NEW)
	vp_stiff.set_custom_geometry(0.86, 1.45, 1.0)
	var sim_s: ValvedSim = ValvedSim.new(vp_stiff)
	sim_s.set_assembly(true, true, true, true)
	sim_s.set_throttle(0.54)
	sim_s.set_igniter_active(true)
	_step_sim(sim_s, 4.0)
	_check(absf(sim_s.state.valve_natural_hz - sim.state.valve_natural_hz) > 10.0, "Stiffness slider directly changes reed natural freq")


func _test_worn_vs_new_comparison() -> void:
	var vp_w: ValvedParams = ValvedParams.new()
	vp_w.apply_valve_preset(ValvedParams.ValvePreset.SPRING_STEEL_WORN)
	var sw: ValvedSim = ValvedSim.new(vp_w)
	sw.set_assembly(true, true, true, true)
	sw.set_throttle(0.54)
	sw.set_igniter_active(true)
	_step_sim(sw, 5.5)
	_check(sw.state.running, "WORN valve stays alive long enough to measure baseline")
	var w_thrust: float = sw.state.avg_thrust_gf
	var w_leak: float = sw.state.reverse_leak_frac * 100.0

	var vp_n: ValvedParams = ValvedParams.new()
	vp_n.apply_valve_preset(ValvedParams.ValvePreset.SPRING_STEEL_NEW)
	var sn: ValvedSim = ValvedSim.new(vp_n)
	sn.set_assembly(true, true, true, true)
	sn.set_throttle(0.54)
	sn.set_igniter_active(true)
	_step_sim(sn, 5.5)
	var n_thrust: float = sn.state.avg_thrust_gf
	var n_leak: float = sn.state.reverse_leak_frac * 100.0

	_check(n_thrust > w_thrust * 1.18, "NEW valve beats WORN thrust by >18%% (new=%.1f vs worn=%.1f gf)" % [n_thrust, w_thrust])
	_check(n_leak < w_leak * 0.72, "NEW valve cuts reverse leakage by >28%% (new=%.1f%% vs worn=%.1f%%)" % [n_leak, w_leak])


func _test_fragile_shim_failure() -> void:
	var vp: ValvedParams = ValvedParams.new()
	vp.apply_valve_preset(ValvedParams.ValvePreset.THIN_SHIM_FRAGILE)
	var sim: ValvedSim = ValvedSim.new(vp)
	sim.set_assembly(true, true, true, true)
	sim.set_throttle(0.70)
	sim.set_igniter_active(true)
	_step_sim(sim, 9.0)
	var degraded_or_failed: bool = sim.state.valve_fatigue > 0.75 or sim.state.valve_broken or sim.state.valve_warped or sim.state.failed
	_check(degraded_or_failed, "THIN_SHIM_FRAGILE visibly degrades/fails under load (fat=%.1f%%, failed=%s, reason=%d)" % [sim.state.valve_fatigue * 100.0, str(sim.state.failed), sim.state.failure_reason])


func _test_titanium_durability() -> void:
	var vp: ValvedParams = ValvedParams.new()
	vp.apply_valve_preset(ValvedParams.ValvePreset.TITANIUM_ALLOY)
	var sim: ValvedSim = ValvedSim.new(vp)
	sim.set_assembly(true, true, true, true)
	sim.set_throttle(0.54)
	sim.set_igniter_active(true)
	_step_sim(sim, 5.5)
	_check(sim.state.running and not sim.state.failed, "TITANIUM_ALLOY runs cleanly to 5.5 s")
	_check(sim.state.valve_fatigue < 0.08, "TITANIUM_ALLOY shows low fatigue (<8%%, got %.2f%%)" % (sim.state.valve_fatigue * 100.0))


func _test_slow_motion_time_control() -> void:
	var tc: TimeControl = TimeControl.new(SimConstants.DEFAULT_FIXED_DT_S)
	var sim: ValvedSim = ValvedSim.new()
	sim.set_assembly(true, true, true, true)
	sim.set_throttle(0.54)
	sim.set_igniter_active(true)
	_step_sim(sim, 1.0)
	tc.set_scale_index(1) # 1/10x
	var st_10: int = tc.advance_valved(sim, 0.016)
	tc.set_scale_index(2) # 1/100x
	var st_100: int = tc.advance_valved(sim, 0.016)
	_check(st_10 >= 4 and st_10 <= 10, "1/10x slow motion steps cleanly (~6 substeps/frame, got %d)" % st_10)
	_check(st_100 <= 2, "1/100x slow motion slows valve motion smoothly (got %d)" % st_100)


func _test_missions_and_level4_unlock() -> void:
	var ev: ValvedMissionEvaluator = ValvedMissionEvaluator.new()
	var s_w: ValvedState = ValvedState.new()
	s_w.valve_preset = ValvedParams.ValvePreset.SPRING_STEEL_WORN
	s_w.assembly_complete = true; s_w.running = true
	s_w.avg_thrust_gf = 54.0; s_w.reverse_leak_frac = 0.098; s_w.valve_wear = 0.40
	s_w.damage_run_s = 2.0; s_w.current_valve_run_s = 2.0; s_w.stable_run_s = 2.0
	ev.evaluate(s_w, true, 0.1, 0.05)
	_check(ev.before_captured, "M2 captures worn valve baseline before swap")

	ev.notify_valve_replaced(true, false, s_w)
	var s_n: ValvedState = ValvedState.new()
	s_n.valve_preset = ValvedParams.ValvePreset.SPRING_STEEL_NEW
	s_n.assembly_complete = true; s_n.running = true
	s_n.avg_thrust_gf = 80.0; s_n.reverse_leak_frac = 0.008; s_n.valve_wear = 0.02
	s_n.current_valve_run_s = 5.5; s_n.stable_run_s = 5.5
	ev.evaluate(s_n, true, 0.1, 0.05)
	ev.mark_valve_inspected(s_n)
	_check(ev.completed_missions.has(ValvedMissionEvaluator.M1_VALVED_RUN), "M1 completes (>5 s stable)")
	_check(ev.completed_missions.has(ValvedMissionEvaluator.M2_COMPARE_VALVE), "M2 completes (before/after swap improvement)")
	_check(ev.completed_missions.has(ValvedMissionEvaluator.M3_SLOWMO_INSPECT), "M3 completes (cutaway + slow-mo + inspect)")

	var s_f: ValvedState = ValvedState.new()
	s_f.failed = true; s_f.valve_broken = true; s_f.failure_reason = ValvedState.FailureReason.VALVE_FATIGUE_FRACTURE
	ev.evaluate(s_f, false, 1.0, 0.05)
	ev.mark_lesson_read(s_f)
	_check(ev.completed_missions.has(ValvedMissionEvaluator.M4_FAILURE_THEORY), "M4 completes after valve failure lesson read")
	_check(ev.is_level3_mastered() and ev.level4_unlocked, "Mastering all 4 L3 missions unlocks Level 4")


func _test_save_v3_round_trip() -> void:
	var path: String = "user://test_jetpulse_v3_save.json"
	var sm: SaveManager = SaveManager.create_for_test(path)
	var ev1: MissionEvaluator = MissionEvaluator.new()
	var ev2: UTubeMissionEvaluator = UTubeMissionEvaluator.new()
	var ev3: ValvedMissionEvaluator = ValvedMissionEvaluator.new()
	ev3.completed_missions.append(ValvedMissionEvaluator.M1_VALVED_RUN)
	ev3.sandbox_unlocked = true
	ev3.max_avg_thrust_gf = 84.5
	_check(sm.save_progress(ev1, ev2, ev3), "SaveManager v3 writes JSON cleanly")

	var sm2: SaveManager = SaveManager.create_for_test(path)
	var ev3_loaded: ValvedMissionEvaluator = ValvedMissionEvaluator.new()
	sm2.load_progress(MissionEvaluator.new(), UTubeMissionEvaluator.new(), ev3_loaded)
	_check(ev3_loaded.sandbox_unlocked and ev3_loaded.completed_missions.has(ValvedMissionEvaluator.M1_VALVED_RUN) and absf(ev3_loaded.max_avg_thrust_gf - 84.5) < 0.1, "SaveManager v3 restores valved_career accurately")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_career_comparison_and_no_hardcoded_keys() -> void:
	var nodes_locked: Array[Dictionary] = CareerData.get_career_nodes(true, false, false)
	var nodes_open: Array[Dictionary] = CareerData.get_career_nodes(true, true, true)
	_check(bool(nodes_locked[2]["implemented"]) == true and bool(nodes_locked[2]["unlocked"]) == false, "Node 3 implemented & gated by L2")
	_check(bool(nodes_open[3]["unlocked"]) == true, "Node 4 unlocks once L3 is mastered")

	var has_cmp: bool = false
	for g: Dictionary in CareerData.get_glossary_entries():
		if str(g.get("text", "")).contains("U-трубы") and str(g.get("text", "")).contains("лепестковый"):
			has_cmp = true
	_check(has_cmp, "Russian glossary explicitly compares L1, L2, and L3 valved designs")

	var files_to_check: Array[String] = [
		"res://scripts/visuals/valved_visual.gd",
		"res://scripts/ui/hud_controller.gd",
		"res://scripts/app/main.gd",
	]
	for fp: String in files_to_check:
		var f: FileAccess = FileAccess.open(fp, FileAccess.READ)
		if f != null:
			var t: String = f.get_as_text()
			f.close()
			_check(not t.contains("KEY_"), "Zero hardcoded KEY_* in " + fp)
