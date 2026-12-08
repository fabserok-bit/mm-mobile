extends RefCounted
## Championship points.
##
## finishing_order: driver ids of classified finishers, winner first.
## Drivers who did not finish are simply left out.
## rules: {points: [25, 18, ...], fastest_lap_point, fastest_lap_requires_top_n}


static func award(finishing_order: Array, fastest_lap_driver: String, rules: Dictionary) -> Dictionary:
	var table: Array = rules.get("points", [])
	var awarded := {}
	for i in finishing_order.size():
		var pts := int(table[i]) if i < table.size() else 0
		awarded[finishing_order[i]] = pts
	var bonus := int(rules.get("fastest_lap_point", 0))
	if bonus > 0 and fastest_lap_driver != "":
		var position := finishing_order.find(fastest_lap_driver)
		var limit := int(rules.get("fastest_lap_requires_top_n", 0))
		if position >= 0 and (limit <= 0 or position < limit):
			awarded[fastest_lap_driver] = int(awarded.get(fastest_lap_driver, 0)) + bonus
	return awarded


## Adds one race to the career's standings and results.
static func apply_race(career: RefCounted, round_number: int, track_id: String,
		finishing_order: Array, fastest_lap_driver: String) -> Dictionary:
	var awarded := award(finishing_order, fastest_lap_driver, career.rules)
	for driver_id in awarded:
		var driver = career.drivers.get(driver_id)
		var pts: int = awarded[driver_id]
		career.standings["drivers"][driver_id] = int(career.standings["drivers"].get(driver_id, 0)) + pts
		if driver != null and driver.team_id() != "":
			var team_id: String = driver.team_id()
			career.standings["teams"][team_id] = int(career.standings["teams"].get(team_id, 0)) + pts
	career.results.append({
		"season": career.season, "round": round_number, "track_id": track_id,
		"order": finishing_order.duplicate(), "fastest_lap": fastest_lap_driver, "points": awarded,
	})
	return awarded


## Driver standings sorted by points, then by count-back of best finishes.
static func sorted_drivers(career: RefCounted) -> Array:
	var finishes := {}  # driver -> Array of finishing positions this season
	for result in career.results:
		if int(result.get("season", 0)) != career.season:
			continue
		var order: Array = result.get("order", [])
		for i in order.size():
			if not finishes.has(order[i]):
				finishes[order[i]] = []
			finishes[order[i]].append(i)
	var ids: Array = career.standings["drivers"].keys()
	var pts: Dictionary = career.standings["drivers"]
	ids.sort_custom(func(a, b):
		var pa := int(pts.get(a, 0))
		var pb := int(pts.get(b, 0))
		if pa != pb:
			return pa > pb
		var fa: Array = finishes.get(a, [])
		var fb: Array = finishes.get(b, [])
		fa.sort()
		fb.sort()
		for i in mini(fa.size(), fb.size()):
			if fa[i] != fb[i]:
				return fa[i] < fb[i]
		if fa.size() != fb.size():
			return fa.size() > fb.size()
		return str(a) < str(b))
	return ids
