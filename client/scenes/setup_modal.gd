class_name SetupModal
extends PanelContainer

signal match_started(tribe_id: int, map_type: int, mode: int, size: int, difficulty: int, map_model: int, num_players: int)
signal resign_requested
signal sim_requested(map_type: int, size: int)
signal online_tab_opened
signal online_host_requested(is_public: bool, player_name: String, max_players: int, size_tier: int)
signal online_join_code_requested(code: String, player_name: String)
signal online_quick_match_requested(player_name: String, max_players: int, size_tier: int)
signal online_resume_requested(match_id: String)
signal online_delete_requested(match_id: String)
signal online_refresh_requested
signal cancelled

var selected_tribe: int = GameTypes.TribeId.AZURE
var selected_map: int = GameTypes.MapType.CONTINENTS
var selected_mode: int = GameTypes.GameMode.MIGHT
var selected_size: int = 20
var selected_diff: int = GameTypes.Difficulty.NORMAL
var selected_model: int = -1 # -1 = Random (0..4)
var selected_solo_players: int = 2
var selected_online_players: int = 2
var selected_online_size_tier: int = 1 # 0 = Small, 1 = Medium, 2 = Large
var _active_tab: int = 0 # 0 = Solo vs AI, 1 = Online

var _tab_btns: Dictionary = {}
var _tribe_btns: Dictionary = {}
var _map_btns: Dictionary = {}
var _mode_btns: Dictionary = {}
var _size_btns: Dictionary = {}
var _diff_btns: Dictionary = {}
var _solo_player_btns: Dictionary = {}
var _online_player_btns: Dictionary = {}
var _online_size_btns: Dictionary = {}

var _solo_box: VBoxContainer
var _online_box: VBoxContainer
var _tribe_desc: Label
var _resign_btn: Button
var _online_resign_btn: Button
var _map_desc: Label
var _mode_desc: Label
var _bots_info_lbl: Label
var _solo_summary_lbl: Label
var _online_map_lbl: Label
var _online_name_edit: LineEdit
var _online_code_edit: LineEdit
var _online_status_lbl: Label
var _online_matches_box: VBoxContainer

func _ready() -> void:
	_build_ui()
	_refresh_selection_visuals()

func _build_ui() -> void:
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, 740.0), custom_minimum_size.y)
	for c in get_children():
		c.queue_free()

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	# Header + Mode Tabs
	var title := Label.new()
	title.text = "NEW GAME"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	root.add_child(title)

	root.add_child(_pill_row([
		[0, "SOLO VS AI"],
		[1, "ONLINE MULTIPLAYER"],
	], _tab_btns, func(val: int):
		_active_tab = val
		_refresh_selection_visuals()
		if val == 1:
			online_tab_opened.emit()
	))

	_solo_box = VBoxContainer.new()
	_solo_box.add_theme_constant_override("separation", 12)
	root.add_child(_solo_box)

	_online_box = VBoxContainer.new()
	_online_box.add_theme_constant_override("separation", 10)
	_online_box.visible = false
	root.add_child(_online_box)
	_build_online_tab(_online_box)

	# 1. Tribe Cards
	var tribe_lbl := _section_label("CHOOSE YOUR TRIBE")
	_solo_box.add_child(tribe_lbl)

	var tribe_row := HBoxContainer.new()
	tribe_row.add_theme_constant_override("separation", 8)
	_solo_box.add_child(tribe_row)

	for tid: int in GameTypes.TRIBE_INFO.keys():
		var td: Dictionary = GameTypes.TRIBE_INFO[tid]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 62)
		var tech_name: String = GameTypes.TECH_INFO[td["tech"]]["name"]
		btn.text = "%s\n(%s)" % [td["name"], tech_name]
		btn.pressed.connect(func():
			selected_tribe = tid
			_refresh_selection_visuals()
		)
		tribe_row.add_child(btn)
		_tribe_btns[tid] = btn

	_tribe_desc = _desc_label()
	_solo_box.add_child(_tribe_desc)

	# 2. Map Type & Game Mode (2-column)
	var mid_cols := HBoxContainer.new()
	mid_cols.add_theme_constant_override("separation", 18)
	_solo_box.add_child(mid_cols)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	mid_cols.add_child(left_col)
	left_col.add_child(_section_label("MAP TYPE"))
	var map_row := _pill_row([
		[GameTypes.MapType.CONTINENTS, "Continents"],
		[GameTypes.MapType.ARCHIPELAGO, "Archipelago"],
		[GameTypes.MapType.WATER_WORLD, "Water World"],
		[GameTypes.MapType.DRYLANDS, "Drylands"],
	], _map_btns, func(val: int):
		selected_map = val
		_refresh_selection_visuals()
	)
	left_col.add_child(map_row)
	_map_desc = _desc_label()
	left_col.add_child(_map_desc)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	mid_cols.add_child(right_col)
	right_col.add_child(_section_label("GAME MODE"))
	var mode_row := _pill_row([
		[GameTypes.GameMode.MIGHT, "Might"],
		[GameTypes.GameMode.DOMINATION, "Domination"],
		[GameTypes.GameMode.PERFECTION, "Perfection (30T)"],
	], _mode_btns, func(val: int):
		selected_mode = val
		_refresh_selection_visuals()
	)
	right_col.add_child(mode_row)
	_mode_desc = _desc_label()
	right_col.add_child(_mode_desc)

	# 3. Map Size & AI Difficulty (2-column)
	var bot_cols := HBoxContainer.new()
	bot_cols.add_theme_constant_override("separation", 18)
	_solo_box.add_child(bot_cols)

	var size_col := VBoxContainer.new()
	size_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_col.add_theme_constant_override("separation", 6)
	bot_cols.add_child(size_col)
	size_col.add_child(_section_label("MAP SIZE"))
	var sz_row := _pill_row([
		[12, "Tiny\n12×12"],
		[16, "Small\n16×16"],
		[20, "Normal\n20×20"],
		[26, "Large\n26×26"],
		[32, "Massive\n32×32"],
	], _size_btns, func(val: int):
		selected_size = val
		selected_solo_players = clampi(selected_solo_players, 2, 1 + GameTypes.get_max_bots_for_map_size(selected_size))
		_refresh_selection_visuals()
	)
	for sb: Button in _size_btns.values():
		sb.custom_minimum_size = Vector2(0, 44)
	size_col.add_child(sz_row)

	var diff_col := VBoxContainer.new()
	diff_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_col.add_theme_constant_override("separation", 6)
	bot_cols.add_child(diff_col)
	diff_col.add_child(_section_label("AI DIFFICULTY"))
	diff_col.add_child(_pill_row([
		[GameTypes.Difficulty.EASY, "Easy"],
		[GameTypes.Difficulty.NORMAL, "Normal"],
		[GameTypes.Difficulty.HARD, "Hard"],
		[GameTypes.Difficulty.BRUTAL, "Brutal"],
	], _diff_btns, func(val: int):
		selected_diff = val
		_refresh_selection_visuals()
	))

	# 3b. Opponents (1 - 8 Bots, scaled by Map Size)
	var bots_hdr := HBoxContainer.new()
	_solo_box.add_child(bots_hdr)
	var bots_lbl := _section_label("OPPONENTS (BOTS)")
	bots_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bots_hdr.add_child(bots_lbl)
	_bots_info_lbl = Label.new()
	_bots_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bots_info_lbl.add_theme_font_size_override("font_size", 11)
	_bots_info_lbl.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	bots_hdr.add_child(_bots_info_lbl)

	var bot_items := []
	for bc: int in range(1, 9):
		bot_items.append([bc + 1, str(bc)])
	_solo_box.add_child(_pill_row(bot_items, _solo_player_btns, func(val: int):
		selected_solo_players = val
		_refresh_selection_visuals()
	))

	# 4. Match Summary & Action Buttons
	var sum_panel := PanelContainer.new()
	sum_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.09, 0.13, 0.20), Color(0.24, 0.34, 0.52), 1))
	_solo_box.add_child(sum_panel)
	_solo_summary_lbl = Label.new()
	_solo_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_solo_summary_lbl.add_theme_font_size_override("font_size", 12)
	_solo_summary_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	sum_panel.add_child(_solo_summary_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	_solo_box.add_child(actions)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(100, 44)
	cancel_btn.pressed.connect(func(): cancelled.emit())
	actions.add_child(cancel_btn)

	_resign_btn = Button.new()
	_resign_btn.text = "Resign Match"
	_resign_btn.custom_minimum_size = Vector2(130, 44)
	_resign_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.38, 0.14, 0.16), Color(0.80, 0.35, 0.38), 1))
	_resign_btn.add_theme_stylebox_override("hover", _make_card_style(Color(0.48, 0.18, 0.20), Color(0.92, 0.45, 0.48), 1))
	_resign_btn.pressed.connect(func(): resign_requested.emit())
	actions.add_child(_resign_btn)

	var start_btn := Button.new()
	start_btn.text = "START MATCH"
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.custom_minimum_size = Vector2(0, 44)
	var cta_style := StyleBoxFlat.new()
	cta_style.bg_color = Color(0.16, 0.56, 0.36, 1.0)
	cta_style.border_color = Color(0.35, 0.85, 0.55, 1.0)
	cta_style.set_border_width_all(2)
	cta_style.set_corner_radius_all(8)
	var cta_hover := cta_style.duplicate()
	cta_hover.bg_color = Color(0.20, 0.66, 0.43, 1.0)
	start_btn.add_theme_stylebox_override("normal", cta_style)
	start_btn.add_theme_stylebox_override("hover", cta_hover)
	start_btn.add_theme_font_size_override("font_size", 16)
	start_btn.pressed.connect(func():
		match_started.emit(selected_tribe, selected_map, selected_mode, selected_size, selected_diff, selected_model, selected_solo_players)
	)
	actions.add_child(start_btn)

func set_can_resign(can_resign: bool) -> void:
	if _resign_btn != null:
		_resign_btn.visible = can_resign
		_resign_btn.disabled = not can_resign
	if _online_resign_btn != null:
		_online_resign_btn.visible = can_resign
		_online_resign_btn.disabled = not can_resign

func open_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 1)
	_refresh_selection_visuals()
	if _active_tab == 1:
		online_tab_opened.emit()
	visible = true

func _section_label(text_str: String) -> Label:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.94))
	return lbl

func _desc_label() -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92))
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl

func _pill_row(items: Array, store: Dictionary, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for item: Array in items:
		var val: int = item[0]
		var label: String = item[1]
		var btn := Button.new()
		btn.text = label
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 40)
		btn.pressed.connect(func(): on_pick.call(val))
		row.add_child(btn)
		store[val] = btn
	return row

func _make_card_style(bg: Color, border: Color, border_w: int = 2) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(7)
	st.set_content_margin_all(6)
	return st

func _refresh_selection_visuals() -> void:
	for tid: int in _tribe_btns.keys():
		var btn: Button = _tribe_btns[tid]
		var td: Dictionary = GameTypes.TRIBE_INFO[tid]
		var col: Color = td["color"]
		var active := tid == selected_tribe
		var bg := col.darkened(0.45) if active else Color(0.13, 0.16, 0.22)
		var brd := col.lightened(0.2) if active else Color(0.28, 0.34, 0.45)
		btn.add_theme_stylebox_override("normal", _make_card_style(bg, brd, 3 if active else 1))
		btn.add_theme_stylebox_override("hover", _make_card_style(bg.lightened(0.08), brd, 3 if active else 1))

	var sel_td: Dictionary = GameTypes.TRIBE_INFO[selected_tribe]
	var sel_tech: Dictionary = GameTypes.TECH_INFO[sel_td["tech"]]
	_tribe_desc.text = "Capital: %s  •  Tech: %s  •  Perk: %s" % [sel_td["capital"], sel_tech["name"], sel_td["perk"]]

	_style_pill_group(_tab_btns, _active_tab)
	if _solo_box != null:
		_solo_box.visible = _active_tab == 0
	if _online_box != null:
		_online_box.visible = _active_tab == 1

	var max_bots := GameTypes.get_max_bots_for_map_size(selected_size)
	selected_solo_players = clampi(selected_solo_players, 2, 1 + max_bots)
	var cur_bots := selected_solo_players - 1

	_style_pill_group(_map_btns, selected_map)
	_style_pill_group(_mode_btns, selected_mode)
	_style_pill_group(_size_btns, selected_size)
	_style_pill_group(_diff_btns, selected_diff)
	_style_pill_group(_solo_player_btns, selected_solo_players)
	for num_p: int in _solo_player_btns.keys():
		var b_count := num_p - 1
		var btn: Button = _solo_player_btns[num_p]
		var allowed := b_count <= max_bots
		btn.disabled = not allowed
		if not allowed:
			var req_sz := GameTypes.get_min_map_size_for_bots(b_count)
			btn.tooltip_text = "Requires %d×%d map or larger" % [req_sz, req_sz]
			btn.add_theme_stylebox_override("disabled", _make_card_style(Color(0.09, 0.11, 0.15), Color(0.18, 0.21, 0.28), 1))
			btn.add_theme_color_override("font_disabled_color", Color(0.36, 0.42, 0.52))
		else:
			btn.tooltip_text = "Play vs %d bot%s" % [b_count, "" if b_count == 1 else "s"]

	if _bots_info_lbl != null:
		_bots_info_lbl.text = "%d Bot%s · %d Tribes Total (Max %d on %d×%d)" % [
			cur_bots, "" if cur_bots == 1 else "s", selected_solo_players, max_bots, selected_size, selected_size
		]

	_style_pill_group(_online_player_btns, selected_online_players)
	_style_pill_group(_online_size_btns, selected_online_size_tier)
	if _online_map_lbl != null:
		var sz := GameTypes.get_map_size_for_players(selected_online_players, selected_online_size_tier)
		_online_map_lbl.text = "Map: %d×%d · Continents · Might" % [sz, sz]

	match selected_map:
		GameTypes.MapType.CONTINENTS:
			_map_desc.text = "Balanced landmasses with lakes and coastal ports."
		GameTypes.MapType.ARCHIPELAGO:
			_map_desc.text = "Island chains & sea channels — naval control is key."
		GameTypes.MapType.WATER_WORLD:
			_map_desc.text = "Mostly open ocean with small scattered islands — pure naval warfare."
		GameTypes.MapType.DRYLANDS:
			_map_desc.text = "Mostly land & mountains for fast cavalry & melee."

	match selected_mode:
		GameTypes.GameMode.MIGHT:
			_mode_desc.text = "Capture all enemy capitals — losing your capital eliminates you!"
		GameTypes.GameMode.DOMINATION:
			_mode_desc.text = "Eliminate all rivals — capturing a rival's capital knocks them out!"
		GameTypes.GameMode.PERFECTION:
			_mode_desc.text = "30-turn score race — highest score wins!"

	if _solo_summary_lbl != null:
		var map_names := {
			GameTypes.MapType.CONTINENTS: "Continents",
			GameTypes.MapType.ARCHIPELAGO: "Archipelago",
			GameTypes.MapType.WATER_WORLD: "Water World",
			GameTypes.MapType.DRYLANDS: "Drylands",
		}
		var mode_names := {
			GameTypes.GameMode.MIGHT: "Might",
			GameTypes.GameMode.DOMINATION: "Domination",
			GameTypes.GameMode.PERFECTION: "Perfection",
		}
		var diff_names := {
			GameTypes.Difficulty.EASY: "Easy",
			GameTypes.Difficulty.NORMAL: "Normal",
			GameTypes.Difficulty.HARD: "Hard",
			GameTypes.Difficulty.BRUTAL: "Brutal",
		}
		_solo_summary_lbl.text = "%s · %s · %s · %d×%d · %d Bot%s (%s)" % [
			sel_td["name"],
			map_names.get(selected_map, "Continents"),
			mode_names.get(selected_mode, "Might"),
			selected_size, selected_size,
			cur_bots, "" if cur_bots == 1 else "s",
			diff_names.get(selected_diff, "Normal"),
		]

func _style_pill_group(group: Dictionary, active_val: int) -> void:
	for val: int in group.keys():
		var btn: Button = group[val]
		var active := val == active_val
		var bg := Color(0.20, 0.42, 0.72) if active else Color(0.14, 0.17, 0.24)
		var brd := Color(0.48, 0.74, 1.0) if active else Color(0.28, 0.34, 0.45)
		btn.add_theme_stylebox_override("normal", _make_card_style(bg, brd, 2 if active else 1))
		btn.add_theme_stylebox_override("hover", _make_card_style(bg.lightened(0.08), brd, 2 if active else 1))

func _build_online_tab(box: VBoxContainer) -> void:
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	box.add_child(name_row)
	var name_lbl := _section_label("YOUR DISPLAY NAME")
	name_lbl.custom_minimum_size = Vector2(130, 0)
	name_row.add_child(name_lbl)
	_online_name_edit = LineEdit.new()
	_online_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_name_edit.placeholder_text = "Commander"
	_online_name_edit.add_theme_stylebox_override("normal", _make_card_style(Color(0.11, 0.14, 0.20), Color(0.30, 0.40, 0.56), 1))
	name_row.add_child(_online_name_edit)

	# Card 1: Create or Find a Match
	var create_card := PanelContainer.new()
	create_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.11, 0.14, 0.21), Color(0.24, 0.32, 0.46), 1))
	box.add_child(create_card)
	var create_box := VBoxContainer.new()
	create_box.add_theme_constant_override("separation", 7)
	create_card.add_child(create_box)

	var create_hdr := HBoxContainer.new()
	create_box.add_child(create_hdr)
	var create_title := _section_label("1. CREATE OR FIND A MATCH")
	create_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_hdr.add_child(create_title)
	_online_map_lbl = Label.new()
	_online_map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_online_map_lbl.add_theme_font_size_override("font_size", 12)
	_online_map_lbl.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	create_hdr.add_child(_online_map_lbl)

	var p_row := _pill_row([
		[2, "2P"], [4, "4P"], [6, "6P"], [8, "8P"], [10, "10P"],
	], _online_player_btns, func(val: int):
		selected_online_players = val
		_refresh_selection_visuals()
	)
	create_box.add_child(p_row)

	var sz_row := _pill_row([
		[0, "Small Map"], [1, "Medium Map"], [2, "Large Map"],
	], _online_size_btns, func(val: int):
		selected_online_size_tier = val
		_refresh_selection_visuals()
	)
	create_box.add_child(sz_row)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 10)
	create_box.add_child(host_row)

	var host_btn := Button.new()
	host_btn.text = "Host Private Room"
	host_btn.tooltip_text = "Create a private match and get a 6-character code to share with friends"
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_btn.custom_minimum_size = Vector2(0, 36)
	host_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.16, 0.44, 0.30), Color(0.35, 0.82, 0.55), 2))
	host_btn.add_theme_stylebox_override("hover", _make_card_style(Color(0.20, 0.54, 0.37), Color(0.45, 0.90, 0.65), 2))
	host_btn.pressed.connect(func(): online_host_requested.emit(false, _online_name_edit.text, selected_online_players, selected_online_size_tier))
	host_row.add_child(host_btn)

	var quick_btn := Button.new()
	quick_btn.text = "Quick Match (Public)"
	quick_btn.tooltip_text = "Automatically join an open public match or create one if none are waiting"
	quick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_btn.custom_minimum_size = Vector2(0, 36)
	quick_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.18, 0.34, 0.58), Color(0.45, 0.72, 0.98), 2))
	quick_btn.add_theme_stylebox_override("hover", _make_card_style(Color(0.24, 0.42, 0.70), Color(0.58, 0.82, 1.0), 2))
	quick_btn.pressed.connect(func(): online_quick_match_requested.emit(_online_name_edit.text, selected_online_players, selected_online_size_tier))
	host_row.add_child(quick_btn)

	var mode_hint := _desc_label()
	mode_hint.text = "Private = share a 6-char code with friends  •  Quick Match = join or start a public room"
	mode_hint.add_theme_font_size_override("font_size", 11)
	mode_hint.add_theme_color_override("font_color", Color(0.65, 0.74, 0.86))
	create_box.add_child(mode_hint)

	# Card 2: Join by Code
	var join_card := PanelContainer.new()
	join_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.11, 0.14, 0.21), Color(0.24, 0.32, 0.46), 1))
	box.add_child(join_card)
	var join_box := VBoxContainer.new()
	join_box.add_theme_constant_override("separation", 6)
	join_card.add_child(join_box)
	join_box.add_child(_section_label("2. JOIN A FRIEND'S ROOM"))

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	join_box.add_child(join_row)
	_online_code_edit = LineEdit.new()
	_online_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_code_edit.placeholder_text = "Enter 6-char code from your friend (e.g. HEX482)"
	_online_code_edit.add_theme_stylebox_override("normal", _make_card_style(Color(0.09, 0.12, 0.18), Color(0.30, 0.40, 0.56), 1))
	join_row.add_child(_online_code_edit)
	var join_btn := Button.new()
	join_btn.text = "Join by Code"
	join_btn.custom_minimum_size = Vector2(128, 34)
	join_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.18, 0.26, 0.42), Color(0.42, 0.60, 0.88), 1))
	join_btn.pressed.connect(func(): online_join_code_requested.emit(_online_code_edit.text, _online_name_edit.text))
	join_row.add_child(join_btn)

	_online_status_lbl = Label.new()
	_online_status_lbl.add_theme_font_size_override("font_size", 12)
	_online_status_lbl.add_theme_color_override("font_color", Color(0.65, 0.86, 1.0))
	box.add_child(_online_status_lbl)

	var list_hdr := HBoxContainer.new()
	box.add_child(list_hdr)
	var list_lbl := _section_label("3. YOUR ACTIVE & WAITING MATCHES (IDLE ROOMS EXPIRE AFTER 1H)")
	list_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_hdr.add_child(list_lbl)
	var ref_btn := Button.new()
	ref_btn.text = "Refresh"
	ref_btn.pressed.connect(func(): online_refresh_requested.emit())
	list_hdr.add_child(ref_btn)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 125)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)

	_online_matches_box = VBoxContainer.new()
	_online_matches_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_matches_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_online_matches_box)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	box.add_child(bottom_row)

	_online_resign_btn = Button.new()
	_online_resign_btn.text = "Resign Current Match"
	_online_resign_btn.custom_minimum_size = Vector2(165, 38)
	_online_resign_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.38, 0.14, 0.16), Color(0.80, 0.35, 0.38), 1))
	_online_resign_btn.add_theme_stylebox_override("hover", _make_card_style(Color(0.48, 0.18, 0.20), Color(0.92, 0.45, 0.48), 1))
	_online_resign_btn.pressed.connect(func(): resign_requested.emit())
	bottom_row.add_child(_online_resign_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Close"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size = Vector2(0, 38)
	cancel_btn.pressed.connect(func(): cancelled.emit())
	bottom_row.add_child(cancel_btn)

func set_online_name(p_name: String) -> void:
	if _online_name_edit != null:
		_online_name_edit.text = p_name

func set_online_status(msg: String, is_error: bool = false) -> void:
	if _online_status_lbl != null:
		_online_status_lbl.text = msg
		_online_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if is_error else Color(0.65, 0.88, 1.0))

func populate_online_matches(items: Array) -> void:
	if _online_matches_box == null:
		return
	for c in _online_matches_box.get_children():
		c.queue_free()
	if items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No active online matches. Host a room or click Quick Match!"
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.90))
		_online_matches_box.add_child(empty_lbl)
		return
	for item: Dictionary in items:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_card_style(Color(0.12, 0.16, 0.23), Color(0.28, 0.36, 0.50), 1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var slot: int = int(item.get("slot", 0))
		var status: String = str(item.get("status", "WAITING"))
		var cur_pid: int = int(item.get("current_player_id", 0))
		var turn: int = int(item.get("turn", 1))
		var p_cnt: int = int(item.get("player_count", 1))
		var max_p: int = int(item.get("max_players", 2))
		var code_str := str(item.get("code", ""))
		var turn_tag := "FINISHED" if status == "FINISHED" else ("WAITING FOR PLAYERS (%d/%d)" % [p_cnt, max_p] if status == "WAITING" else ("YOUR TURN" if cur_pid == slot else "P%d's TURN" % (cur_pid + 1)))

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "[%s] %d/%dP · Turn %d — %s" % [code_str, p_cnt, max_p, turn, turn_tag]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.60) if turn_tag == "YOUR TURN" else (Color(1.0, 0.84, 0.45) if status == "WAITING" else Color(0.88, 0.92, 0.98)))
		row.add_child(lbl)

		if code_str != "":
			var copy_btn := Button.new()
			copy_btn.text = "Copy"
			copy_btn.tooltip_text = "Copy room code to clipboard"
			copy_btn.pressed.connect(func():
				DisplayServer.clipboard_set(code_str)
				set_online_status("Copied room code %s to clipboard!" % code_str)
			)
			row.add_child(copy_btn)

		var mid: String = str(item.get("match_id", ""))
		var open_btn := Button.new()
		open_btn.text = "Play" if turn_tag == "YOUR TURN" else "View"
		open_btn.pressed.connect(func(): online_resume_requested.emit(mid))
		row.add_child(open_btn)

		var del_btn := Button.new()
		del_btn.text = "×"
		del_btn.tooltip_text = "Leave / Delete match"
		del_btn.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55))
		del_btn.pressed.connect(func(): online_delete_requested.emit(mid))
		row.add_child(del_btn)
		_online_matches_box.add_child(card)
