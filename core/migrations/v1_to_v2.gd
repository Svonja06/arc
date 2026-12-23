class_name MigrationV1ToV2
extends RefCounted

## Adds customization, settings, challenge progress, and selected vehicle.


static func migrate(data: Dictionary) -> Dictionary:
	var next := data.duplicate(true)
	next["schema_version"] = 2
	if not next.has("customization") or typeof(next["customization"]) != TYPE_DICTIONARY:
		next["customization"] = {
			"paint": "stock",
			"glow": "cyan",
			"rim": "spoke",
			"unlocked_paint": ["stock"],
			"unlocked_glow": ["cyan"],
			"unlocked_rims": ["spoke"],
		}
	if not next.has("settings") or typeof(next["settings"]) != TYPE_DICTIONARY:
		next["settings"] = {
			"audio_enabled": true,
			"touch_controls": true,
		}
	if not next.has("challenge_progress") or typeof(next["challenge_progress"]) != TYPE_DICTIONARY:
		next["challenge_progress"] = {}
	if not next.has("selected_vehicle") or str(next.get("selected_vehicle", "")).is_empty():
		var unlocked: Array = next.get("unlocked_vehicles", ["starter_dirt_bike"])
		next["selected_vehicle"] = str(unlocked[0]) if unlocked.size() > 0 else "starter_dirt_bike"
	if not next.has("best_distance"):
		next["best_distance"] = 0.0
	return next
