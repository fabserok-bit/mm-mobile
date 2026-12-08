extends RefCounted
## Loads all game content from JSON files.
##
## Each category is a folder under data/ (for example data/teams/). Every
## .json file in that folder holds {"<category>": [ {...}, ... ]}. Items are
## keyed by "id"; a later file with the same id replaces the earlier one, so a
## mod folder can add or override anything.

const CATEGORIES := ["series", "teams", "drivers", "tracks", "part_types", "staff", "sponsors", "rules"]
## Folder name for each category, when it differs from the category key.
const FOLDERS := {"part_types": "parts"}

var items := {}  # category -> {id -> Dictionary}
var errors: Array = []  # problems found while loading or validating


func _init() -> void:
	for category in CATEGORIES:
		items[category] = {}


## Loads the base game, then each mod folder in order.
func load_all(base_dir: String = "res://data", mod_dirs: Array = []) -> void:
	_load_dir(base_dir)
	for mod_dir in mod_dirs:
		_load_dir(mod_dir)
	validate()


func get_item(category: String, id: String) -> Dictionary:
	return items.get(category, {}).get(id, {})


func all(category: String) -> Array:
	var ids: Array = items.get(category, {}).keys()
	ids.sort()
	var out: Array = []
	for id in ids:
		out.append(items[category][id])
	return out


func count(category: String) -> int:
	return items.get(category, {}).size()


func is_valid() -> bool:
	return errors.is_empty()


func _load_dir(root: String) -> void:
	for category in CATEGORIES:
		var folder := root.path_join(FOLDERS.get(category, category))
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		var files: Array = []
		for file_name in dir.get_files():
			# Exported Android builds may list remapped files; plain .json is what we want.
			if file_name.get_extension() == "json":
				files.append(file_name)
		files.sort()
		for file_name in files:
			_load_file(category, folder.path_join(file_name))


func _load_file(category: String, path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		errors.append("%s: empty or unreadable" % path)
		return
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("%s: JSON error on line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return
	var data: Variant = json.data
	if not data is Dictionary or not data.has(category) or not data[category] is Array:
		errors.append("%s: expected {\"%s\": [...]}" % [path, category])
		return
	for entry in data[category]:
		if not entry is Dictionary or str(entry.get("id", "")) == "":
			errors.append("%s: an item has no id" % path)
			continue
		items[category][str(entry["id"])] = entry


## Checks that references between files point at things that exist.
func validate() -> void:
	var teams: Dictionary = items["teams"]
	var race_seats := {}
	for team_id in teams:
		race_seats[team_id] = 0
		var series_id := str(teams[team_id].get("series_id", ""))
		if not items["series"].has(series_id):
			errors.append("team %s: unknown series %s" % [team_id, series_id])
		for slot in teams[team_id].get("car", {}):
			if not items["part_types"].has(slot):
				errors.append("team %s: unknown part type %s" % [team_id, slot])
	for driver_id in items["drivers"]:
		var driver: Dictionary = items["drivers"][driver_id]
		var contract: Dictionary = driver.get("contract", {})
		var team_id := str(contract.get("team_id", ""))
		if team_id != "":
			if not teams.has(team_id):
				errors.append("driver %s: unknown team %s" % [driver_id, team_id])
			elif contract.get("role", "") == "race":
				race_seats[team_id] += 1
		for key in ["pace", "consistency", "wet", "tyre_care", "aggression"]:
			var value := float(driver.get("stats", {}).get(key, -1))
			if value < 0 or value > 100:
				errors.append("driver %s: stat %s out of range" % [driver_id, key])
	for series_id in items["series"]:
		var series: Dictionary = items["series"][series_id]
		var needed := int(series.get("rules", {}).get("race_drivers_per_team", 2))
		for team_id in teams:
			if teams[team_id].get("series_id", "") == series_id and race_seats[team_id] != needed:
				errors.append("team %s: has %d race drivers, needs %d" % [team_id, race_seats[team_id], needed])
		for entry in series.get("calendar", []):
			if not items["tracks"].has(str(entry.get("track_id", ""))):
				errors.append("series %s: unknown track %s" % [series_id, entry.get("track_id", "")])
	for staff_id in items["staff"]:
		var member: Dictionary = items["staff"][staff_id]
		var team_id := str(member.get("team_id", ""))
		if team_id != "" and not teams.has(team_id):
			errors.append("staff %s: unknown team %s" % [staff_id, team_id])
