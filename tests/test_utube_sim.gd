class_name TestUTubeSim
extends RefCounted

## Headless unit & regression tests for Stage 3 (Level 2: Valveless U-Tube Lockwood-Hiller).
## Proves distinct 1D acoustic standing-wave behavior, inverse-length frequency scaling,
## dual-end thrust, material thermal limits, acoustic stall, CSV export, 4 missions,
## Level 3 unlock gating, and SaveManager v1->v2 persistence.

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_errors.append(msg)


func _run_sim(sim: UTubeSim, ev: UTubeMissionEvaluator, duration_s: float, ign_start_s: float, ign_end_s: float, cutaway_on: bool = false) -> void:
	var dt: float = SimConstants.DEFAULT_FIXED_DT_S
	var steps: int = int(round(duration_s / dt))
	for i: int in range(steps):
		var t: float = float(i) * dt
		if ign_start_s >= 0.0:
			sim.set_igniter_active(t >= ign_start_s and t < ign_end_s)
		sim.step(dt)
		if ev != null:
			ev.evaluate(sim.state, cutaway_on, dt)


func run_all() -> Dictionary:
	_passed = 0
	_failed = 0
	_errors.clear()

	# 1. Assembly interlock
	var sim_a: UTubeSim = UTubeSim.new()
	sim_a.set_assembly(false, true, true)
	sim_a.set_throttle(0.48)
	_run_sim(sim_a, null, 0.5, 0.0, 0.4)
	_check(not sim_a.state.running, "Unassembled U-tube must not run")
	_check(sim_a.state.failure_reason == UTubeState.FailureReason.NOT_ASSEMBLED, "Unassembled U-tube must report NOT_ASSEMBLED")

	# 2. Lean misfire & Rich flood (narrower window than jam jar!)
	var sim_lean: UTubeSim = UTubeSim.new()
	sim_lean.set_throttle(0.14)
	_run_sim(sim_lean, null, 1.5, 0.1, 1.2)
	_check(not sim_lean.state.running, "Lean U-tube must not ignite")
	_check(sim_lean.state.failure_reason == UTubeState.FailureReason.LEAN_MISFIRE, "Lean U-tube must report LEAN_MISFIRE")

	var sim_rich: UTubeSim = UTubeSim.new()
	sim_rich.set_throttle(0.92)
	_run_sim(sim_rich, null, 1.5, 0.1, 1.2)
	_check(not sim_rich.state.running, "Rich U-tube must not ignite")
	_check(sim_rich.state.failure_reason == UTubeState.FailureReason.RICH_FLOOD, "Rich U-tube must report RICH_FLOOD")

	# 3. Standing-wave spatial profile (bend antinode >> open-end nodes!)
	var sim_std: UTubeSim = UTubeSim.new()
	sim_std.set_length_preset(UTubeParams.LengthPreset.STANDARD, false)
	sim_std.set_throttle(0.50)
	_run_sim(sim_std, null, 4.5, 0.1, 1.3)
	_check(sim_std.state.running, "Standard U-tube must sustain lambda/2 oscillation")
	_check(sim_std.state.p_bend_amp_pa > 2000.0, "U-bend antinode pressure must exceed 2 kPa (got %.0f)" % sim_std.state.p_bend_amp_pa)
	_check(sim_std.state.p_bend_amp_pa > sim_std.state.p_end_amp_pa * 3.0, "Standing wave bend pressure must exceed open ends by >3x (bend=%.0f end=%.0f)" % [sim_std.state.p_bend_amp_pa, sim_std.state.p_end_amp_pa])
	_check(sim_std.state.intake_thrust_gf > 10.0 and sim_std.state.tail_thrust_gf > 20.0, "Both open ends must contribute positive rearward thrust")
	_check(sim_std.state.avg_thrust_gf > 40.0, "Dual-end U-tube average thrust must exceed Level 1 jar (~24 gf); got %.1f" % sim_std.state.avg_thrust_gf)

	# 4. Contrast with Level 1 JamJarSim (different dynamics & higher thrust)
	var jar: JamJarSim = JamJarSim.new()
	jar.set_vessel_type(JamJarParams.VesselType.STEEL_CAN, false)
	jar.set_throttle(0.45)
	for _k: int in range(int(round(4.5 / SimConstants.DEFAULT_FIXED_DT_S))):
		jar.set_igniter_active(jar.state.time_s < 1.2)
		jar.step(SimConstants.DEFAULT_FIXED_DT_S)
	_check(sim_std.state.avg_thrust_gf > jar.state.avg_thrust_gf * 1.4, "U-tube thrust should clearly exceed JamJar thrust")
	var var_p: float = 0.0
	for ci: int in range(UTubeParams.CELL_COUNT):
		var_p += absf(sim_std.state.p_profile[ci] - sim_std.state.p_profile[0])
	_check(var_p > 0.25, "U-tube must have spatial 1D pressure variation along centerline")

	# 5. Inverse length sensitivity (SHORT >> LONG, >= 25% shift!)
	var sim_sh: UTubeSim = UTubeSim.new()
	sim_sh.set_length_preset(UTubeParams.LengthPreset.SHORT, false)
	sim_sh.set_throttle(0.50)
	_run_sim(sim_sh, null, 4.5, 0.1, 1.3)

	var sim_lg: UTubeSim = UTubeSim.new()
	sim_lg.set_length_preset(UTubeParams.LengthPreset.LONG, false)
	sim_lg.set_throttle(0.50)
	_run_sim(sim_lg, null, 4.5, 0.1, 1.3)

	_check(sim_sh.state.running and sim_lg.state.running, "Both short and long U-tubes must run")
	_check(sim_sh.state.pulse_freq_hz > sim_std.state.pulse_freq_hz + 15.0, "Short tube Hz must exceed standard (%.1f vs %.1f)" % [sim_sh.state.pulse_freq_hz, sim_std.state.pulse_freq_hz])
	_check(sim_std.state.pulse_freq_hz > sim_lg.state.pulse_freq_hz + 15.0, "Standard tube Hz must exceed long (%.1f vs %.1f)" % [sim_std.state.pulse_freq_hz, sim_lg.state.pulse_freq_hz])
	var shift_pct: float = ((sim_sh.state.pulse_freq_hz - sim_lg.state.pulse_freq_hz) / maxf(1.0, sim_lg.state.pulse_freq_hz)) * 100.0
	_check(shift_pct >= 45.0, "Short vs Long shift must be >= 45%% (got %.1f%%)" % shift_pct)

	# 6. Material thermal profile & overheat limit (bend hottest, thin Al overheats fast!)
	var sim_al: UTubeSim = UTubeSim.new()
	sim_al.set_material(UTubeParams.MaterialType.THIN_ALUMINUM, false)
	sim_al.set_throttle(0.68)
	_run_sim(sim_al, null, 15.0, 0.1, 1.3)
	_check(sim_al.state.overheated, "Thin aluminum U-tube must overheat at sustained high throttle")
	_check(sim_al.state.failure_reason == UTubeState.FailureReason.OVERHEAT, "Failure reason must be OVERHEAT")
	_check(sim_al.state.bend_temp_k > sim_al.state.intake_temp_k + 80.0, "Combustor bend must run much hotter than intake leg")

	# 7. Acoustic stall on extreme area imbalance
	var sim_st: UTubeSim = UTubeSim.new()
	sim_st.set_throttle(0.50)
	_run_sim(sim_st, null, 3.0, 0.1, 1.2)
	sim_st.set_custom_geometry(1.15, 1.04, 0.072)
	_run_sim(sim_st, null, 2.0, -1.0, -1.0)
	_check(not sim_st.state.running, "Extreme symmetric imbalance must break standing-wave lock")
	_check(sim_st.state.acoustic_stalled, "Acoustic stall flag must trigger on extreme imbalance")

	# 8. 4 Level 2 missions + Level 3 unlock + CSV header/reset
	var ev2: UTubeMissionEvaluator = UTubeMissionEvaluator.new()
	var sim_m: UTubeSim = UTubeSim.new()
	sim_m.set_material(UTubeParams.MaterialType.STAINLESS_STEEL, false)
	sim_m.set_length_preset(UTubeParams.LengthPreset.SHORT, false)
	sim_m.set_throttle(0.50)
	_run_sim(sim_m, ev2, 6.0, 0.1, 1.3, true)
	_check(ev2.completed_missions.has(UTubeMissionEvaluator.M1_LOCK_IN), "M1 Lock-in should complete after >5s run")
	_check(ev2.sandbox_unlocked, "M1 must unlock Level 2 sandbox")
	_check(ev2.completed_missions.has(UTubeMissionEvaluator.M3_DUAL_THRUST), "M3 Dual thrust >=35 gf (3s) should complete")
	_check(ev2.saw_cutaway_running, "Cutaway standing wave achievement flag should set")

	sim_m.set_length_preset(UTubeParams.LengthPreset.LONG, true)
	_run_sim(sim_m, ev2, 3.0, -1.0, -1.0, true)
	_check(ev2.completed_missions.has(UTubeMissionEvaluator.M2_LENGTH_FREQ), "M2 Length->Freq shift should complete")

	sim_m.set_material(UTubeParams.MaterialType.THIN_ALUMINUM, true)
	sim_m.set_throttle(0.68)
	_run_sim(sim_m, ev2, 15.0, 0.1, 1.3, true)
	ev2.mark_lesson_read(sim_m.state)
	_check(ev2.completed_missions.has(UTubeMissionEvaluator.M4_WAVE_AND_LIMIT), "M4 Wave & limit should complete after overheat + read")
	_check(ev2.is_level2_mastered() and ev2.level3_unlocked, "Completing all 4 Level 2 missions must unlock Level 3")

	var csv_txt: String = sim_m.get_csv_text()
	_check(csv_txt.begins_with("time_s,material,length_preset,length_m,area_ratio,freq_hz,thrust_gf,p_bend_pa,"), "U-tube CSV header mismatch")
	_check(sim_m.get_csv_row_count() > 20, "U-tube CSV must record 10 Hz rows")
	sim_m.reset(true)
	_check(sim_m.get_csv_row_count() == 0, "U-tube reset must clear CSV buffer")

	# 9. SaveManager v2 round-trip persistence + Career unlock gating
	var tmp_save: String = "user://test_utube_save_tmp.json"
	var sm: SaveManager = SaveManager.create_for_test(tmp_save)
	var ev1: MissionEvaluator = MissionEvaluator.new()
	ev1.completed_missions[MissionEvaluator.M1_FIRST_RUN] = true
	ev1.completed_missions[MissionEvaluator.M2_GLASS_LESSON] = true
	ev1.completed_missions[MissionEvaluator.M3_THRUST] = true
	_check(sm.save_progress(ev1, ev2), "SaveManager v2 save should succeed")
	var sm2: SaveManager = SaveManager.create_for_test(tmp_save)
	var ev1_b: MissionEvaluator = MissionEvaluator.new()
	var ev2_b: UTubeMissionEvaluator = UTubeMissionEvaluator.new()
	sm2.load_progress(ev1_b, ev2_b)
	_check(ev2_b.level3_unlocked and ev2_b.is_level2_mastered(), "SaveManager v2 must restore level3_unlocked")
	var nodes_locked: Array[Dictionary] = CareerData.get_career_nodes(false, false)
	var nodes_l2_open: Array[Dictionary] = CareerData.get_career_nodes(true, false)
	var nodes_l3_open: Array[Dictionary] = CareerData.get_career_nodes(true, true)
	_check(not bool(nodes_locked[1]["unlocked"]), "Level 2 must be locked before Level 1 mastery")
	_check(bool(nodes_l2_open[1]["unlocked"]) and not bool(nodes_l2_open[2]["unlocked"]), "Level 1 mastery opens Level 2, keeps Level 3 locked")
	_check(bool(nodes_l3_open[2]["unlocked"]), "Level 2 mastery opens Level 3")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	return {"passed": _passed, "failed": _failed, "errors": _errors}
