extends RefCounted
## Base class for tests. Each method whose name starts with "test_" is one test.

var failures: Array = []
var checks := 0


func assert_true(condition: bool, message: String = "") -> void:
	checks += 1
	if not condition:
		failures.append("expected true. " + message)


func assert_false(condition: bool, message: String = "") -> void:
	assert_true(not condition, message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	checks += 1
	if not deep_equal(actual, expected):
		failures.append("expected %s, got %s. %s" % [str(expected), str(actual), message])


func assert_near(actual: float, expected: float, tolerance: float, message: String = "") -> void:
	checks += 1
	if absf(actual - expected) > tolerance:
		failures.append("expected %f +/- %f, got %f. %s" % [expected, tolerance, actual, message])


## Compares values, treating 3 and 3.0 as equal (JSON turns ints into floats).
static func deep_equal(a: Variant, b: Variant) -> bool:
	var a_num := typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT
	var b_num := typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT
	if a_num and b_num:
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	if a is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not deep_equal(a[key], b[key]):
				return false
		return true
	if a is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not deep_equal(a[i], b[i]):
				return false
		return true
	return a == b
