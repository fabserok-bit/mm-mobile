extends "res://src/core/models/model.gd"
## A racing driver. Stats run from 0 to 100.

const STAT_KEYS := ["pace", "consistency", "wet", "tyre_care", "aggression"]

var id := ""
var first_name := ""
var last_name := ""
var nationality := ""
var birth_year := 2000
var stats := {}
var potential := 50
var traits: Array = []
var morale := 60
var marketability := 50
## {team_id, role ("race" or "reserve"), salary, end_season}; empty = free agent.
var contract := {}
## Agreed deal for a future season: {team_id, role, salary, start_season, end_season}.
var pre_contract := {}
## {tier, races_out, stat_penalty, penalty_races}; empty = healthy.
var injury := {}
var is_youth := false
var retired := false


func full_name() -> String:
	return "%s %s" % [first_name, last_name]


func age(season: int) -> int:
	return season - birth_year


func stat(key: String) -> int:
	var value := int(stats.get(key, 0))
	if not injury.is_empty() and int(injury.get("penalty_races", 0)) > 0:
		value -= int(injury.get("stat_penalty", 0))
	return clampi(value, 0, 100)


func team_id() -> String:
	return str(contract.get("team_id", ""))


func is_free_agent() -> bool:
	return team_id() == "" and not retired


func is_available() -> bool:
	return not retired and int(injury.get("races_out", 0)) <= 0


## Simple overall rating used for menus and AI shortlists.
func overall() -> int:
	var total := 0.0
	total += stat("pace") * 0.40
	total += stat("consistency") * 0.20
	total += stat("tyre_care") * 0.15
	total += stat("wet") * 0.15
	total += stat("aggression") * 0.10
	return int(round(total))
