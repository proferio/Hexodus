class_name TitleOverlay
extends ColorRect

signal continue_pressed
signal new_solo_pressed
signal weekly_challenge_pressed
signal online_pressed
signal guide_pressed
signal tutorial_pressed
signal leaderboard_pressed
signal toggle_fullscreen_pressed
signal quit_pressed

var _display_btn: Button = null

func set_fullscreen_label(is_fullscreen: bool) -> void:
	if _display_btn != null:
		_display_btn.text = "Display: Fullscreen (F11)" if is_fullscreen else "Display: Windowed (F11)"

func _make_btn_style(bg: Color, border: Color, border_w: int = 1, radius: int = 9) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(10)
	return s

func setup(has_saved: bool, state: GameState, challenge_label: String = "", profile = null, is_desktop: bool = false, is_fullscreen: bool = true) -> void:
	_display_btn = null
	for ch: Node in get_children():
		ch.queue_free()

	name = "TitleOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.05, 0.10, 0.86)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.06, 0.09, 0.16, 0.98)
	card_style.border_color = Color(0.88, 0.72, 0.30, 0.95)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(16)
	card_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	card_style.shadow_size = 18
	card_style.content_margin_left = 24
	card_style.content_margin_right = 24
	card_style.content_margin_top = 18
	card_style.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	card.add_child(vbox)

	# Framed Panoramic Hero Banner (warm painted diorama key art)
	var hero_path := "res://assets/menu_hero.png"
	if ResourceLoader.exists(hero_path):
		var hero_frame := PanelContainer.new()
		hero_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		hero_frame.custom_minimum_size = Vector2(532, 192)
		var hero_style := StyleBoxFlat.new()
		hero_style.bg_color = Color(0.06, 0.09, 0.16, 1.0)
		hero_style.border_color = Color(0.88, 0.72, 0.30, 0.92)
		hero_style.set_border_width_all(2)
		hero_style.set_corner_radius_all(10)
		hero_style.set_content_margin_all(2)
		hero_frame.add_theme_stylebox_override("panel", hero_style)
		vbox.add_child(hero_frame)

		var hero_tex := TextureRect.new()
		hero_tex.texture = load(hero_path)
		hero_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hero_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hero_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hero_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hero_frame.add_child(hero_tex)
	else:
		var art_row := HBoxContainer.new()
		art_row.alignment = BoxContainer.ALIGNMENT_CENTER
		art_row.add_theme_constant_override("separation", 18)
		vbox.add_child(art_row)
		for sp_path: String in [
			"res://assets/sprites/unit_swordsman.png",
			"res://assets/sprites/city_castle.png",
			"res://assets/sprites/unit_knight.png",
		]:
			if ResourceLoader.exists(sp_path):
				var tr := TextureRect.new()
				tr.texture = load(sp_path)
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				tr.custom_minimum_size = Vector2(46, 46)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				art_row.add_child(tr)

	var title_lbl := Label.new()
	title_lbl.text = "HEXODUS"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 38)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.89, 0.44))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "ISOMETRIC TURN-BASED STRATEGY"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", Color(0.66, 0.78, 0.94))
	vbox.add_child(sub_lbl)

	if profile != null:
		var prof_pill := PanelContainer.new()
		prof_pill.add_theme_stylebox_override("panel", _make_btn_style(Color(0.09, 0.13, 0.21, 0.95), Color(0.24, 0.34, 0.52, 0.85), 1, 8))
		var prof_lbl := Label.new()
		prof_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prof_lbl.add_theme_font_size_override("font_size", 12)
		prof_lbl.add_theme_color_override("font_color", Color(0.78, 0.88, 1.0))
		prof_lbl.text = "%s (%d ELO)  ·  %dW-%dL  ·  %d/15 ★" % [
			profile.get_rank_tier(), int(profile.elo), int(profile.wins), int(profile.losses), profile.get_total_tribe_stars()
		]
		prof_pill.add_child(prof_lbl)
		vbox.add_child(prof_pill)

	vbox.add_child(HSeparator.new())

	var btn_emerald := _make_btn_style(Color(0.14, 0.48, 0.31, 1.0), Color(0.36, 0.86, 0.56, 1.0), 2)
	var btn_emerald_hov := _make_btn_style(Color(0.19, 0.59, 0.39, 1.0), Color(0.46, 0.94, 0.64, 1.0), 2)
	var btn_royal := _make_btn_style(Color(0.16, 0.30, 0.54, 1.0), Color(0.42, 0.68, 0.96, 1.0), 2)
	var btn_royal_hov := _make_btn_style(Color(0.21, 0.38, 0.66, 1.0), Color(0.54, 0.78, 1.0, 1.0), 2)
	var btn_slate := _make_btn_style(Color(0.12, 0.17, 0.27, 1.0), Color(0.32, 0.44, 0.66, 1.0), 1)
	var btn_slate_hov := _make_btn_style(Color(0.17, 0.24, 0.37, 1.0), Color(0.44, 0.58, 0.84, 1.0), 1)
	var btn_gold := _make_btn_style(Color(0.22, 0.17, 0.07, 1.0), Color(0.94, 0.76, 0.28, 1.0), 2)
	var btn_gold_hov := _make_btn_style(Color(0.30, 0.23, 0.09, 1.0), Color(1.0, 0.86, 0.40, 1.0), 2)

	if has_saved and state != null:
		var cont_btn := Button.new()
		var tag := state.challenge_title if state.challenge_title != "" else state.get_current_player().name
		cont_btn.text = "Continue Match  ·  Turn %d (%s)" % [state.turn, tag]
		cont_btn.custom_minimum_size = Vector2(0, 48)
		cont_btn.add_theme_font_size_override("font_size", 15)
		cont_btn.add_theme_stylebox_override("normal", btn_emerald)
		cont_btn.add_theme_stylebox_override("hover", btn_emerald_hov)
		cont_btn.pressed.connect(func():
			visible = false
			continue_pressed.emit()
		)
		vbox.add_child(cont_btn)

	# 2-Column Primary Row: New Solo & Online Multiplayer
	var primary_row := HBoxContainer.new()
	primary_row.add_theme_constant_override("separation", 10)
	vbox.add_child(primary_row)

	var new_solo_btn := Button.new()
	new_solo_btn.text = "New Solo Match"
	new_solo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_solo_btn.custom_minimum_size = Vector2(0, 48)
	new_solo_btn.add_theme_font_size_override("font_size", 15)
	new_solo_btn.add_theme_stylebox_override("normal", btn_slate if has_saved else btn_emerald)
	new_solo_btn.add_theme_stylebox_override("hover", btn_slate_hov if has_saved else btn_emerald_hov)
	new_solo_btn.pressed.connect(func():
		visible = false
		new_solo_pressed.emit()
	)
	primary_row.add_child(new_solo_btn)

	var online_btn := Button.new()
	online_btn.text = "Online Multiplayer"
	online_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	online_btn.custom_minimum_size = Vector2(0, 48)
	online_btn.add_theme_font_size_override("font_size", 15)
	online_btn.add_theme_stylebox_override("normal", btn_royal)
	online_btn.add_theme_stylebox_override("hover", btn_royal_hov)
	online_btn.pressed.connect(func():
		visible = false
		online_pressed.emit()
	)
	primary_row.add_child(online_btn)

	# Featured Weekly Challenge Banner
	var ch_btn := Button.new()
	ch_btn.text = "★ " + (challenge_label if challenge_label != "" else "Weekly Challenge")
	ch_btn.custom_minimum_size = Vector2(0, 46)
	ch_btn.add_theme_font_size_override("font_size", 14)
	ch_btn.add_theme_stylebox_override("normal", btn_gold)
	ch_btn.add_theme_stylebox_override("hover", btn_gold_hov)
	ch_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45))
	ch_btn.pressed.connect(func():
		visible = false
		weekly_challenge_pressed.emit()
	)
	vbox.add_child(ch_btn)

	# 3-Column Utility Row
	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 8)
	vbox.add_child(util_row)

	for u_spec: Array in [
		["Rankings", leaderboard_pressed],
		["Tutorial", tutorial_pressed],
		["How to Play", guide_pressed],
	]:
		var ub := Button.new()
		ub.text = u_spec[0]
		ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ub.custom_minimum_size = Vector2(0, 42)
		ub.add_theme_font_size_override("font_size", 13)
		ub.add_theme_stylebox_override("normal", btn_slate)
		ub.add_theme_stylebox_override("hover", btn_slate_hov)
		var sig: Signal = u_spec[1]
		ub.pressed.connect(func():
			visible = false
			sig.emit()
		)
		util_row.add_child(ub)

	if is_desktop:
		var desk_row := HBoxContainer.new()
		desk_row.add_theme_constant_override("separation", 8)
		vbox.add_child(desk_row)

		_display_btn = Button.new()
		set_fullscreen_label(is_fullscreen)
		_display_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_display_btn.custom_minimum_size = Vector2(0, 36)
		_display_btn.add_theme_font_size_override("font_size", 12)
		_display_btn.add_theme_stylebox_override("normal", btn_slate)
		_display_btn.add_theme_stylebox_override("hover", btn_slate_hov)
		_display_btn.pressed.connect(func(): toggle_fullscreen_pressed.emit())
		desk_row.add_child(_display_btn)

		var quit_btn := Button.new()
		quit_btn.text = "Quit to Desktop"
		quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quit_btn.custom_minimum_size = Vector2(0, 36)
		quit_btn.add_theme_font_size_override("font_size", 12)
		quit_btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.20, 0.11, 0.13, 1.0), Color(0.58, 0.28, 0.32, 1.0), 1))
		quit_btn.add_theme_stylebox_override("hover", _make_btn_style(Color(0.30, 0.14, 0.17, 1.0), Color(0.84, 0.38, 0.42, 1.0), 1))
		quit_btn.pressed.connect(func(): quit_pressed.emit())
		desk_row.add_child(quit_btn)

	var foot_lbl := Label.new()
	foot_lbl.text = "Expand Cities  ·  Master Tech  ·  Conquer or Outscore"
	foot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot_lbl.add_theme_font_size_override("font_size", 11)
	foot_lbl.add_theme_color_override("font_color", Color(0.50, 0.60, 0.76))
	vbox.add_child(foot_lbl)
