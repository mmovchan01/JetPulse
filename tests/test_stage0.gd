class_name TestStage0
extends RefCounted

## Unit tests for Stage 0 foundation: fixed-timestep SimShell stub & Input Map completeness.

const REQUIRED_ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_back",
	&"move_left",
	&"move_right",
	&"jump",
	&"crouch",
	&"lean_left",
	&"lean_right",
	&"interact",
	&"pickup",
	&"rotate_part",
	&"inspect",
	&"cutaway",
	&"slow_motion",
	&"strobe",
	&"pause",
	&"reset_experiment",
]

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func run_all() -> Dictionary:
	_passed = 0
	_failed = 0
	_errors.clear()

	test_fixed_timestep_independence()
	test_slow_motion_and_pause()
	test_strobe_stub_freezes_display_phase()
	test_reset_determinism()
	test_required_input_map_actions()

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


func test_fixed_timestep_independence() -> void:
	# 60 frames at 1/60 s and 120 frames at 1/120 s should advance identical sim time
	var a: SimShell = SimShell.new(42)
	var b: SimShell = SimShell.new(42)
	for _i: int in range(60):
		a.advance(1.0 / 60.0)
	for _j: int in range(120):
		b.advance(1.0 / 120.0)
	_assert_true(absf(a.sim_time_s - b.sim_time_s) <= SimShell.FIXED_DT_S, "SimShell fixed-timestep independent of render FPS")
	_assert_true(absi(a.step_count - b.step_count) <= 1, "SimShell step count matches across FPS rates")


func test_slow_motion_and_pause() -> void:
	var s_full: SimShell = SimShell.new(7)
	var s_slow: SimShell = SimShell.new(7)
	s_slow.set_scale_index(1) # 1/10
	for _i: int in range(20):
		s_full.advance(0.05)
		s_slow.advance(0.05)
	_assert_true(absf(s_slow.sim_time_s - s_full.sim_time_s * 0.1) < 0.01, "Slow motion 1/10 scales sim time by 0.1")

	var steps_before_pause: int = s_full.step_count
	s_full.paused = true
	s_full.advance(0.05)
	_assert_true(s_full.step_count == steps_before_pause, "Paused SimShell does not advance")


func test_strobe_stub_freezes_display_phase() -> void:
	var s: SimShell = SimShell.new(9)
	s.set_strobe_phase_deg(120.0)
	s.set_strobe_enabled(true)
	var captured: float = s.get_display_phase_rad()
	s.advance(0.04)
	_assert_true(absf(s.get_display_phase_rad() - captured) < 0.15, "Strobe stub locks display phase")


func test_reset_determinism() -> void:
	var s: SimShell = SimShell.new(123)
	s.advance(0.05)
	s.advance(0.05)
	s.reset()
	_assert_true(s.sim_time_s == 0.0 and s.step_count == 0, "SimShell reset zeroes sim time and step count")


func test_required_input_map_actions() -> void:
	for act: StringName in REQUIRED_ACTIONS:
		_assert_true(InputMap.has_action(act), "InputMap contains required action: " + String(act))
