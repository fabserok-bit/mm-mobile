extends "res://src/core/models/model.gd"
## A championship. Teams belong to a series, so new classes (GT, endurance)
## can be added later as new series files with their own rules.

var id := ""
var name := ""
var short_name := ""
var class_type := "single_seater"
var first_season := 2027
## [{round, track_id}, ...]
var calendar: Array = []
var rules := {}


func round_count() -> int:
	return calendar.size()


func track_for_round(round_number: int) -> String:
	for entry in calendar:
		if int(entry.get("round", 0)) == round_number:
			return str(entry.get("track_id", ""))
	return ""
