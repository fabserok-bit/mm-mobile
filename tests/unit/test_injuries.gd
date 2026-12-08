extends "res://tests/test_case.gd"

const Injuries := preload("res://src/core/sim/injuries.gd")
const GameRng := preload("res://src/core/util/game_rng.gd")
const ContentDB := preload("res://src/core/content/content_db.gd")
const Driver := preload("res://src/core/models/driver.gd")


func _rules() -> Dictionary:
	var db := ContentDB.new()
	db.load_all("res://data")
	return db.get_item("rules", "injuries")


func test_tiers_get_rarer() -> void:
	var rules := _rules()
	var rng := GameRng.new(42)
	var counts := {"light": 0, "serious": 0, "career_ending": 0}
	var rolls := 400000
	for i in rolls:
		var tier := Injuries.roll(rng, rules)
		if not tier.is_empty():
			counts[tier["id"]] += 1
	assert_true(counts["light"] > counts["serious"], str(counts))
	assert_true(counts["serious"] > counts["career_ending"], str(counts))
	assert_near(counts["light"] / float(rolls), 0.006, 0.001, "light rate")
	assert_near(counts["serious"] / float(rolls), 0.0012, 0.0004, "serious rate")


func test_crash_raises_risk() -> void:
	var rules := _rules()
	var rng := GameRng.new(1)
	var normal := 0
	var crashed := 0
	for i in 50000:
		if not Injuries.roll(rng, rules, false).is_empty():
			normal += 1
		if not Injuries.roll(rng, rules, true).is_empty():
			crashed += 1
	assert_true(crashed > normal * 5, "normal %d, crashed %d" % [normal, crashed])


func test_serious_injury_makes_news_and_benches_driver() -> void:
	var rules := _rules()
	var driver := Driver.new()
	driver.first_name = "Test"
	driver.last_name = "Driver"
	var serious: Dictionary = rules["tiers"][1]
	var headline := Injuries.apply(GameRng.new(3), driver, serious)
	assert_true(headline.contains("ruled out"), headline)
	assert_false(driver.is_available())


func test_career_ending_injury_retires_driver() -> void:
	var rules := _rules()
	var driver := Driver.new()
	var headline := Injuries.apply(GameRng.new(3), driver, rules["tiers"][2])
	assert_true(driver.retired)
	assert_true(headline.contains("retire"), headline)


func test_light_injury_is_quiet() -> void:
	var rules := _rules()
	var driver := Driver.new()
	driver.stats = {"pace": 80}
	var headline := Injuries.apply(GameRng.new(3), driver, rules["tiers"][0])
	assert_eq(headline, "")
	assert_true(driver.is_available())
	assert_eq(driver.stat("pace"), 75)
