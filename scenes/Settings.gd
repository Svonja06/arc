extends Control

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	UiKit.fill_bg(self)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	v.add_child(UiKit.title("SETTINGS", 40))
	var audio_on := SaveManager.audio_enabled()
	var audio_btn := UiKit.primary_button("AUDIO  %s" % ("ON" if audio_on else "OFF"), Vector2(260, 52))
	audio_btn.pressed.connect(func():
		var next := not SaveManager.audio_enabled()
		AudioSynth.set_enabled(next)
		audio_btn.text = "AUDIO  %s" % ("ON" if next else "OFF")
	)
	v.add_child(audio_btn)
	var hint := UiKit.body("Hold anywhere to ride. Arc stores progress on this device.", 15)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	v.add_child(hint)
	var back := UiKit.pill_button("BACK", Vector2(160, 42))
	back.pressed.connect(GameState.go_to_menu)
	v.add_child(back)
