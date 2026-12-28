class_name TechTreeModal
extends PanelContainer

signal tech_researched(msg: String)
signal closed

var _graph: Control
var _state: GameState
var _detail_label: Label
var _selected_tid: int = -1

func _ready() -> void:
	_build_shell()

func _build_shell() -> void:
	for c in get_children():
		c.queue_free()

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var hdr := HBoxContainer.new()
	root.add_child(hdr)

	var title := Label.new()
	title.text = "TECHNOLOGY TREE  (Follow branches left → right)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(90, 30)
	close_btn.pressed.connect(func(): closed.emit())
	hdr.add_child(close_btn)

	# Column headers
	var col_hdrs := HBoxContainer.new()
	col_hdrs.add_theme_constant_override("separation", 40)
	root.add_child(col_hdrs)
	for t_name: String in ["TIER 1 (Base)", "TIER 2 (Specialization)", "TIER 3 (Mastery)"]:
		var lbl := Label.new()
		lbl.text = t_name
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.65, 0.78, 0.96))
		col_hdrs.add_child(lbl)

	var graph_scroll := ScrollContainer.new()
	graph_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graph_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(graph_scroll)

	_graph = _TechGraphControl.new()
	_graph.custom_minimum_size = Vector2(912.0, 474.0)
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graph_scroll.add_child(_graph)

	var detail_panel := PanelContainer.new()
	detail_panel.custom_minimum_size = Vector2(0, 72)
	var dp_style := StyleBoxFlat.new()
	dp_style.bg_color = Color(0.08, 0.11, 0.17, 1.0)
	dp_style.border_color = Color(0.32, 0.46, 0.72, 1.0)
	dp_style.set_border_width_all(1)
	dp_style.set_corner_radius_all(6)
	dp_style.set_content_margin_all(8)
	detail_panel.add_theme_stylebox_override("panel", dp_style)
	root.add_child(detail_panel)

	_detail_label = Label.new()
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.add_theme_font_size_override("font_size", 12)
	_detail_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	_detail_label.text = "Tap any Tech card to inspect exact unit stats, building bonuses, and ability rules."
	detail_panel.add_child(_detail_label)

func refresh(state: GameState) -> void:
	_state = state
	_graph.rebuild(
		state,
		func(msg: String):
			refresh(state)
			tech_researched.emit(msg),
		func(tid: int):
			_selected_tid = tid
			if _detail_label != null:
				_detail_label.text = GameTypes.get_tech_detail_text(tid)
			refresh(state),
		_selected_tid
	)


class _TechGraphControl extends Control:
	var _edges: Array[Dictionary] = []

	# Ordered by branch row (0..7) so lines NEVER cross!
	const LAYOUT := {
		GameTypes.TechId.ORGANIZATION: [1, 0.5],
		GameTypes.TechId.SHIELDS:      [2, 0.0],
		GameTypes.TechId.PHILOSOPHY:   [3, 0.0],
		GameTypes.TechId.FARMING:      [2, 1.0],
		GameTypes.TechId.CONSTRUCTION: [3, 1.0],

		GameTypes.TechId.HUNTING:      [1, 3.0],
		GameTypes.TechId.ARCHERY:      [2, 2.5],
		GameTypes.TechId.MATHEMATICS:  [3, 2.0],
		GameTypes.TechId.AERONAUTICS:  [3, 3.0],
		GameTypes.TechId.FORESTRY:     [2, 4.0],
		GameTypes.TechId.SPIRITUALISM: [3, 4.0],

		GameTypes.TechId.RIDING:       [1, 5.5],
		GameTypes.TechId.ROADS:        [2, 5.0],
		GameTypes.TechId.TRADE:        [3, 5.0],
		GameTypes.TechId.CHIVALRY:     [3, 6.0],

		GameTypes.TechId.CLIMBING:     [1, 7.0],
		GameTypes.TechId.MINING:       [2, 7.0],
		GameTypes.TechId.SMITHERY:     [3, 7.0],

		GameTypes.TechId.FISHING:      [1, 8.0],
		GameTypes.TechId.SAILING:      [2, 8.0],
		GameTypes.TechId.NAVIGATION:   [3, 8.0],
	}

	func rebuild(state: GameState, on_research: Callable, on_inspect: Callable = Callable(), selected_tid: int = -1) -> void:
		for c in get_children():
			c.queue_free()
		_edges.clear()
		if state == null:
			return

		var pid := state.current_player_id
		var player := state.players[pid]

		var col_x := {1: 8.0, 2: 318.0, 3: 628.0}
		var card_w := 276.0
		var cards_by_id := {}
		var placed: Array[Dictionary] = []
		var eff_card_h := 48.0

		# Compact button styles so buttons never bloat card minimum height past row spacing
		var btn_norm := StyleBoxFlat.new()
		btn_norm.bg_color = Color(0.18, 0.25, 0.38, 1.0)
		btn_norm.border_color = Color(0.45, 0.68, 0.96, 0.95)
		btn_norm.set_border_width_all(1)
		btn_norm.set_corner_radius_all(4)
		btn_norm.content_margin_left = 6
		btn_norm.content_margin_right = 6
		btn_norm.content_margin_top = 1
		btn_norm.content_margin_bottom = 1
		var btn_hov := btn_norm.duplicate()
		btn_hov.bg_color = Color(0.24, 0.34, 0.52, 1.0)
		var btn_dis := btn_norm.duplicate()
		btn_dis.bg_color = Color(0.12, 0.16, 0.24, 0.65)
		btn_dis.border_color = Color(0.24, 0.30, 0.42, 0.65)

		# Pass 1: instantiate cards and measure actual combined minimum height on the active theme/DPI
		for tid: int in LAYOUT.keys():
			var coords: Array = LAYOUT[tid]
			var tier: int = coords[0]
			var row_f: float = coords[1]
			var info: Dictionary = GameTypes.TECH_INFO[tid]

			var card := PanelContainer.new()
			card.custom_minimum_size = Vector2(card_w, 46.0)

			var owned := player.has_tech(tid)
			var avail := GameEngine.can_research_tech(state, pid, tid)
			var is_inspected := tid == selected_tid
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0.13, 0.33, 0.23, 1.0) if owned else (Color(0.16, 0.22, 0.34, 1.0) if avail else Color(0.11, 0.13, 0.18, 1.0))
			st.border_color = Color(1.0, 0.85, 0.30, 1.0) if is_inspected else (Color(0.35, 0.85, 0.55, 1.0) if owned else (Color(0.45, 0.72, 1.0, 1.0) if avail else Color(0.24, 0.28, 0.38, 1.0)))
			st.set_border_width_all(3 if is_inspected else (2 if (owned or avail) else 1))
			st.set_corner_radius_all(6)
			st.content_margin_left = 7
			st.content_margin_right = 7
			st.content_margin_top = 3
			st.content_margin_bottom = 3
			card.add_theme_stylebox_override("panel", st)
			card.mouse_filter = Control.MOUSE_FILTER_STOP
			card.gui_input.connect(func(ev: InputEvent):
				if ((ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)) and on_inspect.is_valid():
					on_inspect.call(tid)
			)

			var vbox := VBoxContainer.new()
			vbox.add_theme_constant_override("separation", 1)
			card.add_child(vbox)

			var top := HBoxContainer.new()
			vbox.add_child(top)
			var name_lbl := Label.new()
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_lbl.text = info["name"]
			name_lbl.add_theme_font_size_override("font_size", 12)
			name_lbl.add_theme_color_override("font_color", Color.WHITE)
			top.add_child(name_lbl)

			var btn := Button.new()
			btn.custom_minimum_size = Vector2(52, 20)
			btn.add_theme_font_size_override("font_size", 11)
			btn.add_theme_stylebox_override("normal", btn_norm)
			btn.add_theme_stylebox_override("hover", btn_hov)
			btn.add_theme_stylebox_override("disabled", btn_dis)
			if owned:
				btn.text = "✓"
				btn.disabled = true
			else:
				btn.text = "%d★" % GameEngine.get_tech_cost(state, pid, tid)
				btn.disabled = not avail
				btn.pressed.connect(func():
					var msg := GameEngine.research_tech(state, pid, tid)
					if msg != "":
						on_research.call(msg)
				)
			top.add_child(btn)

			var desc := Label.new()
			desc.text = info["desc"]
			desc.clip_text = true
			desc.add_theme_font_size_override("font_size", 10)
			desc.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
			vbox.add_child(desc)

			add_child(card)
			eff_card_h = maxf(eff_card_h, ceilf(card.get_combined_minimum_size().y))
			cards_by_id[tid] = card
			placed.append({"tid": tid, "tier": tier, "row": row_f, "card": card})

		# Pass 2: position every card with guaranteed >= 7px vertical gap so cards never overlap
		var row_step := eff_card_h + 7.0
		custom_minimum_size = Vector2(912.0, maxf(474.0, 6.0 + 8.0 * row_step + eff_card_h + 8.0))
		for item: Dictionary in placed:
			var p_card: Control = item["card"]
			var p_tier: int = int(item["tier"])
			var p_row: float = float(item["row"])
			p_card.custom_minimum_size = Vector2(card_w, eff_card_h)
			p_card.size = Vector2(card_w, eff_card_h)
			p_card.position = Vector2(col_x[p_tier], 6.0 + p_row * row_step)

		# Build non-crossing branch edges
		for tid: int in LAYOUT.keys():
			var prereq: int = GameTypes.TECH_INFO[tid]["prereq"]
			if prereq != -1 and cards_by_id.has(prereq) and cards_by_id.has(tid):
				var p_card: Control = cards_by_id[prereq]
				var c_card: Control = cards_by_id[tid]
				var from_pt := p_card.position + Vector2(card_w, eff_card_h * 0.5)
				var to_pt := c_card.position + Vector2(0.0, eff_card_h * 0.5)
				_edges.append({"from": from_pt, "to": to_pt, "active": player.has_tech(prereq), "owned": player.has_tech(tid)})

		queue_redraw()

	func _draw() -> void:
		for e: Dictionary in _edges:
			var a: Vector2 = e["from"]
			var b: Vector2 = e["to"]
			var mid_x := a.x + 26.0
			var col := Color(0.35, 0.85, 0.55, 0.95) if e["owned"] else (Color(0.45, 0.72, 1.0, 0.9) if e["active"] else Color(0.30, 0.36, 0.48, 0.75))
			var w := 2.8 if e["active"] else 1.8
			draw_polyline(PackedVector2Array([a, Vector2(mid_x, a.y), Vector2(mid_x, b.y), b]), col, w, true)
