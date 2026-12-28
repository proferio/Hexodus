class_name OnlineModal
extends PanelContainer

signal host_requested(is_public: bool, player_name: String, max_players: int)
signal join_code_requested(code: String, player_name: String)
signal quick_match_requested(player_name: String, max_players: int)
signal resume_requested(match_id: String)
signal refresh_requested
signal closed

var _selected_players: int = 2
var _player_btns: Dictionary = {}
var _map_info_lbl: Label
var _name_edit: LineEdit
var _code_edit: LineEdit
var _status_lbl: Label
var _matches_box: VBoxContainer

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var title := Label.new()
	title.text = "ONLINE MULTIPLAYER (2–10 PLAYERS)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	root.add_child(title)

	# Player name row
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	root.add_child(name_row)
	var name_lbl := Label.new()
	name_lbl.text = "Your Name:"
	name_row.add_child(name_lbl)
	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.placeholder_text = "Commander"
	name_row.add_child(_name_edit)

	# Max players selector (auto-scales map size)
	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 6)
	root.add_child(p_row)
	var p_lbl := Label.new()
	p_lbl.text = "Players:"
	p_row.add_child(p_lbl)
	for cnt: int in [2, 4, 6, 8, 10]:
		var p_btn := Button.new()
		p_btn.text = "%dP" % cnt
		p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_btn.pressed.connect(func():
			_selected_players = cnt
			_refresh_player_pills()
		)
		p_row.add_child(p_btn)
		_player_btns[cnt] = p_btn
	_map_info_lbl = Label.new()
	_map_info_lbl.add_theme_font_size_override("font_size", 12)
	_map_info_lbl.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	p_row.add_child(_map_info_lbl)
	_refresh_player_pills()

	# Host & Quick Match row
	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 8)
	root.add_child(host_row)

	var host_priv := Button.new()
	host_priv.text = "Host Private (Room Code)"
	host_priv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_priv.custom_minimum_size = Vector2(0, 38)
	host_priv.pressed.connect(func(): host_requested.emit(false, _name_edit.text, _selected_players))
	host_row.add_child(host_priv)

	var quick_btn := Button.new()
	quick_btn.text = "Quick Match (Public)"
	quick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_btn.custom_minimum_size = Vector2(0, 38)
	quick_btn.pressed.connect(func(): quick_match_requested.emit(_name_edit.text, _selected_players))
	host_row.add_child(quick_btn)

	# Join by Room Code row
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	root.add_child(join_row)
	_code_edit = LineEdit.new()
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.placeholder_text = "Enter 6-char Room Code (e.g. HEX482)"
	join_row.add_child(_code_edit)

	var join_btn := Button.new()
	join_btn.text = "Join Code"
	join_btn.custom_minimum_size = Vector2(110, 36)
	join_btn.pressed.connect(func(): join_code_requested.emit(_code_edit.text, _name_edit.text))
	join_row.add_child(join_btn)

	_status_lbl = Label.new()
	_status_lbl.text = ""
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	root.add_child(_status_lbl)

	# Active matches list
	var hdr := HBoxContainer.new()
	root.add_child(hdr)
	var list_lbl := Label.new()
	list_lbl.text = "YOUR ONLINE MATCHES"
	list_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_lbl.add_theme_font_size_override("font_size", 12)
	list_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.94))
	hdr.add_child(list_lbl)
	var ref_btn := Button.new()
	ref_btn.text = "Refresh"
	ref_btn.pressed.connect(func(): refresh_requested.emit())
	hdr.add_child(ref_btn)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 170)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_matches_box = VBoxContainer.new()
	_matches_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_matches_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_matches_box)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(0, 36)
	close_btn.pressed.connect(func(): closed.emit())
	root.add_child(close_btn)

func _refresh_player_pills() -> void:
	for cnt: int in _player_btns.keys():
		var btn: Button = _player_btns[cnt]
		btn.modulate = Color(0.55, 0.90, 1.0) if cnt == _selected_players else Color(0.75, 0.78, 0.85)
	if _map_info_lbl != null:
		var sz := GameTypes.get_map_size_for_players(_selected_players)
		_map_info_lbl.text = "Map: %d×%d" % [sz, sz]

func set_initial_name(p_name: String) -> void:
	if _name_edit != null:
		_name_edit.text = p_name

func set_status(msg: String, is_error: bool = false) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if is_error else Color(0.65, 0.88, 1.0))

func populate_matches(items: Array) -> void:
	for c in _matches_box.get_children():
		c.queue_free()
	if items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No online matches yet. Host one or click Quick Match!"
		empty_lbl.add_theme_font_size_override("font_size", 12)
		_matches_box.add_child(empty_lbl)
		return
	for item: Dictionary in items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var slot: int = int(item.get("slot", 0))
		var status: String = str(item.get("status", "WAITING"))
		var cur_pid: int = int(item.get("current_player_id", 0))
		var turn: int = int(item.get("turn", 1))
		var p_cnt: int = int(item.get("player_count", 1))
		var max_p: int = int(item.get("max_players", 2))
		var turn_tag := "FINISHED" if status == "FINISHED" else ("WAITING (%d/%d)" % [p_cnt, max_p] if status == "WAITING" else ("YOUR TURN" if cur_pid == slot else "P%d's turn" % (cur_pid + 1)))
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "[%s] %d/%dP · T%d — %s" % [str(item.get("code", "")), p_cnt, max_p, turn, turn_tag]
		lbl.add_theme_font_size_override("font_size", 13)
		if turn_tag == "YOUR TURN":
			lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "Open"
		var mid: String = str(item.get("match_id", ""))
		btn.pressed.connect(func(): resume_requested.emit(mid))
		row.add_child(btn)
		_matches_box.add_child(row)
