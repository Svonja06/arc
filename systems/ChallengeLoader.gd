class_name ChallengeLoader
extends RefCounted

## Loads fixed challenge tracks and evaluates win conditions.


static func load_level(level_id: String) -> Dictionary:
	var level := ContentRegistry.get_level(level_id)
	if level.is_empty():
		return {}
	if not FeatureFlags.is_content_available(level):
		return {}
	return level.duplicate(true)


static func terrain_config(level: Dictionary) -> Dictionary:
	var terrain: Dictionary = level.get("terrain", {})
	return {
		"seed": int(terrain.get("seed", 1)),
		"length": float(terrain.get("length", 2800.0)),
		"base_y": float(terrain.get("base_y", 460.0)),
		"profile": str(terrain.get("profile", "gap_run")),
		"amplitude": float(terrain.get("amplitude", 80.0)),
	}


static func goal_progress(level: Dictionary, stats: Dictionary) -> Dictionary:
	var goal: Dictionary = level.get("goal", {})
	var gtype := str(goal.get("type", "distance"))
	var target := float(goal.get("value", 0.0))
	var current := 0.0
	var failed := false
	var complete := false
	match gtype:
		"distance":
			current = float(stats.get("distance", 0.0))
			complete = current >= target
		"flips":
			current = float(stats.get("flips", 0))
			complete = current >= target
		"arc":
			current = float(stats.get("arc_pickups", 0))
			complete = current >= target
		"time_trial":
			current = float(stats.get("distance", 0.0))
			var elapsed := float(stats.get("elapsed", 0.0))
			var limit := float(goal.get("time_limit", 60.0))
			complete = current >= target and elapsed <= limit
			failed = elapsed > limit and current < target
		"no_crash":
			current = float(stats.get("distance", 0.0))
			complete = current >= target and not bool(stats.get("crashed", false))
			failed = bool(stats.get("crashed", false))
		_:
			current = float(stats.get("distance", 0.0))
			complete = current >= target
	return {
		"type": gtype,
		"label": str(goal.get("label", gtype)),
		"current": current,
		"target": target,
		"complete": complete,
		"failed": failed,
		"ratio": 0.0 if target <= 0.0 else clampf(current / target, 0.0, 1.0),
	}
