extends RefCounted
## Everything that changes during one career. This is what gets saved.
## Static content (tracks, part types) stays in ContentDB and is looked up by id.

const Driver := preload("res://src/core/models/driver.gd")
const Team := preload("res://src/core/models/team.gd")
const Staff := preload("res://src/core/models/staff.gd")
const GameRng := preload("res://src/core/util/game_rng.gd")

const FORMAT_VERSION := 1

var career_name := ""
var seed_value := 0
var series_id := ""
var season := 2027
## 0-based index of the next round to race this season.
var round_index := 0
var player_team_id := ""
var difficulty := "standard"
var sandbox := false
## Copy of the series rules; rule votes change this copy, not the content files.
var rules := {}
var calendar: Array = []
var teams := {}    # id -> Team
var drivers := {}  # id -> Driver
var staff := {}    # id -> Staff
## {"drivers": {id: points}, "teams": {id: points}}
var standings := {"drivers": {}, "teams": {}}
## One entry per finished round: {round, track_id, order: [driver ids], fastest_lap, points}
var results: Array = []
var news: Array = []
var history: Array = []
var created_unix := 0
var rng: RefCounted = GameRng.new()


func player_team() -> Team:
	return teams.get(player_team_id)


func team_drivers(team_id: String, role: String = "race") -> Array:
	var out: Array = []
	for id in drivers:
		var driver: Driver = drivers[id]
		if driver.team_id() == team_id and str(driver.contract.get("role", "")) == role:
			out.append(driver)
	out.sort_custom(func(a, b): return a.id < b.id)
	return out


func team_staff(team_id: String) -> Array:
	var out: Array = []
	for id in staff:
		if staff[id].team_id == team_id:
			out.append(staff[id])
	return out


func add_news(headline: String, body: String = "", kind: String = "general") -> void:
	news.append({"season": season, "round": round_index, "headline": headline, "body": body, "kind": kind})


func to_dict() -> Dictionary:
	var out := {
		"format_version": FORMAT_VERSION,
		"career_name": career_name,
		"seed": str(seed_value),
		"series_id": series_id,
		"season": season,
		"round_index": round_index,
		"player_team_id": player_team_id,
		"difficulty": difficulty,
		"sandbox": sandbox,
		"rules": rules.duplicate(true),
		"calendar": calendar.duplicate(true),
		"standings": standings.duplicate(true),
		"results": results.duplicate(true),
		"news": news.duplicate(true),
		"history": history.duplicate(true),
		"created_unix": created_unix,
		"rng": rng.to_dict(),
		"teams": {},
		"drivers": {},
		"staff": {},
	}
	for id in teams:
		out["teams"][id] = teams[id].to_dict()
	for id in drivers:
		out["drivers"][id] = drivers[id].to_dict()
	for id in staff:
		out["staff"][id] = staff[id].to_dict()
	return out


func load_dict(data: Dictionary) -> void:
	career_name = str(data.get("career_name", ""))
	seed_value = str(data.get("seed", "0")).to_int()
	series_id = str(data.get("series_id", ""))
	season = int(data.get("season", 2027))
	round_index = int(data.get("round_index", 0))
	player_team_id = str(data.get("player_team_id", ""))
	difficulty = str(data.get("difficulty", "standard"))
	sandbox = bool(data.get("sandbox", false))
	rules = data.get("rules", {}).duplicate(true)
	calendar = data.get("calendar", []).duplicate(true)
	standings = data.get("standings", {"drivers": {}, "teams": {}}).duplicate(true)
	results = data.get("results", []).duplicate(true)
	news = data.get("news", []).duplicate(true)
	history = data.get("history", []).duplicate(true)
	created_unix = int(data.get("created_unix", 0))
	rng = GameRng.new()
	rng.load_dict(data.get("rng", {}))
	teams.clear()
	drivers.clear()
	staff.clear()
	for id in data.get("teams", {}):
		var team := Team.new()
		team.load_dict(data["teams"][id])
		teams[id] = team
	for id in data.get("drivers", {}):
		var driver := Driver.new()
		driver.load_dict(data["drivers"][id])
		drivers[id] = driver
	for id in data.get("staff", {}):
		var member := Staff.new()
		member.load_dict(data["staff"][id])
		staff[id] = member
