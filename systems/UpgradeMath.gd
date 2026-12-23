class_name UpgradeMath
extends RefCounted

## Deterministic upgrade application. Levels are 1-5.


static func apply_upgrades(base_physics: Dictionary, vehicle_id: String, upgrade_levels: Dictionary) -> Dictionary:
	var result := base_physics.duplicate(true)
	for category_id in ["engine", "suspension", "tires", "fuel", "air_control"]:
		var level := int(upgrade_levels.get(category_id, 1))
		level = clampi(level, 1, 5)
		var level_data := ContentRegistry.get_upgrade_level_data(category_id, level)
		var multipliers: Dictionary = level_data.get("multipliers", {})
		for stat_key in multipliers.keys():
			if result.has(stat_key):
				result[stat_key] = float(result[stat_key]) * float(multipliers[stat_key])
	result["vehicle_id"] = vehicle_id
	return result


static func upgrade_levels_for(vehicle_id: String) -> Dictionary:
	return {
		"engine": SaveManager.get_upgrade_level(vehicle_id, "engine"),
		"suspension": SaveManager.get_upgrade_level(vehicle_id, "suspension"),
		"tires": SaveManager.get_upgrade_level(vehicle_id, "tires"),
		"fuel": SaveManager.get_upgrade_level(vehicle_id, "fuel"),
		"air_control": SaveManager.get_upgrade_level(vehicle_id, "air_control"),
	}


static func preview_stat(base_value: float, category_id: String, level: int, stat_key: String) -> float:
	var level_data := ContentRegistry.get_upgrade_level_data(category_id, clampi(level, 1, 5))
	var multipliers: Dictionary = level_data.get("multipliers", {})
	if multipliers.has(stat_key):
		return base_value * float(multipliers[stat_key])
	return base_value
