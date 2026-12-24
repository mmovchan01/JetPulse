class_name TestJamJarSim
extends RefCounted

## Deterministic headless unit tests for Stage 1 (Level 1 — Jam-Jar Pulsejet Slice):
## 3 vessels (Aluminum, Glass, Steel), 3 lids/necks, lean/ignitable/rich, flameout,
## overheat, glass thermal shock crack/shatter, NaN/negative/runaway/dt-dependence,
## all 3 Stage 1 missions, sandbox unlock, and SaveManager roundtrip.

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func run_all() -> Dictionary:
	_passed = 0
	_failed = 0
	_errors.clear()

	test_determinism()
	test_unassembled_cannot_ignite()
	test_lean_mixture_fails()
	test_rich_flood_and_soot()
	test_aluminum_mission1_and_overheat()
	test_steel_high_temp_and_thrust()
	test_flameout_on_fuel_cut()
	test_geometry_lids_and_volumes_shift_frequency()
	test_glass_thermal_shock_cracks_and_shatters()
	test_no_fuel_failure()
	test_no_nan_negative_runaway_and_dt_sensitivity()
	test_time_control_scales_and_strobe()
	test_stage1_three_missions_and_sandbox_unlock()
	test_save_manager_roundtrip()

	return {
		"passed": _passed,
		"failed": _failed,
		"errors": _errors.duplicate(),
	}


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_errors.append(label)


func _run_sim(sim: JamJarSim, duration_s: float, throttle: float, ign_start_s: float, ign_end_s: float, dt: float = SimConstants.DEFAULT_FIXED_DT_S) -> void:
	sim.set_throttle(throttle)
	var steps: int = int(round(duration_s / dt))
	for i: int in range(steps):
		var t: float = float(i) * dt
		sim.set_igniter_active(t >= ign_start_s and t < ign_end_s)
		sim.step(dt)


func test_determinism() -> void:
	var a: JamJarSim = JamJarSim.new()
	var b: JamJarSim = JamJarSim.new()
	_run_sim(a, 2.5, 0.45, 0.6, 1.8)
	_run_sim(b, 2.5, 0.45, 0.6, 1.8)
	_assert_true(is_equal_approx(a.state.pulse_freq_hz, b.state.pulse_freq_hz), "Determinism: pulse_freq_hz matches")
	_assert_true(is_equal_approx(a.state.gas_temp_k, b.state.gas_temp_k), "Determinism: gas_temp_k matches")
	_assert_true(a.state.cycle_count == b.state.cycle_count, "Determinism: cycle_count matches")


func test_unassembled_cannot_ignite() -> void:
	var sim: JamJarSim = JamJarSim.new()
	sim.set_assembly(true, true, false)
	_run_sim(sim, 1.5, 0.45, 0.2, 1.2)
	_assert_true(not sim.state.ignited, "Missing lid must not ignite")
	_assert_true(sim.state.failure_reason == JamJarState.FailureReason.NOT_ASSEMBLED, "Missing lid sets NOT_ASSEMBLED")

	sim.reset(false)
	sim.set_assembly(false, true, true)
	_run_sim(sim, 1.0, 0.45, 0.2, 0.9)
	_assert_true(not sim.state.ignited, "Missing stand mount must not ignite")


func test_lean_mixture_fails() -> void:
	var sim: JamJarSim = JamJarSim.new()
	sim.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	_run_sim(sim, 2.4, 0.10, 0.6, 1.8)
	_assert_true(not sim.state.ever_ignited, "Lean mixture (phi < 0.55) must not ignite on spark")
	_assert_true(sim.state.failure_reason == JamJarState.FailureReason.LEAN_MISFIRE, "Lean records LEAN_MISFIRE")
	_assert_true(sim.state.avg_thrust_gf < 0.5, "Lean failure produces negligible thrust")


func test_rich_flood_and_soot() -> void:
	var sim_rich: JamJarSim = JamJarSim.new()
	sim_rich.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	_run_sim(sim_rich, 3.2, 0.96, 1.2, 2.5)
	_assert_true(sim_rich.state.equivalence_ratio > SimConstants.PHI_RICH_LIMIT, "High throttle reaches rich phi > 2.65")
	_assert_true(sim_rich.state.soot_level > 0.08, "Rich mixture deposits soot")
	_assert_true(not sim_rich.state.running, "Flooded rich mixture must not sustain clean run")


func test_aluminum_mission1_and_overheat() -> void:
	var sim: JamJarSim = JamJarSim.new()
	sim.set_vessel_type(JamJarParams.VesselType.ALUMINUM_CAN, true)
	sim.set_lid_preset(JamJarParams.LidPreset.STANDARD, true)
	_run_sim(sim, 6.2, 0.45, 0.7, 1.9)
	_assert_true(sim.state.running, "Aluminum can sustains running past 5 s")
	_assert_true(sim.state.aluminum_stable_run_s > 5.0, "Aluminum stable run > 5.0 s for Mission 1")
	_assert_true(sim.state.avg_thrust_gf > 3.0 and sim.state.avg_thrust_gf < 60.0, "Aluminum thrust is realistic grams-force")
	# Continue running until aluminum wall reaches softening overheat limit (~410 C)
	_run_sim(sim, 12.0, 0.45, -1.0, -1.0)
	_assert_true(sim.state.overheated, "Sustained run overheats thin aluminum wall")
	_assert_true(sim.state.failure_reason == JamJarState.FailureReason.OVERHEAT, "Aluminum sets OVERHEAT failure")
	_assert_true(not sim.state.shattered, "Metal aluminum vessel must not shatter like glass")


func test_steel_high_temp_and_thrust() -> void:
	var sim: JamJarSim = JamJarSim.new()
	sim.set_vessel_type(JamJarParams.VesselType.STEEL_CAN, true)
	sim.set_lid_preset(JamJarParams.LidPreset.WIDE_THROAT, true)
	_run_sim(sim, 8.0, 0.45, 0.7, 1.9)
	_assert_true(sim.state.running and not sim.state.overheated and not sim.state.shattered, "Steel wide-throat runs safely")
	_assert_true(sim.state.max_thrust_hold_5gf_s >= 3.0, "Steel wide-throat sustains >= 5 gf for 3 s")


func test_flameout_on_fuel_cut() -> void:
	var sim: JamJarSim = JamJarSim.new()
	sim.set_vessel_type(JamJarParams.VesselType.STEEL_CAN, true)
	_run_sim(sim, 3.0, 0.45, 0.7, 1.9)
	_assert_true(sim.state.running, "Engine running before fuel cut")
	_run_sim(sim, 3.0, 0.0, -1.0, -1.0)
	_assert_true(not sim.state.running and not sim.state.ignited, "Cutting fuel extinguishes engine")


func test_geometry_lids_and_volumes_shift_frequency() -> void:
	# Lid geometry on Glass Jar (1.2 L): wide > std > long
	var s_std: JamJarSim = JamJarSim.new()
	s_std.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	s_std.set_lid_preset(JamJarParams.LidPreset.STANDARD, true)
	_run_sim(s_std, 2.8, 0.45, 0.7, 1.9)

	var s_wide: JamJarSim = JamJarSim.new()
	s_wide.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	s_wide.set_lid_preset(JamJarParams.LidPreset.WIDE_THROAT, true)
	_run_sim(s_wide, 2.8, 0.45, 0.7, 1.9)

	var s_long: JamJarSim = JamJarSim.new()
	s_long.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	s_long.set_lid_preset(JamJarParams.LidPreset.LONG_NECK, true)
	_run_sim(s_long, 2.8, 0.45, 0.7, 1.9)

	_assert_true(s_wide.state.pulse_freq_hz > s_std.state.pulse_freq_hz * 1.15, "Wide throat raises Hz > 15%")
	_assert_true(s_long.state.pulse_freq_hz < s_std.state.pulse_freq_hz * 0.80, "Long narrow neck lowers Hz > 20%")

	# Volume effect with identical Standard lid: Aluminum (0.5 L) > Glass (1.2 L) > Steel (1.8 L)
	var s_al: JamJarSim = JamJarSim.new()
	s_al.set_vessel_type(JamJarParams.VesselType.ALUMINUM_CAN, true)
	_run_sim(s_al, 2.8, 0.45, 0.7, 1.9)

	var s_st: JamJarSim = JamJarSim.new()
	s_st.set_vessel_type(JamJarParams.VesselType.STEEL_CAN, true)
	_run_sim(s_st, 2.8, 0.45, 0.7, 1.9)

	_assert_true(s_al.state.pulse_freq_hz > s_std.state.pulse_freq_hz, "Smaller Aluminum 0.5 L runs higher Hz than Glass 1.2 L")
	_assert_true(s_std.state.pulse_freq_hz > s_st.state.pulse_freq_hz, "Glass 1.2 L runs higher Hz than Steel 1.8 L")


func test_glass_thermal_shock_cracks_and_shatters() -> void:
	var sim: JamJarSim = JamJarSim.new()
	sim.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	_run_sim(sim, 12.0, 0.45, 0.7, 1.9)
	_assert_true(sim.state.glass_cracked_ever and sim.state.crack_damage >= 0.125, "Glass jar develops thermal shock cracks")
	_assert_true(sim.state.shattered, "Glass jar eventually shatters")
	_assert_true(sim.state.failure_reason == JamJarState.FailureReason.THERMAL_SHOCK_SHATTER, "Shatter preserves THERMAL_SHOCK_SHATTER")


func test_no_fuel_failure() -> void:
	var sim: JamJarSim = JamJarSim.new()
	sim.set_fuel_charge_kg(0.0)
	_run_sim(sim, 1.0, 0.45, 0.1, 0.8)
	_assert_true(not sim.state.ignited, "Zero fuel charge cannot ignite")
	_assert_true(sim.state.failure_reason == JamJarState.FailureReason.NO_FUEL, "Zero fuel reports NO_FUEL")


func test_no_nan_negative_runaway_and_dt_sensitivity() -> void:
	var s_fine: JamJarSim = JamJarSim.new()
	s_fine.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	_run_sim(s_fine, 3.0, 0.45, 0.7, 1.9, 0.000125)

	var s_mid: JamJarSim = JamJarSim.new()
	s_mid.set_vessel_type(JamJarParams.VesselType.GLASS_JAR, true)
	_run_sim(s_mid, 3.0, 0.45, 0.7, 1.9, 0.00025)

	_assert_true(not is_nan(s_mid.state.gas_temp_k) and not is_nan(s_mid.state.pressure_pa), "No NaN in temperature/pressure")
	_assert_true(s_mid.state.air_mass_kg >= 0.0 and s_mid.state.fuel_mass_kg >= 0.0 and s_mid.state.prod_mass_kg >= 0.0, "No negative masses")
	_assert_true(s_mid.state.gas_temp_k <= 2400.0 and s_mid.state.peak_thrust_gf < 500.0, "No runaway temperature or thrust")
	var freq_rel_err: float = absf(s_fine.state.pulse_freq_hz - s_mid.state.pulse_freq_hz) / maxf(s_fine.state.pulse_freq_hz, 1.0)
	_assert_true(freq_rel_err < 0.06, "Timestep sensitivity bounded (<6% diff between 0.125 ms and 0.25 ms)")


func test_time_control_scales_and_strobe() -> void:
	var tc: TimeControl = TimeControl.new(SimConstants.DEFAULT_FIXED_DT_S)
	_assert_true(is_equal_approx(tc.get_time_scale(), 1.0), "Default time scale 1.0")
	_assert_true(is_equal_approx(tc.cycle_slow_motion(), 0.1), "First slow motion preset 1/10")
	_assert_true(is_equal_approx(tc.cycle_slow_motion(), 0.01), "Second slow motion preset 1/100")
	_assert_true(is_equal_approx(tc.cycle_slow_motion(), 1.0), "Wraps back to 1.0")

	var sim_full: JamJarSim = JamJarSim.new()
	var sim_slow: JamJarSim = JamJarSim.new()
	tc.set_scale_index(1)
	tc.advance(sim_slow, 0.05)
	var tc_full: TimeControl = TimeControl.new(SimConstants.DEFAULT_FIXED_DT_S)
	tc_full.advance(sim_full, 0.05)
	_assert_true(sim_slow.state.time_s < sim_full.state.time_s * 0.15, "Slow motion advances sim 10x slower")


func test_stage1_three_missions_and_sandbox_unlock() -> void:
	var ev: MissionEvaluator = MissionEvaluator.new()
	var s: JamJarState = JamJarState.new()
	s.assembly_complete = true
	s.vessel_type = JamJarParams.VesselType.ALUMINUM_CAN
	s.running = true
	s.aluminum_stable_run_s = 5.2
	s.pulse_freq_hz = 230.0
	ev.evaluate(s, true, 0.2)
	_assert_true(ev.completed_missions.has(MissionEvaluator.M1_FIRST_RUN), "M1 completes when Aluminum > 5 s")
	_assert_true(ev.sandbox_unlocked, "M1 unlocks Level 1 sandbox")
	_assert_true(ev.achievements.has("ach_cutaway_engineer"), "Cutaway while running awards achievement")

	# M2 glass lesson requires crack AND reading explanation!
	s.vessel_type = JamJarParams.VesselType.GLASS_JAR
	s.glass_cracked_ever = true
	s.crack_event_counter = 1
	ev.evaluate(s, false, 0.1)
	_assert_true(not ev.completed_missions.has(MissionEvaluator.M2_GLASS_LESSON), "M2 waits until glass explanation is read")
	ev.mark_glass_explanation_read(s)
	_assert_true(ev.completed_missions.has(MissionEvaluator.M2_GLASS_LESSON), "M2 completes after reading explanation")

	# M3 thrust >= 5 gf held for 3 s
	s.max_thrust_hold_5gf_s = 3.1
	s.avg_thrust_gf = 8.2
	ev.evaluate(s, false, 0.1)
	_assert_true(ev.completed_missions.has(MissionEvaluator.M3_THRUST), "M3 completes when >=5 gf held 3 s")
	_assert_true(ev.is_level1_mastered(), "All 3 Stage 1 missions mark Level 1 mastered")


func test_save_manager_roundtrip() -> void:
	var test_path: String = "user://jetpulse_test_save.json"
	var mgr: SaveManager = SaveManager.create_for_test(test_path)
	var ev_out: MissionEvaluator = MissionEvaluator.new()
	ev_out.completed_missions[MissionEvaluator.M1_FIRST_RUN] = true
	ev_out.sandbox_unlocked = true
	ev_out.saw_glass_crack = true
	ev_out.glass_explanation_read = true
	ev_out.max_peak_thrust_gf = 42.5
	mgr.quality_preset = 2
	mgr.sdfgi_enabled = true
	mgr.total_runs = 7
	mgr.append_journal([{"summary": "Тест", "freq_hz": 230.0, "thrust_gf": 8.2, "wall_c": 240.0, "phi": 1.15}])
	_assert_true(mgr.save_progress(ev_out), "SaveManager writes JSON successfully")

	var mgr_in: SaveManager = SaveManager.create_for_test(test_path)
	var ev_in: MissionEvaluator = MissionEvaluator.new()
	mgr_in.load_progress(ev_in)
	_assert_true(ev_in.sandbox_unlocked and ev_in.glass_explanation_read, "SaveManager restores mission flags")
	_assert_true(is_equal_approx(ev_in.max_peak_thrust_gf, 42.5), "SaveManager restores max_peak_thrust_gf")
	_assert_true(mgr_in.quality_preset == 2 and mgr_in.sdfgi_enabled and mgr_in.total_runs == 7, "SaveManager restores settings, SDFGI, and runs")

	# Stage 2 CSV telemetry export & reset check
	var sim_csv: JamJarSim = JamJarSim.new()
	_run_sim(sim_csv, 0.5, 0.45, -1.0, -1.0)
	var csv_txt: String = sim_csv.get_csv_text()
	_assert_true(sim_csv.get_csv_row_count() >= 4, "CSV ring buffer logs 10 Hz rows")
	_assert_true(csv_txt.begins_with("time_s,vessel_type,lid_preset"), "CSV starts with header columns")
	var csv_out: String = mgr.export_csv(csv_txt, "user://test_exports")
	_assert_true(csv_out != "" and FileAccess.file_exists(csv_out), "SaveManager.export_csv writes CSV file")
	if csv_out != "" and FileAccess.file_exists(csv_out):
		DirAccess.remove_absolute(csv_out)
	sim_csv.reset(true)
	_assert_true(sim_csv.get_csv_row_count() == 0, "Sim reset clears CSV ring buffer")

	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
