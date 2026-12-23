extends Node

## Offline-first service seams. Gameplay talks to these providers, never to disk or HTTP directly.
## Swap in remote implementations later without touching ride, garage, or UI code.

var content_provider: LocalContentProvider
var save_storage: LocalSaveStorage
var leaderboard_provider: LocalLeaderboardProvider


func _ready() -> void:
	ensure_local_providers()


func ensure_local_providers() -> void:
	if content_provider == null:
		content_provider = LocalContentProvider.new()
	if save_storage == null:
		save_storage = LocalSaveStorage.new()
	if leaderboard_provider == null:
		leaderboard_provider = LocalLeaderboardProvider.new()


func set_content_provider(provider: LocalContentProvider) -> void:
	content_provider = provider


func set_save_storage(storage: LocalSaveStorage) -> void:
	save_storage = storage


func set_leaderboard_provider(provider: LocalLeaderboardProvider) -> void:
	leaderboard_provider = provider
