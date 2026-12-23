class_name LocalLeaderboardProvider
extends RefCounted

## Offline highscore board. Online providers can replace this later.

func submit_score(save_data: Dictionary, entry: Dictionary) -> Dictionary:
	var scores: Array = save_data.get("highscores", [])
	scores.append(entry.duplicate(true))
	scores.sort_custom(func(a, b): return float(a.get("distance", 0.0)) > float(b.get("distance", 0.0)))
	if scores.size() > 10:
		scores.resize(10)
	save_data["highscores"] = scores
	return save_data


func get_scores(save_data: Dictionary) -> Array:
	var scores: Array = save_data.get("highscores", [])
	return scores.duplicate(true)
