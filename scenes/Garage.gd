extends Control

var vehicle_ids: Array = []
var index: int = 0
var name_label: Label
var desc_label: Label
var status_label: Label
var arc_label: Label
var stats_box: VBoxContainer
var preview_host: Control
var preview: VehicleVisual
var _spin: float = 0.0


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	UiKit.fill_bg(self)
	for vehicle in FeatureFlags.available_vehicles():
		vehicle_ids.append(str(vehicle.get("id", "")))
	var selected := SaveManager.selected_vehicle_id()
	index = maxi(vehicle_ids.find(selected), 0)
	_build()
	_refresh()


func _process(delta: float) -> void:
	_spin += delta
	if preview:
		preview.showcase_time = _spin
		preview.queue_redraw()


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	var portrait := UiKit.is_portrait()
	margin.add_theme_constant_override("margin_left", 16 if portrait else 28)
	margin.add_theme_constant_override("margin_right", 16 if portrait else 28)
	margin.add_theme_constant_override("margin_top", 14 if portrait else 18)
	margin.add_theme_constant_override("margin_bottom", 14 if portrait else 18)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := UiKit.title("GARAGE", 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	arc_label = UiKit.body("", 18)
	arc_label.add_theme_color_override("font_color", UiKit.CYAN)
	header.add_child(arc_label)

	var body_host: Control
	if portrait:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		root.add_child(scroll)
		body_host = scroll
	else:
		body_host = root
	var body: BoxContainer = VBoxContainer.new() if portrait else HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12 if portrait else 18)
	if portrait:
		body_host.add_child(body)
	else:
		root.add_child(body)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)

	preview_host = Control.new()
	preview_host.custom_minimum_size = Vector2(280, 200) if UiKit.is_portrait() else Vector2(420, 260)
	preview_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(preview_host)
	preview = VehicleVisual.new()
	preview.position = Vector2(150, 110) if UiKit.is_portrait() else Vector2(210, 150)
	preview_host.add_child(preview)

	name_label = UiKit.body("", 26)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color", UiKit.CYAN)
	left.add_child(name_label)
	desc_label = UiKit.body("", 15)
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(desc_label)
	status_label = UiKit.body("", 15)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(status_label)

	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 10)
	left.add_child(nav)
	var prev := UiKit.pill_button("PREV", Vector2(110, 40))
	prev.pressed.connect(_prev)
	var nxt := UiKit.pill_button("NEXT", Vector2(110, 40))
	nxt.pressed.connect(_next)
	nav.add_child(prev)
	nav.add_child(nxt)
	var select_btn := UiKit.primary_button("SELECT", Vector2(200, 48))
	select_btn.pressed.connect(_select_or_unlock)
	left.add_child(select_btn)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	right.add_child(UiKit.body("UPGRADES", 18))
	stats_box = VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 8)
	right.add_child(stats_box)

	right.add_child(UiKit.body("PAINT", 14))
	right.add_child(_swatch_row("paint", FeatureFlags.available_customization_list("paint")))
	right.add_child(UiKit.body("ARC GLOW", 14))
	right.add_child(_swatch_row("glow", FeatureFlags.available_customization_list("glow")))
	right.add_child(UiKit.body("RIMS", 14))
	right.add_child(_rim_row(FeatureFlags.available_customization_list("rims")))

	var back := UiKit.pill_button("BACK", Vector2(140, 42))
	back.pressed.connect(GameState.go_to_menu)
	root.add_child(back)


func _swatch_row(kind: String, items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var custom := SaveManager.customization()
	for item in items:
		var item_id := str(item.get("id", ""))
		var cost := int(item.get("unlock_cost", 0))
		var unlocked := SaveManager.is_customization_unlocked(kind, item_id)
		var selected := str(custom.get(kind, "")) == item_id
		var btn := UiKit.swatch(Color.html(str(item.get("color", "#3cf0ff"))), selected, not unlocked)
		btn.pressed.connect(func(): _choose_custom(kind, item_id, cost))
		row.add_child(btn)
	return row


func _rim_row(items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var custom := SaveManager.customization()
	for item in items:
		var item_id := str(item.get("id", ""))
		var cost := int(item.get("unlock_cost", 0))
		var unlocked := SaveManager.is_customization_unlocked("rim", item_id)
		var selected := str(custom.get("rim", "")) == item_id
		var label := str(item.get("name", item_id))
		if not unlocked:
			label += " %d" % cost
		var btn := UiKit.pill_button(label, Vector2(92, 34))
		btn.add_theme_font_size_override("font_size", 12)
		if selected:
			btn.modulate = Color(0.7, 1.0, 1.0)
		btn.pressed.connect(func(): _choose_custom("rim", item_id, cost))
		row.add_child(btn)
	return row


func _choose_custom(kind: String, item_id: String, cost: int) -> void:
	if SaveManager.unlock_customization(kind, item_id, cost):
		AudioSynth.play_upgrade()
		_rebuild_keep_index()
	else:
		status_label.text = "Not enough Arc."


func _rebuild_keep_index() -> void:
	for child in get_children():
		child.queue_free()
	_build()
	_refresh()


func _current_id() -> String:
	if vehicle_ids.is_empty():
		return ContentRegistry.starter_vehicle_id()
	return str(vehicle_ids[index])


func _refresh() -> void:
	arc_label.text = "ARC  %d" % SaveManager.get_arc()
	var def := ContentRegistry.get_vehicle(_current_id())
	name_label.text = str(def.get("name", "Vehicle")).to_upper()
	desc_label.text = str(def.get("description", ""))
	var unlocked := SaveManager.is_vehicle_unlocked(_current_id())
	var selected := SaveManager.selected_vehicle_id() == _current_id()
	if selected:
		status_label.text = "SELECTED"
	elif unlocked:
		status_label.text = "UNLOCKED"
	else:
		status_label.text = "LOCKED  ·  %d ARC" % int(def.get("unlock_cost", 0))
	var cosmetics := _preview_cosmetics(def)
	preview.show_showcase(def, cosmetics["paint"], cosmetics["glow"], cosmetics["rim"])
	_rebuild_upgrades(def)


func _preview_cosmetics(def: Dictionary) -> Dictionary:
	var custom := SaveManager.customization()
	var paint := Color.html(str(def.get("visual", {}).get("body_color", "#3cf0ff")))
	if str(custom.get("paint", "stock")) != "stock":
		for item in ContentRegistry.customization.get("paint", []):
			if str(item.get("id", "")) == str(custom.get("paint", "")):
				paint = Color.html(str(item.get("color", "#3cf0ff")))
	var glow := Color(0.24, 0.94, 1.0)
	for item in ContentRegistry.customization.get("glow", []):
		if str(item.get("id", "")) == str(custom.get("glow", "cyan")):
			glow = Color.html(str(item.get("color", "#3cf0ff")))
	var rim := {"spoke_count": 6, "rim_width": 3.0, "style": "spoke"}
	for item in ContentRegistry.customization.get("rims", []):
		if str(item.get("id", "")) == str(custom.get("rim", "spoke")):
			rim = item
	return {"paint": paint, "glow": glow, "rim": rim}


func _rebuild_upgrades(def: Dictionary) -> void:
	for child in stats_box.get_children():
		child.queue_free()
	var unlocked := SaveManager.is_vehicle_unlocked(_current_id())
	for category in ContentRegistry.upgrades.get("categories", []):
		var cid := str(category.get("id", ""))
		var level := SaveManager.get_upgrade_level(_current_id(), cid)
		var card := UiKit.panel()
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		card.add_child(row)
		var header := HBoxContainer.new()
		var label := UiKit.body("%s   %d/5" % [str(category.get("name", cid)).to_upper(), level], 15)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(label)
		if unlocked and level < 5:
			var next := ContentRegistry.get_upgrade_level_data(cid, level + 1)
			var buy := UiKit.pill_button("%d ARC" % int(next.get("cost", 0)), Vector2(100, 32))
			buy.add_theme_font_size_override("font_size", 13)
			buy.pressed.connect(func(): _buy(cid))
			header.add_child(buy)
		row.add_child(header)
		row.add_child(UiKit.body(str(category.get("blurb", "")), 12))
		row.add_child(UiKit.bar(float(level), 5.0, UiKit.CYAN if cid != "landing_boost" else UiKit.MAGENTA))
		stats_box.add_child(card)


func _buy(category: String) -> void:
	if SaveManager.buy_upgrade(_current_id(), category):
		_refresh()
	else:
		status_label.text = "Cannot upgrade — check Arc or max level."


func _select_or_unlock() -> void:
	var vid := _current_id()
	if SaveManager.is_vehicle_unlocked(vid):
		SaveManager.select_vehicle(vid)
		_refresh()
		return
	if SaveManager.unlock_vehicle(vid):
		SaveManager.select_vehicle(vid)
		AudioSynth.play_upgrade()
		_refresh()
	else:
		status_label.text = "Not enough Arc to unlock."


func _prev() -> void:
	if vehicle_ids.is_empty():
		return
	index = (index - 1 + vehicle_ids.size()) % vehicle_ids.size()
	_refresh()


func _next() -> void:
	if vehicle_ids.is_empty():
		return
	index = (index + 1) % vehicle_ids.size()
	_refresh()
