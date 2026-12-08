extends Control
## The race screen: track view, timing tower, event feed and controls for
## your two drivers. Everything is built in code to keep the scene simple.

const RaceSim := preload("res://src/core/sim/race_sim.gd")
const Points := preload("res://src/core/sim/points.gd")
const TrackCanvas := preload("res://src/ui/track_canvas.gd")

const SPEEDS := [1, 5, 10, 30]
const BG := Color("#14161C")
const PANEL := Color("#1E222B")
const TEXT := Color("#E6E8EE")
const QUIET := Color("#9AA0AC")
const TYRE_COLORS := {"soft": Color("#E5484D"), "medium": Color("#F5D90A"), "hard": Color("#EDEEF0")}

var sim: RaceSim
var speed := 10
var paused := false

var _canvas: Control
var _lap_label: Label
var _rows: Array = []  # Array of {bar, pos, name, gap, tyre}
var _feed: Label
var _player_panels: Array = []  # Array of {driver_id, info, mode_buttons}
var _speed_buttons := {}
var _pause_button: Button
var _refresh := 0.0
var _results_shown := false
var _race_setup := {}


func _ready() -> void:
	theme = Theme.new()
	theme.default_font_size = 20
	_race_setup = Game.pending_race
	sim = RaceSim.new()
	var track: Dictionary = Game.content.get_item("tracks", _race_setup["track_id"])
	sim.setup(_race_setup["career"], track, {
		"laps": _race_setup.get("laps", 20),
		"seed": _race_setup.get("seed", 1),
		"injury_rules": Game.content.get_item("rules", "injuries"),
	})
	_build_ui(track)
	_canvas.sim = sim
	_canvas.set_track(track.get("layout", []))
	_update_ui()


func _process(delta: float) -> void:
	if not paused and not sim.finished:
		sim.step(delta * speed)
	_canvas.queue_redraw()
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.2
		_update_ui()
	if sim.finished and not _results_shown:
		_results_shown = true
		_show_results()


# --- Building the screen ---------------------------------------------------

func _build_ui(track: Dictionary) -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	# Left: top bar, track, player controls.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.0
	root.add_child(left)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	left.add_child(_pad(top))
	_lap_label = _label("", 24)
	_lap_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_lap_label)
	_pause_button = _button("Pause", _toggle_pause, 110)
	top.add_child(_pause_button)
	for s in SPEEDS:
		var b := _button("%dx" % s, _set_speed.bind(s), 72)
		_speed_buttons[s] = b
		top.add_child(b)
	_canvas = TrackCanvas.new()
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(300, 200)
	left.add_child(_canvas)
	var name_label := _label(track.get("name", ""), 18, QUIET)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(name_label)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	left.add_child(_pad(controls))
	for car in sim.cars:
		if car["is_player"]:
			controls.add_child(_player_panel(car))

	# Right: timing tower and event feed.
	var right_bg := PanelContainer.new()
	right_bg.custom_minimum_size = Vector2(380, 0)
	right_bg.add_theme_stylebox_override("panel", _box(PANEL))
	root.add_child(right_bg)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	right_bg.add_child(right)
	right.add_child(_label("Positions", 22))
	for i in sim.cars.size():
		right.add_child(_tower_row())
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer)
	_feed = _label("", 16, QUIET)
	_feed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_feed)
	_set_speed(speed)


func _tower_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(6, 22)
	var pos := _label("", 17)
	pos.custom_minimum_size = Vector2(30, 0)
	var name_lbl := _label("", 17)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	var gap := _label("", 17, QUIET)
	gap.custom_minimum_size = Vector2(80, 0)
	gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tyre := _label("", 17)
	tyre.custom_minimum_size = Vector2(62, 0)
	for c in [bar, pos, name_lbl, gap, tyre]:
		row.add_child(c)
	_rows.append({"bar": bar, "pos": pos, "name": name_lbl, "gap": gap, "tyre": tyre})
	return row


func _player_panel(car: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _box(PANEL))
	var box := VBoxContainer.new()
	panel.add_child(box)
	var info := _label(car["full_name"], 18)
	box.add_child(info)
	var modes := HBoxContainer.new()
	box.add_child(modes)
	var mode_buttons := {}
	for mode in ["save", "normal", "push"]:
		var b := _button(mode.capitalize(), _set_mode.bind(car["driver_id"], mode), 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		mode_buttons[mode] = b
		modes.add_child(b)
	var pit := _button("Pit this lap", _pit.bind(car["driver_id"]), 0)
	box.add_child(pit)
	_player_panels.append({"driver_id": car["driver_id"], "info": info, "modes": mode_buttons, "pit": pit})
	return panel


# --- Updating ---------------------------------------------------------------

func _update_ui() -> void:
	var order: Array = sim.standings()
	_lap_label.text = "Lap %d / %d" % [sim.leader_lap(), sim.laps]
	if sim.finished:
		_lap_label.text = "Finished"
	var leader: Dictionary = order[0]
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var car: Dictionary = order[i]
		row["bar"].color = Color(car["color"])
		row["pos"].text = str(i + 1)
		row["name"].text = car["short_name"]
		row["name"].add_theme_color_override("font_color", Color("#FFD166") if car["is_player"] else TEXT)
		row["gap"].text = sim.gap_text(car, leader)
		if car["status"] == "pit":
			row["tyre"].text = "PIT"
			row["tyre"].add_theme_color_override("font_color", Color("#7FDBFF"))
		else:
			row["tyre"].text = "%s %d%%" % [RaceSim.COMPOUNDS[car["compound"]]["letter"], int(car["tyre_life"] * 100)]
			row["tyre"].add_theme_color_override("font_color", TYRE_COLORS[car["compound"]])
	var lines: Array = []
	var start := maxi(0, sim.events.size() - 4)
	for i in range(sim.events.size() - 1, start - 1, -1):
		var e: Dictionary = sim.events[i]
		lines.append("L%d  %s" % [e["lap"], e["text"]])
	_feed.text = "\n".join(PackedStringArray(lines))
	for panel in _player_panels:
		var car := sim.car_for(panel["driver_id"])
		var place := order.find(car) + 1
		var status := "P%d" % place
		if car["status"] == "pit":
			status += ", in the pits"
		elif car["status"] == "dnf":
			status = "Out of the race"
		elif car["pit_request"] != "":
			status += ", pitting this lap"
		panel["info"].text = "%s  %s  %s %d%%" % [car["full_name"], status,
			car["compound"].capitalize(), int(car["tyre_life"] * 100)]
		for mode in panel["modes"]:
			panel["modes"][mode].set_pressed_no_signal(car["mode"] == mode)
		panel["pit"].disabled = car["status"] != "running" or car["pit_request"] != ""


func _show_results() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.75)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PANEL))
	panel.custom_minimum_size = Vector2(760, 600)
	center.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(_label("Race result", 30))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var points := Points.award(sim.classified_order(), sim.fastest_lap["driver_id"], sim.rules)
	var order: Array = sim.standings()
	for i in order.size():
		var car: Dictionary = order[i]
		var pts := int(points.get(car["driver_id"], 0))
		var extra := " (fastest lap)" if car["driver_id"] == sim.fastest_lap["driver_id"] else ""
		var line := "%2d.  %-22s %-10s %s%s" % [i + 1, car["full_name"], sim.gap_text(car, order[0]),
			("%d pts" % pts) if pts > 0 else "", extra]
		list.add_child(_label(line, 18, Color("#FFD166") if car["is_player"] else TEXT))
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	buttons.add_child(_button("Race again", _race_again, 220))
	buttons.add_child(_button("Back to menu", _back, 220))


# --- Actions ----------------------------------------------------------------

func _set_speed(value: int) -> void:
	speed = value
	for s in _speed_buttons:
		_speed_buttons[s].disabled = s == value


func _toggle_pause() -> void:
	paused = not paused
	_pause_button.text = "Play" if paused else "Pause"


func _set_mode(driver_id: String, mode: String) -> void:
	sim.set_mode(driver_id, mode)
	_update_ui()


func _pit(driver_id: String) -> void:
	sim.request_pit(driver_id)
	_update_ui()


func _race_again() -> void:
	Game.start_test_race()


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


# --- Small helpers ------------------------------------------------------------

func _label(text: String, font_size: int = 20, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, action: Callable, min_width: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 60)
	b.pressed.connect(action)
	return b


func _pad(child: Control) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 8)
	m.add_child(child)
	return m


func _box(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_content_margin_all(10)
	s.set_corner_radius_all(8)
	return s
