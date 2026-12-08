extends SceneTree
## Headless test runner. Run from the project folder:
##   godot --headless --path . -s res://tests/run_tests.gd
## Exits with code 1 if any test fails.

const TEST_DIR := "res://tests/unit"


func _initialize() -> void:
	var files: Array = []
	for file_name in DirAccess.get_files_at(TEST_DIR):
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			files.append(file_name)
	files.sort()
	var passed := 0
	var failed := 0
	var checks := 0
	for file_name in files:
		var script: GDScript = load(TEST_DIR.path_join(file_name))
		if script == null:
			print("FAIL %s: could not load" % file_name)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			var test: RefCounted = script.new()
			test.call(method_name)
			checks += int(test.get("checks"))
			var problems: Array = test.get("failures")
			if problems.is_empty():
				passed += 1
			else:
				failed += 1
				print("FAIL %s :: %s" % [file_name, method_name])
				for problem in problems:
					print("     " + str(problem))
	print("")
	print("%d tests passed, %d failed, %d checks" % [passed, failed, checks])
	quit(1 if failed > 0 else 0)
