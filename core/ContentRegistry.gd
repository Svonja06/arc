extends Node

## Loads and validates data-driven JSON from content/.

signal content_loaded

var vehicles: Array = []
var upgrades: Dictionary = {}
var levels: Array = []
var customization: Dictionary = {}
var feature_flags_data: Dictionary = {}
var loaded: bool = false
var validation_errors: PackedStringArray = PackedStringArray()


func _ready() -> void:
	load_all()


func load_all() -> bool:
	validation_errors = PackedStringArray()
	ServiceInterfaces.ensure_local_providers()
	var provider := ServiceInterfaces.content_provider
	var vehicles_doc := provider.load_json("vehicles.json")
	var upgrades_doc := provider.load_json("upgrades.json")
	var levels_doc := provider.load_json("levels.json")
	var customization_doc := provider.load_json("customization.json")
	feature_flags_data = provider.load_json("feature_flags.json")

	vehicles = vehicles_doc.get("vehicles", [])
	upgrades = upgrades_doc
	levels = levels_doc.get("levels", [])
	customization = customization_doc

	_validate_vehicles()
	_validate_upgrades()
	_validate_levels()
	_validate_customization()
	_validate_flags()

	loaded = validation_errors.is_empty()
	if loaded:
		content_loaded.emit()
	else:
		for err in validation_errors:
			push_error(err)
	return loaded


func get_vehicle(vehicle_id: String) -> Dictionary:
	for vehicle in vehicles:
		if str(vehicle.get("id", "")) == vehicle_id:
			return vehicle
	return {}


func get_level(level_id: String) -> Dictionary:
	for level in levels:
		if str(level.get("id", "")) == level_id:
			return level
	return {}


func get_upgrade_category(category_id: String) -> Dictionary:
	for category in upgrades.get("categories", []):
		if str(category.get("id", "")) == category_id:
			return category
	return {}


func get_upgrade_level_data(category_id: String, level: int) -> Dictionary:
	var category := get_upgrade_category(category_id)
	for entry in category.get("levels", []):
		if int(entry.get("level", 0)) == level:
			return entry
	return {}


func starter_vehicle_id() -> String:
	for vehicle in vehicles:
		if int(vehicle.get("unlock_cost", 0)) == 0 and bool(vehicle.get("enabled", true)):
			return str(vehicle.get("id", "starter_dirt_bike"))
	return "starter_dirt_bike"


func _validate_vehicles() -> void:
	if vehicles.size() < 4:
		validation_errors.append("vehicles.json must define at least 4 vehicles")
	var bikes := 0
	var cars := 0
	var ids := {}
	for vehicle in vehicles:
		var vid := str(vehicle.get("id", ""))
		if vid.is_empty():
			validation_errors.append("Vehicle missing id")
			continue
		if ids.has(vid):
			validation_errors.append("Duplicate vehicle id: %s" % vid)
		ids[vid] = true
		if not vehicle.has("physics") or typeof(vehicle["physics"]) != TYPE_DICTIONARY:
			validation_errors.append("Vehicle %s missing physics" % vid)
		if not vehicle.has("geometry"):
			validation_errors.append("Vehicle %s missing geometry" % vid)
		var physics: Dictionary = vehicle.get("physics", {})
		if physics.has("fuel_capacity") or physics.has("fuel_drain"):
			validation_errors.append("Vehicle %s still defines fuel stats" % vid)
		var vtype := str(vehicle.get("type", ""))
		if vtype == "bike":
			bikes += 1
		elif vtype == "car":
			cars += 1
		else:
			validation_errors.append("Vehicle %s has invalid type" % vid)
	if bikes < 2 or cars < 2:
		validation_errors.append("Need at least 2 bikes and 2 cars")


func _validate_upgrades() -> void:
	var categories: Array = upgrades.get("categories", [])
	var required := ["engine", "suspension", "grip", "air_spin", "landing_boost"]
	var found := {}
	for category in categories:
		found[str(category.get("id", ""))] = true
		var levels_arr: Array = category.get("levels", [])
		if levels_arr.size() != 5:
			validation_errors.append("Upgrade %s must have levels 1-5" % category.get("id", "?"))
	for req in required:
		if not found.has(req):
			validation_errors.append("Missing upgrade category: %s" % req)
	if found.has("fuel") or found.has("air_control") or found.has("tires"):
		validation_errors.append("Legacy fuel/tires/air_control upgrade categories must be removed")


func _validate_levels() -> void:
	if levels.size() < 5:
		validation_errors.append("levels.json must define at least 5 challenge levels")
	var gated := 0
	for level in levels:
		if str(level.get("id", "")).is_empty():
			validation_errors.append("Level missing id")
		if not level.has("goal") or not level.has("terrain"):
			validation_errors.append("Level %s missing goal or terrain" % level.get("id", "?"))
		var profile := str(level.get("terrain", {}).get("profile", ""))
		if profile in ["rolling", "valleys", "ramps", "jumps", ""]:
			validation_errors.append("Level %s must use a parkour profile" % level.get("id", "?"))
		if level.has("early_access_gate") or not bool(level.get("enabled", true)):
			gated += 1
	if gated < 1:
		validation_errors.append("Need at least one gated upcoming level")


func _validate_customization() -> void:
	for key in ["paint", "glow", "rims"]:
		if not customization.has(key) or typeof(customization[key]) != TYPE_ARRAY:
			validation_errors.append("customization.json missing %s" % key)
		elif customization[key].is_empty():
			validation_errors.append("customization.json %s is empty" % key)


func _validate_flags() -> void:
	if not feature_flags_data.has("flags"):
		validation_errors.append("feature_flags.json missing flags object")
