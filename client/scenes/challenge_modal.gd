class_name ChallengeModal
extends PanelContainer

const WeeklyChallengeScript := preload("res://core/weekly_challenge.gd")

signal play_challenge_requested(spec: Dictionary)
signal rankings_requested
signal closed

var _profile
var _week_lbl: Label
var _today_box: VBoxContainer
var _days_box: VBoxContainer

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(580, 470)
	offset_left = -290
	offset_right = 290
	offset_top = -235
	offset_bottom = 235

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.13, 0.98)
	style.border_color = Color(0.92, 0.74, 0.28, 0.96)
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
	title.text = "WEEKLY CHALLENGE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 19)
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

	_week_lbl = Label.new()
	_week_lbl.add_theme_font_size_override("font_size", 12)
	_week_lbl.add_theme_color_override("font_color", Color(0.70, 0.84, 1.0))
	vbox.add_child(_week_lbl)

	var today_card := PanelContainer.new()
	var tc_style := StyleBoxFlat.new()
	tc_style.bg_color = Color(0.10, 0.14, 0.23, 1.0)
	tc_style.border_color = Color(0.36, 0.82, 0.54, 0.95)
	tc_style.set_border_width_all(2)
	tc_style.set_corner_radius_all(8)
	tc_style.set_content_margin_all(12)
	today_card.add_theme_stylebox_override("panel", tc_style)
	vbox.add_child(today_card)

	_today_box = VBoxContainer.new()
	_today_box.add_theme_constant_override("separation", 6)
	today_card.add_child(_today_box)

	var sched_hdr := Label.new()
	sched_hdr.text = "THIS WEEK'S DAILY SCENARIOS (BEST SCORE PER DAY COUNTS TOWARD TOTAL)"
	sched_hdr.add_theme_font_size_override("font_size", 10)
	sched_hdr.add_theme_color_override("font_color", Color(0.62, 0.74, 0.90))
	vbox.add_child(sched_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 195)
	vbox.add_child(scroll)

	_days_box = VBoxContainer.new()
	_days_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_days_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_days_box)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	vbox.add_child(footer)

	var rank_btn := Button.new()
	rank_btn.text = "Weekly Rankings & Standings"
	rank_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rank_btn.custom_minimum_size = Vector2(0, 40)
	var rb_style := StyleBoxFlat.new()
	rb_style.bg_color = Color(0.14, 0.20, 0.34, 1.0)
	rb_style.border_color = Color(0.86, 0.70, 0.28, 0.95)
	rb_style.set_border_width_all(1)
	rb_style.set_corner_radius_all(6)
	rank_btn.add_theme_stylebox_override("normal", rb_style)
	rank_btn.pressed.connect(func():
		visible = false
		rankings_requested.emit()
	)
	footer.add_child(rank_btn)

func open(profile) -> void:
	_profile = profile
	visible = true
	_refresh()

func _refresh() -> void:
	if _today_box == null or _days_box == null:
		return
	for ch: Node in _today_box.get_children():
		ch.queue_free()
	for ch: Node in _days_box.get_children():
		ch.queue_free()

	var sched: Array[Dictionary] = WeeklyChallengeScript.get_week_schedule()
	var today: Dictionary = WeeklyChallengeScript.get_today_challenge()
	var week_key: String = WeeklyChallengeScript.get_week_key()
	var summary: Dictionary = _profile.get_weekly_challenge_summary(week_key) if _profile != null else {"total_points": 0, "days_completed": 0, "days": {}}
	var days_done: Dictionary = summary.get("days", {})

	_week_lbl.text = "Season %s   ·   Cumulative Total: %d pts   ·   %d / 7 Days Completed" % [
		week_key,
		int(summary.get("total_points", 0)),
		int(summary.get("days_completed", 0)),
	]

	var top_row := HBoxContainer.new()
	_today_box.add_child(top_row)
	var td_title := Label.new()
	td_title.text = "TODAY (%s): %s" % [str(today.get("day_name", "")), str(today.get("title", ""))]
	td_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	td_title.add_theme_font_size_override("font_size", 15)
	td_title.add_theme_color_override("font_color", Color(0.45, 0.98, 0.62))
	top_row.add_child(td_title)

	var td_rec: Dictionary = days_done.get(str(today.get("day_key", "")), {})
	var td_score_lbl := Label.new()
	if not td_rec.is_empty():
		td_score_lbl.text = "Best: %d pts %s" % [int(td_rec.get("score", 0)), "★".repeat(int(td_rec.get("stars", 0)))]
		td_score_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	else:
		td_score_lbl.text = "Not attempted yet"
		td_score_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	td_score_lbl.add_theme_font_size_override("font_size", 12)
	top_row.add_child(td_score_lbl)

	var meta_lbl := Label.new()
	meta_lbl.text = WeeklyChallengeScript.format_challenge_meta(today)
	meta_lbl.add_theme_font_size_override("font_size", 12)
	meta_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	_today_box.add_child(meta_lbl)

	var strat_lbl := Label.new()
	strat_lbl.text = "Strategy: " + str(today.get("strategy", ""))
	strat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strat_lbl.add_theme_font_size_override("font_size", 12)
	strat_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.62))
	_today_box.add_child(strat_lbl)

	var play_td := Button.new()
	play_td.text = "Replay Today's Challenge" if not td_rec.is_empty() else "Play Today's Challenge"
	play_td.custom_minimum_size = Vector2(0, 36)
	var p_style := StyleBoxFlat.new()
	p_style.bg_color = Color(0.15, 0.50, 0.32, 1.0)
	p_style.border_color = Color(0.38, 0.90, 0.58, 1.0)
	p_style.set_border_width_all(1)
	p_style.set_corner_radius_all(6)
	play_td.add_theme_stylebox_override("normal", p_style)
	play_td.pressed.connect(func():
		visible = false
		play_challenge_requested.emit(today)
	)
	_today_box.add_child(play_td)

	for spec: Dictionary in sched:
		var d_key: String = str(spec["day_key"])
		var rec: Dictionary = days_done.get(d_key, {})
		var is_today := bool(spec.get("is_today", false))
		var is_future := bool(spec.get("is_future", false))

		var row := PanelContainer.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.12, 0.18, 0.28, 1.0) if is_today else Color(0.09, 0.12, 0.19, 1.0)
		rs.border_color = Color(0.38, 0.88, 0.56) if is_today else (Color(0.24, 0.32, 0.48) if not is_future else Color(0.16, 0.20, 0.28))
		rs.set_border_width_all(1)
		rs.set_corner_radius_all(6)
		rs.set_content_margin_all(8)
		row.add_theme_stylebox_override("panel", rs)
		_days_box.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)

		var day_lbl := Label.new()
		day_lbl.text = "%s\n%s" % [str(spec["day_name"]), d_key.substr(5)]
		day_lbl.custom_minimum_size = Vector2(46, 0)
		day_lbl.add_theme_font_size_override("font_size", 11)
		day_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.62) if is_today else Color(0.68, 0.78, 0.94))
		hb.add_child(day_lbl)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 2)
		hb.add_child(info_vb)

		var t_lbl := Label.new()
		t_lbl.text = str(spec["title"]) + ("  [TODAY]" if is_today else "")
		t_lbl.add_theme_font_size_override("font_size", 13)
		t_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45) if is_today else Color.WHITE)
		info_vb.add_child(t_lbl)

		var m_lbl := Label.new()
		m_lbl.text = WeeklyChallengeScript.format_challenge_meta(spec)
		m_lbl.add_theme_font_size_override("font_size", 11)
		m_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.92))
		info_vb.add_child(m_lbl)

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(98, 30)
		act_btn.add_theme_font_size_override("font_size", 11)
		if is_future:
			act_btn.text = "Locked"
			act_btn.disabled = true
		else:
			var sc := int(rec.get("score", -1))
			act_btn.text = ("✓ %d" % sc) if sc >= 0 else "Play"
			var spec_copy := spec.duplicate()
			act_btn.pressed.connect(func():
				visible = false
				play_challenge_requested.emit(spec_copy)
			)
		hb.add_child(act_btn)
