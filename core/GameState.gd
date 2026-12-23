extends Node

## Session state shared by menus and ride scenes.

var current_mode: String = "menu"
var current_level_id: String = ""
var last_run: Dictionary = {}
var pending_retry: bool = false
var ride_seed: int = -1


func go_to_menu() -> void:
	current_mode = "menu"
	current_level_id = ""
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func start_infinite_ride() -> void:
	current_mode = "infinite"
	current_level_id = ""
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ride.tscn")


func start_challenge(level_id: String) -> void:
	current_mode = "challenge"
	current_level_id = level_id
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ride.tscn")


func open_garage() -> void:
	current_mode = "garage"
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/garage.tscn")


func open_highscores() -> void:
	get_tree().change_scene_to_file("res://scenes/highscores.tscn")


func open_challenge_select() -> void:
	get_tree().change_scene_to_file("res://scenes/challenge_select.tscn")


func open_settings() -> void:
	get_tree().change_scene_to_file("res://scenes/settings.tscn")
