class_name TestTurbineSim
extends RefCounted

## Headless unit tests for Level 4 (Turbocharger-Based Gas Turbine).
## Validates JSON catalog loading, 5-part assembly gate, clean Brayton start & cruise,
## all causal failure modes (HOT_START, OVERTEMP_TURBINE, COMPRESSOR_SURGE,
## LUBRICATION_FAILURE, LEAN_FLAMEOUT), intake crouch airflow attenuation,
## FlowTracerField.step_level4, and SaveManager v4 persistence.

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func run_all() -> Dictionary:
	_passed = 0
	_failed = 0
	_errors.clear()

	_test_catalog_loads()
	_test_unassembled_blocks_start()
	_test_clean_start_and_cruise()
	_test_hot_start_causal()
	_test_overtemp_causal()
	_test_surge_restricted_causal()
	_test_oil_failure_causal()
	_test_lean_flameout_and_inertia()
	_test_intake_crouch_airflow_response()
	_test_worn_bearings_hotter()
	_test_flow_tracer_level4()
	_test_mission_evaluator_and_save_v4()

	return {"passed": _passed, "failed": _failed, "errors": _errors}


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_errors.append("[L4] " + msg)


func _run_script(sim: TurbineSim, dur_s: float, dt: float, fn: Callable) -> void:
	var n_steps: int = int(round(dur_s / dt))
	for i: int in range(n_steps):
		var t: float = float(i) * dt
		fn.call(sim, t)
		sim.step(dt)


func _apply_clean_start(sim: TurbineSim, t: float) -> void:
	if t < 1.5:
		sim.params.starter_active = true
		sim.params.igniter_active = false
		sim.params.fuel_valve = 0.0
		sim.params.oil_pump_on = true
		sim.params.load_demand = 0.0
	elif sim.state.rpm < 36000.0 and t < 8.5:
		sim.params.starter_active = true
		sim.params.igniter_active = true
		sim.params.fuel_valve = 0.16
		sim.params.oil_pump_on = true
		sim.params.load_demand = 0.0
	elif t < 11.5:
		sim.params.starter_active = false
		sim.params.igniter_active = false
		sim.params.fuel_valve = 0.24
		sim.params.load_demand = 0.0
	elif t < 14.5:
		sim.params.starter_active = false
		sim.params.igniter_active = false
		sim.params.fuel_valve = 0.34
		sim.params.load_demand = 0.15


func _test_catalog_loads() -> void:
	TurbineParams.ensure_catalog_loaded()
	_assert(TurbineParams.get_preset_count() == 4, "Expected 4 turbine presets in JSON catalog")
	var e3: Dictionary = TurbineParams.get_preset_entry(TurbineParams.RigPreset.RESTRICTED_SURGE_RIG)
	_assert(str(e3.get("id", "")) == "RESTRICTED_SURGE_RIG", "RESTRICTED_SURGE_RIG id mismatch")
	_assert(float(e3.get("backpressure_mult", 1.0)) > 1.3, "RESTRICTED_SURGE_RIG should have elevated backpressure")


func _test_unassembled_blocks_start() -> void:
	var sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	sim.params.oil_system_installed = false
	sim.params.starter_active = true
	sim.params.igniter_active = true
	sim.params.fuel_valve = 0.16
	sim.step(0.002)
	_assert(sim.state.failed, "Missing oil system must fail assembly gate")
	_assert(sim.state.failure_reason == TurbineState.FailureReason.NOT_ASSEMBLED, "Expected NOT_ASSEMBLED reason")


func _test_clean_start_and_cruise() -> void:
	var sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	_run_script(sim, 26.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 14.5:
			_apply_clean_start(sm, t)
		else:
			sm.params.fuel_valve = 0.44
			sm.params.load_demand = 0.45
	)
	_assert(not sim.state.failed, "Clean start & cruise should not fail (got %d)" % sim.state.failure_reason)
	_assert(sim.state.clean_start_achieved, "Clean start flag should be true")
	_assert(sim.state.start_peak_tit_k <= sim.params.start_tit_limit_k, "Start peak TIT exceeded 800 C: %.1f C" % (sim.state.start_peak_tit_k - 273.15))
	_assert(sim.state.rpm > 85000.0, "Cruise RPM too low: %.0f" % sim.state.rpm)
	_assert(sim.state.pressure_ratio > 1.75, "Cruise PR too low: %.2f" % sim.state.pressure_ratio)
	_assert(sim.state.peak_shaft_power_kw > 1.5, "Shaft power too low: %.2f kW" % sim.state.peak_shaft_power_kw)
	_assert(sim.state.peak_thrust_gf > 50.0, "Jet thrust too low: %.1f gf" % sim.state.peak_thrust_gf)
	_assert(sim.state.min_surge_margin > 0.10, "Normal cruise should stay well clear of surge (min SM %.2f)" % sim.state.min_surge_margin)
	_assert(not sim.state.show_shock_diamonds, "Low-PR micro-turbine nozzle should stay subsonic without Mach diamonds")


func _test_hot_start_causal() -> void:
	var sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	_run_script(sim, 8.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 0.8:
			sm.params.starter_active = true
			sm.params.igniter_active = false
			sm.params.fuel_valve = 0.0
		else:
			sm.params.starter_active = true
			sm.params.igniter_active = true
			sm.params.fuel_valve = 0.62
	)
	_assert(sim.state.failed, "Early over-fueling should fail")
	_assert(sim.state.failure_reason == TurbineState.FailureReason.HOT_START, "Expected HOT_START (got %d)" % sim.state.failure_reason)
	_assert(sim.state.peak_tit_k > 1073.15, "HOT_START must exceed 800 C TIT")


func _test_overtemp_causal() -> void:
	var sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	_run_script(sim, 22.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 14.5:
			_apply_clean_start(sm, t)
		else:
			sm.params.fuel_valve = 0.96
			sm.params.load_demand = 0.80
	)
	_assert(sim.state.failed, "Sustained excess fuel should fail")
	_assert(sim.state.failure_reason == TurbineState.FailureReason.OVERTEMP_TURBINE, "Expected OVERTEMP_TURBINE (got %d)" % sim.state.failure_reason)
	_assert(sim.state.peak_tit_k > 1223.15, "OVERTEMP_TURBINE must exceed 950 C TIT")


func _test_surge_restricted_causal() -> void:
	var sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.RESTRICTED_SURGE_RIG)
	_run_script(sim, 24.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 14.5:
			sm.params.intake_throttle = 1.0
			_apply_clean_start(sm, t)
		else:
			sm.params.intake_throttle = 0.68
			sm.params.fuel_valve = 0.28
			sm.params.load_demand = 0.90
	)
	_assert(sim.state.ever_surged, "Restricted surge rig must enter compressor surge")
	_assert(sim.state.min_surge_margin < 0.0, "Surge margin must turn negative during instability")
	_assert(sim.state.failed and sim.state.failure_reason == TurbineState.FailureReason.COMPRESSOR_SURGE, "Expected COMPRESSOR_SURGE (got %d)" % sim.state.failure_reason)


func _test_oil_failure_causal() -> void:
	var sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	_run_script(sim, 28.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 14.5:
			_apply_clean_start(sm, t)
		else:
			sm.params.oil_pump_on = false
			sm.params.fuel_valve = 0.44
			sm.params.load_demand = 0.45
	)
	_assert(sim.state.failed, "Oil starvation at cruise should fail")
	_assert(
		sim.state.failure_reason == TurbineState.FailureReason.LUBRICATION_FAILURE
		or sim.state.failure_reason == TurbineState.FailureReason.BEARING_SEIZURE,
		"Expected lubrication/bearing failure (got %d)" % sim.state.failure_reason
	)
	_assert(sim.state.oil_pressure_kpa < 45.0, "Oil pressure should collapse when pump is off")


func _test_lean_flameout_and_inertia() -> void:
	var sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	_run_script(sim, 17.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 14.5:
			_apply_clean_start(sm, t)
		else:
			sm.params.fuel_valve = 0.44
			sm.params.load_demand = 0.45
	)
	var rpm_before: float = sim.state.rpm
	_run_script(sim, 0.4, 0.002, func(sm: TurbineSim, _t: float) -> void:
		sm.params.fuel_valve = 0.02
	)
	_assert(sim.state.failed and sim.state.failure_reason == TurbineState.FailureReason.LEAN_FLAMEOUT, "Expected LEAN_FLAMEOUT (got %d)" % sim.state.failure_reason)
	_assert(sim.state.rpm > rpm_before * 0.60, "Spool inertia should keep rotor spinning on coast-down")


func _test_intake_crouch_airflow_response() -> void:
	var sim: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	_run_script(sim, 18.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 14.5:
			_apply_clean_start(sm, t)
		else:
			sm.params.fuel_valve = 0.44
			sm.params.load_demand = 0.45
	)
	sim.state.intake_crouch_factor = 0.0
	sim.step(0.002)
	var mdot_clear: float = sim.state.mdot_comp_eff_kg_s
	sim.state.intake_crouch_factor = 1.0
	sim.step(0.002)
	_assert(sim.state.mdot_comp_eff_kg_s < mdot_clear, "Crouching at intake must lower compressor mass flow")
	_assert(sim.state.intake_crouch_airflow_delta < -0.002, "Intake crouch airflow delta must be negative")


func _test_worn_bearings_hotter() -> void:
	var s_new: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.STANDARD_T3_BENCH)
	var s_worn: TurbineSim = TurbineSim.new(TurbineParams.RigPreset.WORN_BEARINGS_DEMO)
	_run_script(s_new, 22.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 14.5: _apply_clean_start(sm, t)
		else: sm.params.fuel_valve = 0.44; sm.params.load_demand = 0.45
	)
	_run_script(s_worn, 22.0, 0.002, func(sm: TurbineSim, t: float) -> void:
		if t < 14.5: _apply_clean_start(sm, t)
		else: sm.params.fuel_valve = 0.44; sm.params.load_demand = 0.45
	)
	_assert(s_worn.state.peak_bearing_temp_k > s_new.state.peak_bearing_temp_k, "Worn bearings should run hotter than fresh bearings")


func _test_flow_tracer_level4() -> void:
	var field: FlowTracerField = FlowTracerField.new(180, 4401)
	var u: PackedFloat32Array = PackedFloat32Array(); u.resize(40); u.fill(0.75)
	var tp: PackedFloat32Array = PackedFloat32Array(); tp.resize(40); tp.fill(0.55)
	var pp: PackedFloat32Array = PackedFloat32Array(); pp.resize(40); pp.fill(0.60)
	for _k: int in range(30):
		field.step_level4(0.016, u, tp, pp, 0.14, 0.82, true, 0.6, 1.2, 0.8)
	_assert(field.active_count > 10, "FlowTracerField.step_level4 should emit and advect active tracers")


func _test_mission_evaluator_and_save_v4() -> void:
	var ev4: TurbineMissionEvaluator = TurbineMissionEvaluator.new()
	var s: TurbineState = TurbineState.new()
	s.clean_start_achieved = true
	s.cruise_time_s = 4.5
	s.peak_shaft_power_kw = 2.7
	s.load_step_armed = true
	s.load_step_max_delta_rpm = 3800.0
	ev4.evaluate(s, true)
	ev4.acknowledge_failure(TurbineState.FailureReason.COMPRESSOR_SURGE)
	ev4.acknowledge_failure(TurbineState.FailureReason.HOT_START)
	_assert(ev4.is_level4_mastered(), "All 5 Level 4 missions should complete mastery")

	var tmp_path: String = "user://test_turbine_v4_save.json"
	var sm: SaveManager = SaveManager.create_for_test(tmp_path)
	var ok: bool = sm.save_progress(MissionEvaluator.new(), UTubeMissionEvaluator.new(), ValvedMissionEvaluator.new(), ev4)
	_assert(ok, "SaveManager v4 write should succeed")

	var ev4_loaded: TurbineMissionEvaluator = TurbineMissionEvaluator.new()
	var sm2: SaveManager = SaveManager.create_for_test(tmp_path)
	sm2.load_progress(MissionEvaluator.new(), UTubeMissionEvaluator.new(), ValvedMissionEvaluator.new(), ev4_loaded)
	_assert(ev4_loaded.is_level4_mastered(), "SaveManager v4 round-trip should preserve Level 4 mastery")
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
