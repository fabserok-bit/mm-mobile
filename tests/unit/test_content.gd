extends "res://tests/test_case.gd"

const ContentDB := preload("res://src/core/content/content_db.gd")


func _content() -> ContentDB:
	var db := ContentDB.new()
	db.load_all("res://data")
	return db


func test_base_content_is_valid() -> void:
	var db := _content()
	assert_eq(db.errors, [], "content validation errors")


func test_v1_content_sizes() -> void:
	var db := _content()
	assert_eq(db.count("series"), 1)
	assert_eq(db.count("teams"), 10)
	assert_eq(db.count("tracks"), 9)
	assert_eq(db.count("part_types"), 6)
	var race_drivers := 0
	for driver in db.all("drivers"):
		if driver.get("contract", {}).get("role", "") == "race":
			race_drivers += 1
	assert_eq(race_drivers, 20)
	assert_eq(db.get_item("series", "meridian_formula").get("calendar", []).size(), 11)


func test_story_team_exists_and_is_weakest() -> void:
	var db := _content()
	var brannigan := db.get_item("teams", "brannigan")
	assert_false(brannigan.is_empty())
	for team in db.all("teams"):
		if team["id"] != "brannigan":
			assert_true(float(team["budget"]) > float(brannigan["budget"]), team["id"] + " should have more money")


func test_mod_folder_overrides_and_adds() -> void:
	var mod_dir := "user://test_mod/teams"
	DirAccess.make_dir_recursive_absolute(mod_dir)
	var file := FileAccess.open(mod_dir.path_join("mod.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"teams": [
		{"id": "brannigan", "name": "Modded Brannigan", "series_id": "meridian_formula"},
	]}))
	file.close()
	var db := ContentDB.new()
	db.load_all("res://data", ["user://test_mod"])
	assert_eq(db.get_item("teams", "brannigan").get("name"), "Modded Brannigan")
	assert_eq(db.count("teams"), 10)
	DirAccess.remove_absolute(mod_dir.path_join("mod.json"))


func test_validation_catches_bad_reference() -> void:
	var db := _content()
	db.errors.clear()
	db.items["drivers"]["ghost"] = {"id": "ghost", "contract": {"team_id": "nobody", "role": "race"},
		"stats": {"pace": 50, "consistency": 50, "wet": 50, "tyre_care": 50, "aggression": 50}}
	db.validate()
	assert_false(db.is_valid(), "unknown team should be reported")
