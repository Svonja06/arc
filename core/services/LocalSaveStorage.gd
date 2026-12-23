class_name LocalSaveStorage
extends RefCounted

## Offline save storage backed by user:// JSON files.

const SAVE_PATH := "user://arc_save.json"
const BACKUP_PATH := "user://arc_save.bak.json"


func save_exists() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func read_save() -> Dictionary:
	return _read_json(SAVE_PATH)


func write_save(data: Dictionary) -> bool:
	return _write_json(SAVE_PATH, data)


func write_backup_from_current() -> bool:
	if not save_exists():
		return true
	var current := read_save()
	if current.is_empty():
		# Preserve raw bytes if JSON is corrupt.
		return _copy_file(SAVE_PATH, BACKUP_PATH)
	return _write_json(BACKUP_PATH, current)


func backup_exists() -> bool:
	return FileAccess.file_exists(BACKUP_PATH)


func read_backup() -> Dictionary:
	return _read_json(BACKUP_PATH)


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _write_json(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Unable to write save: %s" % path)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return true


func _copy_file(from_path: String, to_path: String) -> bool:
	var src := FileAccess.open(from_path, FileAccess.READ)
	if src == null:
		return false
	var dst := FileAccess.open(to_path, FileAccess.WRITE)
	if dst == null:
		return false
	dst.store_buffer(src.get_buffer(src.get_length()))
	return true
