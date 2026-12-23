class_name LocalContentProvider
extends RefCounted

## Offline content provider. Reads JSON packs from res://content/.

const CONTENT_ROOT := "res://content/"


func load_json(file_name: String) -> Dictionary:
	var path := CONTENT_ROOT + file_name
	if not FileAccess.file_exists(path):
		push_error("Missing content file: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Unable to open content file: %s" % path)
		return {}
	var text := file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Content file is not a JSON object: %s" % path)
		return {}
	return parsed


func list_content_files() -> PackedStringArray:
	return PackedStringArray([
		"vehicles.json",
		"upgrades.json",
		"levels.json",
		"customization.json",
		"feature_flags.json",
	])
