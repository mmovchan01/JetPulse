extends SceneTree

## Headless unit test runner for JetPulse (Stage 0 foundation + Stage 1 Level 1 suite).
## Explicitly exits with status 1 on ANY test failure (Godot does not do this automatically).

const TestStage0 = preload("res://tests/test_stage0.gd")
const TestJamJarSim = preload("res://tests/test_jam_jar_sim.gd")
const TestUTubeSim = preload("res://tests/test_utube_sim.gd")
const TestStage35 = preload("res://tests/test_stage35.gd")
const TestValvedSim = preload("res://tests/test_valved_sim.gd")
const TestTurbineSim = preload("res://tests/test_turbine_sim.gd")
const TestTurbojetSim = preload("res://tests/test_turbojet_sim.gd")


func _init() -> void:
	var s0: TestStage0 = TestStage0.new()
	var r0: Dictionary = s0.run_all()
	var s1: TestJamJarSim = TestJamJarSim.new()
	var r1: Dictionary = s1.run_all()
	var s2: TestUTubeSim = TestUTubeSim.new()
	var r2: Dictionary = s2.run_all()
	var s35: TestStage35 = TestStage35.new()
	var r35: Dictionary = s35.run_all()
	var s4: TestValvedSim = TestValvedSim.new()
	var r4: Dictionary = s4.run_all()
	var s5: TestTurbineSim = TestTurbineSim.new()
	var r5: Dictionary = s5.run_all()
	var s6: TestTurbojetSim = TestTurbojetSim.new()
	var r6: Dictionary = s6.run_all()

	var passed: int = int(r0.get("passed", 0)) + int(r1.get("passed", 0)) + int(r2.get("passed", 0)) + int(r35.get("passed", 0)) + int(r4.get("passed", 0)) + int(r5.get("passed", 0)) + int(r6.get("passed", 0))
	var failed: int = int(r0.get("failed", 0)) + int(r1.get("failed", 0)) + int(r2.get("failed", 0)) + int(r35.get("failed", 0)) + int(r4.get("failed", 0)) + int(r5.get("failed", 0)) + int(r6.get("failed", 0))
	var errors: Array = []
	errors.append_array(r0.get("errors", []))
	errors.append_array(r1.get("errors", []))
	errors.append_array(r2.get("errors", []))
	errors.append_array(r35.get("errors", []))
	errors.append_array(r4.get("errors", []))
	errors.append_array(r5.get("errors", []))
	errors.append_array(r6.get("errors", []))

	print("========================================")
	print("JetPulse Headless Unit Tests (Stage 0 + L1 + L2 + Stage 3.5 + L3 + L4 + L5)")
	print("Stage 0   -> Passed: %d | Failed: %d" % [int(r0.get("passed", 0)), int(r0.get("failed", 0))])
	print("Level 1   -> Passed: %d | Failed: %d" % [int(r1.get("passed", 0)), int(r1.get("failed", 0))])
	print("Level 2   -> Passed: %d | Failed: %d" % [int(r2.get("passed", 0)), int(r2.get("failed", 0))])
	print("Stage 3.5 -> Passed: %d | Failed: %d" % [int(r35.get("passed", 0)), int(r35.get("failed", 0))])
	print("Level 3   -> Passed: %d | Failed: %d" % [int(r4.get("passed", 0)), int(r4.get("failed", 0))])
	print("Level 4   -> Passed: %d | Failed: %d" % [int(r5.get("passed", 0)), int(r5.get("failed", 0))])
	print("Level 5   -> Passed: %d | Failed: %d" % [int(r6.get("passed", 0)), int(r6.get("failed", 0))])
	print("TOTAL     -> Passed: %d | Failed: %d" % [passed, failed])
	for err: Variant in errors:
		printerr("FAIL: " + str(err))
	print("========================================")

	if failed > 0:
		quit(1)
		return
	quit(0)
