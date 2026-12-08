extends Control
## Draws the track and the cars, top-down. Reads positions from a RaceSim.

const CAR_RADIUS := 10.0

var sim: RefCounted
var highlight_ids: Array = []

var _curve := Curve2D.new()
var _length := 1.0
var _layout: Array = []


func set_track(layout: Array) -> void:
	_layout = layout
	_rebuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_rebuild()


func _rebuild() -> void:
	_curve = Curve2D.new()
	if _layout.size() < 3 or size.x < 10.0:
		return
	var points: Array = []
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for p in _layout:
		var v := Vector2(float(p[0]), float(p[1]))
		points.append(v)
		min_p = min_p.min(v)
		max_p = max_p.max(v)
	var margin := 40.0
	var span := max_p - min_p
	var scale_factor := minf((size.x - margin * 2) / maxf(span.x, 0.001), (size.y - margin * 2) / maxf(span.y, 0.001))
	var offset := (size - span * scale_factor) / 2.0
	var count := points.size()
	for i in count + 1:
		var p: Vector2 = (points[i % count] - min_p) * scale_factor + offset
		var prev: Vector2 = (points[(i - 1 + count) % count] - min_p) * scale_factor + offset
		var next: Vector2 = (points[(i + 1) % count] - min_p) * scale_factor + offset
		var handle := (next - prev) / 6.0
		_curve.add_point(p, -handle, handle)
	_length = maxf(_curve.get_baked_length(), 1.0)
	queue_redraw()


func point_at(fraction: float) -> Vector2:
	return _curve.sample_baked(fposmod(fraction, 1.0) * _length)


func _draw() -> void:
	if _curve.point_count < 2:
		return
	var line := _curve.get_baked_points()
	draw_polyline(line, Color("#3A3F4B"), 34.0, true)
	draw_polyline(line, Color("#5A606E"), 26.0, true)
	# Overtaking zones in green.
	if sim != null:
		for zone in sim.track.get("overtaking_zones", []):
			var pts := PackedVector2Array()
			var steps := 16
			for s in steps + 1:
				pts.append(point_at(lerpf(float(zone[0]), float(zone[1]), s / float(steps))))
			draw_polyline(pts, Color(0.35, 0.8, 0.45, 0.45), 26.0, true)
	# Start/finish line.
	var start := point_at(0.0)
	var dir := (point_at(0.005) - start).normalized()
	var normal := Vector2(-dir.y, dir.x)
	draw_line(start - normal * 16.0, start + normal * 16.0, Color.WHITE, 4.0)
	if sim == null:
		return
	# Cars in the pits wait in a row beside the start line.
	var pit_slot := 0
	var font := get_theme_default_font()
	var order: Array = sim.standings()
	order.reverse()  # draw the leader last so it sits on top
	for car in order:
		var pos: Vector2
		if car["status"] == "dnf":
			continue
		if car["status"] == "pit":
			pos = start + normal * (40.0 + pit_slot * 22.0)
			pit_slot += 1
		elif car["status"] == "finished" and sim.finished:
			continue
		else:
			pos = point_at(float(car["distance"]))
		var color := Color(car["color"])
		var is_player: bool = car["is_player"]
		draw_circle(pos, CAR_RADIUS + 2.0, Color.WHITE if is_player else Color(0, 0, 0, 0.6))
		draw_circle(pos, CAR_RADIUS, color)
		if is_player or highlight_ids.has(car["driver_id"]):
			draw_string(font, pos + Vector2(14, -10), car["code"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
