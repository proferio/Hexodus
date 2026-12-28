class_name LeaderboardModal
extends PanelContainer

const WeeklyChallengeScript := preload("res://core/weekly_challenge.gd")

signal tab_requested(board: String)
signal closed

var _profile
var _my_player_id: String = ""
var _my_name: String = "Commander"
var _active_tab: String = "profile"
var _tab_btns: Dictionary = {}
var _body_box: VBoxContainer
var _compare_lbl: Label
var _cached_boards: Dictionary = {} # board -> Array
var _offline_boards: Dictionary = {} # board -> bool

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(620, 450)
	offset_left = -310
	offset_right = 310
	offset_top = -225
	offset_bottom = 225

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.13, 0.98)
	style.border_color = Color(0.86, 0.70, 0.28, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(18)
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "RANKINGS & PROFILE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	hdr.add_child(title)

	var close_b := Button.new()
	close_b.text = "✕"
	close_b.custom_minimum_size = Vector2(44, 40)
	close_b.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hdr.add_child(close_b)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	vbox.add_child(tabs_row)
	for spec: Array in [["profile", "My Profile & Tribes"], ["weekly", "Weekly Challenge"], ["perfection", "Perfection Scores"], ["elo", "Online ELO Ladder"]]:
		var key: String = spec[0]
		var b := Button.new()
		b.text = spec[1]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(func(): _select_tab(key))
		tabs_row.add_child(b)
		_tab_btns[key] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 235)
	vbox.add_child(scroll)

	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_body_box)

	_compare_lbl = Label.new()
	_compare_lbl.text = "Select a rival on the leaderboard to compare side-by-side."
	_compare_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_compare_lbl.add_theme_font_size_override("font_size", 12)
	_compare_lbl.add_theme_color_override("font_color", Color(0.66, 0.78, 0.94))
	vbox.add_child(_compare_lbl)

func open(profile, my_pid: String, my_name: String, initial_tab: String = "") -> void:
	_profile = profile
	_my_player_id = my_pid
	_my_name = my_name
	if initial_tab != "" and _tab_btns.has(initial_tab):
		_active_tab = initial_tab
	visible = true
	_select_tab(_active_tab)

func open_tab(profile, my_pid: String, my_name: String, tab_key: String) -> void:
	open(profile, my_pid, my_name, tab_key)

func set_board_rows(board: String, rows: Array) -> void:
	_cached_boards[board] = rows
	if not rows.is_empty():
		_offline_boards[board] = false
	if visible and _active_tab == board:
		_render_current_tab()

func set_board_offline(board: String) -> void:
	_offline_boards[board] = true
	if visible and _active_tab == board:
		_render_current_tab()

func sync_remote_elo(info: Dictionary) -> void:
	if _profile == null or info.is_empty():
		return
	if info.has("elo"):
		_profile.elo = int(info["elo"])
		_profile.save_profile()
	if visible and _active_tab == "profile":
		_render_current_tab()

func _select_tab(tab_key: String) -> void:
	_active_tab = tab_key
	for k: String in _tab_btns.keys():
		(_tab_btns[k] as Button).button_pressed = (k == tab_key)
	_render_current_tab()
	if tab_key == "perfection" or tab_key == "elo" or tab_key == "weekly":
		tab_requested.emit(tab_key)

func _render_current_tab() -> void:
	if _body_box == null:
		return
	for ch: Node in _body_box.get_children():
		ch.queue_free()
	if _active_tab == "profile":
		_compare_lbl.text = "Finish matches in Might, Domination, or Perfection to earn Tribe Stars & climb ELO."
		_render_profile()
	elif _active_tab == "weekly":
		_compare_lbl.text = "Weekly standings rank players by cumulative total points across the 7 daily challenges."
		_render_weekly()
	else:
		_compare_lbl.text = "Click any player row to compare stats vs you (%s)." % _my_name
		_render_board(_active_tab)

func _render_profile() -> void:
	if _profile == null:
		return
	var kpi_row := HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 8)
	_body_box.add_child(kpi_row)
	for kpi: Array in [
		["ONLINE ELO", "%d · %s" % [_profile.elo, _profile.get_rank_tier()], Color(0.45, 0.92, 1.0)],
		["RECORD", "%dW - %dL" % [_profile.wins, _profile.losses], Color(0.55, 0.96, 0.65)],
		["BEST PERFECTION", str(_profile.best_perfection), Color(1.0, 0.86, 0.38)],
		["TRIBE STARS", "%d / 15 ★" % _profile.get_total_tribe_stars(), Color(1.0, 0.84, 0.30)],
	]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(0.10, 0.14, 0.21, 1.0)
		cs.border_color = Color(0.24, 0.34, 0.52, 1.0)
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(6)
		cs.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", cs)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		card.add_child(vb)
		var kl := Label.new()
		kl.text = kpi[0]
		kl.add_theme_font_size_override("font_size", 9)
		kl.add_theme_color_override("font_color", Color(0.58, 0.68, 0.84))
		vb.add_child(kl)
		var vl := Label.new()
		vl.text = kpi[1]
		vl.add_theme_font_size_override("font_size", 14)
		vl.add_theme_color_override("font_color", kpi[2])
		vb.add_child(vl)
		kpi_row.add_child(card)

	var t_hdr := Label.new()
	t_hdr.text = "TRIBE MASTERY"
	t_hdr.add_theme_font_size_override("font_size", 11)
	t_hdr.add_theme_color_override("font_color", Color(0.65, 0.76, 0.92))
	_body_box.add_child(t_hdr)

	for tid: int in [GameTypes.TribeId.AZURE, GameTypes.TribeId.NORD, GameTypes.TribeId.DUNE, GameTypes.TribeId.KRAG, GameTypes.TribeId.TIDE]:
		var info: Dictionary = GameTypes.TRIBE_INFO[tid]
		var rec: Dictionary = _profile.tribe_best.get(str(tid), {"stars": 0, "rating": 0, "score": 0})
		var st := int(rec.get("stars", 0))
		var row := PanelContainer.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.09, 0.12, 0.19, 1.0)
		rs.border_color = (info["color"] as Color).darkened(0.25)
		rs.set_border_width_all(1)
		rs.set_corner_radius_all(6)
		rs.set_content_margin_all(7)
		row.add_theme_stylebox_override("panel", rs)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(10, 18)
		dot.color = info["color"]
		hb.add_child(dot)
		var nl := Label.new()
		nl.text = info["name"]
		nl.custom_minimum_size = Vector2(90, 0)
		nl.add_theme_font_size_override("font_size", 13)
		hb.add_child(nl)
		var stars_lbl := Label.new()
		stars_lbl.text = "★".repeat(st) + "☆".repeat(3 - st)
		stars_lbl.custom_minimum_size = Vector2(64, 0)
		stars_lbl.add_theme_font_size_override("font_size", 13)
		stars_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28) if st > 0 else Color(0.42, 0.48, 0.58))
		hb.add_child(stars_lbl)
		var detail := Label.new()
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		detail.text = ("Best %d%% · %d pts" % [int(rec.get("rating", 0)), int(rec.get("score", 0))]) if int(rec.get("score", 0)) > 0 else "No completed match yet"
		detail.add_theme_font_size_override("font_size", 12)
		detail.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98) if int(rec.get("score", 0)) > 0 else Color(0.50, 0.56, 0.66))
		hb.add_child(detail)
		_body_box.add_child(row)

func _render_board(board: String) -> void:
	if bool(_offline_boards.get(board, false)):
		var off_lbl := Label.new()
		off_lbl.text = "Offline mode — showing local standings. Global rankings sync when online."
		off_lbl.add_theme_font_size_override("font_size", 11)
		off_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
		_body_box.add_child(off_lbl)
	var rows: Array = _cached_boards.get(board, [])
	if rows.is_empty():
		# Offline fallback from local profile
		if _profile != null:
			rows = [{
				"player_id": _my_player_id,
				"display_name": _my_name + " (Local)",
				"elo": _profile.elo,
				"wins": _profile.wins,
				"losses": _profile.losses,
				"score": _profile.best_perfection,
				"rating_pct": int(_profile.recent_matches[0].get("rating_pct", 0)) if not _profile.recent_matches.is_empty() else 0,
				"stars": int(_profile.recent_matches[0].get("stars", 0)) if not _profile.recent_matches.is_empty() else 0,
				"tribe_id": int(_profile.recent_matches[0].get("tribe_id", 0)) if not _profile.recent_matches.is_empty() else 0,
			}]
	if rows.is_empty():
		var empty := Label.new()
		empty.text = "No scores recorded yet."
		_body_box.add_child(empty)
		return

	for idx: int in range(rows.size()):
		var r: Dictionary = rows[idx]
		var is_me := str(r.get("player_id", "")) == _my_player_id and _my_player_id != ""
		var btn := Button.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.14, 0.22, 0.34, 1.0) if is_me else Color(0.09, 0.12, 0.19, 1.0)
		rs.border_color = Color(0.40, 0.85, 1.0) if is_me else Color(0.22, 0.28, 0.40)
		rs.set_border_width_all(1)
		rs.set_corner_radius_all(6)
		rs.set_content_margin_all(7)
		btn.add_theme_stylebox_override("normal", rs)
		var pname := str(r.get("display_name", "Commander"))
		if board == "elo":
			btn.text = "#%d   %s%s   —   %d ELO   (%dW-%dL)" % [
				idx + 1, pname, " (You)" if is_me else "",
				int(r.get("elo", 1000)), int(r.get("wins", 0)), int(r.get("losses", 0))
			]
		else:
			var t_id := int(r.get("tribe_id", 0))
			var t_name: String = GameTypes.TRIBE_INFO.get(t_id, {}).get("name", "Azure")
			var st := int(r.get("stars", 0))
			btn.text = "#%d   %s%s   [%s]   —   %d pts (%d%% %s)" % [
				idx + 1, pname, " (You)" if is_me else "",
				t_name, int(r.get("score", 0)), int(r.get("rating_pct", 0)), "★".repeat(st)
			]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func():
			if board == "elo" and _profile != null:
				var diff: int = int(_profile.elo) - int(r.get("elo", 1000))
				_compare_lbl.text = "You (%d ELO) vs %s (%d ELO): %s%d ELO" % [int(_profile.elo), pname, int(r.get("elo", 1000)), "+" if diff >= 0 else "", diff]
			elif _profile != null:
				var diff: int = int(_profile.best_perfection) - int(r.get("score", 0))
				_compare_lbl.text = "Your Best (%d) vs %s (%d): %s%d pts" % [int(_profile.best_perfection), pname, int(r.get("score", 0)), "+" if diff >= 0 else "", diff]
		)
		_body_box.add_child(btn)

func _render_weekly() -> void:
	var week_key: String = WeeklyChallengeScript.get_week_key()
	var my_sum: Dictionary = _profile.get_weekly_challenge_summary(week_key) if _profile != null else {"total_points": 0, "days_completed": 0, "days": {}}
	var my_total: int = int(my_sum.get("total_points", 0))
	var my_days: int = int(my_sum.get("days_completed", 0))

	var banner := PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.12, 0.14, 0.08, 1.0)
	bs.border_color = Color(0.92, 0.74, 0.28, 0.95)
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(6)
	bs.set_content_margin_all(10)
	banner.add_theme_stylebox_override("panel", bs)
	var b_lbl := Label.new()
	b_lbl.text = "SEASON %s   ·   YOUR TOTAL: %d PTS   ·   %d / 7 DAYS" % [week_key, my_total, my_days]
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.add_theme_font_size_override("font_size", 13)
	b_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	banner.add_child(b_lbl)
	_body_box.add_child(banner)

	if bool(_offline_boards.get("weekly", false)):
		var woff_lbl := Label.new()
		woff_lbl.text = "Offline mode — showing local Weekly progress. Global standings sync when online."
		woff_lbl.add_theme_font_size_override("font_size", 11)
		woff_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
		_body_box.add_child(woff_lbl)

	var rows: Array = _cached_boards.get("weekly", []).duplicate()
	if rows.is_empty() and _profile != null:
		rows = [{
			"player_id": _my_player_id,
			"display_name": _my_name + " (Local)",
			"total_points": my_total,
			"days_completed": my_days,
		}]
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("total_points", a.get("score", 0))) > int(b.get("total_points", b.get("score", 0)))
	)

	var rank_hdr := Label.new()
	rank_hdr.text = "WEEKLY TOTAL POINTS STANDINGS"
	rank_hdr.add_theme_font_size_override("font_size", 10)
	rank_hdr.add_theme_color_override("font_color", Color(0.65, 0.76, 0.92))
	_body_box.add_child(rank_hdr)

	for idx: int in range(rows.size()):
		var r: Dictionary = rows[idx]
		var is_me := str(r.get("player_id", "")) == _my_player_id and _my_player_id != ""
		var btn := Button.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.14, 0.22, 0.34, 1.0) if is_me else Color(0.09, 0.12, 0.19, 1.0)
		rs.border_color = Color(0.92, 0.74, 0.28) if is_me else Color(0.22, 0.28, 0.40)
		rs.set_border_width_all(1)
		rs.set_corner_radius_all(6)
		rs.set_content_margin_all(7)
		btn.add_theme_stylebox_override("normal", rs)
		var pname := str(r.get("display_name", "Commander"))
		var pts := int(r.get("total_points", r.get("score", 0)))
		var dc := int(r.get("days_completed", 0))
		btn.text = "#%d   %s%s   —   %d Total Pts   (%d/7 Days)" % [idx + 1, pname, " (You)" if is_me else "", pts, dc]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func():
			var diff: int = my_total - pts
			_compare_lbl.text = "Your Week Total (%d pts) vs %s (%d pts): %s%d pts" % [my_total, pname, pts, "+" if diff >= 0 else "", diff]
		)
		_body_box.add_child(btn)

	var daily_hdr := Label.new()
	daily_hdr.text = "THIS WEEK'S DAILY BREAKDOWN"
	daily_hdr.add_theme_font_size_override("font_size", 10)
	daily_hdr.add_theme_color_override("font_color", Color(0.65, 0.76, 0.92))
	_body_box.add_child(daily_hdr)

	var days_done: Dictionary = my_sum.get("days", {})
	for spec: Dictionary in WeeklyChallengeScript.get_week_schedule():
		var dk: String = str(spec["day_key"])
		var rec: Dictionary = days_done.get(dk, {})
		var dl := Label.new()
		if not rec.is_empty():
			dl.text = "  %s · %s — %d pts %s" % [str(spec["day_name"]), str(spec["title"]), int(rec.get("score", 0)), "★".repeat(int(rec.get("stars", 0)))]
			dl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.65))
		else:
			dl.text = "  %s · %s — %s" % [str(spec["day_name"]), str(spec["title"]), "Locked" if bool(spec.get("is_future", false)) else "Not played"]
			dl.add_theme_color_override("font_color", Color(0.55, 0.62, 0.74))
		dl.add_theme_font_size_override("font_size", 11)
		_body_box.add_child(dl)

	if _profile != null:
		var all_weeks: Array[Dictionary] = _profile.get_all_weekly_totals()
		if all_weeks.size() > 1 or (all_weeks.size() == 1 and str(all_weeks[0]["week_key"]) != week_key):
			var hist_hdr := Label.new()
			hist_hdr.text = "PAST WEEKLY SEASONS"
			hist_hdr.add_theme_font_size_override("font_size", 10)
			hist_hdr.add_theme_color_override("font_color", Color(0.65, 0.76, 0.92))
			_body_box.add_child(hist_hdr)
			for w_item: Dictionary in all_weeks:
				if str(w_item["week_key"]) == week_key:
					continue
				var wl := Label.new()
				wl.text = "  %s — %d Total Pts (%d/7 Days)" % [str(w_item["week_key"]), int(w_item["total_points"]), int(w_item["days_completed"])]
				wl.add_theme_font_size_override("font_size", 11)
				wl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
				_body_box.add_child(wl)
