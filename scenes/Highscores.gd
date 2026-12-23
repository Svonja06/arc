extends Control

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	UiKit.fill_bg(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	v.add_child(UiKit.title("Local Highscores", 40))
	v.add_child(UiKit.body("Best distance  %d m" % int(SaveManager.data.get("best_distance", 0.0)), 18))
	var scores := SaveManager.get_highscores()
	if scores.is_empty():
		v.add_child(UiKit.body("No rides recorded yet. Hit Infinite Ride and chase the horizon.", 18))
	else:
		var rank := 1
		for entry in scores:
			var vehicle := ContentRegistry.get_vehicle(str(entry.get("vehicle_id", "")))
			var vname := str(vehicle.get("name", entry.get("vehicle_id", "Vehicle")))
			v.add_child(UiKit.body("%d.  %d m   ·   %s   ·   %d flips   ·   %d Arc" % [
				rank,
				int(entry.get("distance", 0.0)),
				vname,
				int(entry.get("flips", 0)),
				int(entry.get("arc", 0)),
			], 18))
			rank += 1
	var back := UiKit.button("Back", Vector2(180, 46))
	back.pressed.connect(GameState.go_to_menu)
	v.add_child(back)
