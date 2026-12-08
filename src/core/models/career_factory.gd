extends RefCounted
## Builds a fresh career from the loaded content.

const Career := preload("res://src/core/models/career.gd")
const Driver := preload("res://src/core/models/driver.gd")
const Team := preload("res://src/core/models/team.gd")
const Staff := preload("res://src/core/models/staff.gd")
const GameRng := preload("res://src/core/util/game_rng.gd")

## The team you inherit from your uncle in story mode.
const STORY_TEAM := "brannigan"


## options: {seed, career_name, series_id, player_team_id, difficulty}
static func create(content: RefCounted, options: Dictionary = {}) -> Career:
	var career := Career.new()
	career.seed_value = int(options.get("seed", 1))
	career.rng = GameRng.new(career.seed_value)
	career.difficulty = str(options.get("difficulty", "standard"))
	career.sandbox = career.difficulty == "sandbox"
	career.series_id = str(options.get("series_id", "meridian_formula"))
	career.player_team_id = str(options.get("player_team_id", STORY_TEAM))
	career.career_name = str(options.get("career_name", "New career"))
	career.created_unix = int(Time.get_unix_time_from_system())

	var series: Dictionary = content.get_item("series", career.series_id)
	career.season = int(series.get("first_season", 2027))
	career.rules = series.get("rules", {}).duplicate(true)
	career.calendar = series.get("calendar", []).duplicate(true)

	var levels: Dictionary = content.get_item("rules", "difficulty").get("levels", {})
	var level: Dictionary = levels.get(career.difficulty, {})
	var budget_mult := float(level.get("start_budget_mult", 1.0))

	for data in content.all("teams"):
		if str(data.get("series_id", "")) != career.series_id:
			continue
		var team := Team.new()
		team.load_dict(data)
		team.is_player = team.id == career.player_team_id
		if team.is_player:
			team.budget = int(team.budget * budget_mult)
		career.teams[team.id] = team
		career.standings["teams"][team.id] = 0

	for data in content.all("drivers"):
		var driver := Driver.new()
		driver.load_dict(data)
		var team_id := driver.team_id()
		if team_id != "" and not career.teams.has(team_id):
			continue  # driver belongs to another series
		career.drivers[driver.id] = driver
		if team_id != "" and str(driver.contract.get("role", "")) == "race":
			career.standings["drivers"][driver.id] = 0

	for data in content.all("staff"):
		var member := Staff.new()
		member.load_dict(data)
		if member.team_id == "" or career.teams.has(member.team_id):
			career.staff[member.id] = member

	if career.player_team_id == STORY_TEAM:
		career.add_news(
			"Brannigan Racing changes hands",
			"Team founder Desmond Brannigan begins a stay at a state facility after a money laundering conviction. "
			+ "His nephew or niece takes over a team with one working kettle and a lot of unpaid invoices.",
			"story")
	return career
