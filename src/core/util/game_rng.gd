extends RefCounted
## Deterministic random numbers: the same seed and the same calls give the
## same results, which makes races replayable and testable.
## Seed and state are stored as strings because JSON loses 64-bit precision.

var seed_value := 0
var _rng := RandomNumberGenerator.new()


func _init(p_seed: int = 0) -> void:
	reseed(p_seed)


func reseed(p_seed: int) -> void:
	seed_value = p_seed
	_rng.seed = p_seed


func next_float() -> float:
	return _rng.randf()


func range_float(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


func range_int(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


func gaussian(mean: float = 0.0, deviation: float = 1.0) -> float:
	return _rng.randfn(mean, deviation)


func chance(probability: float) -> bool:
	return _rng.randf() < probability


func pick(items: Array) -> Variant:
	if items.is_empty():
		return null
	return items[_rng.randi_range(0, items.size() - 1)]


## A child generator with its own stream, e.g. one per race.
func fork(salt: int) -> RefCounted:
	var child: RefCounted = get_script().new(hash([seed_value, salt]))
	return child


func to_dict() -> Dictionary:
	return {"seed": str(seed_value), "state": str(_rng.state)}


func load_dict(data: Dictionary) -> void:
	reseed(str(data.get("seed", "0")).to_int())
	_rng.state = str(data.get("state", "0")).to_int()
