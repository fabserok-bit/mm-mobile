extends "res://src/core/models/model.gd"
## A racing team. Drivers point to their team through their contract,
## so the team does not keep its own driver list.

var id := ""
var name := ""
var short_name := ""
var series_id := ""
var color_primary := "#888888"
var color_secondary := "#FFFFFF"
var tier := 3
var blurb := ""
var budget := 0
var reputation := 50
## Facility levels, 1 to 5: {design, factory, simulator}.
var hq := {}
## One part per slot: {engine: {...}, gearbox: {...}, ...}.
var car := {}
## AI personality: {risk 0..1, focus "engine"/"aero"/"balanced"}.
var ai := {}
var is_player := false
var sponsor_deals: Array = []


func facility(key: String) -> int:
	return int(hq.get(key, 1))


func part(slot: String) -> Dictionary:
	return car.get(slot, {})


## Average part performance, 0 to 100.
func car_rating() -> float:
	if car.is_empty():
		return 0.0
	var total := 0.0
	for slot in car:
		total += float(car[slot].get("performance", 0.0))
	return total / car.size()
