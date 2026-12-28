class_name FeedbackModal
extends PanelContainer

signal submitted(category: String, rating: int, comment: String)
signal cancelled

var _category: String = "Balance"
var _rating: int = 5
var _cat_btns: Dictionary = {}
var _rate_btns: Dictionary = {}
var _comment_edit: TextEdit

func _ready() -> void:
	_build_ui()
	_refresh_visuals()

func open_fresh() -> void:
	_comment_edit.text = ""
	_refresh_visuals()
	visible = true

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var title := Label.new()
	title.text = "SEND FEEDBACK"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	root.add_child(title)

	var cat_lbl := Label.new()
	cat_lbl.text = "CATEGORY"
	cat_lbl.add_theme_font_size_override("font_size", 11)
	cat_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.94))
	root.add_child(cat_lbl)

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	root.add_child(cat_row)
	for c_name: String in ["Bug", "Balance", "UX", "Idea"]:
		var btn := Button.new()
		btn.text = c_name
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			_category = c_name
			_refresh_visuals()
		)
		cat_row.add_child(btn)
		_cat_btns[c_name] = btn

	var rate_lbl := Label.new()
	rate_lbl.text = "RATING"
	rate_lbl.add_theme_font_size_override("font_size", 11)
	rate_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.94))
	root.add_child(rate_lbl)

	var rate_row := HBoxContainer.new()
	rate_row.add_theme_constant_override("separation", 6)
	root.add_child(rate_row)
	for r in [1, 2, 3, 4, 5]:
		var btn := Button.new()
		btn.text = "%d ★" % r
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			_rating = r
			_refresh_visuals()
		)
		rate_row.add_child(btn)
		_rate_btns[r] = btn

	_comment_edit = TextEdit.new()
	_comment_edit.custom_minimum_size = Vector2(0, 110)
	_comment_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_comment_edit.placeholder_text = "What felt great, confusing, or broken? (Match context is auto-attached)"
	_comment_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	root.add_child(_comment_edit)

	var note := Label.new()
	note.text = "Saved locally to user://feedback.jsonl (and synced when backend is configured)."
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", Color(0.70, 0.76, 0.86))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(note)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	root.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(110, 38)
	cancel_btn.pressed.connect(func(): cancelled.emit())
	btn_row.add_child(cancel_btn)

	var send_btn := Button.new()
	send_btn.text = "Submit Feedback"
	send_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	send_btn.custom_minimum_size = Vector2(0, 38)
	var cta := StyleBoxFlat.new()
	cta.bg_color = Color(0.16, 0.56, 0.36, 1.0)
	cta.border_color = Color(0.35, 0.85, 0.55, 1.0)
	cta.set_border_width_all(2)
	cta.set_corner_radius_all(6)
	send_btn.add_theme_stylebox_override("normal", cta)
	send_btn.pressed.connect(func():
		submitted.emit(_category, _rating, _comment_edit.text)
	)
	btn_row.add_child(send_btn)

func _refresh_visuals() -> void:
	for k: String in _cat_btns.keys():
		_style_btn(_cat_btns[k], k == _category)
	for r: int in _rate_btns.keys():
		_style_btn(_rate_btns[r], r == _rating)

func _style_btn(btn: Button, active: bool) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.20, 0.42, 0.72) if active else Color(0.14, 0.17, 0.24)
	st.border_color = Color(0.48, 0.74, 1.0) if active else Color(0.28, 0.34, 0.45)
	st.set_border_width_all(2 if active else 1)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(5)
	btn.add_theme_stylebox_override("normal", st)
