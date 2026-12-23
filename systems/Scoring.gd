class_name Scoring
extends RefCounted

## Flip, landing, and Arc reward math. Kept pure for tests.


static func flip_reward(flip_count_in_air: int, combo: int) -> int:
	var base := 5 * maxi(flip_count_in_air, 1)
	var combo_bonus := maxi(combo - 1, 0) * 2
	return base + combo_bonus


static func crystal_value(kind: String) -> int:
	if kind == "fuel":
		return 0
	if kind == "arc_big":
		return 3
	return 1


static func distance_arc(distance_m: float) -> int:
	return int(floor(distance_m / 80.0))


static func landing_is_smooth(chassis_rotation: float, impact_speed: float) -> bool:
	var upright := absf(wrapf(chassis_rotation, -PI, PI)) < 0.55
	return upright and impact_speed < 520.0


static func landing_boost(speed: float) -> float:
	return clampf(speed * 0.12, 18.0, 90.0)


static func run_payout(distance_m: float, flips: int, crystals: int, already_awarded_distance: int) -> int:
	var dist_arc := distance_arc(distance_m)
	var extra_dist := maxi(dist_arc - already_awarded_distance, 0)
	return extra_dist + crystals + flips * 5
