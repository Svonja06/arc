class_name MigrationPipeline
extends RefCounted

## Deterministic forward-only save migrations.

const CURRENT_VERSION := 3


static func migrate_to_current(data: Dictionary) -> Dictionary:
	var current := data.duplicate(true)
	var version := int(current.get("schema_version", 1))
	if version < 1:
		version = 1
		current["schema_version"] = 1
	while version < CURRENT_VERSION:
		match version:
			1:
				current = MigrationV1ToV2.migrate(current)
				version = 2
			2:
				current = MigrationV2ToV3.migrate(current)
				version = 3
			_:
				push_error("No migration path from schema_version %s" % version)
				break
		current["schema_version"] = version
	return current
