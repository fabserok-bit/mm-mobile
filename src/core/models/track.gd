extends "res://src/core/models/model.gd"
## A circuit. Layout points are normalised to 0..1 and drawn by the race view.

var id := ""
var name := ""
var location := ""
var kind := "permanent"
var length_km := 5.0
var laps := 50
## {straight, cornering, braking, tyre_wear, overtaking, rain_chance} 0..1, plus pit_loss_s.
var traits := {}
## Fractions of the lap where overtaking is easier: [[start, end], ...].
var overtaking_zones: Array = []
var layout: Array = []


func trait_value(key: String, fallback: float = 0.5) -> float:
	return float(traits.get(key, fallback))
