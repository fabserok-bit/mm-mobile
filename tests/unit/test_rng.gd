extends "res://tests/test_case.gd"

const GameRng := preload("res://src/core/util/game_rng.gd")


func test_same_seed_same_numbers() -> void:
	var a := GameRng.new(12345)
	var b := GameRng.new(12345)
	for i in 100:
		assert_eq(a.next_float(), b.next_float())


func test_different_seed_different_numbers() -> void:
	var a := GameRng.new(1)
	var b := GameRng.new(2)
	var same := 0
	for i in 20:
		if a.next_float() == b.next_float():
			same += 1
	assert_true(same < 20)


func test_state_survives_json_round_trip() -> void:
	var a := GameRng.new(987654321987)
	for i in 37:
		a.next_float()
	var text := JSON.stringify(a.to_dict())
	var b := GameRng.new()
	b.load_dict(JSON.parse_string(text))
	for i in 50:
		assert_eq(b.next_float(), a.next_float(), "draw %d after reload" % i)


func test_fork_is_deterministic() -> void:
	var a: RefCounted = GameRng.new(7).fork(3)
	var b: RefCounted = GameRng.new(7).fork(3)
	assert_eq(a.next_float(), b.next_float())
