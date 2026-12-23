extends Control

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	UiKit.fill_bg(self)
	_build()


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)
	v.add_child(UiKit.title("Challenge Levels", 40))
	var arc := UiKit.body("Arc  %d" % SaveManager.get_arc(), 18)
	v.add_child(arc)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	for level in FeatureFlags.available_levels():
		list.add_child(_level_row(level))

	var back := UiKit.button("Back", Vector2(180, 46))
	back.pressed.connect(GameState.go_to_menu)
	v.add_child(back)


func _level_row(level: Dictionary) -> PanelContainer:
	var panel := UiKit.panel()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	panel.add_child(h)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	var name := UiKit.body(str(level.get("name", "Level")), 22)
	name.add_theme_color_override("font_color", UiKit.CYAN)
	info.add_child(name)
	info.add_child(UiKit.body(str(level.get("description", "")), 16))
	var goal := str(level.get("goal", {}).get("label", ""))
	var reward := int(level.get("reward_arc", 0))
	var done := SaveManager.is_challenge_complete(str(level.get("id", "")))
	var meta := UiKit.body("%s   ·   Reward %d Arc%s" % [goal, reward, "   ·   Cleared" if done else ""], 15)
	meta.add_theme_color_override("font_color", UiKit.GOLD if done else UiKit.MUTED)
	info.add_child(meta)
	var play := UiKit.button("Ride", Vector2(120, 44))
	var level_id := str(level.get("id", ""))
	play.pressed.connect(func(): GameState.start_challenge(level_id))
	h.add_child(play)
	return panel
