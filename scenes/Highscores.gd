extends Control

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	UiKit.fill_bg(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	var portrait := UiKit.is_portrait()
	margin.add_theme_constant_override("margin_left", 20 if portrait else 56)
	margin.add_theme_constant_override("margin_right", 20 if portrait else 56)
	margin.add_theme_constant_override("margin_top", 18 if portrait else 28)
	margin.add_theme_constant_override("margin_bottom", 18 if portrait else 28)
	add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	v.add_child(UiKit.title("SCORES", 40))
	var best := UiKit.body("BEST DISTANCE   %d m" % int(SaveManager.data.get("best_distance", 0.0)), 16)
	best.add_theme_color_override("font_color", UiKit.CYAN)
	v.add_child(best)
	var scores := SaveManager.get_highscores()
	if scores.is_empty():
		v.add_child(UiKit.body("No rides yet. Hit PLAY and chase the neon horizon.", 18))
	else:
		var rank := 1
		for entry in scores:
			var vehicle := ContentRegistry.get_vehicle(str(entry.get("vehicle_id", "")))
			var vname := str(vehicle.get("name", entry.get("vehicle_id", "Vehicle")))
			var row := UiKit.panel()
			row.add_child(UiKit.body("%d.   %d m    ·    %s    ·    %d flips    ·    %d Arc" % [
				rank,
				int(entry.get("distance", 0.0)),
				vname,
				int(entry.get("flips", 0)),
				int(entry.get("arc", 0)),
			], 17))
			v.add_child(row)
			rank += 1
	var back := UiKit.pill_button("BACK", Vector2(140, 42))
	back.pressed.connect(GameState.go_to_menu)
	v.add_child(back)
