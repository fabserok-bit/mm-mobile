extends "res://tests/test_case.gd"

const ContentDB := preload("res://src/core/content/content_db.gd")
const CareerFactory := preload("res://src/core/models/career_factory.gd")
const SaveSystem := preload("res://src/core/save/save_system.gd")
const Points := preload("res://src/core/sim/points.gd")

const TEST_DIR := "user://test_saves"


func _new_career(seed_value: int = 99) -> RefCounted:
	var db := ContentDB.new()
	db.load_all("res://data")
	return CareerFactory.create(db, {"seed": seed_value})


func _saves() -> SaveSystem:
	var saves := SaveSystem.new(TEST_DIR)
	for slot in SaveSystem.MAX_SLOTS:
		saves.delete_slot(slot)
	return saves


func test_new_career_starts_with_inherited_team() -> void:
	var career := _new_career()
	assert_eq(career.player_team_id, "brannigan")
	assert_true(career.player_team().is_player)
	assert_eq(career.teams.size(), 10)
	assert_eq(career.standings["drivers"].size(), 20)
	assert_eq(career.team_drivers("brannigan").size(), 2)
	assert_eq(career.news.size(), 1)
	assert_true(career.news[0]["headline"].contains("Brannigan"))


func test_save_and_load_round_trip() -> void:
	var saves := _saves()
	var career := _new_career()
	Points.apply_race(career, 1, "qasr_dunes", ["m_varga", "e_lindqvist"], "m_varga")
	career.rng.next_float()
	assert_true(saves.save(career, 0), saves.last_error)
	var loaded: RefCounted = saves.load_slot(0)
	assert_true(loaded != null, saves.last_error)
	assert_eq(loaded.to_dict(), career.to_dict())
	# The random stream continues exactly where it stopped.
	assert_eq(loaded.rng.next_float(), career.rng.next_float())
	# Types come back right, not as JSON floats.
	assert_eq(typeof(loaded.season), TYPE_INT)
	assert_eq(typeof(loaded.player_team().budget), TYPE_INT)


func test_slots_list_and_delete() -> void:
	var saves := _saves()
	assert_eq(saves.first_free_slot(), 0)
	saves.save(_new_career(1), 0)
	saves.save(_new_career(2), 2)
	var slots := saves.list_slots()
	assert_eq(slots.size(), SaveSystem.MAX_SLOTS)
	assert_eq(slots[0]["team_name"], "Brannigan Racing")
	assert_true(slots[1].is_empty())
	assert_eq(saves.first_free_slot(), 1)
	saves.delete_slot(0)
	assert_false(saves.has_save(0))


func test_damaged_save_falls_back_to_backup() -> void:
	var saves := _saves()
	var career := _new_career()
	saves.save(career, 1)
	career.season = 2030
	saves.save(career, 1)  # the 2027 version is now the .bak
	var file := FileAccess.open(saves.slot_path(1), FileAccess.WRITE)
	file.store_string("{ this is not json")
	file.close()
	var loaded: RefCounted = saves.load_slot(1)
	assert_true(loaded != null, "backup should load")
	assert_eq(loaded.season, 2027)


func test_newer_save_version_is_refused() -> void:
	var saves := _saves()
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var file := FileAccess.open(saves.slot_path(3), FileAccess.WRITE)
	file.store_string(JSON.stringify({"format_version": 999, "career": {}}))
	file.close()
	assert_eq(saves.load_slot(3), null)
	assert_true(saves.last_error.contains("newer"))


func test_bad_slot_is_refused() -> void:
	var saves := _saves()
	assert_false(saves.save(_new_career(), 99))
