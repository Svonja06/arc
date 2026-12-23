extends Node

## Versioned local JSON saves with backup + safe defaults.

signal save_changed

const CURRENT_VERSION := 3
const UPGRADE_KEYS := ["engine", "suspension", "grip", "air_spin", "landing_boost"]

var data: Dictionary = {}
var loaded: bool = false


func _ready() -> void:
	load_save()


func default_upgrade_block() -> Dictionary:
	return {
		"engine": 1,
		"suspension": 1,
		"grip": 1,
		"air_spin": 1,
		"landing_boost": 1,
	}


func default_save() -> Dictionary:
	var starter := "starter_dirt_bike"
	if ContentRegistry.loaded:
		starter = ContentRegistry.starter_vehicle_id()
	return {
		"schema_version": CURRENT_VERSION,
		"arc": 0,
		"unlocked_vehicles": [starter],
		"selected_vehicle": starter,
		"upgrades": {
			starter: default_upgrade_block(),
		},
		"highscores": [],
		"best_distance": 0.0,
		"customization": {
			"paint": "stock",
			"glow": "cyan",
			"rim": "spoke",
			"unlocked_paint": ["stock"],
			"unlocked_glow": ["cyan"],
			"unlocked_rims": ["spoke"],
		},
		"settings": {
			"audio_enabled": true,
		},
		"challenge_progress": {},
	}


func load_save() -> Dictionary:
	ServiceInterfaces.ensure_local_providers()
	var storage := ServiceInterfaces.save_storage
	if not storage.save_exists():
		data = default_save()
		storage.write_save(data)
		loaded = true
		return data

	var raw := storage.read_save()
	if raw.is_empty():
		push_warning("Save file unreadable; using defaults")
		data = default_save()
		loaded = true
		return data

	var version := int(raw.get("schema_version", 1))
	if version < CURRENT_VERSION:
		storage.write_backup_from_current()
		raw = MigrationPipeline.migrate_to_current(raw)

	data = _apply_defaults(raw)
	storage.write_save(data)
	loaded = true
	save_changed.emit()
	return data


func persist() -> void:
	ServiceInterfaces.ensure_local_providers()
	data = _apply_defaults(data)
	ServiceInterfaces.save_storage.write_save(data)
	save_changed.emit()


func get_arc() -> int:
	return int(data.get("arc", 0))


func add_arc(amount: int) -> void:
	data["arc"] = max(0, get_arc() + amount)
	persist()


func spend_arc(amount: int) -> bool:
	if amount <= 0:
		return true
	if get_arc() < amount:
		return false
	data["arc"] = get_arc() - amount
	persist()
	return true


func is_vehicle_unlocked(vehicle_id: String) -> bool:
	return vehicle_id in data.get("unlocked_vehicles", [])


func unlock_vehicle(vehicle_id: String) -> bool:
	if is_vehicle_unlocked(vehicle_id):
		return true
	var vehicle := ContentRegistry.get_vehicle(vehicle_id)
	if vehicle.is_empty():
		return false
	var cost := int(vehicle.get("unlock_cost", 0))
	if not spend_arc(cost):
		return false
	var unlocked: Array = data.get("unlocked_vehicles", [])
	unlocked.append(vehicle_id)
	data["unlocked_vehicles"] = unlocked
	_ensure_upgrade_block(vehicle_id)
	persist()
	return true


func selected_vehicle_id() -> String:
	return str(data.get("selected_vehicle", ContentRegistry.starter_vehicle_id()))


func select_vehicle(vehicle_id: String) -> bool:
	if not is_vehicle_unlocked(vehicle_id):
		return false
	data["selected_vehicle"] = vehicle_id
	persist()
	return true


func get_upgrade_level(vehicle_id: String, category: String) -> int:
	_ensure_upgrade_block(vehicle_id)
	return int(data["upgrades"][vehicle_id].get(category, 1))


func buy_upgrade(vehicle_id: String, category: String) -> bool:
	_ensure_upgrade_block(vehicle_id)
	var current := get_upgrade_level(vehicle_id, category)
	if current >= 5:
		return false
	var next_level := current + 1
	var level_data := ContentRegistry.get_upgrade_level_data(category, next_level)
	var cost := int(level_data.get("cost", 0))
	if not spend_arc(cost):
		return false
	data["upgrades"][vehicle_id][category] = next_level
	persist()
	AudioSynth.play_upgrade()
	return true


func record_highscore(distance: float, vehicle_id: String, flips: int, arc_earned: int) -> void:
	var entry := {
		"distance": snappedf(distance, 0.1),
		"vehicle_id": vehicle_id,
		"flips": flips,
		"arc": arc_earned,
		"timestamp": Time.get_unix_time_from_system(),
	}
	data = ServiceInterfaces.leaderboard_provider.submit_score(data, entry)
	data["best_distance"] = max(float(data.get("best_distance", 0.0)), distance)
	persist()


func get_highscores() -> Array:
	return ServiceInterfaces.leaderboard_provider.get_scores(data)


func mark_challenge_complete(level_id: String, reward: int) -> bool:
	var progress: Dictionary = data.get("challenge_progress", {})
	var already := bool(progress.get(level_id, {}).get("completed", false))
	progress[level_id] = {"completed": true}
	data["challenge_progress"] = progress
	if not already:
		add_arc(reward)
		return true
	persist()
	return false


func is_challenge_complete(level_id: String) -> bool:
	return bool(data.get("challenge_progress", {}).get(level_id, {}).get("completed", false))


func audio_enabled() -> bool:
	return bool(data.get("settings", {}).get("audio_enabled", true))


func set_audio_enabled(enabled: bool) -> void:
	if not data.has("settings"):
		data["settings"] = {}
	data["settings"]["audio_enabled"] = enabled
	persist()


func customization() -> Dictionary:
	return data.get("customization", default_save()["customization"])


func set_customization_choice(kind: String, item_id: String) -> void:
	var custom: Dictionary = customization()
	custom[kind] = item_id
	data["customization"] = custom
	persist()


func unlock_customization(kind: String, item_id: String, cost: int) -> bool:
	var custom: Dictionary = customization()
	var key := "unlocked_rims" if kind == "rim" else "unlocked_%s" % kind
	if kind == "paint":
		key = "unlocked_paint"
	elif kind == "glow":
		key = "unlocked_glow"
	var unlocked: Array = custom.get(key, [])
	if item_id in unlocked:
		custom[kind] = item_id
		data["customization"] = custom
		persist()
		return true
	if not spend_arc(cost):
		return false
	unlocked.append(item_id)
	custom[key] = unlocked
	custom[kind] = item_id
	data["customization"] = custom
	persist()
	return true


func is_customization_unlocked(kind: String, item_id: String) -> bool:
	var custom: Dictionary = customization()
	var key := "unlocked_paint"
	if kind == "glow":
		key = "unlocked_glow"
	elif kind == "rim":
		key = "unlocked_rims"
	return item_id in custom.get(key, [])


func _ensure_upgrade_block(vehicle_id: String) -> void:
	if not data.has("upgrades") or typeof(data["upgrades"]) != TYPE_DICTIONARY:
		data["upgrades"] = {}
	if not data["upgrades"].has(vehicle_id):
		data["upgrades"][vehicle_id] = default_upgrade_block()
	else:
		data["upgrades"][vehicle_id] = _sanitize_upgrade_block(data["upgrades"][vehicle_id])


func _apply_defaults(raw: Dictionary) -> Dictionary:
	var merged := default_save()
	for key in raw.keys():
		merged[key] = raw[key]
	merged["schema_version"] = CURRENT_VERSION
	merged["arc"] = int(merged.get("arc", 0))
	if typeof(merged.get("unlocked_vehicles", [])) != TYPE_ARRAY or merged["unlocked_vehicles"].is_empty():
		merged["unlocked_vehicles"] = [ContentRegistry.starter_vehicle_id()]
	if typeof(merged.get("upgrades", {})) != TYPE_DICTIONARY:
		merged["upgrades"] = {}
	if typeof(merged.get("highscores", [])) != TYPE_ARRAY:
		merged["highscores"] = []
	if typeof(merged.get("customization", {})) != TYPE_DICTIONARY:
		merged["customization"] = default_save()["customization"]
	if typeof(merged.get("settings", {})) != TYPE_DICTIONARY:
		merged["settings"] = default_save()["settings"]
	if typeof(merged.get("challenge_progress", {})) != TYPE_DICTIONARY:
		merged["challenge_progress"] = {}
	if str(merged.get("selected_vehicle", "")).is_empty():
		merged["selected_vehicle"] = str(merged["unlocked_vehicles"][0])
	for vehicle_id in merged["unlocked_vehicles"]:
		_ensure_upgrade_block_on(merged, str(vehicle_id))
	return merged


func _ensure_upgrade_block_on(target: Dictionary, vehicle_id: String) -> void:
	if not target["upgrades"].has(vehicle_id):
		target["upgrades"][vehicle_id] = default_upgrade_block()
	else:
		target["upgrades"][vehicle_id] = _sanitize_upgrade_block(target["upgrades"][vehicle_id])


func _sanitize_upgrade_block(block: Variant) -> Dictionary:
	var src: Dictionary = block if typeof(block) == TYPE_DICTIONARY else {}
	var clean := default_upgrade_block()
	clean["engine"] = clampi(int(src.get("engine", 1)), 1, 5)
	clean["suspension"] = clampi(int(src.get("suspension", 1)), 1, 5)
	clean["grip"] = clampi(int(src.get("grip", src.get("tires", 1))), 1, 5)
	clean["air_spin"] = clampi(int(src.get("air_spin", src.get("air_control", 1))), 1, 5)
	clean["landing_boost"] = clampi(int(src.get("landing_boost", 1)), 1, 5)
	return clean
