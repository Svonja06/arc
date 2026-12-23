class_name MigrationV2ToV3
extends RefCounted

## Strips legacy fuel upgrades, refunds spent Arc, and adds Rider-style upgrade keys.

const FUEL_REFUND := {
	1: 0,
	2: 32,
	3: 96,
	4: 206,
	5: 381,
}


static func migrate(data: Dictionary) -> Dictionary:
	var next := data.duplicate(true)
	next["schema_version"] = 3
	var refund := 0
	var upgrades: Dictionary = next.get("upgrades", {})
	if typeof(upgrades) != TYPE_DICTIONARY:
		upgrades = {}
	var migrated: Dictionary = {}
	for vehicle_id in upgrades.keys():
		var block: Dictionary = upgrades[vehicle_id] if typeof(upgrades[vehicle_id]) == TYPE_DICTIONARY else {}
		refund += _fuel_refund_for(int(block.get("fuel", 1)))
		migrated[str(vehicle_id)] = _migrate_upgrade_block(block)
	next["upgrades"] = migrated
	next["arc"] = int(next.get("arc", 0)) + refund
	if typeof(next.get("settings", {})) != TYPE_DICTIONARY:
		next["settings"] = {"audio_enabled": true}
	else:
		var settings: Dictionary = next["settings"]
		settings.erase("touch_controls")
		next["settings"] = settings
	return next


static func _migrate_upgrade_block(block: Dictionary) -> Dictionary:
	var grip_level := int(block.get("grip", block.get("tires", 1)))
	var spin_level := int(block.get("air_spin", block.get("air_control", 1)))
	return {
		"engine": clampi(int(block.get("engine", 1)), 1, 5),
		"suspension": clampi(int(block.get("suspension", 1)), 1, 5),
		"grip": clampi(grip_level, 1, 5),
		"air_spin": clampi(spin_level, 1, 5),
		"landing_boost": clampi(int(block.get("landing_boost", 1)), 1, 5),
	}


static func _fuel_refund_for(level: int) -> int:
	var clamped := clampi(level, 1, 5)
	return int(FUEL_REFUND.get(clamped, 0))
