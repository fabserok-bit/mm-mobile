extends Node
## Global game service (autoload "Game"). Holds the loaded content and the
## current career, and saves it. Screens talk to this; the sim code does not.

signal career_changed

const ContentDB := preload("res://src/core/content/content_db.gd")
const CareerFactory := preload("res://src/core/models/career_factory.gd")
const SaveSystem := preload("res://src/core/save/save_system.gd")

var content := ContentDB.new()
var saves := SaveSystem.new()
var career: RefCounted = null
var current_slot := -1
## Set before opening the race screen: {career, track_id, laps, seed}.
var pending_race := {}

const TEST_TRACK := "valmora_park"
const TEST_LAPS := 20


func _ready() -> void:
	content.load_all("res://data", _mod_dirs())
	for problem in content.errors:
		push_warning("Content: " + problem)


func new_career(difficulty: String = "standard") -> bool:
	var slot := saves.first_free_slot()
	if slot < 0:
		return false
	var seed_value := int(Time.get_unix_time_from_system()) ^ randi()
	career = CareerFactory.create(content, {
		"seed": seed_value,
		"difficulty": difficulty,
		"career_name": "Career %d" % (slot + 1),
	})
	current_slot = slot
	career_changed.emit()
	return autosave()


func load_career(slot: int) -> bool:
	var loaded = saves.load_slot(slot)
	if loaded == null:
		return false
	career = loaded
	current_slot = slot
	career_changed.emit()
	return true


## Starts a one-off test race with the whole grid. Nothing is saved.
func start_test_race() -> void:
	var seed_value := int(Time.get_unix_time_from_system()) ^ randi()
	pending_race = {
		"career": CareerFactory.create(content, {"seed": seed_value}),
		"track_id": TEST_TRACK,
		"laps": TEST_LAPS,
		"seed": seed_value,
	}
	get_tree().change_scene_to_file("res://scenes/race_view.tscn")


## Called after every race and whenever the player taps Save.
func autosave() -> bool:
	if career == null or current_slot < 0:
		return false
	return saves.save(career, current_slot)


func _notification(what: int) -> void:
	# Save when the app goes to the background or closes (phones kill apps without warning).
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		autosave()


func _mod_dirs() -> Array:
	var root := "user://mods"
	var dir := DirAccess.open(root)
	if dir == null:
		return []
	var out: Array = []
	var names: Array = Array(dir.get_directories())
	names.sort()
	for mod_name in names:
		out.append(root.path_join(mod_name))
	return out
