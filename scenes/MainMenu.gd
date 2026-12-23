extends Control

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	UiKit.fill_bg(self)
	_build()


func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	v.add_child(UiKit.title("ARC", 64))
	var subtitle := UiKit.body("Neon ridge riding  ·  Early Access", 18)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", UiKit.MUTED)
	v.add_child(subtitle)

	var arc_label := UiKit.body("Arc  %d     Best  %d m" % [SaveManager.get_arc(), int(SaveManager.data.get("best_distance", 0.0))], 18)
	arc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(arc_label)

	if FeatureFlags.is_enabled("infinite_ride", true):
		var ride := UiKit.button("Play Infinite Ride")
		ride.pressed.connect(GameState.start_infinite_ride)
		v.add_child(ride)
	if FeatureFlags.is_enabled("challenge_levels", true):
		var challenges := UiKit.button("Challenge Levels")
		challenges.pressed.connect(GameState.open_challenge_select)
		v.add_child(challenges)
	if FeatureFlags.is_enabled("garage_customization", true):
		var garage := UiKit.button("Garage")
		garage.pressed.connect(GameState.open_garage)
		v.add_child(garage)
	if FeatureFlags.is_enabled("local_highscores", true):
		var scores := UiKit.button("Local Highscores")
		scores.pressed.connect(GameState.open_highscores)
		v.add_child(scores)
	var settings := UiKit.button("Settings")
	settings.pressed.connect(GameState.open_settings)
	v.add_child(settings)

	var hint := UiKit.body("Keyboard: D/Right/Up gas & lean back   A/Left/Down brake & lean forward   R restart   Esc pause", 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	v.add_child(hint)
