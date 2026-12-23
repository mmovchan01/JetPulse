extends SceneTree

## Proves the test runner exits with nonzero status (1) when an assertion intentionally fails.


func _init() -> void:
	print("Running intentional failure proof...")
	var passed: int = 0
	var failed: int = 1
	printerr("FAIL: Intentional failure proof assertion (1 == 2)")
	print("Passed: %d | Failed: %d" % [passed, failed])
	quit(1 if failed > 0 else 0)
