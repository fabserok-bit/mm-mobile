extends Control
## Milestone 1 placeholder menu: start a career, load or delete saves, and
## see the loaded teams and drivers. The real hub arrives in later milestones.

const BUTTON_HEIGHT := 72  # large touch targets

var _body: VBoxContainer


func _ready() -> void:
	theme = _make_theme()
	var bg := ColorRect.new()
	bg.color = Color("#14161C")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 16)
	scroll.add_child(_body)
	Game.career_changed.connect(_show_career)
	_show_menu()


func _show_menu() -> void:
	_clear()
	_title("Racing Boss")
	_text("Early test build. Content loaded: %d teams, %d drivers, %d tracks." % [
		Game.content.count("teams"), Game.content.count("drivers"), Game.content.count("tracks")])
	if not Game.content.is_valid():
		_text("Content problems: " + "; ".join(PackedStringArray(Game.content.errors)), Color("#FF8A65"))
	_button("Test race (watch one race)", Game.start_test_race)
	_button("New career", Game.new_career.bind("standard"))
	for info in Game.saves.list_slots():
		if info.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		_body.add_child(row)
		var slot: int = info["slot"]
		var label := "%s: %s, season %d, round %d" % [info["career_name"], info["team_name"], info["season"], info["round"]]
		var load_btn := _make_button(label, Game.load_career.bind(slot))
		load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(load_btn)
		row.add_child(_make_button("Delete", _delete_slot.bind(slot)))


func _delete_slot(slot: int) -> void:
	Game.saves.delete_slot(slot)
	_show_menu()


func _show_career() -> void:
	_clear()
	var career = Game.career
	var team = career.player_team()
	_title(team.name)
	_text("Season %d, round %d of %d. Budget: %s" % [
		career.season, career.round_index + 1, career.calendar.size(), _money(team.budget)])
	for item in career.news:
		_text(item["headline"], Color("#FFD166"))
		_text(item["body"], Color("#B0B4BE"))
	_title("Your drivers", 26)
	for driver in career.team_drivers(team.id):
		_text("%s (%s, age %d): overall %d" % [
			driver.full_name(), driver.nationality, driver.age(career.season), driver.overall()])
	_title("The grid", 26)
	var teams: Array = career.teams.values()
	teams.sort_custom(func(a, b): return a.car_rating() > b.car_rating())
	for t in teams:
		var names: Array = []
		for d in career.team_drivers(t.id):
			names.append(d.last_name)
		_text("%s: car %d, %s" % [t.name, int(t.car_rating()), " and ".join(PackedStringArray(names))], Color(t.color_primary).lightened(0.3))
	_button("Save", Game.autosave)
	_button("Back to menu", _show_menu)


func _clear() -> void:
	for child in _body.get_children():
		child.queue_free()


func _title(text: String, size: int = 40) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	_body.add_child(label)


func _text(text: String, color: Color = Color("#E6E8EE")) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	_body.add_child(label)


func _button(text: String, action: Callable) -> void:
	_body.add_child(_make_button(text, action))


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240, BUTTON_HEIGHT)
	button.pressed.connect(action)
	return button


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	return t


static func _money(amount: int) -> String:
	return "$%.1fM" % (amount / 1000000.0)
