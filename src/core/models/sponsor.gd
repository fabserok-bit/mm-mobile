extends "res://src/core/models/model.gd"
## A sponsor offer. Objective types: finish_position, both_cars_finish, beat_rival, podium.

var id := ""
var name := ""
var tier := 1
var payment_per_race := 0
var bonus_per_race := 0
var penalty_per_race := 0
var objective := {}
var min_reputation := 0
var duration_seasons := 1
