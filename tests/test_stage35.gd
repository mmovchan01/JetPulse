extends RefCounted

## Headless unit tests for Stage 3.5:
##   Part A: X-ray FlowTracerField (determinism, budget, mass-flow density scaling, blackbody LUT, c=sqrt(gRT))
##   Part B: Flame luminance & lights-off exposure brightness + lean blue vs rich orange soot + Input Map action
##   Part C: Reduced-order NozzlePhysics (critical ratio, choke ceiling, wall loss T_exit < T0, NO shock diamonds)
##   Part D: Data-driven 5-vessel Level 1 & 5-variant Level 2 catalogs, Helmholtz sweeps, 20L overpressure & disclaimers

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func run_all() -> Dictionary:
	_passed = 0
	_failed = 0
	_errors.clear()

	_test_acoustic_speed_and_blackbody()
	_test_flow_tracer_field()
	_test_flame_optics_and_lights_off()
	_test_nozzle_physics_choke_and_subsonic()
	_test_vessel_catalogs_and_disclaimers()
	_test_helmholtz_volume_and_neck_sweeps()
	_test_level1_small_tin_and_20l_overpressure()
	_test_level2_variants_and_subsonic()
	_test_shaders_and_input_map()

	return {
		"passed": _passed,
		"failed": _failed,
		"errors": _errors,
	}


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_errors.append(msg)


func _test_acoustic_speed_and_blackbody() -> void:
	var c300: float = ThermoOptics.acoustic_speed_m_s(300.0)
	var c900: float = ThermoOptics.acoustic_speed_m_s(900.0)
	var c1800: float = ThermoOptics.acoustic_speed_m_s(1800.0)
	_assert(absf(c300 - sqrt(SimConstants.GAMMA_AIR * SimConstants.R_AIR * 300.0)) < 0.05, "c(300K) matches sqrt(gRT)")
	_assert(c300 < c900 and c900 < c1800, "Acoustic speed increases strictly with T")

	var col_cold: Color = ThermoOptics.blackbody_rgb(300.0)
	var col_orange: Color = ThermoOptics.blackbody_rgb(1300.0)
	var col_hot: Color = ThermoOptics.blackbody_rgb(2400.0)
	_assert(col_orange.r > col_cold.r and col_orange.r > col_orange.b, "1300 K blackbody shifts strongly to red-orange")
	_assert(col_hot.g > col_orange.g and col_hot.b > col_orange.b, "2400 K blackbody warms toward yellow-white")

	var a_cold: float = ThermoOptics.thermal_opacity(293.15, SimConstants.AMBIENT_DENSITY_KG_M3, 0.0)
	var a_hot: float = ThermoOptics.thermal_opacity(1500.0, SimConstants.AMBIENT_DENSITY_KG_M3, 0.9)
	_assert(a_cold < 0.25, "Cold ambient gas tracer opacity stays near-invisible (<0.25)")
	_assert(a_hot > 0.65, "Hot burned gas tracer opacity is clearly visible (>0.65)")


func _test_flow_tracer_field() -> void:
	var f1: FlowTracerField = FlowTracerField.new(FlowTracerField.BUDGET_MEDIUM, 9001)
	var f2: FlowTracerField = FlowTracerField.new(FlowTracerField.BUDGET_MEDIUM, 9001)
	for _i: int in range(12):
		f1.step_level1(0.016, 22.0, 0.008, 1200.0, 102800.0, 0.65, true, 0.058, 0.17, 0.11)
		f2.step_level1(0.016, 22.0, 0.008, 1200.0, 102800.0, 0.65, true, 0.058, 0.17, 0.11)
	_assert(f1.active_count == f2.active_count and f1.total_emitted == f2.total_emitted, "FlowTracerField deterministic with fixed seed")
	_assert(is_equal_approx(f1.pos_x[0], f2.pos_x[0]) and is_equal_approx(f1.temp_k[0], f2.temp_k[0]), "FlowTracerField slot positions/temps match across reset")

	# Preset budgets strictly enforced
	var f_low: FlowTracerField = FlowTracerField.new(FlowTracerField.BUDGET_LOW, 9001)
	f_low.set_budget_for_quality(0)
	var f_med: FlowTracerField = FlowTracerField.new(FlowTracerField.BUDGET_LOW, 9001)
	f_med.set_budget_for_quality(1)
	var f_hi: FlowTracerField = FlowTracerField.new(FlowTracerField.BUDGET_LOW, 9001)
	f_hi.set_budget_for_quality(2)
	_assert(f_low.max_particles == 180 and f_med.max_particles == 360 and f_hi.max_particles == 640, "Particle budgets match 180/360/640")
	for _j: int in range(80):
		f_low.step_level1(0.016, 40.0, 0.025, 1300.0, 104000.0, 0.8, true, 0.058, 0.17, 0.11)
	_assert(f_low.active_count <= 180, "Active tracers never exceed low preset budget (180)")

	# Higher mass flow -> visibly denser stream
	var f_lo_mdot: FlowTracerField = FlowTracerField.new(FlowTracerField.BUDGET_HIGH, 9001)
	var f_hi_mdot: FlowTracerField = FlowTracerField.new(FlowTracerField.BUDGET_HIGH, 9001)
	for _k: int in range(10):
		f_lo_mdot.step_level1(0.016, 10.0, 0.001, 1000.0, 102000.0, 0.5, true, 0.058, 0.17, 0.11)
		f_hi_mdot.step_level1(0.016, 35.0, 0.012, 1200.0, 103000.0, 0.7, true, 0.058, 0.17, 0.11)
	_assert(f_hi_mdot.active_count > f_lo_mdot.active_count * 2, "Higher mass flow produces strictly denser tracer stream")


func _test_flame_optics_and_lights_off() -> void:
	var l_500: float = ThermoOptics.compute_flame_luminance(500.0, 1.0, 0.7)
	var l_1200: float = ThermoOptics.compute_flame_luminance(1200.0, 1.0, 0.7)
	var l_1900: float = ThermoOptics.compute_flame_luminance(1900.0, 1.0, 0.7)
	_assert(l_500 < l_1200 and l_1200 < l_1900, "Flame luminance increases strictly with gas temperature")

	var b_on: float = ThermoOptics.compute_exposed_flame_brightness(1400.0, 1.0, 0.8, false)
	var b_off: float = ThermoOptics.compute_exposed_flame_brightness(1400.0, 1.0, 0.8, true)
	_assert(b_off > b_on * 1.5, "Flame reads significantly brighter with lights off vs on")

	var lean_c: Dictionary = ThermoOptics.compute_flame_components(1450.0, 0.88, 0.8)
	var rich_c: Dictionary = ThermoOptics.compute_flame_components(1450.0, 2.10, 0.8)
	var lean_ratio: float = float(lean_c["chemi_lum"]) / maxf(float(lean_c["total_lum"]), 1.0e-5)
	var rich_ratio: float = float(rich_c["chemi_lum"]) / maxf(float(rich_c["total_lum"]), 1.0e-5)
	_assert(lean_ratio > rich_ratio * 3.0, "Lean premixed flame has markedly stronger blue chemiluminescence share")
	var lean_rgb: Color = lean_c["combined_color"]
	var rich_rgb: Color = rich_c["combined_color"]
	_assert(lean_rgb.b > rich_rgb.b and rich_rgb.r >= lean_rgb.r, "Lean blue vs rich orange soot visually separated")

	var sh_cold: float = ThermoOptics.compute_shimmer_strength(293.15, 293.15, 0.0)
	var sh_hot: float = ThermoOptics.compute_shimmer_strength(900.0, 293.15, 35.0)
	_assert(sh_cold < 0.01 and sh_hot > 0.5, "Heat shimmer scales with exit temperature gradient")


func _test_nozzle_physics_choke_and_subsonic() -> void:
	var pr_14: float = NozzlePhysics.critical_pressure_ratio(1.4)
	var pr_138: float = NozzlePhysics.critical_pressure_ratio(SimConstants.GAMMA_AIR)
	_assert(absf(pr_14 - 1.89293) < 0.002, "Critical pressure ratio for gamma=1.4 is ~1.893")
	_assert(absf(pr_138 - 1.881) < 0.005, "Critical pressure ratio for SimConstants.GAMMA_AIR=1.38 is ~1.881")

	var pe: float = SimConstants.ATM_PRESSURE_PA
	var area: float = PI * 0.009 * 0.009
	var prev_v: float = -1.0
	var prev_m: float = -1.0
	for pr_val: float in [1.02, 1.15, 1.40, 1.75, 1.88]:
		var r: Dictionary = NozzlePhysics.compute_exhaust_state(pe * pr_val, 1200.0, pe, area, 0.0, 0.78, SimConstants.GAMMA_AIR)
		var v: float = float(r["exit_velocity_m_s"])
		var mdot: float = float(r["mass_flow_kg_s"])
		_assert(v > prev_v, "Subsonic exit velocity monotonic with pressure ratio (pr=%.2f)" % pr_val)
		_assert(mdot > prev_m, "Subsonic mass flow monotonic with pressure ratio (pr=%.2f)" % pr_val)
		prev_v = v
		prev_m = mdot

	var r_ch1: Dictionary = NozzlePhysics.compute_exhaust_state(pe * 2.1, 1200.0, pe, area, 0.0, 0.78, SimConstants.GAMMA_AIR)
	var r_ch2: Dictionary = NozzlePhysics.compute_exhaust_state(pe * 3.0, 1200.0, pe, area, 0.0, 0.78, SimConstants.GAMMA_AIR)
	_assert(bool(r_ch1["is_choked"]) and absf(float(r_ch1["exit_mach"]) - 1.0) < 0.001, "Choked flag & Mach 1.0 ceiling above critical ratio")
	_assert(absf(float(r_ch1["exit_velocity_m_s"]) - float(r_ch2["exit_velocity_m_s"])) < 0.01, "Choked exit velocity capped at sonic speed")

	var r_noloss: Dictionary = NozzlePhysics.compute_exhaust_state(pe * 1.05, 1200.0, pe, area, 0.0)
	var r_loss: Dictionary = NozzlePhysics.compute_exhaust_state(pe * 1.05, 1200.0, pe, area, 250.0)
	_assert(float(r_loss["exit_temp_k"]) < float(r_noloss["exit_temp_k"]), "Wall heat loss lowers exit gas temperature below T_chamber")
	_assert(float(r_loss["exit_temp_k"]) < 1200.0, "Exit T < chamber T when wall heat losses enabled")

	var r_sub: Dictionary = NozzlePhysics.compute_exhaust_state(pe * 1.04, 1200.0, pe, area, 50.0)
	_assert(float(r_sub["exit_mach"]) < 0.35 and not bool(r_sub["show_shock_diamonds"]), "Zero shock diamonds on subsonic jam-jar exhaust")


func _test_vessel_catalogs_and_disclaimers() -> void:
	var l1_cat: Array[Dictionary] = JamJarParams.get_vessel_catalog()
	var l2_cat: Array[Dictionary] = UTubeParams.get_variant_catalog()
	_assert(l1_cat.size() >= 5, "data/vessels.json defines 5 Level 1 vessels")
	_assert(l2_cat.size() >= 5, "data/utube_vessels.json defines 5 Level 2 variants")

	var v20: Dictionary = JamJarParams.get_vessel_entry(JamJarParams.VesselType.VIRTUAL_20L)
	_assert(bool(v20.get("sandbox_only", false)), "Level 1 VIRTUAL_20L is marked sandbox_only")
	_assert(str(v20.get("hazard_note_ru", "")).length() > 30, "Level 1 VIRTUAL_20L includes Russian hazard disclaimer")

	var u20: Dictionary = UTubeParams.get_variant_entry(UTubeParams.MaterialType.VIRTUAL_20L)
	_assert(bool(u20.get("sandbox_only", false)), "Level 2 VIRTUAL_20L is marked sandbox_only")
	_assert(str(u20.get("hazard_note_ru", "")).length() > 30, "Level 2 VIRTUAL_20L includes Russian hazard disclaimer")


func _test_helmholtz_volume_and_neck_sweeps() -> void:
	var p: JamJarParams = JamJarParams.new()
	var prev_f: float = 1.0e9
	for vt: int in [
		JamJarParams.VesselType.SMALL_TIN_CAN,
		JamJarParams.VesselType.ALUMINUM_CAN,
		JamJarParams.VesselType.GLASS_JAR,
		JamJarParams.VesselType.STEEL_CAN,
		JamJarParams.VesselType.VIRTUAL_20L,
	]:
		p.apply_vessel(vt)
		p.apply_lid(JamJarParams.LidPreset.STANDARD)
		var f: float = p.compute_helmholtz_freq_hz(SimConstants.AMBIENT_TEMP_K)
		_assert(f < prev_f, "Helmholtz frequency falls as vessel volume rises (vt=%d, f=%.1f Hz)" % [vt, f])
		prev_f = f

	p.apply_vessel(JamJarParams.VesselType.GLASS_JAR)
	p.apply_lid(JamJarParams.LidPreset.LONG_NECK)
	var f_long: float = p.compute_helmholtz_freq_hz(SimConstants.AMBIENT_TEMP_K)
	p.apply_lid(JamJarParams.LidPreset.STANDARD)
	var f_std: float = p.compute_helmholtz_freq_hz(SimConstants.AMBIENT_TEMP_K)
	p.apply_lid(JamJarParams.LidPreset.WIDE_THROAT)
	var f_wide: float = p.compute_helmholtz_freq_hz(SimConstants.AMBIENT_TEMP_K)
	_assert(f_long < f_std and f_std < f_wide, "Helmholtz frequency rises as neck shortens/widens")


func _test_level1_small_tin_and_20l_overpressure() -> void:
	var sim_tin: JamJarSim = JamJarSim.new()
	sim_tin.set_assembly(true, true, true)
	sim_tin.set_vessel_type(JamJarParams.VesselType.SMALL_TIN_CAN, true)
	sim_tin.set_throttle(0.45)
	for i: int in range(16000): # 4.0 s
		sim_tin.set_igniter_active(i >= 800 and i < 6000)
		sim_tin.step(SimConstants.DEFAULT_FIXED_DT_S)

	var sim_alu: JamJarSim = JamJarSim.new()
	sim_alu.set_assembly(true, true, true)
	sim_alu.set_vessel_type(JamJarParams.VesselType.ALUMINUM_CAN, true)
	sim_alu.set_throttle(0.45)
	for i: int in range(16000): # 4.0 s
		sim_alu.set_igniter_active(i >= 800 and i < 6000)
		sim_alu.step(SimConstants.DEFAULT_FIXED_DT_S)

	_assert(sim_tin.state.pulse_freq_hz > sim_alu.state.pulse_freq_hz, "SMALL_TIN_CAN (0.25L) pulses faster than ALUMINUM_CAN (0.50L)")
	_assert(sim_tin.state.exit_mach < 1.0 and not sim_tin.state.show_shock_diamonds, "SMALL_TIN_CAN stays subsonic with zero Mach diamonds")
	_assert(sim_alu.state.exit_mach < 1.0 and not sim_alu.state.show_shock_diamonds, "ALUMINUM_CAN stays subsonic with zero Mach diamonds")

	var sim_20: JamJarSim = JamJarSim.new()
	sim_20.set_assembly(true, true, true)
	sim_20.set_vessel_type(JamJarParams.VesselType.VIRTUAL_20L, true)
	sim_20.set_fuel_charge_kg(0.025)
	sim_20.set_throttle(0.85)
	var saw_overpressure: bool = false
	for i: int in range(36000): # 9.0 s
		sim_20.set_igniter_active(i >= 400 and i < 30000)
		sim_20.step(SimConstants.DEFAULT_FIXED_DT_S)
		if sim_20.state.overpressured:
			saw_overpressure = true
			break
	_assert(saw_overpressure and sim_20.state.failure_reason == JamJarState.FailureReason.OVERPRESSURE, "VIRTUAL_20L triggers data-driven OVERPRESSURE at excess fuel/pressure")
	_assert(sim_20.state.wall_inner_temp_k < sim_alu.state.wall_inner_temp_k, "VIRTUAL_20L heats far more slowly due to higher thermal mass")
	_assert(not sim_20.state.show_shock_diamonds, "VIRTUAL_20L never draws decorative Mach diamonds")


func _test_level2_variants_and_subsonic() -> void:
	var u_tin: UTubeSim = UTubeSim.new()
	u_tin.set_assembly(true, true, true)
	u_tin.set_material(UTubeParams.MaterialType.SMALL_TIN_CAN, true)
	var u_ss: UTubeSim = UTubeSim.new()
	u_ss.set_assembly(true, true, true)
	u_ss.set_material(UTubeParams.MaterialType.STAINLESS_STEEL, true)
	var u_20: UTubeSim = UTubeSim.new()
	u_20.set_assembly(true, true, true)
	u_20.set_material(UTubeParams.MaterialType.VIRTUAL_20L, true)

	_assert(u_tin.params.compute_theoretical_freq_hz(600.0) > u_ss.params.compute_theoretical_freq_hz(600.0), "L2 SMALL_TIN_CAN fundamental Hz > STAINLESS_STEEL")
	_assert(u_20.params.compute_theoretical_freq_hz(600.0) < u_ss.params.compute_theoretical_freq_hz(600.0), "L2 VIRTUAL_20L fundamental Hz < STAINLESS_STEEL")
	_assert(u_tin.params.wall_heat_rate_mult > u_ss.params.wall_heat_rate_mult and u_20.params.wall_heat_rate_mult < u_ss.params.wall_heat_rate_mult, "L2 thermal response derived directly from data thermal mass")

	u_ss.set_throttle(0.48)
	for i: int in range(12000): # 3.0 s
		u_ss.set_igniter_active(i >= 400 and i < 4000)
		u_ss.step(SimConstants.DEFAULT_FIXED_DT_S)
	_assert(u_ss.state.exit_mach < 1.0 and not u_ss.state.show_shock_diamonds, "L2 U-tube stays subsonic with zero Mach diamonds")
	_assert(u_ss.state.wave_travel_phase_rad > 0.0, "L2 wave_travel_phase_rad advances from acoustic speed c(T)")


func _test_shaders_and_input_map() -> void:
	_assert(InputMap.has_action(&"toggle_lights"), "project.godot Input Map defines toggle_lights action")
	if InputMap.has_action(&"toggle_lights"):
		_assert(not InputMap.action_get_events(&"toggle_lights").is_empty(), "toggle_lights has bound physical key")

	for sp: String in ["res://shaders/cutaway_field.gdshader", "res://shaders/utube_cutaway.gdshader"]:
		var f: FileAccess = FileAccess.open(sp, FileAccess.READ)
		_assert(f != null, "Shader readable: " + sp)
		if f != null:
			var src: String = f.get_as_text()
			f.close()
			_assert(not src.contains("arrow") and not src.contains("chevron"), "Legacy sine chevrons/arrows removed from " + sp)
