class_name MatchGraph
extends Control

var _history: Array[Dictionary] = []
var _players: Array[PlayerState] = []
var _metric: String = "scores"
var _winner_id: int = -1

func _init() -> void:
	custom_minimum_size = Vector2(490, 125)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

func set_data(history: Array[Dictionary], players: Array[PlayerState], metric: String = "scores", winner_id: int = -1) -> void:
	_history = history
	_players = players
	_metric = metric
	_winner_id = winner_id
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 30.0:
		return

	# Dark inset panel background & border
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.07, 0.11, 0.95), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.34, 0.50, 0.85), false, 1.0)

	var pad_l := 44.0
	var pad_r := 14.0
	var pad_t := 12.0
	var pad_b := 22.0
	var plot_w := maxf(10.0, w - pad_l - pad_r)
	var plot_h := maxf(10.0, h - pad_t - pad_b)
	var font := ThemeDB.fallback_font

	if _history.is_empty() or _players.is_empty():
		draw_string(font, Vector2(pad_l + 8.0, pad_t + plot_h * 0.5), "No turn history recorded", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.55, 0.62, 0.74))
		return

	var max_val := 1
	for entry: Dictionary in _history:
		var m_map: Dictionary = entry.get(_metric, {})
		for p: PlayerState in _players:
			max_val = maxi(max_val, int(m_map.get(p.id, 0)))

	# Horizontal gridlines (bottom, mid, top)
	for g_idx: int in range(3):
		var frac := float(g_idx) / 2.0
		var gy := pad_t + plot_h * (1.0 - frac)
		draw_line(Vector2(pad_l, gy), Vector2(pad_l + plot_w, gy), Color(0.22, 0.28, 0.40, 0.55), 1.0)

	# Y-axis labels
	var max_lbl := "%d★/t" % max_val if _metric == "incomes" else str(max_val)
	draw_string(font, Vector2(4.0, pad_t + 10.0), max_lbl, HORIZONTAL_ALIGNMENT_LEFT, int(pad_l - 6.0), 10, Color(0.62, 0.72, 0.88))
	draw_string(font, Vector2(4.0, pad_t + plot_h), "0", HORIZONTAL_ALIGNMENT_LEFT, int(pad_l - 6.0), 10, Color(0.50, 0.58, 0.72))

	# X-axis turn labels (start, mid, end)
	var n := _history.size()
	var x_indices: Array[int] = [0]
	if n >= 3:
		x_indices.append(n / 2)
	if n >= 2:
		x_indices.append(n - 1)
	for xi: int in x_indices:
		var tx := pad_l + (plot_w * 0.5 if n == 1 else (float(xi) / float(n - 1)) * plot_w)
		var t_lbl := "T%d" % int(_history[xi].get("turn", xi + 1))
		draw_string(font, Vector2(tx - 10.0, h - 6.0), t_lbl, HORIZONTAL_ALIGNMENT_LEFT, 36, 10, Color(0.58, 0.68, 0.84))

	# Plot each player's series
	for p: PlayerState in _players:
		var pts := PackedVector2Array()
		for i: int in range(n):
			var px := pad_l + (plot_w * 0.5 if n == 1 else (float(i) / float(n - 1)) * plot_w)
			var val := float(int(_history[i].get(_metric, {}).get(p.id, 0)))
			var py := pad_t + plot_h * (1.0 - clampf(val / float(max_val), 0.0, 1.0))
			pts.append(Vector2(px, py))
		var line_w := 3.0 if p.id == _winner_id else 2.2
		if pts.size() >= 2:
			draw_polyline(pts, p.color, line_w, true)
		if not pts.is_empty():
			draw_circle(pts[-1], 3.8 if p.id == _winner_id else 2.8, p.color)
