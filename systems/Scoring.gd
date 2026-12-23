class_name Scoring
extends RefCounted

## Flip, landing, and Arc reward math. Kept pure for tests.


static func flip_reward(flip_count_in_air: int, combo: int) -> int:
	var base := 25 * maxi(flip_count_in_air, 1)
	var multiplier := maxi(combo, 1)
	return base * multiplier


static func crystal_value(kind: String) -> int:
	if kind == "arc_big":
		return 3
	return 1


static func distance_arc(distance_m: float) -> int:
	return int(floor(distance_m / 80.0))


static func landing_is_smooth(chassis_rotation: float, impact_speed: float) -> bool:
	var upright := absf(wrapf(chassis_rotation, -PI, PI)) < 0.62
	return upright and impact_speed < 780.0


static func landing_boost(speed: float, combo: int, boost_stat: float) -> float:
	var chain := 1.0 + 0.18 * float(maxi(combo, 1) - 1)
	return clampf(speed * 0.16 * maxf(boost_stat, 0.5) * chain, 42.0, 220.0)


static func landing_arc_bonus(combo: int) -> int:
	return 8 * maxi(combo, 1)


static func run_payout(distance_m: float, flips: int, crystals: int, already_awarded_distance: int) -> int:
	var dist_arc := distance_arc(distance_m)
	var extra_dist := maxi(dist_arc - already_awarded_distance, 0)
	return extra_dist + crystals + flips * 25
