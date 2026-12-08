extends "res://tests/test_case.gd"

const Points := preload("res://src/core/sim/points.gd")
const Career := preload("res://src/core/models/career.gd")
const Driver := preload("res://src/core/models/driver.gd")

const RULES := {"points": [25, 18, 15, 12, 10, 8, 6, 4, 2, 1], "fastest_lap_point": 1, "fastest_lap_requires_top_n": 10}


func _order(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append("d%02d" % i)
	return out


func test_points_table() -> void:
	var got := Points.award(_order(20), "", RULES)
	assert_eq(got["d00"], 25)
	assert_eq(got["d01"], 18)
	assert_eq(got["d09"], 1)
	assert_eq(got["d10"], 0)
	assert_eq(got["d19"], 0)


func test_fastest_lap_bonus_in_top_ten() -> void:
	var got := Points.award(_order(20), "d04", RULES)
	assert_eq(got["d04"], 11)


func test_no_fastest_lap_bonus_outside_top_ten() -> void:
	var got := Points.award(_order(20), "d12", RULES)
	assert_eq(got["d12"], 0)


func test_no_bonus_for_non_finisher() -> void:
	var got := Points.award(_order(5), "d17", RULES)
	assert_false(got.has("d17"))


func test_standings_and_countback() -> void:
	var career := _tiny_career()
	Points.apply_race(career, 1, "t", ["a", "b"], "")
	Points.apply_race(career, 2, "t", ["b", "a"], "")
	assert_eq(career.standings["drivers"]["a"], 43)
	assert_eq(career.standings["teams"]["x"], 86)
	# Tied on points with the same finishes (one win, one second each), so id order decides.
	assert_eq(Points.sorted_drivers(career), ["a", "b"])
	Points.apply_race(career, 3, "t", ["b", "a"], "a")
	# b: 25+18+25 = 68 is ahead of a: 25+18+18+1 = 62
	assert_eq(Points.sorted_drivers(career), ["b", "a"])


func _tiny_career() -> RefCounted:
	var career := Career.new()
	career.rules = RULES.duplicate(true)
	for id in ["a", "b"]:
		var d := Driver.new()
		d.id = id
		d.contract = {"team_id": "x", "role": "race"}
		career.drivers[id] = d
		career.standings["drivers"][id] = 0
	career.standings["teams"]["x"] = 0
	return career
