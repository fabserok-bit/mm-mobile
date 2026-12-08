extends RefCounted
## Saves careers as JSON files, one file per career slot.
##
## Writes go to a temporary file first and the previous save is kept as a
## .bak copy, so a crash during saving never destroys a career.

const Career := preload("res://src/core/models/career.gd")

const MAX_SLOTS := 6

var base_dir := "user://saves"
var last_error := ""


func _init(p_base_dir: String = "user://saves") -> void:
	base_dir = p_base_dir


func slot_path(slot: int) -> String:
	return base_dir.path_join("career_%d.json" % slot)


func save(career: Career, slot: int) -> bool:
	last_error = ""
	if slot < 0 or slot >= MAX_SLOTS:
		last_error = "Slot %d does not exist" % slot
		return false
	DirAccess.make_dir_recursive_absolute(base_dir)
	var payload := {
		"format_version": Career.FORMAT_VERSION,
		"saved_unix": int(Time.get_unix_time_from_system()),
		"summary": summary(career),
		"career": career.to_dict(),
	}
	var path := slot_path(slot)
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		last_error = "Could not write %s (error %d)" % [tmp_path, FileAccess.get_open_error()]
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	var err := DirAccess.rename_absolute(tmp_path, path)
	if err != OK:
		last_error = "Could not finish saving (error %d)" % err
		return false
	return true


## Returns the loaded career, or null with last_error set.
func load_slot(slot: int) -> Career:
	last_error = ""
	var payload := _read(slot_path(slot))
	if payload.is_empty():
		# Fall back to the backup from the previous save.
		payload = _read(slot_path(slot) + ".bak")
		if payload.is_empty():
			return null
	var version := int(payload.get("format_version", 0))
	if version > Career.FORMAT_VERSION:
		last_error = "This save was made by a newer version of the game"
		return null
	var data: Dictionary = migrate(payload.get("career", {}), version)
	var career := Career.new()
	career.load_dict(data)
	return career


## Upgrades save data from older versions. Add a step here whenever
## Career.FORMAT_VERSION goes up.
func migrate(data: Dictionary, from_version: int) -> Dictionary:
	var out := data.duplicate(true)
	if from_version < 1:
		pass  # Version 1 is the first format; nothing to upgrade yet.
	return out


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


func delete_slot(slot: int) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(slot_path(slot) + suffix):
			DirAccess.remove_absolute(slot_path(slot) + suffix)


## Short info for the load screen, one entry per slot: {} for an empty slot.
func list_slots() -> Array:
	var out: Array = []
	for slot in MAX_SLOTS:
		var payload := _read(slot_path(slot)) if has_save(slot) else {}
		var info: Dictionary = payload.get("summary", {}).duplicate()
		if not info.is_empty():
			info["slot"] = slot
			info["saved_unix"] = int(payload.get("saved_unix", 0))
		out.append(info)
	return out


func first_free_slot() -> int:
	for slot in MAX_SLOTS:
		if not has_save(slot):
			return slot
	return -1


static func summary(career: Career) -> Dictionary:
	var team = career.player_team()
	return {
		"career_name": career.career_name,
		"team_name": team.name if team != null else "",
		"season": career.season,
		"round": career.round_index + 1,
		"difficulty": career.difficulty,
	}


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		last_error = "No save found"
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		last_error = "The save file is damaged"
		return {}
	return json.data
