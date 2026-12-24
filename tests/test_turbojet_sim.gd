class_name TestTurbojetSim
extends RefCounted

## Headless unit tests for Level 5 Small Single-Spool Turbojet (Stage 6).
## Covers: assembly, clean start/idle, throttle transient & high-thrust rig,
## dt=0.002 vs dt=0.004 numerical stability, modeled hot start + dry-crank recovery,
## overtemp, overspeed, surge, lean flameout, shutdown coast + restart,
## no fake shock diamonds, SaveManager v5 round-trip (incl. v4 compat), missions & CSV.

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_errors.append("[L5] " + msg)


func _step_for(sim: TurbojetSim, dur_s: float, dt: float = 0.002) -> void:
	var n: int = int(round(dur_s / dt))
	for _i: int in range(n):
		sim.step(dt)


func run_all() -> Dictionary:
	_passed = 0
	_failed = 0
	_errors.clear()

	_test_catalog_and_assembly_gate()
	_test_clean_idle_and_full_thrust()
	_test_numerical_stability_dt2x()
	_test_high_thrust_rig_vs_standard()
	_test_hot_start_and_recovery()
	_test_overtemp_and_overspeed()
	_test_surge_and_lean_flameout()
	_test_shutdown_coast_and_restart()
	_test_no_fake_shock_diamonds()
	_test_missions_save_v5_and_csv()
	_test_stage7_gate_hardening()

	return {"passed": _passed, "failed": _failed, "errors": _errors}


func _test_catalog_and_assembly_gate() -> void:
	TurbojetParams.ensure_catalog_loaded()
	_check(TurbojetParams.get_preset_count() == 4, "Expected 4 turbojet presets in JSON catalog")
	var sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	sim.params.set_assembly(true, true, true, true, false)
	sim.params.starter_active = true
	sim.params.fuel_cutoff = false
	sim.params.igniter_active = true
	sim.step(0.002)
	_check(sim.state.failed and sim.state.failure_reason == TurbojetState.FailureReason.NOT_ASSEMBLED, "Missing nozzle must block start with NOT_ASSEMBLED")


func _test_clean_idle_and_full_thrust() -> void:
	var sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	sim.params.starter_active = true
	sim.params.fuel_cutoff = true
	_step_for(sim, 1.6)
	sim.params.fuel_cutoff = false
	sim.params.igniter_active = true
	sim.params.throttle = 0.05
	_step_for(sim, 4.0)
	sim.params.starter_active = false
	sim.params.igniter_active = false
	_step_for(sim, 5.0)
	var idle_rpm: float = sim.state.rpm
	_check(not sim.state.failed, "Clean idle must not fail")
	_check(idle_rpm > 30000.0 and idle_rpm < 52000.0, "Idle RPM out of expected band: %.0f" % idle_rpm)
	_check(sim.state.peak_tit_k - 273.15 < 780.0, "Clean idle peak start TIT must stay below 780 C")

	sim.params.throttle = 1.0
	_step_for(sim, 9.0)
	_check(not sim.state.failed, "Governed full thrust must not fail")
	_check(sim.state.rpm > 105000.0 and sim.state.rpm < 130000.0, "Governed full RPM expected ~117k, got %.0f" % sim.state.rpm)
	_check(sim.state.thrust_n > 30.0 and sim.state.peak_thrust_n >= 35.0, "Full thrust steady > 30 N & peak >= 35 N, got %.1f / %.1f" % [sim.state.thrust_n, sim.state.peak_thrust_n])
	_check(sim.state.pressure_ratio > 2.2, "Full PR must exceed 2.2, got %.2f" % sim.state.pressure_ratio)
	_check(sim.state.surge_margin > 0.05, "Standard full thrust must retain positive surge margin")


func _test_numerical_stability_dt2x() -> void:
	var results: Array[float] = []
	for dt_val: float in [0.002, 0.004]:
		var sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
		sim.params.starter_active = true
		_step_for(sim, 1.6, dt_val)
		sim.params.fuel_cutoff = false
		sim.params.igniter_active = true
		sim.params.throttle = 0.05
		_step_for(sim, 3.8, dt_val)
		sim.params.starter_active = false
		sim.params.igniter_active = false
		sim.params.throttle = 1.0
		_step_for(sim, 8.0, dt_val)
		_check(not is_nan(sim.state.rpm) and not is_inf(sim.state.rpm), "NaN/Inf detected at dt=%.3f" % dt_val)
		_check(not sim.state.failed, "Stability run must not fail at dt=%.3f" % dt_val)
		results.append(sim.state.rpm)
	var rel_err: float = absf(results[0] - results[1]) / maxf(1.0, results[0])
	_check(rel_err < 0.01, "dt=0.002 vs dt=0.004 RPM drift %.4f exceeds 1%%" % rel_err)


func _test_high_thrust_rig_vs_standard() -> void:
	var std_sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	var hi_sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.HIGH_THRUST_CLASS)
	for s_i: TurbojetSim in [std_sim, hi_sim]:
		s_i.params.starter_active = true
		_step_for(s_i, 1.6)
		s_i.params.fuel_cutoff = false
		s_i.params.igniter_active = true
		s_i.params.throttle = 0.05
		_step_for(s_i, 3.8)
		s_i.params.starter_active = false
		s_i.params.igniter_active = false
		s_i.params.throttle = 1.0
		_step_for(s_i, 8.0)
	_check(hi_sim.state.thrust_n > std_sim.state.thrust_n * 1.15, "HIGH_THRUST_CLASS must produce >15%% more thrust than STANDARD_KJ80")


func _test_hot_start_and_recovery() -> void:
	var sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	sim.params.starter_active = true
	_step_for(sim, 0.8)
	sim.params.fuel_cutoff = false
	sim.params.igniter_active = true
	sim.params.throttle = 0.72
	_step_for(sim, 4.0)
	_check(sim.state.failed and sim.state.failure_reason == TurbojetState.FailureReason.HOT_START, "Excess fuel at low RPM must cause HOT_START")

	# Refuse clearing while still hot
	sim.params.fuel_cutoff = true
	sim.params.igniter_active = false
	sim.params.throttle = 0.0
	_check(not sim.clear_hot_start_for_restart(), "Must not clear HOT_START while TIT >= 250 C")

	# Dry-crank cooldown below 250 C, then clear and restart cleanly
	sim.params.starter_active = true
	_step_for(sim, 12.0)
	_check(sim.state.t4_tit_k < 523.15, "Dry crank must cool turbine below 250 C, got %.1f C" % (sim.state.t4_tit_k - 273.15))
	_check(sim.clear_hot_start_for_restart(), "clear_hot_start_for_restart must succeed after cooling")
	_step_for(sim, 1.5)
	sim.params.fuel_cutoff = false
	sim.params.igniter_active = true
	sim.params.throttle = 0.05
	_step_for(sim, 4.5)
	sim.params.starter_active = false
	sim.params.igniter_active = false
	_check(not sim.state.failed and sim.state.rpm > 35000.0 and sim.state.flame_lit, "Clean restart after hot-start cooldown must succeed")


func _test_overtemp_and_overspeed() -> void:
	var ovt: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.GOVERNOR_OFF_TEST)
	ovt.params.starter_active = true
	_step_for(ovt, 1.6)
	ovt.params.fuel_cutoff = false
	ovt.params.igniter_active = true
	ovt.params.throttle = 0.08
	_step_for(ovt, 3.8)
	ovt.params.starter_active = false
	ovt.params.igniter_active = false
	ovt.params.throttle = 1.0
	_step_for(ovt, 9.0)
	_check(ovt.state.failed and ovt.state.failure_reason == TurbojetState.FailureReason.OVERTEMP_TURBINE, "GOVERNOR_OFF_TEST at 100%% must hit OVERTEMP_TURBINE")

	var ovs: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	ovs.params.starter_active = true
	_step_for(ovs, 1.6)
	ovs.params.fuel_cutoff = false
	ovs.params.igniter_active = true
	ovs.params.throttle = 0.05
	_step_for(ovs, 3.8)
	ovs.params.starter_active = false
	ovs.params.igniter_active = false
	ovs.params.governor_enabled = false
	ovs.params.throttle = 0.65
	_step_for(ovs, 9.0)
	_check(ovs.state.failed and ovs.state.failure_reason == TurbojetState.FailureReason.OVERSPEED, "Ungoverned mid-high throttle must trigger OVERSPEED")


func _test_surge_and_lean_flameout() -> void:
	var srg: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.TIGHT_NOZZLE_SURGE)
	srg.params.intake_throttle = 0.50
	srg.params.starter_active = true
	_step_for(srg, 1.6)
	srg.params.fuel_cutoff = false
	srg.params.igniter_active = true
	srg.params.throttle = 0.08
	_step_for(srg, 3.8)
	srg.params.starter_active = false
	srg.params.igniter_active = false
	srg.params.throttle = 0.58
	_step_for(srg, 8.0)
	_check(srg.state.ever_surged and srg.state.min_surge_margin < 0.0, "TIGHT_NOZZLE_SURGE must enter negative surge margin & oscillation")
	_check(srg.state.failed and srg.state.failure_reason == TurbojetState.FailureReason.COMPRESSOR_SURGE, "Sustained surge must trip COMPRESSOR_SURGE")

	var lfo: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	lfo.params.starter_active = true
	_step_for(lfo, 1.6)
	lfo.params.fuel_cutoff = false
	lfo.params.igniter_active = true
	lfo.params.throttle = 0.05
	_step_for(lfo, 3.8)
	lfo.params.starter_active = false
	lfo.params.igniter_active = false
	lfo.params.throttle = 0.90
	_step_for(lfo, 4.0)
	# Force ultra-lean condition (above 0.00014 kg/s intentional-cutoff floor, below phi=0.045)
	lfo.params.manual_fuel_override = 0.06
	_step_for(lfo, 2.0)
	_check(lfo.state.failed and lfo.state.failure_reason == TurbojetState.FailureReason.LEAN_FLAMEOUT, "Ultra-lean mixture at high airflow must cause LEAN_FLAMEOUT")


func _test_shutdown_coast_and_restart() -> void:
	var sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	sim.params.starter_active = true
	_step_for(sim, 1.6)
	sim.params.fuel_cutoff = false
	sim.params.igniter_active = true
	sim.params.throttle = 0.05
	_step_for(sim, 3.8)
	sim.params.starter_active = false
	sim.params.igniter_active = false
	sim.params.throttle = 0.95
	_step_for(sim, 5.0)
	var pre_rpm: float = sim.state.rpm
	sim.params.fuel_cutoff = true
	_step_for(sim, 12.0)
	_check(not sim.state.failed and sim.state.rpm < 18000.0 and pre_rpm > 70000.0, "Shutdown coast-down must decay cleanly below 18k RPM")
	sim.params.starter_active = true
	_step_for(sim, 1.6)
	sim.params.fuel_cutoff = false
	sim.params.igniter_active = true
	sim.params.throttle = 0.05
	_step_for(sim, 4.0)
	sim.params.starter_active = false
	sim.params.igniter_active = false
	sim.params.throttle = 0.60
	_step_for(sim, 5.0)
	_check(not sim.state.failed and sim.state.rpm > 55000.0, "Restart after shutdown coast must succeed above 55k RPM")


func _test_no_fake_shock_diamonds() -> void:
	var sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	sim.params.starter_active = true
	_step_for(sim, 1.6)
	sim.params.fuel_cutoff = false
	sim.params.igniter_active = true
	sim.params.throttle = 0.05
	_step_for(sim, 3.8)
	sim.params.starter_active = false
	sim.params.igniter_active = false
	sim.params.throttle = 1.0
	_step_for(sim, 8.0)
	_check(not sim.state.show_shock_diamonds, "Converging subsonic/sonic micro-turbojet must NOT show fake shock diamonds")
	_check(sim.state.exhaust_mach <= 1.01, "Converging nozzle exit Mach must not exceed 1.01, got %.3f" % sim.state.exhaust_mach)


func _test_missions_save_v5_and_csv() -> void:
	var ev5: TurbojetMissionEvaluator = TurbojetMissionEvaluator.new()
	var s: TurbojetState = TurbojetState.new()
	s.clean_idle_achieved = true
	ev5.evaluate(s, true)
	_check(ev5.completed_missions.has(TurbojetMissionEvaluator.M1_CLEAN_CYCLE) and ev5.is_sandbox_unlocked(), "M1 completion must unlock L5 sandbox")
	s.transient_max_delta_rpm = 45000.0
	s.peak_thrust_n = 42.0
	s.hot_start_recovered = true
	s.failure_reason = TurbojetState.FailureReason.COMPRESSOR_SURGE
	s.clean_restart_achieved = true
	ev5.evaluate(s, true)
	ev5.acknowledge_failure(TurbojetState.FailureReason.COMPRESSOR_SURGE)
	_check(ev5.is_level5_mastered(), "All 5 L5 missions must mark career finale mastered")

	var tmp_path: String = "user://test_jetpulse_v5_save.json"
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(abs_tmp)
	var sm: SaveManager = SaveManager.create_for_test(tmp_path)
	var ev1: MissionEvaluator = MissionEvaluator.new()
	var ev2: UTubeMissionEvaluator = UTubeMissionEvaluator.new()
	var ev3: ValvedMissionEvaluator = ValvedMissionEvaluator.new()
	var ev4: TurbineMissionEvaluator = TurbineMissionEvaluator.new()
	var ok_save: bool = sm.save_progress(ev1, ev2, ev3, ev4, ev5)
	_check(ok_save, "SaveManager v5 save_progress must succeed")
	var loaded_ev5: TurbojetMissionEvaluator = TurbojetMissionEvaluator.new()
	sm.load_progress(ev1, ev2, ev3, ev4, loaded_ev5)
	_check(loaded_ev5.is_level5_mastered(), "SaveManager v5 load_progress must restore L5 mastery")

	# Verify backwards-compatibility loading a v4 save without turbojet_career
	var v4_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if v4_file != null:
		v4_file.store_string(JSON.stringify({
			"version": 4,
			"total_runs": 12,
			"career": {"completed_missions": {"m1_first_run": true}},
			"turbine_career": {"best_rpm": 88000.0},
		}))
		v4_file.close()
	var sm_v4: SaveManager = SaveManager.create_for_test(tmp_path)
	var ev1_b: MissionEvaluator = MissionEvaluator.new()
	var ev4_b: TurbineMissionEvaluator = TurbineMissionEvaluator.new()
	var ev5_b: TurbojetMissionEvaluator = TurbojetMissionEvaluator.new()
	sm_v4.load_progress(ev1_b, ev2, ev3, ev4_b, ev5_b)
	_check(sm_v4.total_runs == 12 and ev4_b.best_rpm == 88000.0 and not ev5_b.is_level5_mastered(), "SaveManager must load legacy v4 JSON without losing progress")
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(abs_tmp)

	var sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	_step_for(sim, 0.5)
	_check(sim.get_csv_row_count() >= 5 and sim.get_csv_text().begins_with("t_s,phase,rpm"), "CSV export must contain header and sampled rows")


func _test_stage7_gate_hardening() -> void:
	# 1. Fail-fast guard must prevent tests from writing or reading production save path
	# Use direct constructor + log_guard_errors=false in this self-test so clean logs stay free of false ERROR lines
	var guard_sm: SaveManager = SaveManager.new(SaveManager.DEFAULT_PATH, true)
	guard_sm.log_guard_errors = false
	var ev1: MissionEvaluator = MissionEvaluator.new()
	var ev2: UTubeMissionEvaluator = UTubeMissionEvaluator.new()
	var ev3: ValvedMissionEvaluator = ValvedMissionEvaluator.new()
	var ev4: TurbineMissionEvaluator = TurbineMissionEvaluator.new()
	var ev5: TurbojetMissionEvaluator = TurbojetMissionEvaluator.new()
	_check(guard_sm.is_production_path(), "Guard must identify DEFAULT_PATH as production save")
	_check(not guard_sm.save_progress(ev1, ev2, ev3, ev4, ev5) and guard_sm.last_guard_error != "", "Test SaveManager must refuse writing production save path")

	# 2. Corrupted, empty, wrong-type, and oversized saves must never crash L1-L5 evaluators
	var bad_path: String = "user://test_jetpulse_corrupt_save.json"
	var abs_bad: String = ProjectSettings.globalize_path(bad_path)
	var bf: FileAccess = FileAccess.open(bad_path, FileAccess.WRITE)
	if bf != null:
		bf.store_string("{not valid json")
		bf.close()
	var sm_bad: SaveManager = SaveManager.create_for_test(bad_path)
	sm_bad.load_progress(ev1, ev2, ev3, ev4, ev5)
	_check(sm_bad.total_runs == 0 and sm_bad.journal.is_empty(), "Malformed JSON must leave default safe state")

	var big_journal: Array = [123, "bad"]
	for i: int in range(120):
		big_journal.append({"t": float(i), "text": "entry %d" % i})
	var wf: FileAccess = FileAccess.open(bad_path, FileAccess.WRITE)
	if wf != null:
		wf.store_string(JSON.stringify({
			"version": 5,
			"total_runs": "oops",
			"quality_preset": "invalid",
			"career": {"completed_missions": "oops", "achievements": 42, "measured_freqs_by_key": []},
			"utube_career": {"completed_missions": 99, "achievements": "nope"},
			"valved_career": {"completed_missions": [], "achievements": null},
			"turbine_career": {"completed_missions": "bad", "achievements": 1},
			"turbojet_career": {"completed_missions": 7, "achievements": "bad"},
			"journal": big_journal,
		}))
		wf.close()
	sm_bad.load_progress(ev1, ev2, ev3, ev4, ev5)
	_check(sm_bad.total_runs == 0 and sm_bad.quality_preset == 2, "Wrong-type save scalars must fall back safely")
	_check(sm_bad.journal.size() == SaveManager.MAX_JOURNAL_ENTRIES, "Oversized corrupted journal must be capped on load")
	if FileAccess.file_exists(bad_path):
		DirAccess.remove_absolute(abs_bad)

	# 3. L5 sandbox must stay locked when only L1 missions are completed
	var l1_only: MissionEvaluator = MissionEvaluator.new()
	l1_only.completed_missions[MissionEvaluator.M1_FIRST_RUN] = true
	l1_only.completed_missions[MissionEvaluator.M2_GLASS_LESSON] = true
	l1_only.completed_missions[MissionEvaluator.M3_THRUST] = true
	var l5_locked: TurbojetMissionEvaluator = TurbojetMissionEvaluator.new()
	_check(l1_only.completed_missions.size() == 3 and not l5_locked.is_sandbox_unlocked(), "L1 mastery must NOT unlock L5 sandbox")
	var st5_m1: TurbojetState = TurbojetState.new()
	st5_m1.clean_idle_achieved = true
	st5_m1.sim_time_s = 12.4
	l5_locked.evaluate(st5_m1, true)
	_check(l5_locked.is_sandbox_unlocked(), "L5 clean cycle must unlock L5 sandbox")
	_check(not l5_locked.pending_journal.is_empty() and float(l5_locked.pending_journal[0].get("t", 0.0)) > 0.0, "L5 journal event must carry non-zero sim_time_s")

	# 4. L4 journal non-zero sim_time_s + L4 & L5 CSV monotonic rows and clean reset()
	var t4_sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	for _j: int in range(350):
		t4_sim.step(0.002)
	var lines4: PackedStringArray = t4_sim.get_csv_text().split("\n", false)
	_check(lines4.size() >= 5, "L4 CSV must contain header + multiple sampled rows")
	if lines4.size() >= 3:
		var t_prev: float = float(lines4[1].split(",")[0])
		var t_last: float = float(lines4[lines4.size() - 1].split(",")[0])
		_check(t_last >= t_prev and t_last > 0.0, "L4 CSV timestamps must be non-decreasing")
	var ev4_j: TurbineMissionEvaluator = TurbineMissionEvaluator.new()
	var st4_j: TurbineState = TurbineState.new()
	st4_j.sim_time_s = 9.2
	st4_j.clean_start_achieved = true
	ev4_j.evaluate(st4_j, true)
	_check(not ev4_j.pending_journal.is_empty() and float(ev4_j.pending_journal[0].get("t", 0.0)) > 0.0, "L4 journal event must carry non-zero sim_time_s")
	t4_sim.reset(false)
	_check(t4_sim.state.sim_time_s == 0.0 and t4_sim.get_csv_text().split("\n", false).size() == 1, "L4 reset() must clear sim_time_s and CSV rows")

	var t5_sim: TurbojetSim = TurbojetSim.new(TurbojetParams.RigPreset.STANDARD_KJ80)
	_step_for(t5_sim, 0.7)
	var lines5: PackedStringArray = t5_sim.get_csv_text().split("\n", false)
	_check(lines5.size() >= 5, "L5 CSV must contain header + multiple sampled rows")
	if lines5.size() >= 3:
		var t5_prev: float = float(lines5[1].split(",")[0])
		var t5_last: float = float(lines5[lines5.size() - 1].split(",")[0])
		_check(t5_last >= t5_prev and t5_last > 0.0, "L5 CSV timestamps must be non-decreasing")
	t5_sim.reset(false)
	_check(t5_sim.state.sim_time_s == 0.0 and t5_sim.get_csv_row_count() == 0, "L5 reset() must clear sim_time_s and CSV data rows")
	_check(t5_sim.state.fail_events == 0 and t5_sim.state.surge_events == 0, "L5 reset() must clear fail/surge counters")
