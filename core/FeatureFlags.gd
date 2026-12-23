extends Node

## Reads content/feature_flags.json and per-item enabled / early_access_gate fields.

var flags: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	if ContentRegistry.feature_flags_data.is_empty():
		ContentRegistry.load_all()
	flags = ContentRegistry.feature_flags_data.get("flags", {}).duplicate(true)


func is_enabled(flag_name: String, default_value: bool = false) -> bool:
	if flags.is_empty():
		reload()
	if flags.has(flag_name):
		return bool(flags[flag_name])
	return default_value


func is_content_available(item: Dictionary) -> bool:
	if item.has("enabled") and not bool(item.get("enabled", true)):
		var gate := str(item.get("early_access_gate", ""))
		if gate.is_empty():
			return false
		return is_enabled(gate, false)
	var gate_name := str(item.get("early_access_gate", ""))
	if not gate_name.is_empty() and not is_enabled(gate_name, false):
		return false
	return true


func available_vehicles() -> Array:
	var result: Array = []
	for vehicle in ContentRegistry.vehicles:
		if is_content_available(vehicle):
			result.append(vehicle)
	return result


func available_levels() -> Array:
	if not is_enabled("challenge_levels", true):
		return []
	var result: Array = []
	for level in ContentRegistry.levels:
		if is_content_available(level):
			result.append(level)
	return result


func available_customization_list(kind: String) -> Array:
	var result: Array = []
	for item in ContentRegistry.customization.get(kind, []):
		if is_content_available(item):
			result.append(item)
	return result
