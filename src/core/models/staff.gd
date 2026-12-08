extends "res://src/core/models/model.gd"
## A staff member. Roles: chief_designer, race_engineer, head_of_rnd, scout, pit_crew_chief.

const ROLES := ["chief_designer", "race_engineer", "head_of_rnd", "scout", "pit_crew_chief"]

var id := ""
var name := ""
var role := ""
var skill := 50
var salary := 0
var contract_end := 0
var team_id := ""
