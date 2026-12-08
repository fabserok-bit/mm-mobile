extends "res://tests/test_case.gd"

const Driver := preload("res://src/core/models/driver.gd")
const Team := preload("res://src/core/models/team.gd")


func test_driver_round_trip_through_json() -> void:
	var d := Driver.new()
	d.id = "x"
	d.first_name = "Ada"
	d.birth_year = 2001
	d.stats = {"pace": 77, "consistency": 60}
	d.traits = ["rain_master"]
	var back := Driver.new()
	back.load_dict(JSON.parse_string(JSON.stringify(d.to_dict())))
	assert_eq(back.to_dict(), d.to_dict())
	assert_eq(typeof(back.birth_year), TYPE_INT)
	assert_eq(back.age(2027), 26)


func test_private_fields_are_not_saved() -> void:
	var d := Driver.new()
	assert_false(d.field_names().has("_rng"))
	assert_true(d.field_names().has("stats"))


func test_team_car_rating() -> void:
	var t := Team.new()
	t.car = {"engine": {"performance": 60.0}, "brakes": {"performance": 80.0}}
	assert_near(t.car_rating(), 70.0, 0.001)


func test_overall_rating_in_range() -> void:
	var d := Driver.new()
	d.stats = {"pace": 100, "consistency": 100, "wet": 100, "tyre_care": 100, "aggression": 100}
	assert_eq(d.overall(), 100)
