extends "res://tests/test_case.gd"

const ContentDB := preload("res://src/core/content/content_db.gd")
const CareerFactory := preload("res://src/core/models/career_factory.gd")
const RaceSim := preload("res://src/core/sim/race_sim.gd")

const TRACK := "valmora_park"

static var _db: ContentDB


func _content() -> ContentDB:
	if _db == null:
		_db = ContentDB.new()
		_db.load_all("res://data")
	return _db


func _race(seed_value: int, laps: int = 20) -> RaceSim:
	var db := _content()
	var career: RefCounted = CareerFactory.create(db, {"seed": 1})
	var sim := RaceSim.new()
	sim.setup(career, db.get_item("tracks", TRACK), {"laps": laps, "seed": seed_value,
		"injury_rules": db.get_item("rules", "injuries")})
	return sim


func test_race_finishes() -> void:
	var sim := _race(11)
	sim.run_to_end()
	assert_true(sim.finished, "race should end")
	assert_eq(sim.cars.size(), 20)
	var classified := sim.classified_order().size()
	assert_true(classified >= 14, "%d classified" % classified)
	for car in sim.cars:
		assert_true(car["status"] == "finished" or car["status"] == "dnf", car["status"])
	assert_true(sim.fastest_lap["driver_id"] != "")
	# 20 laps of about 90 s should take roughly 30 minutes of race time.
	assert_true(sim.time > 1500.0 and sim.time < 2400.0, "race time %f" % sim.time)


func test_same_seed_same_race() -> void:
	var a := _race(5)
	var b := _race(5)
	a.run_to_end()
	# Watching at a different speed must not change the result.
	while not b.finished:
		b.step(3.7)
	assert_eq(a.classified_order(), b.classified_order())
	assert_eq(a.events.size(), b.events.size())
	assert_near(a.time, b.time, 0.001)


func test_finishers_use_two_compounds_and_pit() -> void:
	var sim := _race(21)
	sim.run_to_end()
	for car in sim.cars:
		if car["status"] == "finished":
			assert_true(car["compounds_used"].size() >= 2, "%s used %s" % [car["short_name"], str(car["compounds_used"])])
			assert_true(car["pit_stops"] >= 1)


func test_player_can_call_a_pit_stop() -> void:
	var sim := _race(3)
	var driver_id: String = sim.cars[0]["driver_id"]
	sim.request_pit(driver_id, "hard")
	while sim.car_for(driver_id)["laps_done"] < 2 and not sim.finished:
		sim.step(1.0)
	var car := sim.car_for(driver_id)
	assert_true(car["pit_stops"] >= 1 or car["status"] == "dnf")
	assert_true(car["compounds_used"].has("hard") or car["status"] == "dnf")


func test_many_races_are_varied_and_fair() -> void:
	var wins := {}
	var overtakes := 0
	var dnfs := 0
	var stops := 0
	var races := 30
	for i in races:
		var sim := _race(1000 + i)
		sim.run_to_end()
		overtakes += sim.overtakes
		for car in sim.cars:
			stops += int(car["pit_stops"])
			if car["status"] == "dnf":
				dnfs += 1
		var order := sim.classified_order()
		var winner_team: String = sim.car_for(order[0])["team_id"]
		wins[winner_team] = int(wins.get(winner_team, 0)) + 1
	print("    winners by team over %d races: %s" % [races, str(wins)])
	print("    per race: %.1f overtakes, %.1f retirements, %.1f pit stops" % [
		overtakes / float(races), dnfs / float(races), stops / float(races)])
	assert_true(overtakes / float(races) >= 3.0, "too few overtakes")
	var top := int(wins.get("aurelian", 0)) + int(wins.get("strand", 0))
	assert_true(top > races / 3, "top teams should win most races: %s" % str(wins))
	assert_true(int(wins.get("brannigan", 0)) <= 1, "the uncle's team should not win yet")
	assert_true(wins.size() >= 2, "more than one team should win")
