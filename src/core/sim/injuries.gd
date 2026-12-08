extends RefCounted
## Injury rolls. Tiers come from data/rules/injuries.json:
## light (rare), serious (much rarer, misses races), career_ending (rarest).


## Returns the injury tier dictionary that happened, or {} for none.
## crashed: true if the driver crashed this weekend (raises the chance).
static func roll(rng: RefCounted, injury_rules: Dictionary, crashed: bool = false) -> Dictionary:
	var mult := float(injury_rules.get("crash_multiplier", 1.0)) if crashed else 1.0
	var roll_value: float = rng.next_float()
	var threshold := 0.0
	# Check the rarest tier first so the tiers never overlap.
	var tiers: Array = injury_rules.get("tiers", []).duplicate()
	tiers.reverse()
	for tier in tiers:
		threshold += float(tier.get("chance", 0.0)) * mult
		if roll_value < threshold:
			return tier
	return {}


## Applies an injury tier to a driver and returns a news headline ("" if none).
static func apply(rng: RefCounted, driver: RefCounted, tier: Dictionary) -> String:
	if tier.is_empty():
		return ""
	var out_range: Array = tier.get("races_out", [0, 0])
	var pen_range: Array = tier.get("penalty_races", [0, 0])
	var races_out: int = rng.range_int(int(out_range[0]), int(out_range[1]))
	driver.injury = {
		"tier": tier.get("id", ""),
		"races_out": races_out,
		"stat_penalty": int(tier.get("stat_penalty", 0)),
		"penalty_races": races_out + rng.range_int(int(pen_range[0]), int(pen_range[1])),
	}
	if tier.get("id", "") == "career_ending":
		driver.retired = true
	if not bool(tier.get("makes_news", false)):
		return ""
	if driver.retired:
		return "%s forced to retire after a career-ending injury" % driver.full_name()
	return "%s ruled out for %d races with injury" % [driver.full_name(), races_out]
