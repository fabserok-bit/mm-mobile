extends RefCounted
## Race simulation. Pure logic, no screens: the race view calls step() and
## reads snapshot(); tests call run_to_end().
##
## Time moves in fixed ticks, so the same seed and the same player inputs
## always give the same race, whatever speed the race is watched at.
##
## Each car has a progress value in laps ("distance"). Every lap the car gets
## a target lap time from car, driver, tyres, fuel, driving mode and a little
## randomness. A faster car that catches a slower one is held behind it, and
## can only try to pass in the track's overtaking zones. Each failed attempt
## makes the next one more likely, so no car is stuck behind forever.

const GameRng := preload("res://src/core/util/game_rng.gd")
const Injuries := preload("res://src/core/sim/injuries.gd")

const TICK := 0.25  # seconds of race time per simulation step
const MIN_GAP_S := 0.35  # closest a car can follow before it must pass or wait
const START_SPACING := 0.0025  # grid spacing, in laps
const FUEL_START_KG := 60.0
const FUEL_S_PER_KG := 0.03

const COMPOUNDS := {
	"soft": {"pace": -0.9, "wear": 0.055, "letter": "S"},
	"medium": {"pace": 0.0, "wear": 0.036, "letter": "M"},
	"hard": {"pace": 0.7, "wear": 0.024, "letter": "H"},
}
const COMPOUND_ORDER := ["soft", "medium", "hard"]
const MODES := {
	"save": {"pace": 0.6, "wear": 0.75, "mistake": 0.5},
	"normal": {"pace": 0.0, "wear": 1.0, "mistake": 1.0},
	"push": {"pace": -0.45, "wear": 1.35, "mistake": 1.8},
}

var track := {}
var laps := 20
var time := 0.0
var cars: Array = []  # Array of Dictionary, one per car
var events: Array = []  # {time, lap, text, kind, driver_id}
var fastest_lap := {"driver_id": "", "time": 0.0, "lap": 0}
var leader_finished := false
var finished := false
var overtakes := 0
var player_team_id := ""
var rules := {}

var _rng: RefCounted
var _base_lap := 90.0
var _pit_loss := 21.0
var _wear_scale := 1.0
var _zones: Array = []
var _accum := 0.0
var _finish_order: Array = []
var _injury_rules := {}


## career: a Career; track_data: a track dictionary from ContentDB.
## options: {laps, seed, injury_rules}
func setup(career: RefCounted, track_data: Dictionary, options: Dictionary = {}) -> void:
	track = track_data
	rules = career.rules
	player_team_id = career.player_team_id
	laps = int(options.get("laps", 20))
	_rng = GameRng.new(int(options.get("seed", 1)))
	_injury_rules = options.get("injury_rules", {})
	var traits: Dictionary = track.get("traits", {})
	_base_lap = float(track.get("length_km", 5.0)) * 17.5
	_pit_loss = float(traits.get("pit_loss_s", 21.0))
	_zones = track.get("overtaking_zones", [])
	# A short race wears tyres faster so it still has real pit strategy.
	_wear_scale = maxf(1.0, float(track.get("laps", laps)) / laps * 0.6)

	var entries: Array = []
	for team_id in career.teams:
		var team = career.teams[team_id]
		var crew := _staff_skill(career, team_id, "pit_crew_chief")
		var engineer := _staff_skill(career, team_id, "race_engineer")
		for driver in career.team_drivers(team_id):
			if not driver.is_available():
				continue
			entries.append(_make_car(team, driver, crew, engineer))
	# Grid: a quick one-lap shoot-out with a little randomness.
	for car in entries:
		car["quali"] = car["base_lap"] + _rng.gaussian(0.0, 0.35)
	entries.sort_custom(func(a, b): return a["quali"] < b["quali"])
	for i in entries.size():
		var car: Dictionary = entries[i]
		car["grid"] = i + 1
		car["distance"] = -START_SPACING * (i + 1)
		car["start_compound"] = _choose_start_compound(i, entries.size())
		car["compound"] = car["start_compound"]
		car["compounds_used"] = [car["compound"]]
		car["lap_time"] = _next_lap_time(car) + 1.5 + i * 0.05  # standing start
		cars.append(car)
	_log("Lights out at %s!" % track.get("name", "the track"), "start", "")


## Advances the race by real_seconds * speed, in fixed ticks.
func step(seconds: float) -> void:
	_accum += seconds
	while _accum >= TICK and not finished:
		_accum -= TICK
		_tick()


func run_to_end(max_seconds: float = 20000.0) -> void:
	while not finished and time < max_seconds:
		_tick()


# --- Player controls -------------------------------------------------------

func set_mode(driver_id: String, mode: String) -> void:
	var car := car_for(driver_id)
	if not car.is_empty() and MODES.has(mode):
		car["mode"] = mode


## Ask the car to stop at the end of this lap. compound "" = let the engineer pick.
func request_pit(driver_id: String, compound: String = "") -> void:
	var car := car_for(driver_id)
	if not car.is_empty() and car["status"] == "running":
		car["pit_request"] = compound if compound != "" else "auto"


## Auto-strategist rule: pit when tyre life drops below this (0..1).
func set_pit_threshold(driver_id: String, threshold: float) -> void:
	var car := car_for(driver_id)
	if not car.is_empty():
		car["pit_threshold"] = clampf(threshold, 0.05, 0.9)


func car_for(driver_id: String) -> Dictionary:
	for car in cars:
		if car["driver_id"] == driver_id:
			return car
	return {}


# --- Reading the race ------------------------------------------------------

## Cars in running order with display info.
func standings() -> Array:
	var order := cars.duplicate()
	order.sort_custom(_position_less)
	return order


func leader_lap() -> int:
	var best := 0
	for car in cars:
		best = maxi(best, int(car["laps_done"]))
	return mini(best + 1, laps)


func gap_text(car: Dictionary, leader: Dictionary) -> String:
	if car == leader:
		return "Leader"
	if car["status"] == "dnf":
		return "Out"
	var lap_diff := int(leader["laps_done"]) - int(car["laps_done"])
	if car["status"] == "finished" and leader["status"] == "finished":
		if lap_diff > 0:
			return "+%d lap%s" % [lap_diff, "s" if lap_diff > 1 else ""]
		return "+%.1f" % (float(car["finish_time"]) - float(leader["finish_time"]))
	var gap_laps := float(leader["distance"]) - float(car["distance"])
	if gap_laps >= 1.0:
		var whole := int(gap_laps)
		return "+%d lap%s" % [whole, "s" if whole > 1 else ""]
	return "+%.1f" % (gap_laps * float(car["lap_time"]))


## Finishing order (driver ids) for the points table; DNFs are left out.
func classified_order() -> Array:
	var out: Array = []
	for car in standings():
		if car["status"] == "finished":
			out.append(car["driver_id"])
	return out


# --- Simulation ------------------------------------------------------------

func _tick() -> void:
	var order: Array = []
	for car in cars:
		if car["status"] == "running":
			order.append(car)
	order.sort_custom(func(a, b): return a["distance"] > b["distance"])
	var ahead: Dictionary = {}
	for car in order:
		var old_distance: float = car["distance"]
		var new_distance := old_distance + TICK / float(car["lap_time"])
		if not ahead.is_empty():
			new_distance = _apply_traffic(car, ahead, new_distance)
		car["distance"] = new_distance
		_check_line(car, old_distance, new_distance)
		if car["status"] == "running":
			ahead = car
	for car in cars:
		if car["status"] == "pit":
			car["pit_timer"] = float(car["pit_timer"]) - TICK
			if car["pit_timer"] <= 0.0:
				car["status"] = "running"
	time += TICK
	_check_finished()


func _apply_traffic(car: Dictionary, ahead: Dictionary, wanted: float) -> float:
	var min_gap := MIN_GAP_S / float(car["lap_time"])
	var limit := float(ahead["distance"]) - min_gap
	if wanted <= limit:
		return wanted
	if car["passing"] == ahead["driver_id"]:
		return wanted
	# Lapped cars let the leaders through.
	if int(ahead["laps_done"]) < int(car["laps_done"]):
		car["passing"] = ahead["driver_id"]
		return wanted
	var faster := float(car["lap_time"]) < float(ahead["lap_time"]) - 0.2
	var zone := _zone_at(wanted)
	if faster and zone >= 0:
		var key := "%d:%d:%s" % [int(floor(wanted)), zone, ahead["driver_id"]]
		if car["attempt_key"] != key:
			car["attempt_key"] = key
			if _rng.chance(_pass_chance(car, ahead)):
				car["passing"] = ahead["driver_id"]
				car["failed_attempts"] = 0
				overtakes += 1
				_log("%s passes %s" % [car["short_name"], ahead["short_name"]], "overtake", car["driver_id"])
				return wanted
			car["failed_attempts"] = int(car["failed_attempts"]) + 1
	return maxf(float(car["distance"]), limit)


func _pass_chance(car: Dictionary, ahead: Dictionary) -> float:
	var delta := float(ahead["lap_time"]) - float(car["lap_time"])
	var overtaking := float(track.get("traits", {}).get("overtaking", 0.5))
	var chance := 0.02 + delta * 0.18 + overtaking * 0.15
	chance += (float(car["aggression"]) - 50.0) / 300.0
	chance += int(car["failed_attempts"]) * 0.06
	return clampf(chance, 0.03, 0.8)


func _zone_at(distance: float) -> int:
	var fraction := fposmod(distance, 1.0)
	for i in _zones.size():
		var zone: Array = _zones[i]
		if fraction >= float(zone[0]) and fraction <= float(zone[1]):
			return i
	return -1


func _check_line(car: Dictionary, old_distance: float, new_distance: float) -> void:
	var old_lap := int(floor(old_distance))
	var new_lap := int(floor(new_distance))
	if new_lap <= old_lap:
		return
	var cross_time := time + TICK * (float(new_lap) - old_distance) / (new_distance - old_distance)
	if new_lap == 0:
		car["lap_start"] = cross_time  # crossed the start line from the grid
		return
	var lap_time := cross_time - float(car["lap_start"])
	car["lap_start"] = cross_time
	car["laps_done"] = new_lap
	car["last_lap"] = lap_time
	car["passing"] = ""
	if fastest_lap["driver_id"] == "" or lap_time < float(fastest_lap["time"]):
		fastest_lap = {"driver_id": car["driver_id"], "time": lap_time, "lap": new_lap}
		if new_lap > 1:
			_log("%s sets the fastest lap, %s" % [car["short_name"], format_time(lap_time)], "fastest", car["driver_id"])
	if float(car["best_lap"]) <= 0.0 or lap_time < float(car["best_lap"]):
		car["best_lap"] = lap_time
	if new_lap >= laps or leader_finished:
		car["status"] = "finished"
		car["finish_time"] = cross_time
		if not leader_finished:
			leader_finished = true
			_log("%s wins the race!" % car["full_name"], "finish", car["driver_id"])
		_finish_order.append(car["driver_id"])
		return
	_end_of_lap(car)


## Tyres, fuel, failures and the pit decision, once per lap.
func _end_of_lap(car: Dictionary) -> void:
	var mode: Dictionary = MODES[car["mode"]]
	var compound: Dictionary = COMPOUNDS[car["compound"]]
	var wear := float(compound["wear"]) * _wear_scale
	wear *= 0.5 + float(track.get("traits", {}).get("tyre_wear", 0.5))
	wear *= 1.25 - float(car["tyre_care"]) / 200.0
	wear *= float(mode["wear"])
	car["tyre_life"] = maxf(0.0, float(car["tyre_life"]) - wear)
	car["fuel"] = maxf(0.0, float(car["fuel"]) - FUEL_START_KG / laps)
	car["stint_laps"] = int(car["stint_laps"]) + 1

	if _rng.chance(float(car["failure_chance"])):
		_retire(car, "%s retires with a %s failure" % [car["short_name"], _rng.pick(["engine", "gearbox", "hydraulics", "brake"])], false)
		return
	var crash_chance := 0.0015 * float(mode["mistake"]) * (0.6 + float(car["aggression"]) / 100.0)
	if _rng.chance(crash_chance):
		_retire(car, "%s crashes out!" % car["full_name"], true)
		return

	var laps_left := laps - int(car["laps_done"])
	if _wants_pit(car, laps_left):
		_pit(car, laps_left)
	car["lap_time"] = _next_lap_time(car)


func _wants_pit(car: Dictionary, laps_left: int) -> bool:
	if laps_left <= 0:
		return false
	if car["pit_request"] != "":
		return true
	var must_change: bool = int(rules.get("mandatory_dry_compounds", 1)) > car["compounds_used"].size()
	if must_change and laps_left <= 2:
		return true
	if float(car["tyre_life"]) < float(car["pit_threshold"]):
		# Not worth stopping for the last lap or two unless the tyres are gone.
		return laps_left > 2 or float(car["tyre_life"]) < 0.08 or must_change
	return false


func _pit(car: Dictionary, laps_left: int) -> void:
	var request: String = car["pit_request"]
	var compound := request if COMPOUNDS.has(request) else _choose_compound(car, laps_left)
	var stationary := 2.3 + (100.0 - float(car["crew"])) / 100.0 * 1.6 + absf(_rng.gaussian(0.0, 0.25))
	if _rng.chance(0.015 + (100.0 - float(car["crew"])) / 2000.0):
		stationary += _rng.range_float(2.0, 6.0)
		_log("Slow stop for %s!" % car["short_name"], "pit", car["driver_id"])
	car["status"] = "pit"
	car["pit_timer"] = _pit_loss + stationary
	car["pit_stops"] = int(car["pit_stops"]) + 1
	car["compound"] = compound
	car["tyre_life"] = 1.0
	car["stint_laps"] = 0
	car["pit_request"] = ""
	if not car["compounds_used"].has(compound):
		car["compounds_used"].append(compound)
	_log("%s pits for %s tyres (%.1f s stop)" % [car["short_name"], compound, stationary], "pit", car["driver_id"])


## The engineer picks the quickest tyre that lasts to the end, or the
## longest-lasting one if none does. A better engineer judges wear better.
func _choose_compound(car: Dictionary, laps_left: int) -> String:
	var must_change: bool = int(rules.get("mandatory_dry_compounds", 1)) > car["compounds_used"].size()
	var error := (100.0 - float(car["engineer"])) / 100.0 * 0.3
	var best := ""
	for name in COMPOUND_ORDER:
		if must_change and car["compounds_used"].has(name):
			continue
		var per_lap: float = _wear_per_lap(car, name) * (1.0 + _rng.range_float(-error, error))
		var lasts := (1.0 - float(car["pit_threshold"])) / maxf(per_lap, 0.001)
		if lasts >= laps_left:
			return name
		best = name
	return best if best != "" else "hard"


func _wear_per_lap(car: Dictionary, compound_name: String) -> float:
	var wear := float(COMPOUNDS[compound_name]["wear"]) * _wear_scale
	wear *= 0.5 + float(track.get("traits", {}).get("tyre_wear", 0.5))
	wear *= 1.25 - float(car["tyre_care"]) / 200.0
	return wear * float(MODES[car["mode"]]["wear"])


func _choose_start_compound(grid_index: int, grid_size: int) -> String:
	# Front runners start on softs for track position; the back gambles on hards.
	if grid_index < grid_size * 0.35:
		return "soft" if _rng.chance(0.7) else "medium"
	if grid_index < grid_size * 0.7:
		return "medium" if _rng.chance(0.6) else "soft"
	return "hard" if _rng.chance(0.5) else "medium"


func _next_lap_time(car: Dictionary) -> float:
	var compound: Dictionary = COMPOUNDS[car["compound"]]
	var life := float(car["tyre_life"])
	var lap := float(car["base_lap"])
	lap += float(compound["pace"])
	lap += pow(1.0 - life, 2.0) * 4.0
	if life < 0.1:
		lap += 3.0  # the tyres have fallen off the cliff
	lap += float(car["fuel"]) * FUEL_S_PER_KG
	lap += float(MODES[car["mode"]]["pace"])
	lap += _rng.gaussian(0.0, float(car["spread"]))
	if _rng.chance(0.03 * float(MODES[car["mode"]]["mistake"])):
		lap += _rng.range_float(0.8, 3.0)  # a small mistake
	return lap


func _retire(car: Dictionary, text: String, crashed: bool) -> void:
	car["status"] = "dnf"
	_log(text, "dnf", car["driver_id"])
	if crashed and not _injury_rules.is_empty():
		var tier := Injuries.roll(_rng, _injury_rules, true)
		if not tier.is_empty():
			car["injury_tier"] = tier.get("id", "")
			_log("%s is checked by the medical team" % car["short_name"], "injury", car["driver_id"])


func _check_finished() -> void:
	for car in cars:
		if car["status"] == "running" or car["status"] == "pit":
			return
	if not finished:
		finished = true
		_log("Chequered flag. Race over.", "end", "")


func _make_car(team: RefCounted, driver: RefCounted, crew: int, engineer: int) -> Dictionary:
	var traits: Dictionary = track.get("traits", {})
	var straight := float(traits.get("straight", 0.5))
	var cornering := float(traits.get("cornering", 0.5))
	var braking := float(traits.get("braking", 0.5))
	var weights := {
		"engine": straight * 1.2, "gearbox": straight * 0.6,
		"front_wing": cornering, "rear_wing": cornering * 0.8, "suspension": cornering * 0.7,
		"brakes": braking,
	}
	var total := 0.0
	var weight_sum := 0.0
	var failure := 0.0
	for slot in team.car:
		var part: Dictionary = team.car[slot]
		var w := float(weights.get(slot, 0.5))
		total += float(part.get("performance", 50.0)) * w
		weight_sum += w
		failure += (100.0 - float(part.get("reliability", 90.0))) / 100.0 * 0.0012
	var car_score := total / maxf(weight_sum, 0.001)
	var pace := float(driver.stat("pace"))
	var base := _base_lap * (1.0 + (75.0 - car_score) / 100.0 * 0.05 + (75.0 - pace) / 100.0 * 0.035)
	base += _rng.gaussian(0.0, 0.3)  # race-day form: setup, track feel, luck
	return {
		"driver_id": driver.id,
		"team_id": team.id,
		"full_name": driver.full_name(),
		"short_name": driver.last_name,
		"code": driver.last_name.substr(0, 3).to_upper(),
		"color": team.color_primary,
		"is_player": team.id == player_team_id,
		"base_lap": base,
		"spread": 0.15 + (100.0 - float(driver.stat("consistency"))) / 100.0 * 0.5,
		"tyre_care": driver.stat("tyre_care"),
		"aggression": driver.stat("aggression"),
		"failure_chance": failure,
		"crew": crew,
		"engineer": engineer,
		"distance": 0.0,
		"lap_time": base,
		"lap_start": 0.0,
		"laps_done": 0,
		"last_lap": 0.0,
		"best_lap": 0.0,
		"status": "running",
		"mode": "normal",
		"compound": "medium",
		"compounds_used": [],
		"tyre_life": 1.0,
		"fuel": FUEL_START_KG,
		"stint_laps": 0,
		"pit_stops": 0,
		"pit_timer": 0.0,
		"pit_request": "",
		"pit_threshold": 0.30,
		"passing": "",
		"attempt_key": "",
		"failed_attempts": 0,
		"finish_time": 0.0,
		"grid": 0,
		"injury_tier": "",
	}


static func _staff_skill(career: RefCounted, team_id: String, role: String) -> int:
	for member in career.team_staff(team_id):
		if member.role == role:
			return member.skill
	return 40


func _position_less(a: Dictionary, b: Dictionary) -> bool:
	var rank_a := _status_rank(a)
	var rank_b := _status_rank(b)
	if rank_a != rank_b:
		return rank_a < rank_b
	if a["status"] == "finished":
		if a["laps_done"] != b["laps_done"]:
			return a["laps_done"] > b["laps_done"]
		return a["finish_time"] < b["finish_time"]
	if a["status"] == "dnf":
		return a["laps_done"] > b["laps_done"]
	return a["distance"] > b["distance"]


static func _status_rank(car: Dictionary) -> int:
	match car["status"]:
		"finished":
			return 0
		"dnf":
			return 2
	return 1


func _log(text: String, kind: String, driver_id: String) -> void:
	events.append({"time": time, "lap": leader_lap() if not cars.is_empty() else 0, "text": text, "kind": kind, "driver_id": driver_id})


static func format_time(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	return "%d:%06.3f" % [minutes, seconds - minutes * 60]
