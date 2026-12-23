extends Node

## Instantiates every major scene and fails on runtime errors.

var scenes := [
	"res://scenes/main_menu.tscn",
	"res://scenes/challenge_select.tscn",
	"res://scenes/garage.tscn",
	"res://scenes/highscores.tscn",
	"res://scenes/settings.tscn",
	"res://scenes/ride.tscn",
]


func _ready() -> void:
	print("=== Scene instantiation ===")
	var errors := 0
	for path in scenes:
		if path.ends_with("ride.tscn"):
			GameState.current_mode = "infinite"
		var packed: PackedScene = load(path)
		if packed == null:
			print("FAIL  could not load %s" % path)
			errors += 1
			continue
		var node := packed.instantiate()
		if node == null:
			print("FAIL  could not instantiate %s" % path)
			errors += 1
			continue
		add_child(node)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().physics_frame
		print("PASS  instantiated %s" % path)
		node.queue_free()
		await get_tree().process_frame

	# Challenge ride path
	GameState.current_mode = "challenge"
	GameState.current_level_id = "first_ridge"
	var ride_packed: PackedScene = load("res://scenes/ride.tscn")
	var ride := ride_packed.instantiate()
	add_child(ride)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("PASS  instantiated challenge ride")
	ride.queue_free()
	await get_tree().process_frame

	print("=== Scene instantiation %s ===" % ("FAILED" if errors > 0 else "OK"))
	get_tree().quit(1 if errors > 0 else 0)
