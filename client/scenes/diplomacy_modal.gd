class_name DiplomacyModal
extends PanelContainer

signal action_taken(msg: String)

var _list_box: VBoxContainer

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(460, 0)
	offset_left = -230
	offset_right = 230
	offset_top = -170
	offset_bottom = 170

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.13, 0.98)
	style.border_color = Color(0.38, 0.54, 0.84, 1.0)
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
	title.text = "DIPLOMACY"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
	hdr.add_child(title)

	var close_b := Button.new()
	close_b.text = "✕"
	close_b.custom_minimum_size = Vector2(44, 40)
	close_b.pressed.connect(func(): visible = false)
	hdr.add_child(close_b)

	var hint := Label.new()
	hint.text = "Meet tribes (+3★ First Contact). Unlock Philosophy for +1★/turn per Peace Treaty."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.68, 0.78, 0.92))
	vbox.add_child(hint)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_list_box)

func refresh(state: GameState, my_pid: int) -> void:
	if _list_box == null or state == null:
		return
	for ch: Node in _list_box.get_children():
		ch.queue_free()
	var me := state.players[my_pid]
	for p: PlayerState in state.players:
		if p.id == my_pid:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_list_box.add_child(row)

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.color = p.color if me.has_met(p.id) else Color(0.35, 0.38, 0.45)
		row.add_child(dot)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not p.is_alive:
			info.text = "%s — Eliminated" % p.name
			info.add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))
		elif not me.has_met(p.id):
			info.text = "Unknown Tribe — Explore to make First Contact"
			info.add_theme_color_override("font_color", Color(0.60, 0.65, 0.74))
		else:
			var cities := GameEngine.get_city_count(state, p.id)
			var pts := GameEngine.get_player_score(state, p.id)
			var status := "PEACE" if me.is_at_peace_with(p.id) else "AT WAR"
			info.text = "%s (%d Cities · %d Pts) — %s" % [p.name, cities, pts, status]
			info.add_theme_color_override("font_color", Color(0.45, 0.95, 0.60) if me.is_at_peace_with(p.id) else Color(1.0, 0.65, 0.55))
		row.add_child(info)

		if p.is_alive and me.has_met(p.id) and state.winner_id == -1 and state.current_player_id == my_pid:
			var other_id := p.id
			if me.has_embassy_with(other_id):
				var emb_lbl := Label.new()
				emb_lbl.text = "Embassy ✓ (+2★)"
				emb_lbl.add_theme_font_size_override("font_size", 12)
				emb_lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.35))
				row.add_child(emb_lbl)
			elif GameEngine.get_player_capital(state, other_id) != null:
				var emb_btn := Button.new()
				emb_btn.custom_minimum_size = Vector2(128, 30)
				emb_btn.text = "Embassy (5★)" if me.has_tech(GameTypes.TechId.PHILOSOPHY) else "Embassy (Phil.)"
				emb_btn.disabled = not GameEngine.can_build_embassy(state, my_pid, other_id)
				emb_btn.pressed.connect(func():
					var msg := GameEngine.build_embassy(state, my_pid, other_id)
					refresh(state, my_pid)
					action_taken.emit(msg)
				)
				row.add_child(emb_btn)

			var act_btn := Button.new()
			act_btn.custom_minimum_size = Vector2(120, 30)
			if me.is_at_peace_with(other_id):
				act_btn.text = "Declare War"
				act_btn.pressed.connect(func():
					var msg := GameEngine.break_peace(state, my_pid, other_id)
					refresh(state, my_pid)
					action_taken.emit(msg)
				)
			else:
				act_btn.text = "Propose Peace"
				act_btn.pressed.connect(func():
					var msg := GameEngine.offer_peace(state, my_pid, other_id)
					refresh(state, my_pid)
					action_taken.emit(msg)
				)
			row.add_child(act_btn)
