extends Control

var vehicle_ids: Array = []
var index: int = 0
var name_label: Label
var desc_label: Label
var status_label: Label
var arc_label: Label
var stats_box: VBoxContainer
var preview: VehiclePreview


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	UiKit.fill_bg(self)
	for vehicle in FeatureFlags.available_vehicles():
		vehicle_ids.append(str(vehicle.get("id", "")))
	var selected := SaveManager.selected_vehicle_id()
	index = maxi(vehicle_ids.find(selected), 0)
	_build()
	_refresh()


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	root.add_child(UiKit.title("Garage", 40))
	arc_label = UiKit.body("", 18)
	root.add_child(arc_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)

	preview = VehiclePreview.new()
	preview.custom_minimum_size = Vector2(360, 180)
	left.add_child(preview)
	name_label = UiKit.body("", 26)
	name_label.add_theme_color_override("font_color", UiKit.CYAN)
	left.add_child(name_label)
	desc_label = UiKit.body("", 16)
	left.add_child(desc_label)
	status_label = UiKit.body("", 16)
	left.add_child(status_label)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 10)
	left.add_child(nav)
	var prev := UiKit.button("Previous", Vector2(140, 44))
	prev.pressed.connect(_prev)
	var nxt := UiKit.button("Next", Vector2(140, 44))
	nxt.pressed.connect(_next)
	nav.add_child(prev)
	nav.add_child(nxt)

	var select_btn := UiKit.button("Select / Unlock")
	select_btn.pressed.connect(_select_or_unlock)
	left.add_child(select_btn)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	right.add_child(UiKit.body("Upgrades", 22))
	stats_box = VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 8)
	right.add_child(stats_box)

	right.add_child(UiKit.body("Customization", 22))
	right.add_child(_custom_row("Paint", "paint", FeatureFlags.available_customization_list("paint")))
	right.add_child(_custom_row("Arc Glow", "glow", FeatureFlags.available_customization_list("glow")))
	right.add_child(_custom_row("Rims", "rim", FeatureFlags.available_customization_list("rims")))

	var back := UiKit.button("Back", Vector2(180, 46))
	back.pressed.connect(GameState.go_to_menu)
	root.add_child(back)


func _custom_row(label: String, kind: String, items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var caption := UiKit.body(label, 16)
	caption.custom_minimum_size = Vector2(90, 0)
	row.add_child(caption)
	for item in items:
		var item_id := str(item.get("id", ""))
		var cost := int(item.get("unlock_cost", 0))
		var unlocked := SaveManager.is_customization_unlocked(kind, item_id)
		var text := str(item.get("name", item_id))
		if not unlocked:
			text += " (%d)" % cost
		var btn := UiKit.button(text, Vector2(120, 36))
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(func(): _choose_custom(kind, item_id, cost))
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
	arc_label.text = "Arc  %d" % SaveManager.get_arc()
	var def := ContentRegistry.get_vehicle(_current_id())
	name_label.text = str(def.get("name", "Vehicle"))
	desc_label.text = str(def.get("description", ""))
	var unlocked := SaveManager.is_vehicle_unlocked(_current_id())
	var selected := SaveManager.selected_vehicle_id() == _current_id()
	if selected:
		status_label.text = "Selected"
	elif unlocked:
		status_label.text = "Unlocked"
	else:
		status_label.text = "Locked  ·  %d Arc" % int(def.get("unlock_cost", 0))
	preview.show_vehicle(def)
	_rebuild_upgrades(def)


func _rebuild_upgrades(def: Dictionary) -> void:
	for child in stats_box.get_children():
		child.queue_free()
	var unlocked := SaveManager.is_vehicle_unlocked(_current_id())
	for category in ContentRegistry.upgrades.get("categories", []):
		var cid := str(category.get("id", ""))
		var level := SaveManager.get_upgrade_level(_current_id(), cid)
		var row := VBoxContainer.new()
		var header := HBoxContainer.new()
		var label := UiKit.body("%s  Lv %d/5" % [str(category.get("name", cid)), level], 16)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(label)
		if unlocked and level < 5:
			var next := ContentRegistry.get_upgrade_level_data(cid, level + 1)
			var buy := UiKit.button("Upgrade %d" % int(next.get("cost", 0)), Vector2(140, 34))
			buy.add_theme_font_size_override("font_size", 14)
			buy.pressed.connect(func(): _buy(cid))
			header.add_child(buy)
		row.add_child(header)
		row.add_child(UiKit.bar(float(level), 5.0))
		stats_box.add_child(row)


func _buy(category: String) -> void:
	if SaveManager.buy_upgrade(_current_id(), category):
		_refresh()
		arc_label.text = "Arc  %d" % SaveManager.get_arc()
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


class VehiclePreview:
	extends Control
	var def: Dictionary = {}

	func show_vehicle(vehicle_def: Dictionary) -> void:
		def = vehicle_def
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.13, 1.0), true)
		if def.is_empty():
			return
		var paint := Color.html(str(def.get("visual", {}).get("body_color", "#3cf0ff")))
		var custom := SaveManager.customization()
		if str(custom.get("paint", "stock")) != "stock":
			for item in ContentRegistry.customization.get("paint", []):
				if str(item.get("id", "")) == str(custom.get("paint", "")):
					paint = Color.html(str(item.get("color", "#3cf0ff")))
		var glow := Color(0.24, 0.94, 1.0)
		for item in ContentRegistry.customization.get("glow", []):
			if str(item.get("id", "")) == str(custom.get("glow", "cyan")):
				glow = Color.html(str(item.get("color", "#3cf0ff")))
		var cx := size.x * 0.5
		var cy := size.y * 0.62
		var radius := float(def.get("physics", {}).get("wheel_radius", 18.0))
		var half := float(def.get("physics", {}).get("wheelbase", 76.0)) * 0.5
		_wheel(Vector2(cx - half, cy + 18), radius, glow, paint)
		_wheel(Vector2(cx + half, cy + 18), radius, glow, paint)
		draw_line(Vector2(cx - half, cy + 18), Vector2(cx - half, cy - 6), glow, 2.0)
		draw_line(Vector2(cx + half, cy + 18), Vector2(cx + half, cy - 6), glow, 2.0)
		var w := float(def.get("geometry", {}).get("chassis_width", 70.0))
		var h := float(def.get("geometry", {}).get("chassis_height", 16.0))
		if str(def.get("type", "bike")) == "bike":
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - w * 0.45, cy),
				Vector2(cx - w * 0.1, cy - h),
				Vector2(cx + w * 0.35, cy - h * 1.1),
				Vector2(cx + w * 0.48, cy),
			]), paint)
			draw_circle(Vector2(cx + 16, cy - 28), 9.0, Color(0.92, 0.95, 1, 1))
		else:
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - w * 0.5, cy + 4),
				Vector2(cx - w * 0.3, cy - h),
				Vector2(cx + w * 0.28, cy - h * 1.15),
				Vector2(cx + w * 0.5, cy + 4),
			]), paint)


	func _wheel(center: Vector2, radius: float, glow: Color, paint: Color) -> void:
		draw_circle(center, radius, Color(0.08, 0.1, 0.14))
		draw_arc(center, radius - 1.0, 0.0, TAU, 24, Color(0.8, 0.85, 0.9), 2.0)
		draw_circle(center, radius * 0.35, paint)
		draw_circle(center, radius + 3.0, Color(glow.r, glow.g, glow.b, 0.12))
