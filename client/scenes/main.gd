extends Node2D

const TitleOverlay = preload("res://scenes/title_overlay.gd")
const DiplomacyModal = preload("res://scenes/diplomacy_modal.gd")
const MatchGraphScript = preload("res://scenes/match_graph.gd")
const LeaderboardModalScript = preload("res://scenes/leaderboard_modal.gd")
const ChallengeModalScript = preload("res://scenes/challenge_modal.gd")
const WeeklyChallengeScript = preload("res://core/weekly_challenge.gd")
const ProfileManagerScript = preload("res://core/profile_manager.gd")

@onready var sfx: SfxPlayer = $SfxPlayer
@onready var telemetry: TelemetryClient = $TelemetryClient
@onready var board_view: BoardView = $BoardView
@onready var camera: CameraController = $Camera2D

@onready var top_bar: PanelContainer = $HUD/TopBar
@onready var bottom_bar: PanelContainer = $HUD/BottomBar
@onready var mode_label: Label = $HUD/TopBar/HBox/ModeLabel
@onready var season_label: Label = $HUD/TopBar/HBox/SeasonLabel
@onready var turn_label: Label = $HUD/TopBar/HBox/TurnLabel
@onready var stars_label: Label = $HUD/TopBar/HBox/StarsLabel
@onready var score_btn: Button = $HUD/TopBar/HBox/ScoreBtn
@onready var ready_btn: Button = $HUD/TopBar/HBox/ReadyBtn
@onready var status_label: Label = $HUD/BottomBar/HBox/StatusLabel
@onready var heal_btn: Button = $HUD/BottomBar/HBox/HealBtn
@onready var heal_allies_btn: Button = $HUD/BottomBar/HBox/HealAlliesBtn
@onready var promote_btn: Button = $HUD/BottomBar/HBox/PromoteBtn
@onready var disband_btn: Button = $HUD/BottomBar/HBox/DisbandBtn
@onready var harvest_btn: Button = $HUD/BottomBar/HBox/HarvestBtn
@onready var lumber_hut_btn: Button = $HUD/BottomBar/HBox/LumberHutBtn
@onready var clear_forest_btn: Button = $HUD/BottomBar/HBox/ClearForestBtn
@onready var burn_forest_btn: Button = $HUD/BottomBar/HBox/BurnForestBtn
@onready var destroy_btn: Button = $HUD/BottomBar/HBox/DestroyBtn
@onready var port_btn: Button = $HUD/BottomBar/HBox/PortBtn
@onready var road_btn: Button = $HUD/BottomBar/HBox/RoadBtn
@onready var sawmill_btn: Button = $HUD/BottomBar/HBox/SawmillBtn
@onready var windmill_btn: Button = $HUD/BottomBar/HBox/WindmillBtn
@onready var forge_btn: Button = $HUD/BottomBar/HBox/ForgeBtn
@onready var market_btn: Button = $HUD/BottomBar/HBox/MarketBtn
@onready var temple_btn: Button = $HUD/BottomBar/HBox/TempleBtn
@onready var grow_forest_btn: Button = $HUD/BottomBar/HBox/GrowForestBtn
@onready var bridge_btn: Button = $HUD/BottomBar/HBox/BridgeBtn
@onready var monument_btn: Button = $HUD/BottomBar/HBox/MonumentBtn
@onready var upgrade_box: HBoxContainer = $HUD/BottomBar/HBox/UpgradeBox
@onready var train_box: HBoxContainer = $HUD/BottomBar/HBox/TrainBox
@onready var end_turn_btn: Button = $HUD/BottomBar/HBox/EndTurnBtn
@onready var new_game_btn: Button = $HUD/TopBar/HBox/NewGameBtn
@onready var tech_btn: Button = $HUD/TopBar/HBox/TechBtn
@onready var zoom_out_btn: Button = $HUD/TopBar/HBox/ZoomOutBtn
@onready var zoom_in_btn: Button = $HUD/TopBar/HBox/ZoomInBtn
@onready var tips_toggle_btn: Button = $HUD/TopBar/HBox/TipsToggleBtn
@onready var sfx_toggle_btn: Button = $HUD/TopBar/HBox/SfxToggleBtn
@onready var help_btn: Button = $HUD/TopBar/HBox/HelpBtn
@onready var mp_client: MultiplayerClient = $MultiplayerClient

@onready var help_bubble: PanelContainer = $HUD/HelpBubble
@onready var bubble_label: Label = $HUD/HelpBubble/Margin/BubbleLabel

@onready var setup_modal: SetupModal = $HUD/SetupModal
@onready var sim_modal: PanelContainer = $HUD/SimModal
@onready var sim_text: Label = $HUD/SimModal/VBox/SimText
@onready var close_sim_btn: Button = $HUD/SimModal/VBox/CloseSimBtn

@onready var victory_modal: PanelContainer = $HUD/VictoryModal
@onready var victory_title: Label = $HUD/VictoryModal/VBox/HeaderRow/VictoryTitle
@onready var close_victory_btn: Button = $HUD/VictoryModal/VBox/HeaderRow/CloseVictoryBtn
@onready var victory_stats: Label = $HUD/VictoryModal/VBox/VictoryStats
@onready var inspect_map_btn: Button = $HUD/VictoryModal/VBox/BtnRow/InspectMapBtn
@onready var play_again_btn: Button = $HUD/VictoryModal/VBox/BtnRow/PlayAgainBtn
@onready var new_setup_btn: Button = $HUD/VictoryModal/VBox/BtnRow/NewSetupBtn
@onready var vic_feedback_btn: Button = $HUD/VictoryModal/VBox/BtnRow/VicFeedbackBtn

@onready var perk_modal: PanelContainer = $HUD/PerkModal
@onready var perk_title: Label = $HUD/PerkModal/VBox/TitleLabel
@onready var perk_btn_a: Button = $HUD/PerkModal/VBox/ChoiceABtn
@onready var perk_btn_b: Button = $HUD/PerkModal/VBox/ChoiceBBtn

@onready var tech_modal: TechTreeModal = $HUD/TechModal

@onready var help_modal: PanelContainer = $HUD/HelpModal
@onready var close_help_btn: Button = $HUD/HelpModal/VBox/CloseHelpBtn
@onready var start_tut_btn: Button = $HUD/HelpModal/VBox/StartTutBtn
@onready var open_feedback_btn: Button = $HUD/HelpModal/VBox/OpenFeedbackBtn
@onready var feedback_modal: FeedbackModal = $HUD/FeedbackModal

@onready var tutorial_banner: PanelContainer = $HUD/TutorialBanner
@onready var tut_label: Label = $HUD/TutorialBanner/HBox/TutLabel
@onready var skip_tut_btn: Button = $HUD/TutorialBanner/HBox/SkipTutBtn

var state: GameState
var selected_pos := Vector2i(-1, -1)
var _current_perk_a: int = -1
var _current_perk_b: int = -1
var _tips_enabled: bool = true
var _fullscreen_enabled: bool = true
var _edge_scroll_enabled: bool = true
var _actions_near_tile: bool = true
var _floating_actions_panel: PanelContainer = null
var _floating_actions_title: Label = null
var _floating_actions_grid: GridContainer = null
var _suppress_floating_once: bool = false
var _auto_explore_btn: Button = null
var _next_unit_btn: Button = null
var _pause_overlay: ColorRect = null
var _pause_btns: Dictionary = {}
var _match_mode: int = GameTypes.GameMode.MIGHT
var _match_size: int = 20
var _match_diff: int = GameTypes.Difficulty.NORMAL
var _match_tribe: int = GameTypes.TribeId.AZURE
var _match_map: int = GameTypes.MapType.CONTINENTS
var _match_model: int = -1
var _match_players: int = 2
var _event_bubble_text: String = ""
var _ai_playing: bool = false
var _tut_step: int = -1 # -1 = inactive, 0..5 = active steps
var _tutorial_enabled: bool = true
var _tutorial_completed: bool = false
var _is_tutorial_match: bool = false
var _tut_next_btn: Button
var _victory_shown: bool = false
var _resigned_notice: String = ""
var _logger := MatchLogger.new()
var _profile := ProfileManagerScript.new()
var _leaderboard_modal: LeaderboardModalScript
var _challenge_modal: ChallengeModalScript
var _online_match_id: String = ""
var _online_code: String = ""
var _online_slot: int = -1
var _online_poll_timer: Timer
var _online_turn_remaining: float = 120.0
var _online_turn_active: bool = false
var _turn_alert_panel: PanelContainer
var _turn_alert_label: Label
var _surrender_offer_panel: PanelContainer = null
var _surrender_offer_label: Label = null
var _surrender_accept_btn: Button = null
var _surrender_dismiss_btn: Button = null
var _surrender_offer_dismissed: bool = false
var _title_overlay: TitleOverlay
var _diplo_btn: Button
var _diplo_modal: DiplomacyModal
var _cities_btn: Button
var _log_btn: Button
var _event_log_panel: PanelContainer
var _event_log_label: Label
var _event_log_entries: Array[String] = []
var _victory_cards_box: VBoxContainer
var _chip_turn: Dictionary = {}
var _chip_stars: Dictionary = {}
var _chip_units: Dictionary = {}
var _chip_score_btn: Button
var _chip_score_title: Label
var _chip_score_val: Label
var _style_btn: Button
var _menu_btn: MenuButton
var _action_scroll: ScrollContainer
var _action_strip: HBoxContainer
var _action_left_btn: Button
var _action_right_btn: Button
var _last_action_tile := Vector2i(-1, -1)
var _autosave_timer: Timer
var _sel_moves: Array[Vector2i] = []
var _sel_targets: Array[Vector2i] = []
var _kbd_target_pos := Vector2i(-1, -1)
var _is_title_preview: bool = false
var _undo_snapshot: String = ""
var _undo_btn: Button
var _confirm_overlay: ColorRect
var _confirm_title_lbl: Label
var _confirm_body_lbl: Label
var _confirm_ok_btn: Button
var _confirm_cancel_btn: Button
var _pending_confirm_cb: Callable = Callable()

func _ready() -> void:
	_autosave_timer = Timer.new()
	_autosave_timer.one_shot = true
	_autosave_timer.wait_time = 0.35
	_autosave_timer.timeout.connect(func(): _autosave_if_solo(true))
	add_child(_autosave_timer)
	camera.board_tapped.connect(_on_board_tapped)
	camera.board_right_clicked.connect(_on_board_right_clicked)
	camera.board_long_pressed.connect(_on_board_long_pressed)
	camera.board_long_press_released.connect(_on_board_long_press_released)
	camera.zoom_changed.connect(func(_z: float):
		_update_help_bubble()
		_reposition_floating_actions()
	)
	camera.camera_moved.connect(_reposition_floating_actions)
	end_turn_btn.pressed.connect(_on_end_turn_pressed)
	new_game_btn.pressed.connect(_on_open_setup_modal)
	ready_btn.pressed.connect(_on_next_ready_unit_pressed)
	harvest_btn.pressed.connect(_on_harvest_pressed)
	lumber_hut_btn.pressed.connect(func(): _run_tile_action(GameEngine.build_lumber_hut))
	clear_forest_btn.pressed.connect(func(): _run_tile_action(GameEngine.clear_forest))
	burn_forest_btn.pressed.connect(func(): _run_tile_action(GameEngine.burn_forest))
	destroy_btn.pressed.connect(func(): _run_tile_action(GameEngine.destroy_building))
	port_btn.pressed.connect(func(): _run_tile_action(GameEngine.build_port))
	road_btn.pressed.connect(func(): _run_tile_action(GameEngine.build_road))
	sawmill_btn.pressed.connect(func(): _run_synergy_action(GameTypes.BuildingType.SAWMILL))
	windmill_btn.pressed.connect(func(): _run_synergy_action(GameTypes.BuildingType.WINDMILL))
	forge_btn.pressed.connect(func(): _run_synergy_action(GameTypes.BuildingType.FORGE))
	market_btn.pressed.connect(func(): _run_synergy_action(GameTypes.BuildingType.MARKET))
	temple_btn.pressed.connect(func(): _run_tile_action(GameEngine.build_temple))
	grow_forest_btn.pressed.connect(func(): _run_tile_action(GameEngine.grow_forest))
	bridge_btn.pressed.connect(func(): _run_tile_action(GameEngine.build_bridge))
	monument_btn.pressed.connect(func(): _run_tile_action(GameEngine.build_monument))
	heal_btn.pressed.connect(_on_heal_pressed)
	heal_btn.visible = false
	heal_allies_btn.pressed.connect(_on_heal_allies_pressed)
	promote_btn.pressed.connect(_on_promote_pressed)
	disband_btn.pressed.connect(_on_disband_pressed)
	perk_btn_a.pressed.connect(func(): _on_perk_chosen(_current_perk_a))
	perk_btn_b.pressed.connect(func(): _on_perk_chosen(_current_perk_b))
	tech_btn.pressed.connect(_on_open_tech_modal)
	zoom_out_btn.pressed.connect(func(): camera.zoom_by(0.82))
	zoom_in_btn.pressed.connect(func(): camera.zoom_by(1.22))
	tips_toggle_btn.toggled.connect(_on_tips_toggled)
	sfx_toggle_btn.set_pressed_no_signal(not sfx.muted)
	sfx_toggle_btn.text = "Sound" if not sfx.muted else "Muted"
	sfx_toggle_btn.toggled.connect(func(on: bool):
		sfx.set_muted(not on)
		sfx_toggle_btn.text = "Sound" if on else "Muted"
		if on:
			sfx.play("tap")
	)
	tech_modal.closed.connect(func(): tech_modal.visible = false)
	tech_modal.tech_researched.connect(func(msg: String):
		_clear_undo()
		sfx.play("tech")
		_autosave_if_solo()
		_refresh_selection_and_hud(msg)
	)
	score_btn.pressed.connect(_on_score_btn_pressed)
	help_btn.pressed.connect(func():
		start_tut_btn.text = "Play Tutorial Match"
		help_modal.visible = not help_modal.visible
	)
	close_help_btn.pressed.connect(func(): help_modal.visible = false)
	start_tut_btn.pressed.connect(func():
		_request_abandon_confirmation("the Tutorial", func():
			help_modal.visible = false
			_start_tutorial_match()
		)
	)
	_setup_tutorial_banner_controls()
	skip_tut_btn.pressed.connect(func(): _stop_tutorial(true))
	inspect_map_btn.pressed.connect(func(): victory_modal.visible = false)
	close_victory_btn.pressed.connect(func(): victory_modal.visible = false)
	play_again_btn.pressed.connect(func():
		victory_modal.visible = false
		if _online_match_id != "":
			setup_modal.set_can_resign(false)
			setup_modal.open_tab(1)
		else:
			_start_new_game()
	)
	new_setup_btn.pressed.connect(func():
		victory_modal.visible = false
		setup_modal.set_can_resign(state != null and state.winner_id == -1 and not _is_title_preview)
		setup_modal.open_tab(1 if _online_match_id != "" else 0)
	)
	open_feedback_btn.pressed.connect(func():
		help_modal.visible = false
		feedback_modal.open_fresh()
	)
	vic_feedback_btn.pressed.connect(func():
		victory_modal.visible = false
		feedback_modal.open_fresh()
	)
	feedback_modal.cancelled.connect(func(): feedback_modal.visible = false)
	feedback_modal.submitted.connect(func(cat: String, rating: int, comment: String):
		var saved_path := telemetry.submit_feedback(cat, rating, comment, state)
		feedback_modal.visible = false
		_refresh_selection_and_hud("Feedback saved! (%s)" % saved_path)
	)
	_setup_online_multiplayer()
	_setup_turn_alert_banner()
	_setup_surrender_offer_banner()
	_setup_diplomacy_ui()
	_setup_cities_and_log_ui()
	_setup_header_ui()
	_setup_leaderboard_ui()
	_setup_confirm_overlay()
	_load_visual_style_pref()

	_load_tutorial_pref()
	_load_and_apply_display_pref()
	_init_setup_options()
	_apply_readable_panel_styles()
	_setup_bottom_action_bar()
	_setup_floating_actions_ui()
	_setup_pause_modal()
	_setup_pc_controls_help()
	_apply_safe_area_margins()
	get_viewport().size_changed.connect(_apply_safe_area_margins)
	var saved := SaveManager.load_game()
	var has_active_save := saved != null and saved.winner_id == -1
	if has_active_save:
		_is_title_preview = false
		state = saved
		selected_pos = Vector2i(-1, -1)
		board_view.set_state(state)
		camera.set_iso_bounds(state.width, state.height, BoardView.TILE_W, BoardView.TILE_H)
		var res_cap := GameEngine.get_player_capital(state, 0)
		camera.position = board_view.tile_to_world(res_cap.pos if res_cap != null else Vector2i(2, 2))
		_refresh_selection_and_hud("Resumed saved match (Turn %d)." % state.turn)
		_setup_title_screen(true)
	elif not _tutorial_completed:
		_start_tutorial_match()
		_setup_title_screen(false)
		if _title_overlay != null:
			_title_overlay.visible = false
	else:
		_start_new_game(false)
		_setup_title_screen(false)

func _init_setup_options() -> void:
	setup_modal.cancelled.connect(func(): setup_modal.visible = false)
	setup_modal.resign_requested.connect(_on_resign_match)
	close_sim_btn.pressed.connect(func(): sim_modal.visible = false)
	setup_modal.sim_requested.connect(func(map_t: int, sz: int):
		var job := BalanceSimulator.create_tournament_job(2, map_t, sz, 50)
		var total: int = job["pairs"].size()
		sim_modal.visible = true
		close_sim_btn.disabled = true
		while true:
			var elapsed := float(Time.get_ticks_msec() - int(job["t_start"])) / 1000.0
			sim_text.text = "Running Balance Simulation...\n\nMatch %d / %d  |  Elapsed: %.1fs" % [job["index"] + 1, total, elapsed]
			await get_tree().process_frame
			var more := BalanceSimulator.step_match(job)
			if not more:
				break
		var res := BalanceSimulator.finalize_job(job)
		sim_text.text = res["report"]
		close_sim_btn.disabled = false
	)
	setup_modal.match_started.connect(func(tribe_id: int, map_t: int, mode_id: int, sz: int, diff: int, model_id: int, num_p: int):
		_request_abandon_confirmation("a new Solo Match", func():
			_match_tribe = tribe_id
			_match_map = map_t
			_match_model = model_id
			_match_mode = mode_id
			_match_size = sz
			_match_diff = diff
			_match_players = num_p
			setup_modal.visible = false
			_start_new_game()
		)
	)

func _on_open_setup_modal() -> void:
	setup_modal.set_can_resign(state != null and state.winner_id == -1 and not _is_title_preview)
	setup_modal.visible = not setup_modal.visible

var _btn_action_style: StyleBoxFlat
var _btn_action_hover: StyleBoxFlat
var _btn_whale_style: StyleBoxFlat
var _btn_whale_hover: StyleBoxFlat
var _btn_train_style: StyleBoxFlat
var _btn_train_hover: StyleBoxFlat
var _btn_end_ready_style: StyleBoxFlat
var _btn_end_ready_hover: StyleBoxFlat
var _btn_end_wait_style: StyleBoxFlat
var _btn_end_wait_hover: StyleBoxFlat

func _apply_readable_panel_styles() -> void:
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.07, 0.11, 0.18, 0.88)
	bar_style.border_color = Color(0.45, 0.72, 0.88, 0.42)
	bar_style.border_width_bottom = 2
	bar_style.shadow_color = Color(0.02, 0.05, 0.10, 0.35)
	bar_style.shadow_size = 8
	bar_style.set_content_margin_all(6)
	bar_style.content_margin_left = 12
	bar_style.content_margin_right = 12
	top_bar.add_theme_stylebox_override("panel", bar_style)
	var top_hbox := top_bar.get_node_or_null("HBox") as HBoxContainer
	if top_hbox != null:
		top_hbox.add_theme_constant_override("separation", 8)

	mode_label.add_theme_font_size_override("font_size", 12)
	mode_label.modulate = Color(1.0, 0.88, 0.45)
	stars_label.add_theme_font_size_override("font_size", 12)
	stars_label.modulate = Color(1.0, 0.88, 0.40)
	turn_label.add_theme_font_size_override("font_size", 12)
	season_label.add_theme_font_size_override("font_size", 12)

	mode_label.tooltip_text = "Hexodus Game Mode"
	turn_label.tooltip_text = "Current Turn · Active Tribe · Units / Capacity"
	stars_label.tooltip_text = "Stars Treasury (+income per turn)"
	score_btn.tooltip_text = "Your Score vs Top Rival (click for full standings)"
	ready_btn.tooltip_text = "Jump to next unit with remaining actions"
	tech_btn.text = "Tech"
	tech_btn.tooltip_text = "Open Technology Tree"
	new_game_btn.text = "New Game"
	new_game_btn.tooltip_text = "Start a new match, Weekly Challenge, Online room, or Resign"

	var bot_style := StyleBoxFlat.new()
	bot_style.bg_color = Color(0.07, 0.11, 0.18, 0.88)
	bot_style.border_color = Color(0.45, 0.72, 0.88, 0.42)
	bot_style.border_width_top = 2
	bot_style.shadow_color = Color(0.02, 0.05, 0.10, 0.35)
	bot_style.shadow_size = 8
	bot_style.set_content_margin_all(8)
	bot_style.content_margin_left = 14
	bot_style.content_margin_right = 14
	bot_style.content_margin_left = 12
	bot_style.content_margin_right = 12
	bottom_bar.add_theme_stylebox_override("panel", bot_style)

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.15, 0.20, 0.29, 1.0)
	btn_normal.border_color = Color(0.36, 0.48, 0.68, 1.0)
	btn_normal.set_border_width_all(1)
	btn_normal.set_corner_radius_all(6)
	btn_normal.set_content_margin_all(5)
	btn_normal.content_margin_left = 7
	btn_normal.content_margin_right = 7

	var btn_hover := btn_normal.duplicate()
	btn_hover.bg_color = Color(0.22, 0.29, 0.42, 1.0)
	btn_hover.border_color = Color(0.55, 0.72, 0.96, 1.0)

	for b: Button in [score_btn, ready_btn, zoom_out_btn, zoom_in_btn, tips_toggle_btn, sfx_toggle_btn, help_btn, new_game_btn]:
		b.add_theme_stylebox_override("normal", btn_normal)
		b.add_theme_stylebox_override("hover", btn_hover)
		b.add_theme_font_size_override("font_size", 12)

	var tech_style := btn_normal.duplicate()
	tech_style.bg_color = Color(0.14, 0.28, 0.52, 1.0)
	tech_style.border_color = Color(0.40, 0.66, 0.98, 1.0)
	var tech_hover := tech_style.duplicate()
	tech_hover.bg_color = Color(0.18, 0.36, 0.64, 1.0)
	tech_btn.add_theme_stylebox_override("normal", tech_style)
	tech_btn.add_theme_stylebox_override("hover", tech_hover)
	tech_btn.add_theme_font_size_override("font_size", 12)

	if new_game_btn != null:
		var ng_style := btn_normal.duplicate()
		ng_style.bg_color = Color(0.16, 0.28, 0.44, 1.0)
		ng_style.border_color = Color(0.45, 0.72, 1.0, 1.0)
		var ng_hover := ng_style.duplicate()
		ng_hover.bg_color = Color(0.22, 0.36, 0.56, 1.0)
		new_game_btn.add_theme_stylebox_override("normal", ng_style)
		new_game_btn.add_theme_stylebox_override("hover", ng_hover)
		new_game_btn.add_theme_font_size_override("font_size", 12)

	# Contextual action button styles
	_btn_action_style = btn_normal.duplicate()
	_btn_action_style.bg_color = Color(0.14, 0.30, 0.36, 1.0)
	_btn_action_style.border_color = Color(0.32, 0.72, 0.80, 1.0)
	_btn_action_hover = _btn_action_style.duplicate()
	_btn_action_hover.bg_color = Color(0.18, 0.38, 0.46, 1.0)

	_btn_whale_style = btn_normal.duplicate()
	_btn_whale_style.bg_color = Color(0.58, 0.38, 0.05, 1.0)
	_btn_whale_style.border_color = Color(1.0, 0.86, 0.25, 1.0)
	_btn_whale_style.set_border_width_all(2)
	_btn_whale_hover = _btn_whale_style.duplicate()
	_btn_whale_hover.bg_color = Color(0.72, 0.48, 0.08, 1.0)

	_btn_train_style = btn_normal.duplicate()
	_btn_train_style.bg_color = Color(0.16, 0.28, 0.50, 1.0)
	_btn_train_style.border_color = Color(0.42, 0.68, 0.98, 1.0)
	_btn_train_hover = _btn_train_style.duplicate()
	_btn_train_hover.bg_color = Color(0.22, 0.36, 0.62, 1.0)

	var btn_danger := btn_normal.duplicate()
	btn_danger.bg_color = Color(0.36, 0.16, 0.18, 1.0)
	btn_danger.border_color = Color(0.75, 0.35, 0.38, 1.0)
	var btn_danger_hover := btn_danger.duplicate()
	btn_danger_hover.bg_color = Color(0.46, 0.20, 0.22, 1.0)

	for b: Button in [harvest_btn, lumber_hut_btn, port_btn, road_btn, sawmill_btn, windmill_btn, forge_btn, market_btn, temple_btn, grow_forest_btn, bridge_btn, monument_btn, heal_btn, heal_allies_btn, promote_btn]:
		b.add_theme_stylebox_override("normal", _btn_action_style)
		b.add_theme_stylebox_override("hover", _btn_action_hover)
	for b: Button in [clear_forest_btn, burn_forest_btn, destroy_btn, disband_btn]:
		b.add_theme_stylebox_override("normal", btn_danger)
		b.add_theme_stylebox_override("hover", btn_danger_hover)

	# End Turn dynamic styles
	_btn_end_ready_style = btn_normal.duplicate()
	_btn_end_ready_style.bg_color = Color(0.15, 0.52, 0.32, 1.0)
	_btn_end_ready_style.border_color = Color(0.35, 0.85, 0.55, 1.0)
	_btn_end_ready_style.set_border_width_all(2)
	_btn_end_ready_hover = _btn_end_ready_style.duplicate()
	_btn_end_ready_hover.bg_color = Color(0.20, 0.62, 0.40, 1.0)

	_btn_end_wait_style = btn_normal.duplicate()
	_btn_end_wait_style.bg_color = Color(0.22, 0.24, 0.30, 1.0)
	_btn_end_wait_style.border_color = Color(0.45, 0.50, 0.60, 1.0)
	_btn_end_wait_hover = _btn_end_wait_style.duplicate()
	_btn_end_wait_hover.bg_color = Color(0.28, 0.30, 0.38, 1.0)

	# Header badge pills
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0.11, 0.14, 0.20, 1.0)
	badge_style.border_color = Color(0.26, 0.34, 0.48, 1.0)
	badge_style.set_border_width_all(1)
	badge_style.set_corner_radius_all(5)
	badge_style.set_content_margin_all(5)
	badge_style.content_margin_left = 8
	badge_style.content_margin_right = 8
	for lbl: Label in [mode_label, season_label, turn_label, stars_label]:
		lbl.add_theme_stylebox_override("normal", badge_style)

	stars_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	mode_label.add_theme_color_override("font_color", Color(0.60, 0.78, 1.0))

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.10, 0.14, 0.98)
	panel_style.border_color = Color(0.42, 0.55, 0.78, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.set_content_margin_all(14)

	for p: PanelContainer in [help_bubble, tech_modal, perk_modal, help_modal, setup_modal, tutorial_banner]:
		p.add_theme_stylebox_override("panel", panel_style)

	var opaque_style := panel_style.duplicate()
	opaque_style.bg_color = Color(0.06, 0.08, 0.12, 1.0)
	sim_modal.add_theme_stylebox_override("panel", opaque_style)
	victory_modal.add_theme_stylebox_override("panel", opaque_style)
	feedback_modal.add_theme_stylebox_override("panel", opaque_style)

	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	sim_text.add_theme_font_override("font", mono)
	sim_text.add_theme_font_size_override("font_size", 13)
	victory_stats.add_theme_font_override("font", mono)
	victory_stats.add_theme_font_size_override("font_size", 13)

	bubble_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))

func _apply_safe_area_margins() -> void:
	var vp_size := get_viewport_rect().size
	var top_hbox := top_bar.get_node_or_null("HBox") as HBoxContainer
	if top_hbox != null and vp_size.x > 0.0:
		top_hbox.add_theme_constant_override("separation", 4 if vp_size.x < 1120.0 else 6)
	if not (OS.get_name() in ["iOS", "Android"]):
		return
	var win_pos := Vector2(DisplayServer.window_get_position())
	var win_size := Vector2(DisplayServer.window_get_size())
	if win_size.x <= 0.0 or win_size.y <= 0.0:
		return
	var safe := DisplayServer.get_display_safe_area()
	var scale_x := vp_size.x / win_size.x
	var scale_y := vp_size.y / win_size.y

	var top_in := clampf((float(safe.position.y) - win_pos.y) * scale_y, 0.0, 80.0)
	var left_in := clampf((float(safe.position.x) - win_pos.x) * scale_x, 0.0, 80.0)
	var bottom_in := clampf((win_pos.y + win_size.y - float(safe.position.y + safe.size.y)) * scale_y, 0.0, 80.0)
	var right_in := clampf((win_pos.x + win_size.x - float(safe.position.x + safe.size.x)) * scale_x, 0.0, 80.0)

	top_bar.offset_top = top_in
	top_bar.offset_bottom = 58.0 + top_in
	top_bar.offset_left = left_in
	top_bar.offset_right = -right_in

	bottom_bar.offset_top = -68.0 - bottom_in
	bottom_bar.offset_bottom = -bottom_in
	bottom_bar.offset_left = left_in
	bottom_bar.offset_right = -right_in

func _start_new_game(persist_save: bool = true) -> void:
	_ai_playing = false
	_is_tutorial_match = false
	_is_title_preview = not persist_save
	_undo_snapshot = ""
	if _autosave_timer != null and not _autosave_timer.is_stopped():
		_autosave_timer.stop()
	if board_view != null:
		board_view.tutorial_target_pos = Vector2i(-1, -1)
	_online_match_id = ""
	_online_code = ""
	_online_slot = -1
	_online_turn_active = false
	board_view.forced_view_player_id = -1
	if _online_poll_timer != null:
		_online_poll_timer.stop()
	state = GameEngine.create_new_game(_match_size, _match_size, _match_mode, _match_diff, _match_tribe, _match_map, GameTypes.TribeId.NORD, _match_model, _match_players)
	selected_pos = Vector2i(-1, -1)
	board_view.set_state(state)
	camera.set_iso_bounds(state.width, state.height, BoardView.TILE_W, BoardView.TILE_H)
	var cap_pos := Vector2i(2, 2)
	for t: TileModel in state.tiles.values():
		if t.is_capital and t.owner_id == 0:
			cap_pos = t.pos
			break
	camera.position = board_view.tile_to_world(cap_pos)
	tech_modal.visible = false
	help_modal.visible = false
	setup_modal.visible = false
	victory_modal.visible = false
	_victory_shown = false
	_surrender_offer_dismissed = false
	_resigned_notice = ""
	_event_bubble_text = ""
	_event_log_entries.clear()
	_refresh_event_log_panel()
	_logger.start_new_log(state)
	if persist_save:
		SaveManager.save_game(state)
	var model_name: String = GameTypes.MAP_MODEL_NAMES[state.map_model]
	_refresh_selection_and_hud("Map: %s — Tap your Warrior or Fruit inside your border." % model_name)

func _start_tutorial_match() -> void:
	_ai_playing = false
	_is_tutorial_match = true
	_is_title_preview = false
	_undo_snapshot = ""
	_online_match_id = ""
	_online_code = ""
	_online_slot = -1
	_online_turn_active = false
	board_view.forced_view_player_id = -1
	if _online_poll_timer != null:
		_online_poll_timer.stop()
	state = GameEngine.create_tutorial_game()
	selected_pos = Vector2i(-1, -1)
	board_view.set_state(state)
	camera.set_iso_bounds(state.width, state.height, BoardView.TILE_W, BoardView.TILE_H)
	camera.position = board_view.tile_to_world(Vector2i(3, 6))
	tech_modal.visible = false
	help_modal.visible = false
	setup_modal.visible = false
	victory_modal.visible = false
	_victory_shown = false
	_surrender_offer_dismissed = false
	_resigned_notice = ""
	_event_bubble_text = ""
	_event_log_entries.clear()
	_refresh_event_log_panel()
	_logger.start_new_log(state)
	_tut_step = 0
	_refresh_selection_and_hud("Tutorial Match — Learn Movement, Cities, Combat & Opponents!")

func _start_weekly_challenge(spec: Dictionary) -> void:
	_ai_playing = false
	_is_tutorial_match = false
	_is_title_preview = false
	_undo_snapshot = ""
	if board_view != null:
		board_view.tutorial_target_pos = Vector2i(-1, -1)
	_online_match_id = ""
	_online_code = ""
	_online_slot = -1
	_online_turn_active = false
	board_view.forced_view_player_id = -1
	if _online_poll_timer != null:
		_online_poll_timer.stop()
	state = GameEngine.create_challenge_game(spec)
	selected_pos = Vector2i(-1, -1)
	board_view.set_state(state)
	camera.set_iso_bounds(state.width, state.height, BoardView.TILE_W, BoardView.TILE_H)
	var cap_pos := Vector2i(2, 2)
	for t: TileModel in state.tiles.values():
		if t.is_capital and t.owner_id == 0:
			cap_pos = t.pos
			break
	camera.position = board_view.tile_to_world(cap_pos)
	tech_modal.visible = false
	help_modal.visible = false
	setup_modal.visible = false
	victory_modal.visible = false
	if _challenge_modal != null:
		_challenge_modal.visible = false
	_victory_shown = false
	_surrender_offer_dismissed = false
	_resigned_notice = ""
	_event_bubble_text = ""
	_event_log_entries.clear()
	_refresh_event_log_panel()
	_logger.start_new_log(state)
	SaveManager.save_game(state)
	_refresh_selection_and_hud("Weekly Challenge: %s — %s" % [str(spec.get("title", "Daily")), str(spec.get("strategy", ""))])

func _on_board_long_pressed(world_pos: Vector2) -> void:
	if _ai_playing or _is_online_waiting() or state.winner_id != -1 or state.pending_level_ups.size() > 0 or tech_modal.visible or help_modal.visible or setup_modal.visible or sim_modal.visible or victory_modal.visible or feedback_modal.visible or (_diplo_modal != null and _diplo_modal.visible) or (_leaderboard_modal != null and _leaderboard_modal.visible) or (_challenge_modal != null and _challenge_modal.visible) or (_title_overlay != null and _title_overlay.visible) or (_confirm_overlay != null and _confirm_overlay.visible):
		return
	var pos := board_view.screen_to_tile(world_pos)
	if pos in _sel_targets:
		board_view.set_pinned_preview(pos)
		var sel_u := state.get_unit_at(selected_pos)
		if sel_u != null:
			var prev := GameEngine.preview_attack(state, sel_u, pos)
			if bool(prev.get("kills", false)):
				status_label.text = "Preview: LETHAL -%d (%s) — release, then tap to attack" % [int(prev["deal"]), str(prev.get("def_label", "")) if str(prev.get("def_label", "")) != "" else "Open"]
			else:
				status_label.text = "Preview: Deal %d | Take %d · %s — release, then tap to attack" % [int(prev["deal"]), int(prev["retaliate"]), str(prev.get("def_label", "")) if str(prev.get("def_label", "")) != "" else "No bonus"]

func _on_board_long_press_released() -> void:
	if board_view != null:
		board_view.set_pinned_preview(Vector2i(-1, -1))

func _on_board_tapped(world_pos: Vector2) -> void:
	if _ai_playing or _is_online_waiting() or state.winner_id != -1 or state.pending_level_ups.size() > 0 or tech_modal.visible or help_modal.visible or setup_modal.visible or sim_modal.visible or victory_modal.visible or feedback_modal.visible or (_diplo_modal != null and _diplo_modal.visible) or (_leaderboard_modal != null and _leaderboard_modal.visible) or (_challenge_modal != null and _challenge_modal.visible) or (_title_overlay != null and _title_overlay.visible) or (_confirm_overlay != null and _confirm_overlay.visible):
		return

	var pos := board_view.screen_to_tile(world_pos)
	if not state.in_bounds(pos):
		if selected_pos != Vector2i(-1, -1):
			selected_pos = Vector2i(-1, -1)
			_refresh_selection_and_hud("", false)
		return

	var selected_unit := state.get_unit_at(selected_pos) if state.in_bounds(selected_pos) else null
	var msg := ""
	_event_bubble_text = ""

	if selected_unit != null and pos == selected_pos:
		if _is_tutorial_match and _tut_step >= 0 and _tut_step < 5:
			return
		selected_pos = Vector2i(-1, -1)
		sfx.play("tap")
		_refresh_selection_and_hud("", false)
		return

	if _is_tutorial_match and not _is_tutorial_tap_allowed(pos):
		sfx.play("tap")
		_update_tutorial_guidance()
		return

	if selected_unit != null and pos in _sel_targets:
		_clear_undo()
		selected_unit.auto_explore = false
		var target_u := state.get_unit_at(pos)
		var att_old_pos := selected_unit.pos
		var att_range := int(GameEngine.get_effective_stats(state, selected_unit).get("range", 1))
		var prev := GameEngine.preview_attack(state, selected_unit, pos)
		msg = GameEngine.attack_unit(state, selected_unit, pos)
		sfx.play("ranged" if att_range > 1 else "attack")
		var is_kill: bool = bool(prev.get("kills", false))
		camera.shake(7.5 if is_kill else 4.0, 0.16)
		board_view.spawn_burst(pos, Color(1.0, 0.80, 0.25) if is_kill else Color(1.0, 0.36, 0.28), 14 if is_kill else 8)
		if selected_unit.pos == pos:
			board_view.animate_unit_move(selected_unit.id, att_old_pos, pos)
			selected_pos = pos
		else:
			if target_u != null:
				board_view.animate_unit_hit(target_u.id)
			selected_pos = Vector2i(-1, -1)
		if prev.get("infiltrate", false):
			board_view.add_floating_text(pos, "INFIL!", Color(1.0, 0.78, 0.25))
		elif prev.get("convert", false):
			board_view.add_floating_text(pos, "CONV!", Color(0.78, 0.55, 1.0))
		else:
			board_view.add_floating_text(pos, "-%d" % prev["deal"], Color(1.0, 0.35, 0.35))
		if prev["retaliate"] > 0:
			board_view.animate_unit_hit(selected_unit.id)
			board_view.add_floating_text(selected_unit.pos, "-%d" % prev["retaliate"], Color(1.0, 0.65, 0.30))
		if _tut_step == 4:
			_advance_tutorial(5)
		_refresh_selection_and_hud(msg)
		_autosave_if_solo()
		return

	if selected_unit != null and pos in _sel_moves:
		selected_unit.auto_explore = false
		var can_record_undo := _online_match_id == "" and not _is_tutorial_match and state.current_player_id == 0
		var pre_explored := state.players[0].explored_tiles.size() if can_record_undo else 0
		var pre_snap := SaveManager.serialize_state(state) if can_record_undo else ""
		var old_pos := selected_unit.pos
		msg = GameEngine.move_unit(state, selected_unit, pos)
		GameEngine.check_monuments(state, state.current_player_id)
		board_view.animate_unit_move(selected_unit.id, old_pos, pos)
		_autosave_if_solo()
		sfx.play("move")
		if _tut_step == 0:
			_tut_step = 1
			pos = Vector2i(-1, -1)
		elif _tut_step == 3 and "sieging" in msg:
			pos = Vector2i(-1, -1)
		_undo_snapshot = pre_snap if (can_record_undo and state.players[0].explored_tiles.size() == pre_explored and state.winner_id == -1) else ""
		selected_pos = pos
		_refresh_selection_and_hud(msg)
		return

	selected_pos = pos
	sfx.play("tap")
	if not GameEngine.is_tile_explored(state, board_view.get_view_player_id(), pos):
		_refresh_selection_and_hud("Unexplored territory (%d, %d)" % [pos.x, pos.y], false)
		return

	var tapped_unit := state.get_unit_at(pos)
	var tapped_tile := state.get_tile(pos)
	if tapped_unit != null:
		var eff := GameEngine.get_effective_stats(state, tapped_unit)
		var u_title := ("%s (%s)" % [eff["name"], tapped_unit.get_display_name()]) if tapped_unit.ship_type != GameTypes.ShipType.NONE else tapped_unit.get_display_name()
		var def_lbl := GameEngine.get_tile_defense_label(state, pos, tapped_unit.owner_id)
		var def_suffix := (" | Def %s" % def_lbl) if def_lbl != "" else ""
		var whale_suffix := ""
		if tapped_tile.resource == GameTypes.ResourceType.WHALE and tapped_unit.owner_id == state.current_player_id:
			if GameEngine.can_harvest(state, pos):
				whale_suffix = " | WHALE (+10★): Tap 'Hunt Whale (+10★)' below!"
			elif not state.get_current_player().has_tech(GameTypes.TechId.SAILING):
				whale_suffix = " | On Whale (+10★ — unlock Sailing to hunt)"
			else:
				whale_suffix = " | On Whale (+10★ — hunt next turn)"
		msg = "%s (%s) — HP %d/%d | Atk %d Def %d | Mov %d Rng %d%s%s" % [
			u_title,
			state.players[tapped_unit.owner_id].name,
			tapped_unit.hp,
			tapped_unit.max_hp,
			eff["attack"],
			eff["defense"],
			eff["movement"],
			eff["range"],
			def_suffix,
			whale_suffix,
		]
	elif tapped_tile.is_city:
		var owner_text := state.players[tapped_tile.owner_id].name if tapped_tile.owner_id != -1 else "Neutral"
		var unit_cap_str := (" · Units %d/%d" % [GameEngine.get_city_unit_count(state, pos), tapped_tile.get_pop_needed()]) if tapped_tile.owner_id != -1 else ""
		var wall_str := " · Wall" if tapped_tile.has_wall else ""
		msg = "%s (%s) — Lvl %d (%d/%d Pop)%s%s" % [
			tapped_tile.city_name, owner_text, tapped_tile.city_level, tapped_tile.population, tapped_tile.get_pop_needed(), unit_cap_str, wall_str
		]
	elif tapped_tile.resource != GameTypes.ResourceType.NONE:
		var r_info: Dictionary = GameTypes.RESOURCE_INFO[tapped_tile.resource]
		var tech_name: String = GameTypes.TECH_INFO[r_info["tech"]]["name"]
		var reward_str := "+%d★" % r_info["stars_reward"] if r_info.get("stars_reward", 0) > 0 else "+%d Pop" % r_info["pop"]
		var city_hint := ""
		var in_my_territory := false
		if tapped_tile.territory_city_pos != Vector2i(-1, -1):
			var oc := state.get_tile(tapped_tile.territory_city_pos)
			if oc != null:
				city_hint = " → %s" % oc.city_name
				in_my_territory = oc.owner_id == state.current_player_id
		var r_cost := GameEngine.get_resource_cost(state, state.get_current_player(), tapped_tile.resource)
		if tapped_tile.resource == GameTypes.ResourceType.WHALE:
			var wu := state.get_unit_at(pos)
			if not state.get_current_player().has_tech(r_info["tech"]):
				msg = "Whale (+10★) — Unlock Sailing in Tech Tree, then move a unit onto it to hunt"
			elif wu != null and wu.owner_id == state.current_player_id and not wu.has_moved and not wu.has_attacked:
				msg = "Whale (+10★) — Tap 'Hunt Whale' below (uses unit's turn)"
			elif wu != null and wu.owner_id == state.current_player_id:
				msg = "Whale (+10★) — Unit already acted; tap 'Hunt Whale' next turn"
			else:
				msg = "Whale (+10★) — Move a unit onto the Whale & spend its turn to hunt"
		elif not in_my_territory:
			msg = "%s (%d★ -> %s) — Outside your territory (expand borders to harvest)" % [r_info["name"], r_cost, reward_str]
		else:
			msg = "%s (%d★ -> %s%s, requires %s)" % [r_info["name"], r_cost, reward_str, city_hint, tech_name]
	else:
		msg = "Tile (%d, %d)" % [pos.x, pos.y]

	_refresh_selection_and_hud(msg, false)

func _on_harvest_pressed() -> void:
	_run_tile_action(GameEngine.harvest_resource)

func _run_tile_action(action_fn: Callable) -> void:
	if not state.in_bounds(selected_pos):
		return
	var msg: String = action_fn.call(state, selected_pos)
	if msg != "":
		_clear_undo()
		var base_sfx := "harvest" if action_fn == GameEngine.harvest_resource else "build"
		sfx.play("level_up" if state.pending_level_ups.size() > 0 else base_sfx)
		if "10★" in msg:
			board_view.add_floating_text(selected_pos, "+10★!", Color(1.0, 0.86, 0.30))
		board_view.spawn_burst(selected_pos, Color(0.96, 0.85, 0.38), 8, 48.0)
		if _tut_step == 1:
			_advance_tutorial(2)
		_autosave_if_solo()
		_refresh_selection_and_hud(msg)

func _run_synergy_action(b_type: int) -> void:
	if not state.in_bounds(selected_pos):
		return
	var msg := GameEngine.build_synergy(state, selected_pos, b_type)
	if msg != "":
		_clear_undo()
		sfx.play("level_up" if state.pending_level_ups.size() > 0 else "build")
		board_view.add_floating_text(selected_pos, "Built!", Color(0.45, 0.95, 1.0))
		_autosave_if_solo()
		_refresh_selection_and_hud(msg)

func _on_heal_pressed() -> void:
	if not state.in_bounds(selected_pos):
		return
	var unit := state.get_unit_at(selected_pos)
	var old_hp := unit.hp if unit != null else 0
	var msg := GameEngine.heal_unit(state, unit)
	if msg != "":
		_clear_undo()
		board_view.add_floating_text(selected_pos, "+%d" % (unit.hp - old_hp), Color(0.4, 0.95, 0.45))
		_autosave_if_solo()
		_refresh_selection_and_hud(msg)

func _on_heal_allies_pressed() -> void:
	if not state.in_bounds(selected_pos):
		return
	var unit := state.get_unit_at(selected_pos)
	var msg := GameEngine.heal_adjacent_allies(state, unit)
	if msg != "":
		_clear_undo()
		board_view.add_floating_text(selected_pos, "Healed Allies!", Color(0.4, 0.95, 0.45))
		_autosave_if_solo()
		_refresh_selection_and_hud(msg)

func _on_disband_pressed() -> void:
	if not state.in_bounds(selected_pos):
		return
	var unit := state.get_unit_at(selected_pos)
	if not GameEngine.can_disband(state, unit):
		return
	var refund := maxi(1, int(GameTypes.UNIT_STATS[unit.unit_type]["cost"]) / 2)
	var target_pos := selected_pos
	_show_confirm_dialog(
		"DISBAND UNIT?",
		"Disband %s (%d/%d HP) for +%d★ refund?\nThis cannot be undone." % [unit.get_display_name(), unit.hp, unit.max_hp, refund],
		"Cancel",
		"Disband (+%d★)" % refund,
		func():
			var cur_u := state.get_unit_at(target_pos)
			var msg := GameEngine.disband_unit(state, cur_u)
			if msg != "":
				_clear_undo()
				selected_pos = Vector2i(-1, -1)
				_autosave_if_solo()
				_refresh_selection_and_hud(msg)
	)

func _on_promote_pressed() -> void:
	if not state.in_bounds(selected_pos):
		return
	var unit := state.get_unit_at(selected_pos)
	if unit != null and unit.can_promote():
		_clear_undo()
		unit.promote()
		_autosave_if_solo()
		_refresh_selection_and_hud("%s promoted to Veteran! (+5 Max HP & healed)" % unit.get_display_name())

func _on_upgrade_unit(to_type: int) -> void:
	if not state.in_bounds(selected_pos):
		return
	var unit := state.get_unit_at(selected_pos)
	if unit == null:
		return
	var msg: String = GameEngine.upgrade_unit(state, unit, to_type)
	if msg != "":
		_clear_undo()
		board_view.add_floating_text(selected_pos, "UPGRADED!", Color(0.45, 0.85, 1.0))
		_autosave_if_solo()
		_refresh_selection_and_hud(msg)

func _on_upgrade_ship(to_ship: int) -> void:
	if not state.in_bounds(selected_pos):
		return
	var unit := state.get_unit_at(selected_pos)
	if unit == null:
		return
	var msg: String = GameEngine.upgrade_ship(state, unit, to_ship)
	if msg != "":
		_clear_undo()
		board_view.add_floating_text(selected_pos, "SHIP UPGRADED!", Color(0.45, 0.85, 1.0))
		_autosave_if_solo()
		_refresh_selection_and_hud(msg)

func _on_perk_chosen(perk: int) -> void:
	if state.pending_level_ups.is_empty():
		return
	_clear_undo()
	var city_pos: Vector2i = state.pending_level_ups[0]["pos"]
	var msg := GameEngine.apply_city_perk(state, city_pos, perk)
	board_view.spawn_burst(city_pos, Color(1.0, 0.88, 0.35), 16, 72.0)
	camera.shake(3.5, 0.12)
	if _is_tutorial_match and _tut_step == 2:
		selected_pos = Vector2i(-1, -1)
	_autosave_if_solo()
	_refresh_selection_and_hud(msg)

func _on_train_unit(unit_type: int) -> void:
	if not state.in_bounds(selected_pos):
		return
	var unit := GameEngine.train_unit(state, selected_pos, unit_type)
	if unit != null:
		_clear_undo()
		if _tut_step == 2:
			tut_label.text = "TUTORIAL (3/6) · READY! %s trained — now press END TURN ✓ in the bottom-right to watch Nord Bot's turn!" % unit.get_display_name()
			tutorial_banner.visible = true
		_autosave_if_solo()
		_refresh_selection_and_hud("Trained %s!" % unit.get_display_name())

func _on_tips_toggled(enabled: bool) -> void:
	_tips_enabled = enabled
	tips_toggle_btn.text = "Tips: ON" if enabled else "Tips: OFF"
	if not enabled:
		help_bubble.visible = false
	else:
		_update_help_bubble()

func _on_open_tech_modal() -> void:
	tech_modal.visible = not tech_modal.visible
	if tech_modal.visible:
		tech_modal.refresh(state)

func _clear_undo() -> void:
	_undo_snapshot = ""
	if _undo_btn != null:
		_undo_btn.visible = false

func _on_undo_move_pressed() -> void:
	if _undo_snapshot == "" or _ai_playing or _online_match_id != "":
		return
	var restored := SaveManager.deserialize_state(_undo_snapshot)
	if restored == null:
		_clear_undo()
		return
	state = restored
	_clear_undo()
	selected_pos = Vector2i(-1, -1)
	board_view.set_state(state)
	sfx.play("tap")
	_autosave_if_solo()
	_refresh_selection_and_hud("Undid last move.")

func _on_next_ready_unit_pressed() -> void:
	if state == null or _ai_playing or _is_online_waiting() or state.winner_id != -1:
		return
	var my_pid: int = _online_slot if _online_slot >= 0 else 0
	if state.current_player_id != my_pid or state.get_current_player().is_ai:
		return
	var ready := GameEngine.get_ready_units(state, my_pid)
	if ready.is_empty():
		return
	var next_idx := 0
	for i in range(ready.size()):
		if ready[i].pos == selected_pos:
			next_idx = (i + 1) % ready.size()
			break
	var u := ready[next_idx]
	GameEngine.reveal_around(state, my_pid, u.pos, 1)
	selected_pos = u.pos
	camera.position = board_view.tile_to_world(u.pos).clamp(camera.min_bounds, camera.max_bounds)
	_refresh_selection_and_hud("%s ready (%d/%d HP)." % [u.get_display_name(), u.hp, u.max_hp])

func _on_end_turn_pressed() -> void:
	if _ai_playing or _is_online_waiting() or state.pending_level_ups.size() > 0:
		return
	if _is_tutorial_match and not _is_tutorial_end_turn_allowed():
		return
	selected_pos = Vector2i(-1, -1)
	if _floating_actions_panel != null:
		_floating_actions_panel.visible = false
	_clear_undo()
	_logger.log_turn(state, state.current_player_id)
	var pre_heal_units: Array[Dictionary] = []
	for u: UnitModel in state.units.values():
		if u.owner_id == state.current_player_id and GameEngine.can_heal(state, u):
			pre_heal_units.append({"unit": u, "pos": u.pos, "old_hp": u.hp})
	var pre_end_events := GameEngine.end_turn(state)
	for ev_str: String in pre_end_events:
		_push_event_log(ev_str)
	var any_auto_healed := false
	for h_info: Dictionary in pre_heal_units:
		var hu: UnitModel = h_info["unit"]
		var gained: int = hu.hp - int(h_info["old_hp"])
		if gained > 0:
			any_auto_healed = true
			board_view.add_floating_text(h_info["pos"], "+%d HP" % gained, Color(0.38, 0.96, 0.48))
	if any_auto_healed:
		board_view.queue_redraw()
	selected_pos = Vector2i(-1, -1)
	_event_bubble_text = ""

	if _online_match_id != "":
		_online_turn_active = false
		mp_client.submit_turn(_online_match_id, state)
		if _online_poll_timer != null:
			_online_poll_timer.start()
		_refresh_selection_and_hud("Online [%s] — Turn sent! Waiting for opponent..." % _online_code)
		return

	var ai_msg := ""
	var tut_ai_logs: Array[String] = []
	var run_state := state
	while state == run_state and state.winner_id == -1 and state.get_current_player().is_ai:
		_ai_playing = true
		end_turn_btn.disabled = true
		_update_turn_alert_banner()
		var ai_res: Dictionary = AIController.take_turn(state)
		ai_msg = ai_res["summary"]
		var ai_events: Array = ai_res["events"]
		var ai_logs: Array[String] = ai_res.get("logs", [])
		for l: String in ai_logs:
			if not l.begins_with("AI Doctrine:"):
				tut_ai_logs.append(l)
		_logger.log_turn(state, state.current_player_id, ai_logs)

		if _is_tutorial_match and tutorial_banner != null:
			var econ_notes: Array[String] = []
			for l: String in tut_ai_logs:
				if "Hunt" in l or "Harvest" in l or "Trained" in l or "reached Level" in l:
					econ_notes.append(l)
			if not econ_notes.is_empty():
				tut_label.text = "OPPONENT TURN (Nord Bot): %s" % " • ".join(econ_notes.slice(0, 2))
				tutorial_banner.visible = true

		board_view.queue_redraw()
		for ev: Dictionary in ai_events:
			var ev_pos: Vector2i = ev["pos"]
			if GameEngine.is_tile_explored(state, 0, ev_pos):
				if _is_tutorial_match:
					camera.position = board_view.tile_to_world(ev_pos).clamp(camera.min_bounds, camera.max_bounds)
					if str(ev["text"]).begins_with("-"):
						tut_label.text = "OPPONENT TURN (Nord Bot): Nord Bot is attacking your unit!"
					elif ev.get("type", "") == "move":
						tut_label.text = "OPPONENT TURN (Nord Bot): Nord Bot is moving toward the center, closing in for an attack!"
					tutorial_banner.visible = true
				if ev.get("type", "") == "move" and ev.has("uid"):
					board_view.animate_unit_move(ev["uid"], ev["from"], ev_pos)
					sfx.play("move")
				elif str(ev["text"]).begins_with("-"):
					sfx.play("attack")
				var ev_txt: String = "Closing in!" if (_is_tutorial_match and ev.get("type", "") == "move" and ev["text"] == "Moved") else ev["text"]
				board_view.add_floating_text(ev_pos, ev_txt, ev["color"])
				await get_tree().create_timer(1.4 if _is_tutorial_match else 0.22).timeout
				if state != run_state:
					return

		if state == run_state and state.winner_id == -1:
			var cap_events := GameEngine.end_turn(state)
			if cap_events.size() > 0:
				for ce: String in cap_events:
					_push_event_log(ce)
				ai_msg = " ".join(cap_events)
				sfx.play("capture")
	if _is_tutorial_match and state == run_state and state.winner_id == -1:
		await get_tree().create_timer(1.0).timeout
		if state != run_state:
			return
	if state != run_state:
		return
	_ai_playing = false

	if _is_tutorial_match and state.winner_id == -1:
		selected_pos = Vector2i(-1, -1)
		if _tut_step == 2:
			_tut_step = 3
		elif _tut_step == 3 and GameEngine.get_city_count(state, 0) >= 2:
			_tut_step = 4

	var final_msg := ai_msg if ai_msg != "" else "%s's turn." % state.get_current_player().name
	if state.winner_id == -1 and state.current_player_id == 0:
		sfx.play("turn_start")
		var ae_note := _run_auto_explore_for_current_player()
		if ae_note != "":
			final_msg = ae_note
	_autosave_if_solo()
	_refresh_selection_and_hud(final_msg)

func _autosave_if_solo(immediate: bool = false) -> void:
	if state == null or _is_tutorial_match or _is_title_preview or _online_match_id != "":
		return
	if state.winner_id != -1:
		if _autosave_timer != null and not _autosave_timer.is_stopped():
			_autosave_timer.stop()
		SaveManager.clear_save()
		return
	if immediate or _autosave_timer == null or not _autosave_timer.is_inside_tree():
		SaveManager.save_game(state)
	else:
		_autosave_timer.start()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _autosave_timer != null and not _autosave_timer.is_stopped():
			_autosave_timer.stop()
		_autosave_if_solo(true)
		if sfx != null:
			sfx.pause_audio()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if sfx != null:
			sfx.resume_audio()

func _refresh_selection_and_hud(status_msg: String, state_changed: bool = true) -> void:
	var moves: Array[Vector2i] = []
	var targets: Array[Vector2i] = []
	var selected_unit: UnitModel = null
	if state.in_bounds(selected_pos):
		selected_unit = state.get_unit_at(selected_pos)
		if selected_unit != null and selected_unit.owner_id == state.current_player_id:
			moves = GameEngine.get_valid_moves(state, selected_unit)
			targets = GameEngine.get_attackable_targets(state, selected_unit)
	_sel_moves = moves
	_sel_targets = targets
	_kbd_target_pos = Vector2i(-1, -1)

	if state.pending_notices.size() > 0:
		var notice := state.pending_notices[0]
		state.pending_notices.remove_at(0)
		_event_bubble_text = notice
		_push_event_log(notice)
		sfx.play("upgrade")

	board_view.set_selection(selected_pos, moves, targets, state_changed)
	var view_pid := board_view.get_view_player_id()
	if selected_unit != null and selected_unit.owner_id != state.current_player_id and GameEngine.is_tile_explored(state, view_pid, selected_pos):
		var is_cloaked := selected_unit.is_hidden and not GameEngine.is_at_peace(state, view_pid, selected_unit.owner_id)
		if not is_cloaked:
			var tp := GameEngine.get_threat_preview(state, selected_unit)
			board_view.set_threat_preview(tp["moves"], tp["attacks"])
		else:
			board_view.set_threat_preview([], [])
	else:
		board_view.set_threat_preview([], [])

	var player := state.get_current_player()
	var my_pid: int = _online_slot if _online_slot >= 0 else 0
	if state_changed:
		var income := state.get_player_income(player.id)
		var u_count := GameEngine.get_unit_count(state, player.id)
		var u_cap := GameEngine.get_unit_capacity(state, player.id)
		var my_score := GameEngine.get_player_score(state, my_pid)
		var bot_score := 0
		var my_rank := 1
		for p in state.players:
			if p.id != my_pid:
				var ps := GameEngine.get_player_score(state, p.id)
				bot_score = maxi(bot_score, ps)
				if ps > my_score:
					my_rank += 1

		match state.mode:
			GameTypes.GameMode.MIGHT:
				mode_label.text = "MIGHT"
			GameTypes.GameMode.DOMINATION:
				mode_label.text = "DOM"
			GameTypes.GameMode.PERFECTION:
				mode_label.text = "PERF %d/%d" % [mini(state.turn, state.max_turns), state.max_turns]

		var tribe_short := player.name.replace(" Tribe", "")
		if not _chip_turn.is_empty():
			(_chip_turn["title"] as Label).text = "TURN · %s" % mode_label.text
			(_chip_turn["value"] as Label).text = str(state.turn)
		if not _chip_stars.is_empty():
			(_chip_stars["value"] as Label).text = "★%d (+%d/t)" % [player.stars, income]
		if not _chip_units.is_empty():
			(_chip_units["title"] as Label).text = "UNITS · %s" % tribe_short.to_upper()
			(_chip_units["value"] as Label).text = "%d / %d" % [u_count, u_cap]
			(_chip_units["value"] as Label).add_theme_color_override("font_color", player.color.lightened(0.35))

		if not GameTypes.SEASONS_ENABLED:
			season_label.visible = false
		else:
			match state.season:
				GameTypes.Season.HARVEST_MOON:
					season_label.visible = true
					season_label.text = "HARVEST"
					season_label.modulate = Color(1.0, 0.85, 0.35)
					season_label.tooltip_text = "Harvest Moon: +1★/city & +1 Pop on harvests"
				GameTypes.Season.STORM:
					season_label.visible = true
					season_label.text = "STORM"
					season_label.modulate = Color(0.55, 0.78, 1.0)
					season_label.tooltip_text = "Storm: -1 Ranged distance, +1★ on Whales"
				_:
					var next_mod := (state.turn + 1) % 10
					if next_mod == 5:
						season_label.visible = true
						season_label.text = "HARVEST NEXT"
						season_label.modulate = Color(0.95, 0.85, 0.55, 0.85)
						season_label.tooltip_text = "Next turn: Harvest Moon (+1★/city & +1 Pop on harvests)"
					elif next_mod == 0:
						season_label.visible = true
						season_label.text = "STORM NEXT"
						season_label.modulate = Color(0.65, 0.82, 1.0, 0.85)
						season_label.tooltip_text = "Next turn: Storm (-1 Ranged distance, +1★ Whales)"
					else:
						season_label.visible = false

		turn_label.text = "Turn %d · %s · Units %d/%d" % [state.turn, tribe_short, u_count, u_cap]
		turn_label.modulate = player.color.lightened(0.30)
		stars_label.text = "Stars ★%d (+%d/t)" % [player.stars, income]
		if state.players.size() > 2:
			score_btn.text = "Rank #%d/%d · %d pts" % [my_rank, state.players.size(), my_score]
			var sc_col := Color(0.45, 0.95, 0.60) if my_rank == 1 else (Color(1.0, 0.85, 0.40) if my_rank == 2 else Color(1.0, 0.62, 0.40))
			score_btn.modulate = sc_col
			score_btn.tooltip_text = "Rank #%d of %d (%d pts, leader %d) — click for standings" % [my_rank, state.players.size(), my_score, maxi(my_score, bot_score)]
			if _chip_score_btn != null:
				_chip_score_title.text = "RANK #%d/%d" % [my_rank, state.players.size()]
				_chip_score_val.text = "%d pts" % my_score
				_chip_score_val.add_theme_color_override("font_color", sc_col)
				_chip_score_btn.tooltip_text = score_btn.tooltip_text
		else:
			score_btn.text = "Score %d vs %d" % [my_score, bot_score]
			var sc_col := Color(0.45, 0.95, 0.60) if my_score >= bot_score else Color(1.0, 0.68, 0.40)
			score_btn.modulate = sc_col
			score_btn.tooltip_text = "Your Score vs Rival (click for full standings)"
			if _chip_score_btn != null:
				_chip_score_title.text = "SCORE"
				_chip_score_val.text = "%d vs %d" % [my_score, bot_score]
				_chip_score_val.add_theme_color_override("font_color", sc_col)
				_chip_score_btn.tooltip_text = score_btn.tooltip_text
		if _cities_btn != null:
			var c_count := GameEngine.get_city_count(state, my_pid)
			_cities_btn.text = "Cities (%d)" % c_count
			_cities_btn.disabled = c_count == 0
		if tech_modal.visible and not _ai_playing:
			tech_modal.refresh(state)

		var ready_units := GameEngine.get_ready_units(state, player.id)
		if _is_online_waiting() or _ai_playing or player.is_ai:
			ready_btn.text = "Wait" if _is_online_waiting() else "Bot Turn"
			ready_btn.modulate = Color(0.65, 0.70, 0.75)
			ready_btn.disabled = true
			end_turn_btn.disabled = true
			end_turn_btn.text = "Bot Turn..." if (_ai_playing or player.is_ai) else "Waiting..."
			end_turn_btn.add_theme_stylebox_override("normal", _btn_end_wait_style)
			end_turn_btn.add_theme_stylebox_override("hover", _btn_end_wait_hover)
			if _next_unit_btn != null:
				_next_unit_btn.visible = false
		elif ready_units.size() > 0:
			end_turn_btn.disabled = _ai_playing
			ready_btn.text = "Next Unit (%d)" % ready_units.size()
			ready_btn.modulate = Color(0.45, 0.95, 1.0)
			ready_btn.disabled = false
			end_turn_btn.text = "End Turn"
			end_turn_btn.add_theme_stylebox_override("normal", _btn_end_wait_style)
			end_turn_btn.add_theme_stylebox_override("hover", _btn_end_wait_hover)
			if _next_unit_btn != null:
				_next_unit_btn.visible = state.winner_id == -1
				_next_unit_btn.text = "▶ Next Unit (%d) [Tab]" % ready_units.size() if _is_desktop_platform() else "▶ Next Unit (%d)" % ready_units.size()
		else:
			end_turn_btn.disabled = _ai_playing
			ready_btn.text = "All Moved"
			ready_btn.modulate = Color(0.65, 0.70, 0.75)
			ready_btn.disabled = true
			end_turn_btn.text = "END TURN ✓"
			end_turn_btn.add_theme_stylebox_override("normal", _btn_end_ready_style)
			end_turn_btn.add_theme_stylebox_override("hover", _btn_end_ready_hover)
			if _next_unit_btn != null:
				_next_unit_btn.visible = false

	if _undo_btn != null:
		_undo_btn.visible = _undo_snapshot != "" and not _ai_playing and _online_match_id == "" and state != null and state.winner_id == -1

	if "resigned" in status_msg:
		_resigned_notice = status_msg
	if state.winner_id != -1:
		status_label.text = _resigned_notice if _resigned_notice != "" else ("VICTORY: %s wins!" % state.players[state.winner_id].name)
		if not _victory_shown:
			_victory_shown = true
			_show_victory_modal()
	elif _is_online_waiting():
		status_label.text = "Online [%s] — Waiting for opponent..." % _online_code
	else:
		status_label.text = status_msg
	_update_turn_alert_banner()
	_update_surrender_offer_banner()

	# Heal is automatic on End Turn; keep manual button hidden while preserving Heal Allies, Promote & Disband
	heal_btn.visible = false
	heal_allies_btn.visible = state.winner_id == -1 and GameEngine.can_heal_allies(state, selected_unit)
	promote_btn.visible = state.winner_id == -1 and selected_unit != null and selected_unit.owner_id == state.current_player_id and selected_unit.can_promote()
	disband_btn.visible = state.winner_id == -1 and GameEngine.can_disband(state, selected_unit)
	if disband_btn.visible:
		var refund := maxi(1, int(GameTypes.UNIT_STATS[selected_unit.unit_type]["cost"]) / 2)
		disband_btn.text = "Disband (+%d★)" % refund
	if _auto_explore_btn != null:
		var can_ae := (
			state.winner_id == -1
			and not _is_tutorial_match
			and selected_unit != null
			and selected_unit.owner_id == state.current_player_id
		)
		_auto_explore_btn.visible = can_ae
		if can_ae:
			_auto_explore_btn.text = "Auto-Explore: ON [E]" if selected_unit.auto_explore else "Auto-Explore [E]"

	# Harvest & Infrastructure buttons
	var show_harvest := false
	var show_hut := false
	var show_clear := false
	var show_port := false
	var show_road := false
	if state.in_bounds(selected_pos) and state.winner_id == -1:
		var tile := state.get_tile(selected_pos)
		if tile.resource != GameTypes.ResourceType.NONE:
			var can_show_res := false
			if tile.resource == GameTypes.ResourceType.WHALE:
				var wu := state.get_unit_at(selected_pos)
				can_show_res = wu != null and wu.owner_id == state.current_player_id
			elif tile.territory_city_pos != Vector2i(-1, -1):
				var owner_city := state.get_tile(tile.territory_city_pos)
				can_show_res = owner_city != null and owner_city.owner_id == state.current_player_id
			if can_show_res:
				show_harvest = true
				var r_info: Dictionary = GameTypes.RESOURCE_INFO[tile.resource]
				var r_cost := GameEngine.get_resource_cost(state, player, tile.resource)
				if tile.resource == GameTypes.ResourceType.WHALE:
					var whale_reward := int(r_info.get("stars_reward", 10)) + (1 if (GameTypes.SEASONS_ENABLED and state.season == GameTypes.Season.STORM) else 0)
					harvest_btn.text = "%s (+%d★)" % [r_info["action"], whale_reward]
				else:
					harvest_btn.text = "%s (%d★)" % [r_info["action"], r_cost]
				harvest_btn.disabled = not GameEngine.can_harvest(state, selected_pos)
				if tile.resource == GameTypes.ResourceType.WHALE and not harvest_btn.disabled:
					harvest_btn.add_theme_stylebox_override("normal", _btn_whale_style)
					harvest_btn.add_theme_stylebox_override("hover", _btn_whale_hover)
				else:
					harvest_btn.add_theme_stylebox_override("normal", _btn_action_style)
					harvest_btn.add_theme_stylebox_override("hover", _btn_action_hover)
		if tile.terrain == GameTypes.Terrain.FOREST and tile.building == GameTypes.BuildingType.NONE and GameEngine._owns_tile_territory(state, tile, state.current_player_id) and player.has_tech(GameTypes.TechId.FORESTRY):
			show_hut = true
			show_clear = true
			lumber_hut_btn.disabled = not GameEngine.can_build_lumber_hut(state, selected_pos)
		if tile.terrain == GameTypes.Terrain.WATER and tile.building == GameTypes.BuildingType.NONE and GameEngine._owns_tile_territory(state, tile, state.current_player_id) and player.has_tech(GameTypes.TechId.SAILING):
			show_port = true
			port_btn.text = "Port (%d★)" % GameEngine.get_port_cost(player)
			port_btn.disabled = not GameEngine.can_build_port(state, selected_pos)
		if not tile.is_city and not tile.has_road and tile.terrain != GameTypes.Terrain.WATER and tile.terrain != GameTypes.Terrain.MOUNTAIN and player.has_tech(GameTypes.TechId.ROADS):
			if tile.territory_city_pos == Vector2i(-1, -1) or GameEngine._owns_tile_territory(state, tile, state.current_player_id):
				show_road = true
				road_btn.text = "Road (%d★)" % GameEngine.get_road_cost(player)
				road_btn.disabled = not GameEngine.can_build_road(state, selected_pos)
	harvest_btn.visible = show_harvest
	lumber_hut_btn.visible = show_hut
	clear_forest_btn.visible = show_clear
	var can_show_burn := state.in_bounds(selected_pos) and state.winner_id == -1 and player.has_tech(GameTypes.TechId.CONSTRUCTION)
	if can_show_burn:
		var bt := state.get_tile(selected_pos)
		can_show_burn = bt.terrain == GameTypes.Terrain.FOREST and bt.building == GameTypes.BuildingType.NONE and GameEngine._owns_tile_territory(state, bt, state.current_player_id)
	burn_forest_btn.visible = can_show_burn
	burn_forest_btn.disabled = not GameEngine.can_burn_forest(state, selected_pos)
	destroy_btn.visible = state.in_bounds(selected_pos) and state.winner_id == -1 and GameEngine.can_destroy_building(state, selected_pos)
	port_btn.visible = show_port
	road_btn.visible = show_road

	# Synergy building buttons on empty friendly Grass
	var is_empty_friendly_grass := false
	var sel_city_pos := Vector2i(-1, -1)
	if state.in_bounds(selected_pos) and state.winner_id == -1:
		var t := state.get_tile(selected_pos)
		is_empty_friendly_grass = not t.is_city and t.terrain == GameTypes.Terrain.GRASS and t.resource == GameTypes.ResourceType.NONE and t.building == GameTypes.BuildingType.NONE and GameEngine._owns_tile_territory(state, t, state.current_player_id)
		sel_city_pos = t.territory_city_pos

	sawmill_btn.visible = is_empty_friendly_grass and player.has_tech(GameTypes.TechId.MATHEMATICS) and not GameEngine._city_has_building(state, sel_city_pos, GameTypes.BuildingType.SAWMILL)
	sawmill_btn.disabled = not GameEngine.can_build_synergy(state, selected_pos, GameTypes.BuildingType.SAWMILL)
	windmill_btn.visible = is_empty_friendly_grass and player.has_tech(GameTypes.TechId.CONSTRUCTION) and not GameEngine._city_has_building(state, sel_city_pos, GameTypes.BuildingType.WINDMILL)
	windmill_btn.disabled = not GameEngine.can_build_synergy(state, selected_pos, GameTypes.BuildingType.WINDMILL)
	forge_btn.visible = is_empty_friendly_grass and player.has_tech(GameTypes.TechId.SMITHERY) and not GameEngine._city_has_building(state, sel_city_pos, GameTypes.BuildingType.FORGE)
	forge_btn.disabled = not GameEngine.can_build_synergy(state, selected_pos, GameTypes.BuildingType.FORGE)
	market_btn.visible = is_empty_friendly_grass and player.has_tech(GameTypes.TechId.TRADE) and not GameEngine._city_has_building(state, sel_city_pos, GameTypes.BuildingType.MARKET)
	market_btn.disabled = not GameEngine.can_build_synergy(state, selected_pos, GameTypes.BuildingType.MARKET)
	temple_btn.visible = state.in_bounds(selected_pos) and state.winner_id == -1 and player.has_tech(GameTypes.TechId.SPIRITUALISM) and state.get_tile(selected_pos).building == GameTypes.BuildingType.NONE and not state.get_tile(selected_pos).is_city and state.get_tile(selected_pos).terrain in [GameTypes.Terrain.GRASS, GameTypes.Terrain.FOREST] and GameEngine._owns_tile_territory(state, state.get_tile(selected_pos), state.current_player_id)
	temple_btn.disabled = not GameEngine.can_build_temple(state, selected_pos)

	grow_forest_btn.visible = is_empty_friendly_grass and player.has_tech(GameTypes.TechId.SPIRITUALISM)
	grow_forest_btn.disabled = not GameEngine.can_grow_forest(state, selected_pos)

	var show_bridge := false
	if state.in_bounds(selected_pos) and state.winner_id == -1 and player.has_tech(GameTypes.TechId.ROADS):
		var bt2 := state.get_tile(selected_pos)
		if bt2.terrain == GameTypes.Terrain.WATER and bt2.building == GameTypes.BuildingType.NONE:
			var l_cnt := 0
			for dir: Vector2i in GameEngine.DIRECTIONS:
				var nb := selected_pos + dir
				if state.in_bounds(nb) and state.get_tile(nb).terrain != GameTypes.Terrain.WATER:
					l_cnt += 1
			show_bridge = l_cnt >= 2
	bridge_btn.visible = show_bridge
	bridge_btn.disabled = not GameEngine.can_build_bridge(state, selected_pos)

	if state_changed:
		GameEngine.check_monuments(state, player.id)
	var avail_mon := GameEngine.get_available_monument(state, player.id)
	monument_btn.visible = is_empty_friendly_grass and avail_mon != -1
	if monument_btn.visible:
		monument_btn.text = "%s (+3 Pop)" % GameTypes.MONUMENT_NAMES[avail_mon]

	# Dynamic Upgrade buttons for eligible friendly units
	for child in upgrade_box.get_children():
		child.queue_free()
	if state.in_bounds(selected_pos) and state.winner_id == -1:
		var sel_unit := state.get_unit_at(selected_pos)
		var upgrades: Array[int] = GameEngine.get_available_upgrades(state, sel_unit)
		for to_type: int in upgrades:
			var target_stats: Dictionary = GameTypes.UNIT_STATS[to_type]
			var upg_cost: int = GameEngine.get_upgrade_cost(sel_unit.unit_type, to_type)
			var btn := Button.new()
			btn.text = "Upgrade -> %s (%d★)" % [target_stats["name"], upg_cost]
			btn.custom_minimum_size = Vector2(0, 42)
			btn.add_theme_font_size_override("font_size", 13)
			btn.disabled = not GameEngine.can_upgrade_unit(state, sel_unit, to_type)
			btn.add_theme_stylebox_override("normal", _btn_train_style)
			btn.add_theme_stylebox_override("hover", _btn_train_hover)
			btn.pressed.connect(func(): _on_upgrade_unit(to_type))
			upgrade_box.add_child(btn)

		var ship_upgrades: Array[int] = GameEngine.get_available_ship_upgrades(state, sel_unit)
		for to_ship: int in ship_upgrades:
			var sinfo: Dictionary = GameTypes.SHIP_INFO[to_ship]
			var sbtn := Button.new()
			sbtn.text = "-> %s (%d★)" % [sinfo["name"], int(sinfo["cost"])]
			sbtn.custom_minimum_size = Vector2(0, 42)
			sbtn.add_theme_font_size_override("font_size", 13)
			sbtn.disabled = not GameEngine.can_upgrade_ship(state, sel_unit, to_ship)
			sbtn.add_theme_stylebox_override("normal", _btn_train_style)
			sbtn.add_theme_stylebox_override("hover", _btn_train_hover)
			sbtn.pressed.connect(func(): _on_upgrade_ship(to_ship))
			upgrade_box.add_child(sbtn)

		if GameEngine.can_examine_ruins(state, sel_unit):
			var r_tile: TileModel = state.get_tile(sel_unit.pos)
			var rbtn := Button.new()
			rbtn.text = "Open Treasure" if (r_tile != null and r_tile.terrain == GameTypes.Terrain.WATER) else "Examine Ruins"
			rbtn.custom_minimum_size = Vector2(0, 42)
			rbtn.add_theme_font_size_override("font_size", 13)
			rbtn.add_theme_stylebox_override("normal", _btn_train_style)
			rbtn.add_theme_stylebox_override("hover", _btn_train_hover)
			rbtn.pressed.connect(func():
				var ru := state.get_unit_at(selected_pos)
				var r_pos := selected_pos
				var rmsg := GameEngine.examine_ruins(state, ru)
				if rmsg != "":
					_clear_undo()
					_event_bubble_text = "ANCIENT RUINS!\n" + rmsg.replace("Ruins explored! ", "")
					sfx.play("level_up")
					board_view.spawn_burst(r_pos, Color(1.0, 0.86, 0.32), 16, 68.0)
					selected_pos = Vector2i(-1, -1)
					_autosave_if_solo()
					_refresh_selection_and_hud(rmsg)
			)
			upgrade_box.add_child(rbtn)

	# Dynamic Train buttons for unlocked unit types
	for child in train_box.get_children():
		child.queue_free()
	if state.in_bounds(selected_pos) and state.winner_id == -1:
		var tile := state.get_tile(selected_pos)
		if tile.is_city and tile.owner_id == state.current_player_id and state.get_unit_at(selected_pos) == null:
			var trainable := [
				GameTypes.UnitType.WARRIOR,
				GameTypes.UnitType.RIDER,
				GameTypes.UnitType.ARCHER,
				GameTypes.UnitType.DEFENDER,
				GameTypes.UnitType.SWORDSMAN,
				GameTypes.UnitType.KNIGHT,
				GameTypes.UnitType.CATAPULT,
				GameTypes.UnitType.MIND_BENDER,
				GameTypes.UnitType.CLOAK,
				GameTypes.UnitType.AIRSHIP,
			]
			for u_type: int in trainable:
				var stats: Dictionary = GameTypes.UNIT_STATS[u_type]
				if not player.has_tech(stats["tech"]):
					continue
				var btn := Button.new()
				btn.text = "%s (%d★)" % [stats["name"], stats["cost"]]
				btn.custom_minimum_size = Vector2(0, 42)
				btn.add_theme_font_size_override("font_size", 13)
				btn.disabled = not GameEngine.can_train_unit(state, selected_pos, u_type)
				btn.add_theme_stylebox_override("normal", _btn_train_style)
				btn.add_theme_stylebox_override("hover", _btn_train_hover)
				btn.pressed.connect(func(): _on_train_unit(u_type))
				train_box.add_child(btn)

	var action_count := upgrade_box.get_child_count() + train_box.get_child_count()
	if _action_strip != null:
		for ch: Node in _action_strip.get_children():
			if ch is Button and (ch as Button).visible:
				action_count += 1
	var has_actions := action_count > 0
	var sel_u_done := false
	if state.in_bounds(selected_pos):
		var su_chk := state.get_unit_at(selected_pos)
		if su_chk != null and su_chk.owner_id == state.current_player_id and su_chk.has_moved and su_chk.has_attacked:
			sel_u_done = true
	var has_non_mgmt_action := false
	for ab: Button in _get_visible_action_buttons():
		if ab != disband_btn and ab != _auto_explore_btn:
			has_non_mgmt_action = true
			break
	var use_floating := (
		_is_desktop_platform()
		and _actions_near_tile
		and has_actions
		and state.in_bounds(selected_pos)
		and not _suppress_floating_once
		and not _ai_playing
		and not _is_online_waiting()
		and state.winner_id == -1
		and (not sel_u_done or has_non_mgmt_action)
	)
	_suppress_floating_once = false
	if _action_scroll != null:
		_action_scroll.visible = has_actions and not use_floating
		if has_actions and not use_floating:
			if action_count <= 2:
				status_label.custom_minimum_size = Vector2(220, 0)
				status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				status_label.custom_minimum_size = Vector2(160, 0)
				status_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			if selected_pos != _last_action_tile:
				_action_scroll.scroll_horizontal = 0
				_last_action_tile = selected_pos
		else:
			status_label.custom_minimum_size = Vector2(220, 0)
			status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if not has_actions:
				_last_action_tile = Vector2i(-1, -1)
		call_deferred("_sync_action_scroll_arrows")
	_refresh_floating_actions(use_floating)

	# Level-up perk modal
	if state.pending_level_ups.size() > 0:
		var pending_entry: Dictionary = state.pending_level_ups[0]
		var city_pos: Vector2i = pending_entry["pos"]
		var reached_level: int = int(pending_entry["level"])
		var city: TileModel = state.get_tile(city_pos)
		var choices := GameEngine.get_level_up_choices(reached_level)
		_current_perk_a = choices[0]
		_current_perk_b = choices[1]
		var tut_hint := ""
		if _is_tutorial_match:
			match reached_level:
				2:
					tut_hint = "\nTip: Pick Workshop (+1★/turn) for steady income (Explorer only reveals fog)."
				3:
					tut_hint = "\nTip: City Wall defends against attacks; Resources (+5★) gives instant stars."
				4:
					tut_hint = "\nTip: Border Growth expands your territory to claim nearby resources."
				_:
					tut_hint = "\nTip: Giant spawns a 40 HP unit; Park gives +1★/turn & score."
		perk_title.text = "%s reached Level %d!\nChoose a reward:%s" % [city.city_name, reached_level, tut_hint]
		perk_btn_a.text = GameEngine.get_perk_label(_current_perk_a)
		perk_btn_b.text = GameEngine.get_perk_label(_current_perk_b)
		perk_modal.visible = true
	else:
		perk_modal.visible = false

	end_turn_btn.disabled = _ai_playing or _is_online_waiting() or player.is_ai or state.winner_id != -1 or state.pending_level_ups.size() > 0 or (_is_tutorial_match and not _is_tutorial_end_turn_allowed())
	_update_help_bubble(moves, targets)
	if _is_tutorial_match and not _ai_playing and state.winner_id == -1:
		_update_tutorial_guidance()

func _update_help_bubble(cached_moves: Array[Vector2i] = [], cached_targets: Array[Vector2i] = []) -> void:
	if state.winner_id != -1 or state.pending_level_ups.size() > 0 or tech_modal.visible or help_modal.visible or setup_modal.visible or not state.in_bounds(selected_pos):
		help_bubble.visible = false
		return

	var use_moves := cached_moves if not cached_moves.is_empty() else _sel_moves
	var use_targets := cached_targets if not cached_targets.is_empty() else _sel_targets
	var tip := _event_bubble_text if _event_bubble_text != "" else (_get_tile_help_text(selected_pos, use_moves, use_targets) if _tips_enabled else "")
	if tip == "":
		help_bubble.visible = false
		return

	bubble_label.text = tip
	help_bubble.visible = true
	help_bubble.reset_size()

	# Dock in bottom-left above BottomBar (or top-right if tapped tile is in bottom-left) so it never blocks adjacent tiles
	var tile_screen := get_viewport().get_canvas_transform() * board_view.tile_to_world(selected_pos)
	var vp_size := get_viewport_rect().size
	var b_size := help_bubble.size
	var in_bottom_left := tile_screen.x < b_size.x + 80.0 and tile_screen.y > vp_size.y - b_size.y - 160.0
	if in_bottom_left:
		help_bubble.position = Vector2(vp_size.x - b_size.x - 16.0, 64.0)
	else:
		help_bubble.position = Vector2(16.0, vp_size.y - b_size.y - 72.0)

func _get_tile_help_text(pos: Vector2i, moves: Array[Vector2i] = [], targets: Array[Vector2i] = []) -> String:
	var view_pid := board_view.get_view_player_id()
	if not GameEngine.is_tile_explored(state, view_pid, pos):
		return ""

	var lines: Array[String] = []
	var unit := state.get_unit_at(pos)
	var tile := state.get_tile(pos)

	if unit != null and unit.owner_id == state.current_player_id:
		var eff := GameEngine.get_effective_stats(state, unit)
		var u_title := ("%s (%s)" % [eff["name"], unit.get_display_name()]) if unit.ship_type != GameTypes.ShipType.NONE else unit.get_display_name()
		lines.append("%s (HP %d/%d)" % [u_title, unit.hp, unit.max_hp])
		lines.append("• Atk %d · Def %d · Mov %d · Rng %d" % [int(eff["attack"]), int(eff["defense"]), int(eff["movement"]), int(eff["range"])])
		var u_abs := GameTypes.get_unit_abilities(unit.unit_type, unit.ship_type)
		for ab: String in u_abs:
			if GameTypes.ABILITY_GLOSSARY.has(ab):
				lines.append("• %s: %s" % [ab, GameTypes.ABILITY_GLOSSARY[ab]])
		var u_def := GameEngine.get_tile_defense_label(state, pos, unit.owner_id)
		if u_def != "":
			lines.append("• Defense: %s" % u_def)
		if moves.size() > 0:
			lines.append("• Tap a blue dot to move")
		if targets.size() > 0:
			lines.append("• Tap a red square to attack")
		if GameEngine.can_heal(state, unit):
			lines.append("• Auto-recovers +%d HP on End Turn if idle" % GameEngine.get_heal_amount(state, unit))
		if unit.can_promote():
			lines.append("• Tap 'Promote (+5 HP)' below for Veteran!")
		if GameEngine.can_examine_ruins(state, unit):
			lines.append("• Tap 'Examine Ruins' / 'Open Treasure' below")
		if tile.resource == GameTypes.ResourceType.WHALE:
			if GameEngine.can_harvest(state, pos):
				lines.append("• WHALE (+10★): Tap 'Hunt Whale (+10★)' below!")
			elif not state.get_current_player().has_tech(GameTypes.TechId.SAILING):
				lines.append("• On Whale (+10★) — unlock Sailing to hunt")
			else:
				lines.append("• On Whale (+10★) — tap 'Hunt Whale' next turn")
		if GameEngine.get_available_upgrades(state, unit).size() > 0 or GameEngine.get_available_ship_upgrades(state, unit).size() > 0:
			lines.append("• Tap 'Upgrade' below to evolve this unit")
		elif unit.ship_type == GameTypes.ShipType.RAFT:
			lines.append("• Move into your water territory or next to a Port to upgrade")
		if moves.is_empty() and targets.is_empty() and not GameEngine.can_heal(state, unit):
			lines.append("• Done for this turn")
		return "\n".join(lines)

	if tile.is_city:
		if tile.owner_id == state.current_player_id:
			if unit == null:
				var c_units := GameEngine.get_city_unit_count(state, pos)
				var c_cap := GameEngine.get_city_unit_cap(tile)
				lines.append("%s (Lvl %d · Units %d/%d)" % [tile.city_name, tile.city_level, c_units, c_cap])
				if c_units >= c_cap:
					lines.append("• City unit cap full (%d/%d) — level up city for +1 slot" % [c_units, c_cap])
				else:
					lines.append("• Tap a unit button below to train")
				lines.append("• Harvest nearby resources to level up")
			elif unit.owner_id != state.current_player_id:
				lines.append("Under Siege! Clear the enemy before next turn or lose %s." % tile.city_name)
		else:
			var label := "Neutral Village" if tile.owner_id == -1 else "Enemy City"
			lines.append("%s — Move a unit here & survive 1 turn to capture!" % label)
		return "\n".join(lines)

	if tile.has_ruins:
		return "Ancient Ruins — Move a unit here to discover a free Tech or +10★!"

	if tile.resource != GameTypes.ResourceType.NONE:
		var r_info: Dictionary = GameTypes.RESOURCE_INFO[tile.resource]
		var tech_name: String = GameTypes.TECH_INFO[r_info["tech"]]["name"]
		var reward_str := "+%d★" % r_info["stars_reward"] if r_info.get("stars_reward", 0) > 0 else "+%d Pop" % r_info["pop"]
		if tile.resource == GameTypes.ResourceType.WHALE:
			var wu := state.get_unit_at(pos)
			if not state.get_current_player().has_tech(r_info["tech"]):
				return "Whale (+10★) — Unlock Sailing in Tech Tree, then move a unit onto it to hunt."
			elif GameEngine.can_harvest(state, pos):
				return "Whale (+10★)\n• Tap 'Hunt Whale' below (uses unit's turn)!"
			elif wu != null and wu.owner_id == state.current_player_id:
				return "Whale (+10★) — Unit already acted; tap 'Hunt Whale' next turn."
			return "Whale (+10★) — Move a unit onto this Whale & spend its turn to hunt."
		if tile.territory_city_pos != Vector2i(-1, -1) and state.get_tile(tile.territory_city_pos).owner_id == state.current_player_id:
			var owner_city := state.get_tile(tile.territory_city_pos)
			var target_city := " (Feeds: %s %d/%d)" % [owner_city.city_name, owner_city.population, owner_city.get_pop_needed()] if r_info.get("stars_reward", 0) == 0 else ""
			if GameEngine.can_harvest(state, pos):
				var r_cost := GameEngine.get_resource_cost(state, state.get_current_player(), tile.resource)
				return "%s (%d★ -> %s)%s\n• Tap '%s' below!" % [r_info["name"], r_cost, reward_str, target_city, r_info["action"]]
			elif not state.get_current_player().has_tech(r_info["tech"]):
				return "%s — Unlock %s in Tech Tree (%s).%s" % [r_info["name"], tech_name, reward_str, target_city]
			else:
				return "%s — Need %d★ (%s).%s" % [r_info["name"], r_info["cost"], reward_str, target_city]
		else:
			return "%s — Claim a nearby city or expand borders to harvest." % r_info["name"]

	if tile.terrain == GameTypes.Terrain.WATER and tile.building != GameTypes.BuildingType.PORT:
		return "Water — Build a Port (Sailing) inside your border to embark units as ships."
	if tile.terrain == GameTypes.Terrain.MOUNTAIN and not state.get_current_player().has_tech(GameTypes.TechId.CLIMBING):
		return "Mountain — Unlock Climbing in Tech Tree to move onto mountains."

	return ""

func _setup_title_screen(has_saved: bool) -> void:
	_title_overlay = TitleOverlay.new()
	$HUD.add_child(_title_overlay)
	var ch_today: Dictionary = WeeklyChallengeScript.get_today_challenge()
	var ch_sum: Dictionary = _profile.get_weekly_challenge_summary(WeeklyChallengeScript.get_week_key())
	var ch_label := "Weekly Challenge · %s (%d pts)" % [str(ch_today.get("title", "Daily")), int(ch_sum.get("total_points", 0))]
	_title_overlay.setup(has_saved, state, ch_label, _profile, _is_desktop_platform(), _fullscreen_enabled)
	_title_overlay.toggle_fullscreen_pressed.connect(_toggle_fullscreen)
	_title_overlay.quit_pressed.connect(_quit_to_desktop)
	_title_overlay.new_solo_pressed.connect(func():
		setup_modal.set_can_resign(state != null and state.winner_id == -1 and not _is_title_preview)
		setup_modal.open_tab(0)
	)
	_title_overlay.weekly_challenge_pressed.connect(_open_challenge_modal)
	_title_overlay.online_pressed.connect(func():
		setup_modal.set_can_resign(state != null and state.winner_id == -1 and not _is_title_preview)
		setup_modal.open_tab(1)
	)
	_title_overlay.guide_pressed.connect(func():
		start_tut_btn.text = "Play Tutorial Match"
		help_modal.visible = true
	)
	_title_overlay.tutorial_pressed.connect(func():
		_request_abandon_confirmation("the Tutorial", func():
			_start_tutorial_match()
		)
	)
	_title_overlay.leaderboard_pressed.connect(_open_leaderboard_modal)

func _setup_leaderboard_ui() -> void:
	_leaderboard_modal = LeaderboardModalScript.new()
	$HUD.add_child(_leaderboard_modal)
	_leaderboard_modal.tab_requested.connect(func(board: String):
		var wk := WeeklyChallengeScript.get_week_key() if board == "weekly" else ""
		telemetry.fetch_leaderboard(mp_client.base_url, mp_client.api_key, board, -1, "all", wk)
	)
	telemetry.leaderboard_loaded.connect(func(board: String, rows: Array):
		if _leaderboard_modal != null:
			_leaderboard_modal.set_board_rows(board, rows)
	)
	telemetry.leaderboard_offline.connect(func(board: String):
		if _leaderboard_modal != null:
			_leaderboard_modal.set_board_offline(board)
	)
	telemetry.score_synced.connect(func(info: Dictionary):
		if _leaderboard_modal != null:
			_leaderboard_modal.sync_remote_elo(info)
	)
	_challenge_modal = ChallengeModalScript.new()
	$HUD.add_child(_challenge_modal)
	_challenge_modal.play_challenge_requested.connect(func(spec: Dictionary):
		_request_abandon_confirmation("Weekly Challenge (%s)" % str(spec.get("title", "Daily")), func():
			_start_weekly_challenge(spec)
		)
	)
	_challenge_modal.rankings_requested.connect(func():
		_open_leaderboard_modal("weekly")
	)

func _has_match_in_progress() -> bool:
	return state != null and state.winner_id == -1 and not _is_title_preview and not _is_tutorial_match and _online_match_id == ""

func _setup_confirm_overlay() -> void:
	if _confirm_overlay != null:
		return
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.visible = false
	_confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.02, 0.04, 0.08, 0.72)
	_confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	$HUD.add_child(_confirm_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.10, 0.16, 0.98)
	st.border_color = Color(0.92, 0.72, 0.28, 0.95)
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	st.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	_confirm_title_lbl = Label.new()
	_confirm_title_lbl.text = "REPLACE MATCH IN PROGRESS?"
	_confirm_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title_lbl.add_theme_font_size_override("font_size", 18)
	_confirm_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	vb.add_child(_confirm_title_lbl)

	_confirm_body_lbl = Label.new()
	_confirm_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_body_lbl.add_theme_font_size_override("font_size", 13)
	_confirm_body_lbl.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
	vb.add_child(_confirm_body_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	_confirm_cancel_btn = Button.new()
	_confirm_cancel_btn.text = "Keep Current Match"
	_confirm_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_cancel_btn.custom_minimum_size = Vector2(0, 44)
	_confirm_cancel_btn.add_theme_font_size_override("font_size", 13)
	var cancel_st := StyleBoxFlat.new()
	cancel_st.bg_color = Color(0.14, 0.44, 0.28, 1.0)
	cancel_st.border_color = Color(0.36, 0.84, 0.56, 1.0)
	cancel_st.set_border_width_all(2)
	cancel_st.set_corner_radius_all(8)
	var cancel_hov := cancel_st.duplicate()
	cancel_hov.bg_color = Color(0.18, 0.54, 0.35, 1.0)
	_confirm_cancel_btn.add_theme_stylebox_override("normal", cancel_st)
	_confirm_cancel_btn.add_theme_stylebox_override("hover", cancel_hov)
	_confirm_cancel_btn.pressed.connect(func():
		_confirm_overlay.visible = false
		_pending_confirm_cb = Callable()
	)
	btn_row.add_child(_confirm_cancel_btn)

	_confirm_ok_btn = Button.new()
	_confirm_ok_btn.text = "Abandon & Start"
	_confirm_ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_ok_btn.custom_minimum_size = Vector2(0, 44)
	_confirm_ok_btn.add_theme_font_size_override("font_size", 13)
	var ok_st := StyleBoxFlat.new()
	ok_st.bg_color = Color(0.52, 0.16, 0.18, 1.0)
	ok_st.border_color = Color(0.92, 0.38, 0.40, 1.0)
	ok_st.set_border_width_all(2)
	ok_st.set_corner_radius_all(8)
	var ok_hov := ok_st.duplicate()
	ok_hov.bg_color = Color(0.64, 0.20, 0.22, 1.0)
	_confirm_ok_btn.add_theme_stylebox_override("normal", ok_st)
	_confirm_ok_btn.add_theme_stylebox_override("hover", ok_hov)
	_confirm_ok_btn.pressed.connect(func():
		_confirm_overlay.visible = false
		var cb := _pending_confirm_cb
		_pending_confirm_cb = Callable()
		if cb.is_valid():
			cb.call()
	)
	btn_row.add_child(_confirm_ok_btn)

func _show_confirm_dialog(title_text: String, body_text: String, cancel_text: String, ok_text: String, on_confirm: Callable) -> void:
	if _confirm_overlay == null:
		_setup_confirm_overlay()
	$HUD.move_child(_confirm_overlay, $HUD.get_child_count() - 1)
	_confirm_title_lbl.text = title_text
	_confirm_body_lbl.text = body_text
	_confirm_cancel_btn.text = cancel_text
	_confirm_ok_btn.text = ok_text
	_pending_confirm_cb = on_confirm
	_confirm_overlay.visible = true

func _request_abandon_confirmation(action_label: String, on_confirm: Callable) -> void:
	if not _has_match_in_progress():
		on_confirm.call()
		return
	var p0 := state.players[0] if state.players.size() > 0 else null
	var match_tag := state.challenge_title if state.challenge_title != "" else (p0.name if p0 != null else "Solo")
	_show_confirm_dialog(
		"REPLACE MATCH IN PROGRESS?",
		"You currently have a solo match in progress (Turn %d · %s).\nStarting %s will overwrite your saved game." % [state.turn, match_tag, action_label],
		"Keep Current Match",
		"Abandon & Start",
		on_confirm
	)

func _open_leaderboard_modal(initial_tab: String = "") -> void:
	if _leaderboard_modal == null:
		return
	_leaderboard_modal.open(_profile, mp_client.player_id, mp_client.player_name, initial_tab)

func _open_challenge_modal() -> void:
	if _challenge_modal == null:
		return
	_challenge_modal.open(_profile)

func _is_text_input_focused() -> bool:
	var fo := get_viewport().gui_get_focus_owner()
	return fo is LineEdit or fo is TextEdit

func _is_any_modal_open() -> bool:
	return (
		(state != null and state.pending_level_ups.size() > 0)
		or (_pause_overlay != null and _pause_overlay.visible)
		or tech_modal.visible
		or help_modal.visible
		or setup_modal.visible
		or sim_modal.visible
		or victory_modal.visible
		or feedback_modal.visible
		or (_diplo_modal != null and _diplo_modal.visible)
		or (_leaderboard_modal != null and _leaderboard_modal.visible)
		or (_challenge_modal != null and _challenge_modal.visible)
		or (_title_overlay != null and _title_overlay.visible)
		or (_confirm_overlay != null and _confirm_overlay.visible)
	)

func _on_board_right_clicked(world_pos: Vector2) -> void:
	if state == null or _ai_playing or _is_online_waiting() or state.winner_id != -1 or _is_any_modal_open():
		return
	var pos := board_view.screen_to_tile(world_pos)
	var selected_unit := state.get_unit_at(selected_pos) if state.in_bounds(selected_pos) else null
	if selected_unit != null and selected_unit.owner_id == state.current_player_id and (pos in _sel_targets or pos in _sel_moves):
		_on_board_tapped(world_pos)
		return
	if selected_pos != Vector2i(-1, -1):
		selected_pos = Vector2i(-1, -1)
		sfx.play("tap")
		_refresh_selection_and_hud("", false)

func _has_ready_selected_unit() -> bool:
	return (
		state != null
		and not _ai_playing
		and not _is_online_waiting()
		and state.winner_id == -1
		and state.in_bounds(selected_pos)
		and (not _sel_moves.is_empty() or not _sel_targets.is_empty())
	)

func _step_kbd_target(dir_screen: Vector2) -> bool:
	if not _has_ready_selected_unit():
		return false
	var candidates: Array[Vector2i] = []
	for p: Vector2i in _sel_moves:
		if not (p in candidates):
			candidates.append(p)
	for p: Vector2i in _sel_targets:
		if not (p in candidates):
			candidates.append(p)
	if candidates.is_empty():
		return false
	var origin: Vector2i = _kbd_target_pos if (_kbd_target_pos in candidates) else selected_pos
	var origin_w := board_view.tile_to_world(origin)
	var best := Vector2i(-1, -1)
	var best_score := 1e18
	for c: Vector2i in candidates:
		if c == origin:
			continue
		var delta := board_view.tile_to_world(c) - origin_w
		var forward := delta.dot(dir_screen)
		if forward <= 4.0:
			continue
		var perp := absf(delta.cross(dir_screen))
		var score := delta.length() + perp * 1.35
		if score < best_score:
			best_score = score
			best = c
	if best == Vector2i(-1, -1) and _kbd_target_pos == Vector2i(-1, -1):
		var best_dot := -1e18
		for c: Vector2i in candidates:
			var d := (board_view.tile_to_world(c) - origin_w).dot(dir_screen)
			if d > best_dot:
				best_dot = d
				best = c
	if best == Vector2i(-1, -1):
		return true
	_kbd_target_pos = best
	board_view.set_kbd_target(_kbd_target_pos)
	sfx.play("tap")
	return true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _is_desktop_platform() and (event.keycode == KEY_F11 or (event.alt_pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER))):
			_toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_Z and event.is_command_or_control_pressed():
			if _undo_snapshot != "" and not _ai_playing and _online_match_id == "":
				_on_undo_move_pressed()
				get_viewport().set_input_as_handled()
				return
		if not _is_text_input_focused() and not event.is_command_or_control_pressed() and not event.alt_pressed:
			if event.keycode == KEY_F1:
				start_tut_btn.text = "Play Tutorial Match"
				help_modal.visible = not help_modal.visible
				get_viewport().set_input_as_handled()
				return
			if not _is_any_modal_open() and state != null:
				if _has_ready_selected_unit():
					match event.keycode:
						KEY_LEFT:
							_step_kbd_target(Vector2(-1.0, 0.0))
							get_viewport().set_input_as_handled()
							return
						KEY_RIGHT:
							_step_kbd_target(Vector2(1.0, 0.0))
							get_viewport().set_input_as_handled()
							return
						KEY_UP:
							_step_kbd_target(Vector2(0.0, -1.0))
							get_viewport().set_input_as_handled()
							return
						KEY_DOWN:
							_step_kbd_target(Vector2(0.0, 1.0))
							get_viewport().set_input_as_handled()
							return
				match event.keycode:
					KEY_TAB:
						_on_next_ready_unit_pressed()
						get_viewport().set_input_as_handled()
						return
					KEY_SPACE:
						if _kbd_target_pos != Vector2i(-1, -1) and (_kbd_target_pos in _sel_moves or _kbd_target_pos in _sel_targets):
							var target_world := board_view.tile_to_world(_kbd_target_pos)
							_on_board_tapped(target_world)
						else:
							_on_next_ready_unit_pressed()
						get_viewport().set_input_as_handled()
						return
					KEY_ENTER, KEY_KP_ENTER:
						_on_end_turn_pressed()
						get_viewport().set_input_as_handled()
						return
					KEY_T:
						_on_open_tech_modal()
						get_viewport().set_input_as_handled()
						return
					KEY_E:
						_on_toggle_auto_explore_pressed()
						get_viewport().set_input_as_handled()
						return
					KEY_P:
						_open_diplomacy_modal()
						get_viewport().set_input_as_handled()
						return
					KEY_C:
						_on_next_city_pressed()
						get_viewport().set_input_as_handled()
						return
					KEY_L:
						if _event_log_panel != null:
							_event_log_panel.visible = not _event_log_panel.visible
							if _event_log_panel.visible:
								_refresh_event_log_panel()
						get_viewport().set_input_as_handled()
						return
					KEY_R:
						_open_leaderboard_modal()
						get_viewport().set_input_as_handled()
						return
					KEY_H:
						var my_pid: int = _online_slot if _online_slot >= 0 else 0
						var cap := GameEngine.get_player_capital(state, my_pid)
						if cap != null:
							camera.position = board_view.tile_to_world(cap.pos).clamp(camera.min_bounds, camera.max_bounds)
							selected_pos = cap.pos
							_refresh_selection_and_hud("Centered on capital.", false)
						get_viewport().set_input_as_handled()
						return
					KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
						camera.zoom_by(1.18)
						get_viewport().set_input_as_handled()
						return
					KEY_MINUS, KEY_KP_SUBTRACT:
						camera.zoom_by(0.85)
						get_viewport().set_input_as_handled()
						return
				var hotkey_idx := -1
				if event.keycode >= KEY_1 and event.keycode <= KEY_9:
					hotkey_idx = event.keycode - KEY_1
				elif event.keycode >= KEY_KP_1 and event.keycode <= KEY_KP_9:
					hotkey_idx = event.keycode - KEY_KP_1
				if hotkey_idx >= 0 and _trigger_action_hotkey(hotkey_idx):
					get_viewport().set_input_as_handled()
					return
	if event.is_action_pressed("ui_cancel"):
		if _confirm_overlay != null and _confirm_overlay.visible:
			_confirm_overlay.visible = false
			_pending_confirm_cb = Callable()
			get_viewport().set_input_as_handled()
		elif _pause_overlay != null and _pause_overlay.visible:
			_pause_overlay.visible = false
			get_viewport().set_input_as_handled()
		elif _title_overlay != null and _title_overlay.visible:
			_title_overlay.visible = false
			_is_title_preview = false
			get_viewport().set_input_as_handled()
		elif feedback_modal.visible:
			feedback_modal.visible = false
			get_viewport().set_input_as_handled()
		elif _challenge_modal != null and _challenge_modal.visible:
			_challenge_modal.visible = false
			get_viewport().set_input_as_handled()
		elif _diplo_modal != null and _diplo_modal.visible:
			_diplo_modal.visible = false
			get_viewport().set_input_as_handled()
		elif _leaderboard_modal != null and _leaderboard_modal.visible:
			_leaderboard_modal.visible = false
			get_viewport().set_input_as_handled()
		elif _event_log_panel != null and _event_log_panel.visible:
			_event_log_panel.visible = false
			get_viewport().set_input_as_handled()
		elif victory_modal.visible:
			victory_modal.visible = false
			get_viewport().set_input_as_handled()
		elif sim_modal.visible:
			sim_modal.visible = false
			get_viewport().set_input_as_handled()
		elif tech_modal.visible:
			tech_modal.visible = false
			get_viewport().set_input_as_handled()
		elif help_modal.visible:
			help_modal.visible = false
			get_viewport().set_input_as_handled()
		elif setup_modal.visible:
			setup_modal.visible = false
			get_viewport().set_input_as_handled()
		elif _kbd_target_pos != Vector2i(-1, -1):
			_kbd_target_pos = Vector2i(-1, -1)
			board_view.set_kbd_target(Vector2i(-1, -1))
			get_viewport().set_input_as_handled()
		elif selected_pos != Vector2i(-1, -1):
			selected_pos = Vector2i(-1, -1)
			sfx.play("tap")
			_refresh_selection_and_hud("", false)
			get_viewport().set_input_as_handled()
		else:
			_open_pause_modal()
			get_viewport().set_input_as_handled()

func _setup_diplomacy_ui() -> void:
	var top_hbox := top_bar.get_node_or_null("HBox") as HBoxContainer
	if top_hbox != null:
		_diplo_btn = Button.new()
		_diplo_btn.text = "Diplo"
		_diplo_btn.tooltip_text = "View met tribes, First Contact, and Peace/War treaties"
		var tech_idx := tech_btn.get_index()
		top_hbox.add_child(_diplo_btn)
		top_hbox.move_child(_diplo_btn, tech_idx + 1)
		var btn_norm := StyleBoxFlat.new()
		btn_norm.bg_color = Color(0.15, 0.20, 0.29, 1.0)
		btn_norm.border_color = Color(0.36, 0.48, 0.68, 1.0)
		btn_norm.set_border_width_all(1)
		btn_norm.set_corner_radius_all(6)
		btn_norm.set_content_margin_all(4)
		btn_norm.content_margin_left = 6
		btn_norm.content_margin_right = 6
		var btn_hov := btn_norm.duplicate()
		btn_hov.bg_color = Color(0.22, 0.29, 0.42, 1.0)
		_diplo_btn.add_theme_stylebox_override("normal", btn_norm)
		_diplo_btn.add_theme_stylebox_override("hover", btn_hov)
		_diplo_btn.add_theme_font_size_override("font_size", 12)
		_diplo_btn.pressed.connect(_open_diplomacy_modal)

	_diplo_modal = DiplomacyModal.new()
	$HUD.add_child(_diplo_modal)
	_diplo_modal.action_taken.connect(func(msg: String):
		if msg != "":
			_clear_undo()
			sfx.play("diplomacy")
			_push_event_log(msg)
			_autosave_if_solo()
		_refresh_selection_and_hud(msg)
	)

func _open_diplomacy_modal() -> void:
	if state == null or _diplo_modal == null:
		return
	if _diplo_modal.visible:
		_diplo_modal.visible = false
		return
	var my_pid: int = _online_slot if _online_slot >= 0 else 0
	_diplo_modal.refresh(state, my_pid)
	_diplo_modal.visible = true

func _setup_cities_and_log_ui() -> void:
	var top_hbox := top_bar.get_node_or_null("HBox") as HBoxContainer
	if top_hbox != null:
		var btn_norm := StyleBoxFlat.new()
		btn_norm.bg_color = Color(0.15, 0.20, 0.29, 1.0)
		btn_norm.border_color = Color(0.36, 0.48, 0.68, 1.0)
		btn_norm.set_border_width_all(1)
		btn_norm.set_corner_radius_all(6)
		btn_norm.set_content_margin_all(4)
		btn_norm.content_margin_left = 6
		btn_norm.content_margin_right = 6
		var btn_hov := btn_norm.duplicate()
		btn_hov.bg_color = Color(0.22, 0.29, 0.42, 1.0)

		_cities_btn = Button.new()
		_cities_btn.text = "Cities"
		_cities_btn.tooltip_text = "Cycle through your cities"
		_cities_btn.add_theme_stylebox_override("normal", btn_norm)
		_cities_btn.add_theme_stylebox_override("hover", btn_hov)
		_cities_btn.add_theme_font_size_override("font_size", 12)
		_cities_btn.pressed.connect(_on_next_city_pressed)
		top_hbox.add_child(_cities_btn)
		top_hbox.move_child(_cities_btn, ready_btn.get_index() + 1)

		_log_btn = Button.new()
		_log_btn.text = "Log"
		_log_btn.tooltip_text = "Show recent match events"
		_log_btn.add_theme_stylebox_override("normal", btn_norm)
		_log_btn.add_theme_stylebox_override("hover", btn_hov)
		_log_btn.add_theme_font_size_override("font_size", 12)
		_log_btn.pressed.connect(func():
			if _event_log_panel != null:
				_event_log_panel.visible = not _event_log_panel.visible
				if _event_log_panel.visible:
					_refresh_event_log_panel()
		)
		top_hbox.add_child(_log_btn)
		if _diplo_btn != null:
			top_hbox.move_child(_log_btn, _diplo_btn.get_index() + 1)

func _make_stat_chip(title_txt: String, val_col: Color, tip: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.tooltip_text = tip
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.11, 0.17, 0.26, 0.92)
	st.border_color = Color(0.42, 0.66, 0.84, 0.48)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	st.shadow_size = 4
	st.content_margin_left = 11
	st.content_margin_right = 11
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	panel.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 9)
	t_lbl.add_theme_color_override("font_color", Color(0.68, 0.80, 0.92))
	vb.add_child(t_lbl)

	var v_lbl := Label.new()
	v_lbl.text = "—"
	v_lbl.add_theme_font_size_override("font_size", 14)
	v_lbl.add_theme_color_override("font_color", val_col)
	vb.add_child(v_lbl)
	return {"panel": panel, "title": t_lbl, "value": v_lbl}

func _setup_header_ui() -> void:
	var top_hbox := top_bar.get_node_or_null("HBox") as HBoxContainer
	if top_hbox == null:
		return
	top_bar.custom_minimum_size = Vector2(0, 54)
	top_hbox.add_theme_constant_override("separation", 6)

	# Hide legacy flat labels & secondary clutter buttons (all accessible via Pause/Settings & hotkeys)
	for ctrl: Control in [mode_label, turn_label, stars_label, score_btn, zoom_out_btn, zoom_in_btn, tips_toggle_btn, help_btn, sfx_toggle_btn, ready_btn, _cities_btn, _log_btn]:
		if ctrl != null:
			ctrl.visible = false

	# Left Zone: Labeled Stat Chips (warm modern pills)
	_chip_turn = _make_stat_chip("⏳ TURN", Color(0.95, 0.97, 1.0), "Current Turn & Active Mode")
	_chip_stars = _make_stat_chip("★ STARS", Color(1.0, 0.88, 0.38), "Treasury Stars (+Income per turn)")
	_chip_units = _make_stat_chip("UNITS", Color(0.55, 0.85, 1.0), "Active Tribe Units / City Capacity")

	_chip_score_btn = Button.new()
	_chip_score_btn.custom_minimum_size = Vector2(124, 40)
	_chip_score_btn.tooltip_text = "Score vs Rival (click for standings)"
	var sc_norm := StyleBoxFlat.new()
	sc_norm.bg_color = Color(0.11, 0.17, 0.26, 0.92)
	sc_norm.border_color = Color(0.42, 0.66, 0.84, 0.48)
	sc_norm.set_border_width_all(1)
	sc_norm.set_corner_radius_all(10)
	sc_norm.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	sc_norm.shadow_size = 4
	sc_norm.content_margin_left = 10
	sc_norm.content_margin_right = 10
	sc_norm.content_margin_top = 3
	sc_norm.content_margin_bottom = 3
	var sc_hov := sc_norm.duplicate()
	sc_hov.bg_color = Color(0.16, 0.24, 0.36, 0.98)
	sc_hov.border_color = Color(0.58, 0.84, 0.98, 0.82)
	_chip_score_btn.add_theme_stylebox_override("normal", sc_norm)
	_chip_score_btn.add_theme_stylebox_override("hover", sc_hov)
	_chip_score_btn.pressed.connect(_on_score_btn_pressed)

	var sc_vb := VBoxContainer.new()
	sc_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc_vb.offset_left = 10
	sc_vb.offset_right = -10
	sc_vb.offset_top = 3
	sc_vb.offset_bottom = -3
	sc_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc_vb.add_theme_constant_override("separation", 0)
	_chip_score_btn.add_child(sc_vb)
	_chip_score_title = Label.new()
	_chip_score_title.text = "🏆 SCORE"
	_chip_score_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_score_title.add_theme_font_size_override("font_size", 9)
	_chip_score_title.add_theme_color_override("font_color", Color(0.68, 0.80, 0.92))
	sc_vb.add_child(_chip_score_title)
	_chip_score_val = Label.new()
	_chip_score_val.text = "0 vs 0"
	_chip_score_val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_score_val.add_theme_font_size_override("font_size", 14)
	sc_vb.add_child(_chip_score_val)

	var insert_idx := 0
	for w: Control in [_chip_turn["panel"] as Control, _chip_stars["panel"] as Control, _chip_units["panel"] as Control, _chip_score_btn]:
		top_hbox.add_child(w)
		top_hbox.move_child(w, insert_idx)
		insert_idx += 1
	(_chip_units["panel"] as Control).visible = false
	top_hbox.move_child(season_label, insert_idx)
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(header_spacer)
	top_hbox.move_child(header_spacer, insert_idx + 1)
	if _is_desktop_platform():
		tech_btn.text = "Tech [T]"
		if _diplo_btn != null:
			_diplo_btn.text = "Diplo [P]"

	# Right Zone: Modern frosted pill buttons
	var util_norm := StyleBoxFlat.new()
	util_norm.bg_color = Color(0.12, 0.19, 0.29, 0.94)
	util_norm.border_color = Color(0.42, 0.66, 0.84, 0.52)
	util_norm.set_border_width_all(1)
	util_norm.set_corner_radius_all(9)
	util_norm.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	util_norm.shadow_size = 4
	util_norm.set_content_margin_all(6)
	util_norm.content_margin_left = 11
	util_norm.content_margin_right = 11
	var util_hov := util_norm.duplicate()
	util_hov.bg_color = Color(0.18, 0.28, 0.42, 0.98)
	util_hov.border_color = Color(0.58, 0.86, 1.0, 0.85)

	_style_btn = Button.new()
	_style_btn.text = "Diorama"
	_style_btn.visible = false
	_style_btn.tooltip_text = "Visual Style: Painted Diorama / Classic Pixel — tap to switch"
	_style_btn.add_theme_stylebox_override("normal", util_norm)
	_style_btn.add_theme_stylebox_override("hover", util_hov)
	_style_btn.add_theme_font_size_override("font_size", 12)
	_style_btn.pressed.connect(_on_toggle_visual_style)
	top_hbox.add_child(_style_btn)
	top_hbox.move_child(_style_btn, sfx_toggle_btn.get_index())

	if new_game_btn != null:
		new_game_btn.visible = true
		new_game_btn.text = "New Game"
		new_game_btn.tooltip_text = "Start a new match, Weekly Challenge, Online room, or Resign"
		var ng_norm := util_norm.duplicate()
		ng_norm.bg_color = Color(0.16, 0.28, 0.44, 1.0)
		ng_norm.border_color = Color(0.45, 0.72, 1.0, 1.0)
		var ng_hov := ng_norm.duplicate()
		ng_hov.bg_color = Color(0.22, 0.36, 0.56, 1.0)
		new_game_btn.add_theme_stylebox_override("normal", ng_norm)
		new_game_btn.add_theme_stylebox_override("hover", ng_hov)
		new_game_btn.add_theme_font_size_override("font_size", 12)

	_menu_btn = MenuButton.new()
	_menu_btn.text = "Menu ▾"
	_menu_btn.flat = false
	_menu_btn.tooltip_text = "New Game, Rankings, Rules, Zoom, Tips & Music"
	_menu_btn.add_theme_stylebox_override("normal", util_norm)
	_menu_btn.add_theme_stylebox_override("hover", util_hov)
	_menu_btn.add_theme_font_size_override("font_size", 12)
	var pop := _menu_btn.get_popup()
	pop.add_item("Pause & Settings (Esc)", 11)
	pop.add_separator()
	pop.add_item("New Game / Setup", 4)
	pop.add_separator()
	pop.add_item("Rankings & Profile", 5)
	pop.add_item("How to Play (?)", 3)
	pop.add_separator()
	pop.add_item("Tips: ON", 2)
	pop.add_item("Music: ON", 6)
	pop.add_item("Zoom In (+)", 0)
	pop.add_item("Zoom Out (-)", 1)
	if _is_desktop_platform():
		pop.add_separator()
		pop.add_item("Display: Fullscreen (F11)", 7)
		pop.add_item("Edge Scroll: ON", 9)
		pop.add_item("Actions: Near Tile", 10)
		pop.add_separator()
		pop.add_item("Quit to Desktop", 8)
	pop.about_to_popup.connect(func():
		var tips_idx := pop.get_item_index(2)
		if tips_idx >= 0:
			pop.set_item_text(tips_idx, "Tips: ON" if _tips_enabled else "Tips: OFF")
		var music_idx := pop.get_item_index(6)
		if music_idx >= 0 and sfx != null:
			pop.set_item_text(music_idx, "Music: ON" if sfx.music_enabled else "Music: OFF")
		var disp_idx := pop.get_item_index(7)
		if disp_idx >= 0:
			pop.set_item_text(disp_idx, "Display: Fullscreen (F11)" if _fullscreen_enabled else "Display: Windowed (F11)")
		var edge_idx := pop.get_item_index(9)
		if edge_idx >= 0:
			pop.set_item_text(edge_idx, "Edge Scroll: ON" if _edge_scroll_enabled else "Edge Scroll: OFF")
		var act_idx := pop.get_item_index(10)
		if act_idx >= 0:
			pop.set_item_text(act_idx, "Actions: Near Tile" if _actions_near_tile else "Actions: Bottom Bar")
	)
	pop.id_pressed.connect(func(id: int):
		match id:
			0:
				camera.zoom_by(1.22)
			1:
				camera.zoom_by(0.82)
			2:
				tips_toggle_btn.button_pressed = not _tips_enabled
			6:
				if sfx != null:
					sfx.set_music_enabled(not sfx.music_enabled)
			3:
				start_tut_btn.text = "Play Tutorial Match"
				help_modal.visible = not help_modal.visible
			4:
				_on_open_setup_modal()
			5:
				_open_leaderboard_modal()
			7:
				_toggle_fullscreen()
			9:
				_toggle_edge_scroll()
			10:
				_toggle_actions_near_tile()
			11:
				_open_pause_modal()
			8:
				_quit_to_desktop()
	)
	top_hbox.add_child(_menu_btn)

func _setup_bottom_action_bar() -> void:
	var bot_hbox := bottom_bar.get_node_or_null("HBox") as HBoxContainer
	if bot_hbox == null:
		return
	bottom_bar.offset_top = -68.0
	_action_scroll = ScrollContainer.new()
	_action_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_action_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_action_scroll.follow_focus = true
	_action_scroll.visible = false

	_action_strip = HBoxContainer.new()
	_action_strip.add_theme_constant_override("separation", 8)
	_action_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_action_strip.alignment = BoxContainer.ALIGNMENT_END
	_action_scroll.add_child(_action_strip)

	var action_nodes: Array[Control] = [
		heal_btn, heal_allies_btn, promote_btn, disband_btn,
		harvest_btn, lumber_hut_btn, clear_forest_btn, burn_forest_btn, destroy_btn,
		port_btn, road_btn, sawmill_btn, windmill_btn, forge_btn, market_btn,
		temple_btn, grow_forest_btn, bridge_btn, monument_btn,
		upgrade_box, train_box,
	]
	_auto_explore_btn = Button.new()
	_auto_explore_btn.text = "Auto-Explore [E]"
	_auto_explore_btn.tooltip_text = "Automatically explore fog each turn; pauses if an enemy or ruin is spotted"
	_auto_explore_btn.visible = false
	_auto_explore_btn.add_theme_stylebox_override("normal", _btn_action_style)
	_auto_explore_btn.add_theme_stylebox_override("hover", _btn_action_hover)
	_auto_explore_btn.pressed.connect(_on_toggle_auto_explore_pressed)
	action_nodes.insert(4, _auto_explore_btn)
	for ctrl: Control in action_nodes:
		if ctrl == null:
			continue
		if ctrl.get_parent() == bot_hbox:
			bot_hbox.remove_child(ctrl)
		_action_strip.add_child(ctrl)
		if ctrl is Button:
			var b := ctrl as Button
			b.custom_minimum_size = Vector2(0, 42)
			b.add_theme_font_size_override("font_size", 13)

	_action_left_btn = Button.new()
	_action_left_btn.text = "◀"
	_action_left_btn.visible = false
	_action_left_btn.custom_minimum_size = Vector2(36, 42)
	_action_left_btn.add_theme_font_size_override("font_size", 14)
	_action_left_btn.pressed.connect(func():
		if _action_scroll != null:
			_action_scroll.scroll_horizontal = maxi(0, _action_scroll.scroll_horizontal - 240)
	)
	_action_right_btn = Button.new()
	_action_right_btn.text = "▶"
	_action_right_btn.visible = false
	_action_right_btn.custom_minimum_size = Vector2(36, 42)
	_action_right_btn.add_theme_font_size_override("font_size", 14)
	_action_right_btn.pressed.connect(func():
		if _action_scroll != null:
			_action_scroll.scroll_horizontal += 240
	)

	_undo_btn = Button.new()
	_undo_btn.text = "Undo Move"
	_undo_btn.visible = false
	_undo_btn.custom_minimum_size = Vector2(96, 42)
	_undo_btn.add_theme_font_size_override("font_size", 13)
	_undo_btn.add_theme_stylebox_override("normal", _btn_action_style)
	_undo_btn.add_theme_stylebox_override("hover", _btn_action_hover)
	_undo_btn.pressed.connect(_on_undo_move_pressed)

	_next_unit_btn = Button.new()
	_next_unit_btn.text = "▶ Next Unit [Tab]"
	_next_unit_btn.tooltip_text = "Jump to next unit with remaining actions (Tab)"
	_next_unit_btn.visible = false
	_next_unit_btn.custom_minimum_size = Vector2(158, 42)
	_next_unit_btn.add_theme_font_size_override("font_size", 13)
	var nu_norm := StyleBoxFlat.new()
	nu_norm.bg_color = Color(0.11, 0.44, 0.36, 1.0)
	nu_norm.border_color = Color(0.32, 0.90, 0.72, 1.0)
	nu_norm.set_border_width_all(2)
	nu_norm.set_corner_radius_all(8)
	nu_norm.set_content_margin_all(6)
	var nu_hov := nu_norm.duplicate()
	nu_hov.bg_color = Color(0.15, 0.56, 0.46, 1.0)
	_next_unit_btn.add_theme_stylebox_override("normal", nu_norm)
	_next_unit_btn.add_theme_stylebox_override("hover", nu_hov)
	_next_unit_btn.add_theme_color_override("font_color", Color(0.95, 1.0, 0.98))
	_next_unit_btn.pressed.connect(_on_next_ready_unit_pressed)

	bot_hbox.add_child(_action_left_btn)
	bot_hbox.add_child(_action_scroll)
	bot_hbox.add_child(_action_right_btn)
	bot_hbox.add_child(_undo_btn)
	bot_hbox.add_child(_next_unit_btn)
	if end_turn_btn != null and end_turn_btn.get_parent() == bot_hbox:
		var et_idx := end_turn_btn.get_index()
		bot_hbox.move_child(_action_left_btn, et_idx)
		bot_hbox.move_child(_action_scroll, et_idx + 1)
		bot_hbox.move_child(_action_right_btn, et_idx + 2)
		bot_hbox.move_child(_undo_btn, et_idx + 3)
		bot_hbox.move_child(_next_unit_btn, et_idx + 4)
		end_turn_btn.custom_minimum_size = Vector2(132, 42)
	get_viewport().size_changed.connect(func(): call_deferred("_sync_action_scroll_arrows"))

func _sync_action_scroll_arrows() -> void:
	if _action_scroll == null or _action_strip == null or _action_left_btn == null or _action_right_btn == null:
		return
	if not _action_scroll.visible:
		_action_left_btn.visible = false
		_action_right_btn.visible = false
		return
	var overflows := _action_strip.get_combined_minimum_size().x > _action_scroll.size.x + 2.0
	_action_strip.alignment = BoxContainer.ALIGNMENT_BEGIN if overflows else BoxContainer.ALIGNMENT_END
	_action_left_btn.visible = overflows
	_action_right_btn.visible = overflows

func _on_toggle_visual_style() -> void:
	if board_view == null:
		return
	var next_style: int = BoardView.VisualStyle.CLASSIC if board_view.visual_style == BoardView.VisualStyle.MODERN else BoardView.VisualStyle.MODERN
	board_view.set_visual_style(next_style)
	_sync_visual_style_btn()
	_save_visual_style_pref(next_style)

func _sync_visual_style_btn() -> void:
	if _style_btn != null and board_view != null:
		_style_btn.text = "Painted Diorama" if board_view.visual_style == BoardView.VisualStyle.MODERN else "Classic Pixel"
	_refresh_pause_modal_labels()

func _load_visual_style_pref() -> void:
	var path := "user://visual_style.cfg"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var raw := f.get_as_text().strip_edges()
			f.close()
			if raw == "classic":
				board_view.set_visual_style(BoardView.VisualStyle.CLASSIC)
			elif raw == "modern":
				board_view.set_visual_style(BoardView.VisualStyle.MODERN)
	_sync_visual_style_btn()

func _save_visual_style_pref(style: int) -> void:
	var f := FileAccess.open("user://visual_style.cfg", FileAccess.WRITE)
	if f != null:
		f.store_string("classic" if style == BoardView.VisualStyle.CLASSIC else "modern")
		f.close()

	_event_log_panel = PanelContainer.new()
	_event_log_panel.visible = false
	_event_log_panel.anchor_left = 1.0
	_event_log_panel.anchor_right = 1.0
	_event_log_panel.offset_left = -336.0
	_event_log_panel.offset_right = -12.0
	_event_log_panel.offset_top = 64.0
	_event_log_panel.offset_bottom = 260.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.09, 0.14, 0.94)
	st.border_color = Color(0.36, 0.50, 0.78, 1.0)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(10)
	_event_log_panel.add_theme_stylebox_override("panel", st)
	$HUD.add_child(_event_log_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_event_log_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "EVENT LOG"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	hdr.add_child(title)
	var close_b := Button.new()
	close_b.text = "✕"
	close_b.custom_minimum_size = Vector2(24, 22)
	close_b.pressed.connect(func(): _event_log_panel.visible = false)
	hdr.add_child(close_b)

	_event_log_label = Label.new()
	_event_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_log_label.add_theme_font_size_override("font_size", 11)
	_event_log_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	vbox.add_child(_event_log_label)

func _push_event_log(entry: String) -> void:
	if entry == "" or state == null:
		return
	_event_log_entries.append("T%d · %s" % [state.turn, entry])
	if _event_log_entries.size() > 8:
		_event_log_entries.remove_at(0)
	_refresh_event_log_panel()

func _refresh_event_log_panel() -> void:
	if _event_log_label == null:
		return
	_event_log_label.text = "No notable events yet." if _event_log_entries.is_empty() else "\n".join(_event_log_entries)

func _on_next_city_pressed() -> void:
	if state == null or _ai_playing or _is_online_waiting() or state.winner_id != -1:
		return
	var my_pid: int = _online_slot if _online_slot >= 0 else 0
	if state.current_player_id != my_pid or state.get_current_player().is_ai:
		return
	var cities: Array[TileModel] = []
	for t: TileModel in state.tiles.values():
		if t.is_city and t.owner_id == my_pid:
			cities.append(t)
	if cities.is_empty():
		return
	cities.sort_custom(func(a: TileModel, b: TileModel) -> bool:
		if a.is_capital != b.is_capital:
			return a.is_capital
		if a.pos.y != b.pos.y:
			return a.pos.y < b.pos.y
		return a.pos.x < b.pos.x
	)
	var next_idx := 0
	for i: int in range(cities.size()):
		if cities[i].pos == selected_pos:
			next_idx = (i + 1) % cities.size()
			break
	var c := cities[next_idx]
	selected_pos = c.pos
	camera.position = board_view.tile_to_world(c.pos).clamp(camera.min_bounds, camera.max_bounds)
	var c_units := GameEngine.get_city_unit_count(state, c.pos)
	_refresh_selection_and_hud("%s — Lvl %d (%d/%d Pop · Units %d/%d)" % [c.city_name, c.city_level, c.population, c.get_pop_needed(), c_units, c.get_pop_needed()])

func _show_victory_modal() -> void:
	if _autosave_timer != null and not _autosave_timer.is_stopped():
		_autosave_timer.stop()
	if _online_match_id == "" and not _is_tutorial_match:
		SaveManager.clear_save()
	tech_modal.visible = false
	help_modal.visible = false
	setup_modal.visible = false
	perk_modal.visible = false
	feedback_modal.visible = false
	if _diplo_modal != null:
		_diplo_modal.visible = false
	if _event_log_panel != null:
		_event_log_panel.visible = false
	if _is_tutorial_match:
		_is_tutorial_match = false
		_tutorial_completed = true
		_save_tutorial_pref(true)
		_tut_step = -1
		if tutorial_banner != null:
			tutorial_banner.visible = false
	sfx.play("victory")
	_logger.log_match_end(state)
	telemetry.submit_match_stats(state)
	telemetry.submit_match_log(state, _logger.get_log_lines(), mp_client.player_id)

	var my_pid: int = _online_slot if _online_slot >= 0 else 0
	var rating_info := GameEngine.calculate_match_rating(state, my_pid)
	var challenge_res := {}
	if not _is_tutorial_match:
		_profile.record_match(state, my_pid, rating_info, _online_match_id != "")
		if state.challenge_week != "" and state.challenge_day != "":
			challenge_res = _profile.record_challenge_result(state.challenge_week, state.challenge_day, state.challenge_title, rating_info)
		telemetry.submit_leaderboard_score(mp_client.base_url, mp_client.api_key, mp_client.player_id, mp_client.player_name, state, rating_info, _online_match_id != "")
	var winner := state.players[state.winner_id]
	var is_human_win := state.winner_id == my_pid
	if _resigned_notice != "":
		victory_title.text = ("★ VICTORY — %s ★" if is_human_win else "DEFEAT — %s") % _resigned_notice
	else:
		victory_title.text = ("★ VICTORY — %s Wins! ★" if is_human_win else "DEFEAT — %s Wins") % winner.name
	victory_title.modulate = Color(0.42, 0.96, 0.58) if is_human_win else Color(1.0, 0.45, 0.45)

	var vic_style := StyleBoxFlat.new()
	vic_style.bg_color = Color(0.06, 0.08, 0.13, 0.98)
	vic_style.border_color = Color(0.35, 0.88, 0.52, 1.0) if is_human_win else Color(0.88, 0.32, 0.36, 1.0)
	vic_style.set_border_width_all(2)
	vic_style.set_corner_radius_all(12)
	vic_style.set_content_margin_all(20)
	victory_modal.add_theme_stylebox_override("panel", vic_style)
	victory_modal.custom_minimum_size = Vector2(540, 0)

	var mode_names := {
		GameTypes.GameMode.MIGHT: "Might",
		GameTypes.GameMode.DOMINATION: "Domination",
		GameTypes.GameMode.PERFECTION: "Perfection",
	}
	victory_stats.visible = false
	if _victory_cards_box == null:
		_victory_cards_box = VBoxContainer.new()
		_victory_cards_box.add_theme_constant_override("separation", 8)
		var vic_vbox := victory_modal.get_node("VBox") as VBoxContainer
		var stats_idx := victory_stats.get_index()
		vic_vbox.add_child(_victory_cards_box)
		vic_vbox.move_child(_victory_cards_box, stats_idx + 1)
	for ch: Node in _victory_cards_box.get_children():
		ch.queue_free()

	# Match summary pill
	var summary_pill := PanelContainer.new()
	var sum_style := StyleBoxFlat.new()
	sum_style.bg_color = Color(0.10, 0.14, 0.22, 1.0)
	sum_style.border_color = Color(0.25, 0.35, 0.55, 1.0)
	sum_style.set_border_width_all(1)
	sum_style.set_corner_radius_all(6)
	sum_style.set_content_margin_all(8)
	summary_pill.add_theme_stylebox_override("panel", sum_style)
	var sum_lbl := Label.new()
	var mode_summary := "%s Mode   ·   %dx%d Map   ·   %d Turns" % [mode_names.get(state.mode, "Might"), state.width, state.height, state.turn]
	sum_lbl.text = ("%s   ·   %s" % [_resigned_notice, mode_summary]) if _resigned_notice != "" else mode_summary
	sum_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sum_lbl.add_theme_font_size_override("font_size", 13)
	sum_lbl.add_theme_color_override("font_color", Color(0.78, 0.86, 0.98))
	summary_pill.add_child(sum_lbl)
	_victory_cards_box.add_child(summary_pill)

	# Polytopia-style Rating & Stars Banner
	var r_stars := int(rating_info.get("stars", 0))
	var r_pct := int(rating_info.get("rating_pct", 0))
	var rating_pill := PanelContainer.new()
	var rp_style := StyleBoxFlat.new()
	rp_style.bg_color = Color(0.14, 0.12, 0.06, 0.96) if r_stars >= 2 else Color(0.10, 0.12, 0.18, 0.96)
	rp_style.border_color = Color(1.0, 0.82, 0.28) if r_stars > 0 else Color(0.32, 0.40, 0.56)
	rp_style.set_border_width_all(1)
	rp_style.set_corner_radius_all(6)
	rp_style.set_content_margin_all(7)
	rating_pill.add_theme_stylebox_override("panel", rp_style)
	var r_lbl := Label.new()
	var stars_str := ("★".repeat(r_stars) + "☆".repeat(3 - r_stars))
	r_lbl.text = "%s  %d%% Rating   ·   Speed %d%%   ·   Battle %d%%   ·   Adj. Score %d" % [
		stars_str, r_pct, int(rating_info["speed_pct"]), int(rating_info["battle_pct"]), int(rating_info["final_score"])
	]
	r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_lbl.add_theme_font_size_override("font_size", 12)
	r_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40) if r_stars > 0 else Color(0.80, 0.86, 0.96))
	rating_pill.add_child(r_lbl)
	_victory_cards_box.add_child(rating_pill)

	if not challenge_res.is_empty():
		var ch_pill := PanelContainer.new()
		var cp_style := StyleBoxFlat.new()
		cp_style.bg_color = Color(0.16, 0.13, 0.06, 0.98)
		cp_style.border_color = Color(0.96, 0.78, 0.30)
		cp_style.set_border_width_all(1)
		cp_style.set_corner_radius_all(6)
		cp_style.set_content_margin_all(7)
		ch_pill.add_theme_stylebox_override("panel", cp_style)
		var ch_lbl := Label.new()
		var best_badge := " · NEW DAY BEST!" if bool(challenge_res.get("is_new_day_best", false)) else ""
		ch_lbl.text = "WEEKLY CHALLENGE (%s)   ·   Day Best: %d pts%s   ·   Week Total: %d pts (%d/7 Days)" % [
			state.challenge_title,
			int(challenge_res.get("day_best", 0)),
			best_badge,
			int(challenge_res.get("week_total", 0)),
			int(challenge_res.get("days_completed", 0)),
		]
		ch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ch_lbl.add_theme_font_size_override("font_size", 12)
		ch_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
		ch_pill.add_child(ch_lbl)
		_victory_cards_box.add_child(ch_pill)

	if state.score_history.is_empty() or int(state.score_history[-1].get("turn", -1)) != state.turn:
		GameEngine.record_turn_snapshot(state)

	# Turn-by-turn graph with Score / Income toggle
	var graph_hdr := HBoxContainer.new()
	graph_hdr.add_theme_constant_override("separation", 6)
	_victory_cards_box.add_child(graph_hdr)
	var graph_lbl := Label.new()
	graph_lbl.text = "MATCH TIMELINE"
	graph_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graph_lbl.add_theme_font_size_override("font_size", 11)
	graph_lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.88))
	graph_hdr.add_child(graph_lbl)

	var match_graph := MatchGraphScript.new()
	match_graph.set_data(state.score_history, state.players, "scores", state.winner_id)

	var score_tab_btn := Button.new()
	score_tab_btn.text = "Score"
	score_tab_btn.toggle_mode = true
	score_tab_btn.button_pressed = true
	score_tab_btn.custom_minimum_size = Vector2(64, 24)
	score_tab_btn.add_theme_font_size_override("font_size", 11)
	var inc_tab_btn := Button.new()
	inc_tab_btn.text = "Income ★/t"
	inc_tab_btn.toggle_mode = true
	inc_tab_btn.button_pressed = false
	inc_tab_btn.custom_minimum_size = Vector2(88, 24)
	inc_tab_btn.add_theme_font_size_override("font_size", 11)
	score_tab_btn.pressed.connect(func():
		score_tab_btn.button_pressed = true
		inc_tab_btn.button_pressed = false
		match_graph.set_data(state.score_history, state.players, "scores", state.winner_id)
	)
	inc_tab_btn.pressed.connect(func():
		inc_tab_btn.button_pressed = true
		score_tab_btn.button_pressed = false
		match_graph.set_data(state.score_history, state.players, "incomes", state.winner_id)
	)
	graph_hdr.add_child(score_tab_btn)
	graph_hdr.add_child(inc_tab_btn)
	_victory_cards_box.add_child(match_graph)

	# Match Highlights strip (Conqueror / Slayer / Peak Economy)
	var top_conq := ""
	var max_caps := 0
	var top_slayer := ""
	var max_kills := 0
	var top_econ := ""
	var max_inc := 0
	for p: PlayerState in state.players:
		if p.cities_captured > max_caps:
			max_caps = p.cities_captured
			top_conq = "%s (%d)" % [p.name, max_caps]
		if p.total_kills > max_kills:
			max_kills = p.total_kills
			top_slayer = "%s (%d)" % [p.name, max_kills]
		for entry: Dictionary in state.score_history:
			var p_inc := int(entry.get("incomes", {}).get(p.id, 0))
			if p_inc > max_inc:
				max_inc = p_inc
				top_econ = "%s (%d★/t)" % [p.name, max_inc]
	var hl_parts: Array[String] = []
	if max_caps > 0:
		hl_parts.append("Conqueror: %s" % top_conq)
	if max_kills > 0:
		hl_parts.append("Slayer: %s" % top_slayer)
	if max_inc > 0:
		hl_parts.append("Peak ★/t: %s" % top_econ)
	if not hl_parts.is_empty():
		var hl_lbl := Label.new()
		hl_lbl.text = "   ·   ".join(hl_parts)
		hl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hl_lbl.add_theme_font_size_override("font_size", 11)
		hl_lbl.add_theme_color_override("font_color", Color(0.88, 0.82, 0.52))
		_victory_cards_box.add_child(hl_lbl)

	# Column header
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	_victory_cards_box.add_child(hdr_row)
	for col_spec: Array in [["TRIBE", 160, HORIZONTAL_ALIGNMENT_LEFT], ["CITIES", 58, HORIZONTAL_ALIGNMENT_RIGHT], ["UNITS", 54, HORIZONTAL_ALIGNMENT_RIGHT], ["TECHS", 54, HORIZONTAL_ALIGNMENT_RIGHT], ["KILLS", 54, HORIZONTAL_ALIGNMENT_RIGHT], ["SCORE", 74, HORIZONTAL_ALIGNMENT_RIGHT]]:
		var hl := Label.new()
		hl.text = col_spec[0]
		hl.custom_minimum_size = Vector2(col_spec[1], 0)
		hl.horizontal_alignment = col_spec[2]
		if col_spec[0] == "TRIBE":
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hl.add_theme_font_size_override("font_size", 11)
		hl.add_theme_color_override("font_color", Color(0.58, 0.68, 0.84))
		hdr_row.add_child(hl)

	# Sort players by score descending
	var ranked: Array[PlayerState] = []
	for p: PlayerState in state.players:
		ranked.append(p)
	ranked.sort_custom(func(a: PlayerState, b: PlayerState) -> bool:
		if a.id == state.winner_id:
			return true
		if b.id == state.winner_id:
			return false
		return GameEngine.get_player_score(state, a.id) > GameEngine.get_player_score(state, b.id)
	)

	for p: PlayerState in ranked:
		var is_win := p.id == state.winner_id
		var row_card := PanelContainer.new()
		var r_style := StyleBoxFlat.new()
		r_style.bg_color = Color(0.13, 0.19, 0.28, 1.0) if is_win else Color(0.09, 0.12, 0.18, 1.0)
		r_style.border_color = p.color if is_win else Color(0.22, 0.28, 0.40, 1.0)
		r_style.set_border_width_all(2 if is_win else 1)
		r_style.set_corner_radius_all(6)
		r_style.set_content_margin_all(8)
		row_card.add_theme_stylebox_override("panel", r_style)
		_victory_cards_box.add_child(row_card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_card.add_child(row)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(10, 18)
		swatch.color = p.color
		row.add_child(swatch)

		var name_lbl := Label.new()
		name_lbl.text = ("%s ★" % p.name) if is_win else p.name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.custom_minimum_size = Vector2(142, 0)
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color", Color.WHITE if is_win else Color(0.80, 0.85, 0.94))
		row.add_child(name_lbl)

		var kills := p.total_kills
		var vals := [
			[str(GameEngine.get_city_count(state, p.id)), 58],
			[str(GameEngine.get_unit_count(state, p.id)), 54],
			[str(p.unlocked_techs.size()), 54],
			[str(kills), 54],
			[str(GameEngine.get_player_score(state, p.id)), 74],
		]
		for v_pair: Array in vals:
			var vl := Label.new()
			vl.text = v_pair[0]
			vl.custom_minimum_size = Vector2(v_pair[1], 0)
			vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			vl.add_theme_font_size_override("font_size", 13)
			if v_pair[1] == 74:
				vl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if is_win else Color(0.92, 0.95, 1.0))
			row.add_child(vl)

	var cta_s := StyleBoxFlat.new()
	cta_s.bg_color = Color(0.15, 0.50, 0.32, 1.0)
	cta_s.border_color = Color(0.36, 0.86, 0.56, 1.0)
	cta_s.set_border_width_all(2)
	cta_s.set_corner_radius_all(6)
	var cta_h := cta_s.duplicate()
	cta_h.bg_color = Color(0.20, 0.62, 0.40, 1.0)
	play_again_btn.text = "Online Lobby" if _online_match_id != "" else "Play Again"
	play_again_btn.add_theme_stylebox_override("normal", cta_s)
	play_again_btn.add_theme_stylebox_override("hover", cta_h)

	victory_modal.visible = true

func _on_score_btn_pressed() -> void:
	var lines: Array[String] = ["MATCH STANDINGS (Turn %d)" % state.turn, ""]
	lines.append("%-16s %6s %6s %7s %7s" % ["Tribe", "Cities", "Units", "Techs", "Score"])
	lines.append("-".repeat(48))
	for p in state.players:
		var cities := GameEngine.get_city_count(state, p.id)
		var units := GameEngine.get_unit_count(state, p.id)
		var techs := p.unlocked_techs.size()
		var pts := GameEngine.get_player_score(state, p.id)
		lines.append("%-16s %6d %6d %7d %7d" % [p.name, cities, units, techs, pts])
	lines.append("")
	lines.append("Points come from Cities (+100 + 50/Lvl), Explored tiles (+5), Techs (+100/Tier), Units, & Temples.")
	sim_text.text = "\n".join(lines)
	close_sim_btn.disabled = false
	sim_modal.visible = true

func _load_tutorial_pref() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		_tutorial_completed = bool(cfg.get_value("ui", "tutorial_completed", false))
		_tutorial_enabled = bool(cfg.get_value("ui", "tutorial_enabled", true))
	else:
		_tutorial_completed = false
		_tutorial_enabled = true

func _save_tutorial_pref(completed: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("ui", "tutorial_completed", completed)
	cfg.set_value("ui", "tutorial_enabled", not completed)
	cfg.save("user://settings.cfg")

func _is_desktop_platform() -> bool:
	return OS.get_name() in ["Windows", "macOS", "Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]

func _load_and_apply_display_pref() -> void:
	if not _is_desktop_platform():
		_edge_scroll_enabled = false
		_actions_near_tile = false
		camera.edge_scroll_enabled = false
		return
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		_fullscreen_enabled = bool(cfg.get_value("display", "fullscreen", true))
		_edge_scroll_enabled = bool(cfg.get_value("display", "edge_scroll", true))
		_actions_near_tile = bool(cfg.get_value("display", "actions_near_tile", true))
	else:
		_fullscreen_enabled = true
		_edge_scroll_enabled = true
		_actions_near_tile = true
	camera.edge_scroll_enabled = _edge_scroll_enabled
	_apply_display_mode(_fullscreen_enabled, false)

func _toggle_edge_scroll() -> void:
	_edge_scroll_enabled = not _edge_scroll_enabled
	camera.edge_scroll_enabled = _edge_scroll_enabled
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("display", "edge_scroll", _edge_scroll_enabled)
	cfg.save("user://settings.cfg")

func _toggle_actions_near_tile() -> void:
	_actions_near_tile = not _actions_near_tile
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("display", "actions_near_tile", _actions_near_tile)
	cfg.save("user://settings.cfg")
	if state != null:
		_refresh_selection_and_hud("", false)

func _setup_floating_actions_ui() -> void:
	_floating_actions_panel = PanelContainer.new()
	_floating_actions_panel.name = "FloatingActionsPanel"
	_floating_actions_panel.visible = false
	_floating_actions_panel.z_index = 40
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.07, 0.11, 0.18, 0.94)
	pstyle.border_color = Color(0.52, 0.80, 0.94, 0.72)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(12)
	pstyle.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	pstyle.shadow_size = 14
	pstyle.content_margin_left = 12
	pstyle.content_margin_right = 12
	pstyle.content_margin_top = 10
	pstyle.content_margin_bottom = 10
	_floating_actions_panel.add_theme_stylebox_override("panel", pstyle)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_floating_actions_panel.add_child(vbox)

	_floating_actions_title = Label.new()
	_floating_actions_title.text = "Actions (1-9)"
	_floating_actions_title.add_theme_font_size_override("font_size", 11)
	_floating_actions_title.add_theme_color_override("font_color", Color(0.96, 0.84, 0.42))
	vbox.add_child(_floating_actions_title)

	_floating_actions_grid = GridContainer.new()
	_floating_actions_grid.columns = 2
	_floating_actions_grid.add_theme_constant_override("h_separation", 6)
	_floating_actions_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(_floating_actions_grid)

	$HUD.add_child(_floating_actions_panel)
	get_viewport().size_changed.connect(_reposition_floating_actions)

func _get_visible_action_buttons() -> Array[Button]:
	var enabled_btns: Array[Button] = []
	var disabled_btns: Array[Button] = []
	var raw: Array[Button] = []
	if _action_strip != null:
		for ch: Node in _action_strip.get_children():
			if ch is Button and (ch as Button).visible:
				raw.append(ch as Button)
	if upgrade_box != null:
		for ch: Node in upgrade_box.get_children():
			if ch is Button and (ch as Button).visible:
				raw.append(ch as Button)
	if train_box != null:
		for ch: Node in train_box.get_children():
			if ch is Button and (ch as Button).visible:
				raw.append(ch as Button)
	for b: Button in raw:
		if b.disabled:
			disabled_btns.append(b)
		else:
			enabled_btns.append(b)
	var result: Array[Button] = []
	result.append_array(enabled_btns)
	result.append_array(disabled_btns)
	return result

func _trigger_action_hotkey(idx: int) -> bool:
	var enabled_only: Array[Button] = []
	for b: Button in _get_visible_action_buttons():
		if not b.disabled:
			enabled_only.append(b)
	if idx < 0 or idx >= enabled_only.size():
		return false
	if _floating_actions_panel != null:
		_floating_actions_panel.visible = false
	_suppress_floating_once = true
	enabled_only[idx].pressed.emit()
	return true

func _refresh_floating_actions(show_floating: bool) -> void:
	if _floating_actions_panel == null or _floating_actions_grid == null:
		return
	if not show_floating or _is_any_modal_open() or _ai_playing or _is_online_waiting() or state == null or state.winner_id != -1:
		_floating_actions_panel.visible = false
		return
	for ch: Node in _floating_actions_grid.get_children():
		ch.queue_free()
	var btns := _get_visible_action_buttons()
	if btns.is_empty():
		_floating_actions_panel.visible = false
		return

	# Separate clearly into actionable (enabled) vs locked/unaffordable (disabled)
	var enabled_btns: Array[Button] = []
	var disabled_btns: Array[Button] = []
	for b: Button in btns:
		if b.disabled:
			disabled_btns.append(b)
		else:
			enabled_btns.append(b)

	var total_shown := enabled_btns.size() + disabled_btns.size()
	_floating_actions_grid.columns = 1 if total_shown <= 4 else 2

	var header := "Actions"
	if state != null and state.in_bounds(selected_pos):
		var u := state.get_unit_at(selected_pos)
		var t := state.get_tile(selected_pos)
		if u != null:
			header = "%s · %d/%d HP" % [u.get_display_name(), u.hp, u.max_hp]
		elif t != null and t.is_city:
			header = "%s (Lv.%d)" % [t.city_name, t.city_level]
		elif t != null:
			header = str(GameTypes.TERRAIN_NAMES.get(t.terrain, "Tile"))
	if enabled_btns.size() > 0:
		_floating_actions_title.text = "%s  ·  %d ready [1-%d]" % [header, enabled_btns.size(), mini(enabled_btns.size(), 9)]
	else:
		_floating_actions_title.text = "%s  ·  Need more ★ / Tech" % header

	var disabled_style := StyleBoxFlat.new()
	disabled_style.bg_color = Color(0.08, 0.10, 0.14, 0.72)
	disabled_style.border_color = Color(0.22, 0.26, 0.34, 0.55)
	disabled_style.set_border_width_all(1)
	disabled_style.set_corner_radius_all(6)
	disabled_style.set_content_margin_all(6)

	var hotkey_num := 1
	for orig: Button in enabled_btns:
		var clone := Button.new()
		var prefix := "[%d] " % hotkey_num if hotkey_num <= 9 else ""
		hotkey_num += 1
		var label_txt := orig.text
		if "Examine Ruins" in label_txt or "Open Treasure" in label_txt or "Hunt Whale" in label_txt:
			label_txt += " · Ends Turn"
		clone.text = prefix + label_txt
		clone.disabled = false
		clone.tooltip_text = orig.tooltip_text
		clone.custom_minimum_size = Vector2(150, 34)
		clone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clone.add_theme_font_size_override("font_size", 12)
		if orig == disband_btn:
			var d_norm := StyleBoxFlat.new()
			d_norm.bg_color = Color(0.24, 0.11, 0.13, 0.96)
			d_norm.border_color = Color(0.68, 0.30, 0.34, 0.95)
			d_norm.set_border_width_all(1)
			d_norm.set_corner_radius_all(6)
			d_norm.set_content_margin_all(6)
			var d_hov := d_norm.duplicate()
			d_hov.bg_color = Color(0.36, 0.15, 0.18, 1.0)
			clone.add_theme_stylebox_override("normal", d_norm)
			clone.add_theme_stylebox_override("hover", d_hov)
			clone.add_theme_color_override("font_color", Color(1.0, 0.78, 0.78))
		else:
			var norm := orig.get_theme_stylebox("normal")
			var hov := orig.get_theme_stylebox("hover")
			if norm != null:
				clone.add_theme_stylebox_override("normal", norm)
			if hov != null:
				clone.add_theme_stylebox_override("hover", hov)
			clone.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
		clone.pressed.connect(func():
			if is_instance_valid(orig) and not orig.disabled:
				_floating_actions_panel.visible = false
				_suppress_floating_once = true
				orig.pressed.emit()
		)
		_floating_actions_grid.add_child(clone)

	for orig: Button in disabled_btns:
		var clone := Button.new()
		clone.text = "🔒 " + orig.text
		clone.disabled = true
		clone.tooltip_text = orig.tooltip_text
		clone.custom_minimum_size = Vector2(150, 30)
		clone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clone.add_theme_font_size_override("font_size", 11)
		clone.add_theme_stylebox_override("disabled", disabled_style)
		clone.add_theme_color_override("font_disabled_color", Color(0.50, 0.56, 0.66, 0.75))
		_floating_actions_grid.add_child(clone)

	_floating_actions_panel.visible = true
	_floating_actions_panel.reset_size()
	call_deferred("_reposition_floating_actions")

func _reposition_floating_actions() -> void:
	if _floating_actions_panel == null or not _floating_actions_panel.visible:
		return
	if state == null or not state.in_bounds(selected_pos) or _is_any_modal_open():
		_floating_actions_panel.visible = false
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	var xform := vp.get_canvas_transform()
	var tile_screen := xform * board_view.tile_to_world(selected_pos)
	var psize := _floating_actions_panel.get_combined_minimum_size()
	var margin := 14.0
	var top_limit := (top_bar.size.y if top_bar != null and top_bar.size.y > 0.0 else 56.0) + 10.0
	var bot_limit := vp_size.y - (bottom_bar.size.y if bottom_bar != null and bottom_bar.size.y > 0.0 else 68.0) - 10.0

	# Compute screen bounding box of selected tile + all valid movement/attack tiles so we never block them
	var z := camera.zoom.x if camera != null else 1.0
	var pad_x := 46.0 * z
	var pad_y := 28.0 * z
	var min_x := tile_screen.x - pad_x
	var max_x := tile_screen.x + pad_x
	var min_y := tile_screen.y - pad_y
	var max_y := tile_screen.y + pad_y
	for mp: Vector2i in _sel_moves:
		var sp := xform * board_view.tile_to_world(mp)
		min_x = minf(min_x, sp.x - pad_x)
		max_x = maxf(max_x, sp.x + pad_x)
		min_y = minf(min_y, sp.y - pad_y)
		max_y = maxf(max_y, sp.y + pad_y)
	for tp: Vector2i in _sel_targets:
		var sp := xform * board_view.tile_to_world(tp)
		min_x = minf(min_x, sp.x - pad_x)
		max_x = maxf(max_x, sp.x + pad_x)
		min_y = minf(min_y, sp.y - pad_y)
		max_y = maxf(max_y, sp.y + pad_y)

	var gap := 12.0
	var px := 0.0
	var py := 0.0
	if max_x + gap + psize.x <= vp_size.x - margin:
		# Place cleanly to the right of the entire movement/attack zone
		px = max_x + gap
		py = clampf(tile_screen.y - psize.y * 0.5, top_limit, maxf(top_limit, bot_limit - psize.y))
	elif min_x - gap - psize.x >= margin:
		# Place cleanly to the left of the entire movement/attack zone
		px = min_x - gap - psize.x
		py = clampf(tile_screen.y - psize.y * 0.5, top_limit, maxf(top_limit, bot_limit - psize.y))
	elif max_y + gap + psize.y <= bot_limit:
		# Place cleanly below the movement/attack zone
		px = clampf(tile_screen.x - psize.x * 0.5, margin, maxf(margin, vp_size.x - psize.x - margin))
		py = max_y + gap
	elif min_y - gap - psize.y >= top_limit:
		# Place cleanly above the movement/attack zone
		px = clampf(tile_screen.x - psize.x * 0.5, margin, maxf(margin, vp_size.x - psize.x - margin))
		py = min_y - gap - psize.y
	else:
		# Fallback when zoomed way in: park neatly in bottom-right corner above bottom bar
		px = maxf(margin, vp_size.x - psize.x - margin)
		py = maxf(top_limit, bot_limit - psize.y)
	_floating_actions_panel.position = Vector2(px, py)

func _apply_display_mode(fullscreen: bool, persist: bool = true) -> void:
	_fullscreen_enabled = fullscreen
	if persist:
		var cfg := ConfigFile.new()
		cfg.load("user://settings.cfg")
		cfg.set_value("display", "fullscreen", fullscreen)
		cfg.save("user://settings.cfg")
	if _title_overlay != null:
		_title_overlay.set_fullscreen_label(_fullscreen_enabled)
	if not _is_desktop_platform() or DisplayServer.get_name() == "headless":
		return
	if fullscreen:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var screen_idx := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen_idx)
		var target_w := mini(1280, maxi(960, usable.size.x - 80))
		var target_h := mini(800, maxi(640, usable.size.y - 80))
		DisplayServer.window_set_size(Vector2i(target_w, target_h))
		var centered := usable.position + (usable.size - Vector2i(target_w, target_h)) / 2
		DisplayServer.window_set_position(centered)

func _toggle_fullscreen() -> void:
	_apply_display_mode(not _fullscreen_enabled, true)

func _quit_to_desktop() -> void:
	_autosave_if_solo(true)
	get_tree().quit()

func _setup_pause_modal() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.name = "PauseSettingsOverlay"
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.02, 0.04, 0.08, 0.78)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.visible = false
	_pause_overlay.z_index = 60

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 0)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.06, 0.09, 0.15, 0.98)
	cs.border_color = Color(0.88, 0.72, 0.30, 0.95)
	cs.set_border_width_all(2)
	cs.set_corner_radius_all(14)
	cs.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	cs.shadow_size = 20
	cs.content_margin_left = 22
	cs.content_margin_right = 22
	cs.content_margin_top = 18
	cs.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", cs)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := Label.new()
	title.text = "HEXODUS · MENU & SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	vb.add_child(title)

	var mk_style := func(bg: Color, bd: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = bd
		s.set_border_width_all(1)
		s.set_corner_radius_all(8)
		s.set_content_margin_all(8)
		return s

	var s_em: StyleBoxFlat = mk_style.call(Color(0.13, 0.45, 0.30, 1.0), Color(0.36, 0.86, 0.58, 1.0))
	var s_em_h: StyleBoxFlat = mk_style.call(Color(0.18, 0.56, 0.38, 1.0), Color(0.46, 0.94, 0.66, 1.0))
	var s_sl: StyleBoxFlat = mk_style.call(Color(0.12, 0.17, 0.26, 1.0), Color(0.32, 0.44, 0.66, 1.0))
	var s_sl_h: StyleBoxFlat = mk_style.call(Color(0.17, 0.24, 0.36, 1.0), Color(0.44, 0.58, 0.84, 1.0))
	var s_red: StyleBoxFlat = mk_style.call(Color(0.24, 0.11, 0.13, 1.0), Color(0.68, 0.30, 0.34, 1.0))
	var s_red_h: StyleBoxFlat = mk_style.call(Color(0.35, 0.15, 0.18, 1.0), Color(0.88, 0.40, 0.44, 1.0))

	var resume_btn := Button.new()
	resume_btn.text = "Resume Game  [Esc]"
	resume_btn.custom_minimum_size = Vector2(0, 42)
	resume_btn.add_theme_font_size_override("font_size", 14)
	resume_btn.add_theme_stylebox_override("normal", s_em)
	resume_btn.add_theme_stylebox_override("hover", s_em_h)
	resume_btn.pressed.connect(func(): _pause_overlay.visible = false)
	vb.add_child(resume_btn)

	var nav_grid := GridContainer.new()
	nav_grid.columns = 2
	nav_grid.add_theme_constant_override("h_separation", 8)
	nav_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(nav_grid)

	var add_nav := func(lbl: String, cb: Callable) -> void:
		var b := Button.new()
		b.text = lbl
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 36)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_stylebox_override("normal", s_sl)
		b.add_theme_stylebox_override("hover", s_sl_h)
		b.pressed.connect(func():
			_pause_overlay.visible = false
			cb.call()
		)
		nav_grid.add_child(b)

	add_nav.call("New Game / Setup", _on_open_setup_modal)
	add_nav.call("Rankings & Profile [R]", _open_leaderboard_modal)
	add_nav.call("How to Play [F1]", func():
		start_tut_btn.text = "Play Tutorial Match"
		help_modal.visible = true
	)
	add_nav.call("Event Log [L]", func():
		if _event_log_panel != null:
			_event_log_panel.visible = true
			_refresh_event_log_panel()
	)

	vb.add_child(HSeparator.new())
	var set_lbl := Label.new()
	set_lbl.text = "SETTINGS"
	set_lbl.add_theme_font_size_override("font_size", 11)
	set_lbl.add_theme_color_override("font_color", Color(0.64, 0.74, 0.88))
	vb.add_child(set_lbl)

	var set_grid := GridContainer.new()
	set_grid.columns = 2
	set_grid.add_theme_constant_override("h_separation", 8)
	set_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(set_grid)

	var add_toggle := func(key: String, cb: Callable) -> void:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_stylebox_override("normal", s_sl)
		b.add_theme_stylebox_override("hover", s_sl_h)
		b.pressed.connect(func():
			cb.call()
			_refresh_pause_modal_labels()
		)
		set_grid.add_child(b)
		_pause_btns[key] = b

	add_toggle.call("style", _on_toggle_visual_style)
	add_toggle.call("sound", func():
		sfx.set_muted(not sfx.muted)
		sfx_toggle_btn.set_pressed_no_signal(not sfx.muted)
	)
	add_toggle.call("music", func():
		if sfx != null:
			sfx.set_music_enabled(not sfx.music_enabled)
	)
	add_toggle.call("tips", func():
		tips_toggle_btn.button_pressed = not _tips_enabled
	)
	if _is_desktop_platform():
		add_toggle.call("display", _toggle_fullscreen)
		add_toggle.call("edge", _toggle_edge_scroll)
		add_toggle.call("actions", _toggle_actions_near_tile)

	if _is_desktop_platform():
		vb.add_child(HSeparator.new())
		var quit_b := Button.new()
		quit_b.text = "Quit to Desktop"
		quit_b.custom_minimum_size = Vector2(0, 36)
		quit_b.add_theme_font_size_override("font_size", 13)
		quit_b.add_theme_stylebox_override("normal", s_red)
		quit_b.add_theme_stylebox_override("hover", s_red_h)
		quit_b.pressed.connect(_quit_to_desktop)
		vb.add_child(quit_b)

	$HUD.add_child(_pause_overlay)
	_refresh_pause_modal_labels()

func _open_pause_modal() -> void:
	if _pause_overlay == null:
		return
	_refresh_pause_modal_labels()
	_pause_overlay.visible = true

func _refresh_pause_modal_labels() -> void:
	if _pause_btns.is_empty():
		return
	if _pause_btns.has("style") and board_view != null:
		(_pause_btns["style"] as Button).text = "Art: Painted Diorama" if board_view.visual_style == BoardView.VisualStyle.MODERN else "Art: Classic Pixel"
	if _pause_btns.has("sound") and sfx != null:
		(_pause_btns["sound"] as Button).text = "Sound: OFF" if sfx.muted else "Sound: ON"
	if _pause_btns.has("music") and sfx != null:
		(_pause_btns["music"] as Button).text = "Music: ON" if sfx.music_enabled else "Music: OFF"
	if _pause_btns.has("tips"):
		(_pause_btns["tips"] as Button).text = "Tips: ON" if _tips_enabled else "Tips: OFF"
	if _pause_btns.has("display"):
		(_pause_btns["display"] as Button).text = "Display: Fullscreen" if _fullscreen_enabled else "Display: Windowed"
	if _pause_btns.has("edge"):
		(_pause_btns["edge"] as Button).text = "Edge Scroll: ON" if _edge_scroll_enabled else "Edge Scroll: OFF"
	if _pause_btns.has("actions"):
		(_pause_btns["actions"] as Button).text = "Actions: Near Tile" if _actions_near_tile else "Actions: Bottom Bar"

func _setup_pc_controls_help() -> void:
	if not _is_desktop_platform() or help_modal == null:
		return
	var vbox := help_modal.get_node_or_null("VBox") as VBoxContainer
	if vbox == null:
		return
	var pc_panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.08, 0.12, 0.20, 0.95)
	ps.border_color = Color(0.36, 0.54, 0.82, 0.85)
	ps.set_border_width_all(1)
	ps.set_corner_radius_all(8)
	ps.set_content_margin_all(10)
	pc_panel.add_theme_stylebox_override("panel", ps)
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	lbl.text = (
		"PC / STEAM CONTROLS\n"
		+ "• Camera: WASD / Edge Scroll / Right-Drag / Middle-Drag · Wheel or +/- to Zoom · H Capital\n"
		+ "• Units: Tab next ready · Arrows aim + Space move/attack · Right-Click move/attack · E Auto-Explore\n"
		+ "• Shortcuts: 1-9 Tile Actions · T Tech · P Diplo · C Cities · L Log · R Rankings · Enter End Turn · Ctrl+Z Undo · F11 Fullscreen"
	)
	pc_panel.add_child(lbl)
	vbox.add_child(pc_panel)
	if start_tut_btn != null and start_tut_btn.get_parent() == vbox:
		vbox.move_child(pc_panel, start_tut_btn.get_index())

func _auto_explore_spot_reason(u: UnitModel) -> String:
	if state == null or u == null:
		return ""
	for other: UnitModel in state.units.values():
		if other.owner_id != u.owner_id and not GameEngine.is_at_peace(state, u.owner_id, other.owner_id):
			var dist := maxi(absi(other.pos.x - u.pos.x), absi(other.pos.y - u.pos.y))
			if dist <= 2 and GameEngine.is_tile_explored(state, u.owner_id, other.pos):
				return "enemy %s" % other.get_display_name()
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var p := u.pos + Vector2i(dx, dy)
			if state.in_bounds(p) and GameEngine.is_tile_explored(state, u.owner_id, p):
				var t: TileModel = state.get_tile(p)
				if t != null and t.has_ruins:
					return "ancient ruins"
	return ""

func _step_auto_explore_unit(u: UnitModel) -> String:
	if state == null or u == null or u.has_moved or u.has_attacked:
		return ""
	var danger := _auto_explore_spot_reason(u)
	if danger != "":
		u.auto_explore = false
		board_view.add_floating_text(u.pos, "SPOTTED!", Color(1.0, 0.80, 0.30))
		return "%s spotted %s — Auto-Explore paused." % [u.get_display_name(), danger]
	var moves: Array[Vector2i] = GameEngine.get_valid_moves(state, u)
	if moves.is_empty():
		return ""
	var unexplored: Array[Vector2i] = []
	for y: int in range(state.height):
		for x: int in range(state.width):
			var p := Vector2i(x, y)
			if not GameEngine.is_tile_explored(state, u.owner_id, p):
				unexplored.append(p)
	if unexplored.is_empty():
		u.auto_explore = false
		return "Map fully explored — Auto-Explore complete."
	var best_pos := Vector2i(-1, -1)
	var best_score := -1e18
	for m: Vector2i in moves:
		var reveal_cnt := 0
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var np := m + Vector2i(dx, dy)
				if state.in_bounds(np) and not GameEngine.is_tile_explored(state, u.owner_id, np):
					reveal_cnt += 1
		var min_d := 9999
		for up: Vector2i in unexplored:
			var d := maxi(absi(up.x - m.x), absi(up.y - m.y))
			if d < min_d:
				min_d = d
		var score := float(reveal_cnt) * 20.0 - float(min_d)
		if score > best_score:
			best_score = score
			best_pos = m
	if best_pos == Vector2i(-1, -1):
		return ""
	var old_pos := u.pos
	var mv_msg := GameEngine.move_unit(state, u, best_pos)
	board_view.animate_unit_move(u.id, old_pos, best_pos)
	var post_danger := _auto_explore_spot_reason(u)
	if post_danger != "":
		u.auto_explore = false
		board_view.add_floating_text(u.pos, "SPOTTED!", Color(1.0, 0.80, 0.30))
		return "%s spotted %s — Auto-Explore paused." % [u.get_display_name(), post_danger]
	return mv_msg

func _on_toggle_auto_explore_pressed() -> void:
	if state == null or not state.in_bounds(selected_pos) or _ai_playing or _is_online_waiting() or state.winner_id != -1 or _is_tutorial_match:
		return
	var u := state.get_unit_at(selected_pos)
	if u == null or u.owner_id != state.current_player_id:
		return
	u.auto_explore = not u.auto_explore
	var msg := "%s Auto-Explore: %s." % [u.get_display_name(), "ON" if u.auto_explore else "OFF"]
	if u.auto_explore and not u.has_moved and not u.has_attacked:
		var step_msg := _step_auto_explore_unit(u)
		if step_msg != "":
			msg = step_msg
		selected_pos = u.pos
		camera.position = board_view.tile_to_world(u.pos).clamp(camera.min_bounds, camera.max_bounds)
	sfx.play("tap")
	_autosave_if_solo()
	_refresh_selection_and_hud(msg)

func _run_auto_explore_for_current_player() -> String:
	if state == null or _is_tutorial_match:
		return ""
	var pid := state.current_player_id
	var ae_units: Array[UnitModel] = []
	for u: UnitModel in state.units.values():
		if u.owner_id == pid and u.auto_explore and not u.has_moved and not u.has_attacked:
			ae_units.append(u)
	var last_msg := ""
	for u: UnitModel in ae_units:
		if state.units.get(u.pos, null) != u:
			continue
		var res := _step_auto_explore_unit(u)
		if res != "":
			_push_event_log(res)
			last_msg = res
			if not u.auto_explore:
				camera.position = board_view.tile_to_world(u.pos).clamp(camera.min_bounds, camera.max_bounds)
	return last_msg

func _setup_tutorial_banner_controls() -> void:
	tutorial_banner.offset_left = -360.0
	tutorial_banner.offset_right = 360.0
	tutorial_banner.offset_bottom = 132.0
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.08, 0.12, 0.20, 0.96)
	b_style.border_color = Color(0.86, 0.70, 0.28, 0.95)
	b_style.set_border_width_all(2)
	b_style.set_corner_radius_all(8)
	b_style.set_content_margin_all(10)
	tutorial_banner.add_theme_stylebox_override("panel", b_style)

	skip_tut_btn.text = "Skip Tutorial"
	skip_tut_btn.custom_minimum_size = Vector2(110, 32)
	var hbox := tutorial_banner.get_node_or_null("HBox") as HBoxContainer
	if hbox != null and _tut_next_btn == null:
		_tut_next_btn = Button.new()
		_tut_next_btn.text = "Next ›"
		_tut_next_btn.custom_minimum_size = Vector2(72, 32)
		_tut_next_btn.pressed.connect(func():
			if _tut_step >= 0 and _tut_step < 5:
				_advance_tutorial(_tut_step + 1)
			else:
				_stop_tutorial(true)
		)
		hbox.add_child(_tut_next_btn)
		hbox.move_child(_tut_next_btn, skip_tut_btn.get_index())

func _stop_tutorial(disable_future: bool = true) -> void:
	_tut_step = -1
	tutorial_banner.visible = false
	if board_view != null:
		board_view.tutorial_target_pos = Vector2i(-1, -1)
		board_view.queue_redraw()
	if disable_future:
		_tutorial_completed = true
		_tutorial_enabled = false
		_save_tutorial_pref(true)
		if _is_tutorial_match and state != null and state.winner_id == -1:
			_is_tutorial_match = false
			_start_new_game(false)
			if _title_overlay != null:
				_title_overlay.visible = true

func _start_tutorial() -> void:
	_advance_tutorial(0)

func _advance_tutorial(step: int) -> void:
	_tut_step = step
	if _is_tutorial_match:
		_update_tutorial_guidance()
		return
	var steps_text := [
		"TUTORIAL (1/6) · MOVEMENT: Tap your Warrior at (2,6), then tap a blue dot to move east toward the grey village Haven.",
		"TUTORIAL (2/6) · CITY & POPULATION: Tap the Fruit at (1,6) inside Aurelia's border and click Harvest Fruit (+1 Pop) to level up!",
		"TUTORIAL (3/6) · TRAIN & END TURN: Tap your Capital Aurelia to train a Warrior (2★), then press END TURN ✓ to watch Nord Bot's turn!",
		"TUTORIAL (4/6) · CAPTURE A CITY: Move your Warrior onto the grey village Haven (4,6) to siege it, then press END TURN ✓ to capture it!",
		"TUTORIAL (5/6) · COMBAT: Haven is yours! Move next to Nord Bot's Warrior and tap the red target ring to attack.",
		"TUTORIAL (6/6) · VICTORY! Capture Nord Bot's Capital Frostholm to win this practice game, or click Finish Tutorial to play a full match.",
	]
	if step >= 0 and step < steps_text.size():
		tut_label.text = steps_text[step]
		tutorial_banner.visible = true
		skip_tut_btn.text = "Finish Tutorial" if step == 5 else "Skip Tutorial"
		if _tut_next_btn != null:
			_tut_next_btn.visible = step < 5
	else:
		_stop_tutorial(false)

func _get_tutorial_designated_warrior() -> UnitModel:
	if state == null:
		return null
	var best_u: UnitModel = null
	var best_score := -999
	for u: UnitModel in state.units.values():
		if u.owner_id != 0:
			continue
		if u.has_moved and GameEngine.get_attackable_targets(state, u).is_empty():
			continue
		var sc := 0
		if GameEngine.get_attackable_targets(state, u).size() > 0:
			sc += 100
		if _tut_step == 3 and Vector2i(4, 6) in GameEngine.get_valid_moves(state, u):
			sc += 80
		if u.pos == Vector2i(3, 6) or u.pos == Vector2i(4, 6):
			sc += 20
		if not u.has_moved:
			sc += 10
		if sc > best_score:
			best_score = sc
			best_u = u
	return best_u

func _get_tutorial_combat_move(u: UnitModel) -> Vector2i:
	if u == null or u.has_moved:
		return Vector2i(-1, -1)
	var nearest_enemy := Vector2i(-1, -1)
	var best_edist := 999
	for eu: UnitModel in state.units.values():
		if eu.owner_id != 0:
			var d := maxi(absi(eu.pos.x - u.pos.x), absi(eu.pos.y - u.pos.y))
			if d < best_edist:
				best_edist = d
				nearest_enemy = eu.pos
	if nearest_enemy == Vector2i(-1, -1):
		return Vector2i(-1, -1)
	var best_m := Vector2i(-1, -1)
	var best_mdist := 999
	for m: Vector2i in GameEngine.get_valid_moves(state, u):
		var md := maxi(absi(m.x - nearest_enemy.x), absi(m.y - nearest_enemy.y))
		if md < best_mdist:
			best_mdist = md
			best_m = m
	return best_m

func _is_tutorial_end_turn_allowed() -> bool:
	if not _is_tutorial_match or _tut_step < 0 or _tut_step >= 5:
		return true
	match _tut_step:
		2:
			return state.get_unit_at(Vector2i(1, 7)) != null or state.players[0].stars < 2
		3:
			var occ := state.get_unit_at(Vector2i(4, 6))
			return occ != null and occ.owner_id == 0
		4:
			return _get_tutorial_designated_warrior() == null
	return false

func _is_tutorial_tap_allowed(pos: Vector2i) -> bool:
	if not _is_tutorial_match or _tut_step < 0 or _tut_step >= 5:
		return true
	var sel_u := state.get_unit_at(selected_pos) if state.in_bounds(selected_pos) else null
	match _tut_step:
		0:
			if sel_u != null and sel_u.owner_id == 0:
				return pos == Vector2i(3, 6)
			return pos == Vector2i(2, 6)
		1:
			return pos == Vector2i(1, 6) and GameEngine.can_harvest(state, pos)
		2:
			return state.get_unit_at(Vector2i(1, 7)) == null and state.players[0].stars >= 2 and pos == Vector2i(1, 7)
		3:
			var haven_occ := state.get_unit_at(Vector2i(4, 6))
			if haven_occ != null and haven_occ.owner_id == 0:
				return false
			if sel_u != null and sel_u.owner_id == 0 and Vector2i(4, 6) in GameEngine.get_valid_moves(state, sel_u):
				return pos == Vector2i(4, 6)
			var desig := _get_tutorial_designated_warrior()
			return desig != null and pos == desig.pos
		4:
			var desig := _get_tutorial_designated_warrior()
			if desig == null:
				return false
			if sel_u == desig:
				var tg := GameEngine.get_attackable_targets(state, sel_u)
				if tg.size() > 0:
					return pos == tg[0]
				var cm := _get_tutorial_combat_move(sel_u)
				return cm != Vector2i(-1, -1) and pos == cm
			return pos == desig.pos
	return true

func _update_tutorial_guidance() -> void:
	if not _is_tutorial_match or state == null or _tut_step < 0:
		return
	tutorial_banner.visible = true
	skip_tut_btn.text = "Finish Tutorial" if _tut_step >= 5 else "Skip Tutorial"
	if _tut_next_btn != null:
		_tut_next_btn.visible = _tut_step < 5

	var target_hl := Vector2i(-1, -1)
	if state.pending_level_ups.size() > 0:
		tut_label.text = "TUTORIAL · CITY LEVEL UP! Pick Workshop (+1★/turn) for permanent extra income every turn (Explorer is for foggy maps)."
		board_view.tutorial_target_pos = target_hl
		board_view.queue_redraw()
		return

	var sel_u := state.get_unit_at(selected_pos) if state.in_bounds(selected_pos) else null
	match _tut_step:
		0:
			if sel_u != null and sel_u.owner_id == 0:
				target_hl = Vector2i(3, 6)
				tut_label.text = "TUTORIAL (1/6) · MOVE EAST: Now tap the highlighted 'TAP' tile to move toward Haven."
			else:
				target_hl = Vector2i(2, 6)
				tut_label.text = "TUTORIAL (1/6) · SELECT WARRIOR: Tap your highlighted blue Warrior to see where it can move."
		1:
			if selected_pos == Vector2i(1, 6) and GameEngine.can_harvest(state, selected_pos):
				tut_label.text = "TUTORIAL (2/6) · HARVEST: Now click the 'Harvest Fruit' button at the bottom-left to grow Aurelia to Level 2!"
			else:
				target_hl = Vector2i(1, 6)
				tut_label.text = "TUTORIAL (2/6) · SELECT FRUIT: Tap the highlighted Fruit tile next to your Capital Aurelia."
		2:
			var aurelia_occ := state.get_unit_at(Vector2i(1, 7))
			if aurelia_occ == null and state.players[0].stars >= 2:
				if selected_pos == Vector2i(1, 7):
					tut_label.text = "TUTORIAL (3/6) · TRAIN WARRIOR: Click 'Warrior (2★)' at the bottom to recruit a second unit!"
				else:
					target_hl = Vector2i(1, 7)
					tut_label.text = "TUTORIAL (3/6) · SELECT CAPITAL: Tap your highlighted Capital Aurelia to open unit training."
			else:
				tut_label.text = "TUTORIAL (3/6) · END TURN: Click 'END TURN ✓' in the bottom-right to collect ★ income and watch Nord Bot!"
		3:
			var haven_occ := state.get_unit_at(Vector2i(4, 6))
			if haven_occ != null and haven_occ.owner_id == 0:
				tut_label.text = "TUTORIAL (4/6) · CAPTURE HAVEN: Your Warrior is sieging Haven! Click 'END TURN ✓' in the bottom-right to capture it."
			elif sel_u != null and sel_u.owner_id == 0 and Vector2i(4, 6) in GameEngine.get_valid_moves(state, sel_u):
				target_hl = Vector2i(4, 6)
				tut_label.text = "TUTORIAL (4/6) · SIEGE HAVEN: Now tap the highlighted grey village Haven to move onto it!"
			else:
				var desig := _get_tutorial_designated_warrior()
				if desig != null:
					target_hl = desig.pos
				tut_label.text = "TUTORIAL (4/6) · SELECT WARRIOR: Tap your highlighted forward Warrior near Haven."
		4:
			var desig := _get_tutorial_designated_warrior()
			if desig == null:
				tut_label.text = "TUTORIAL (5/6) · END TURN: No moves left — click 'END TURN ✓' in the bottom-right to refresh your Warriors!"
			elif sel_u != desig:
				target_hl = desig.pos
				tut_label.text = "TUTORIAL (5/6) · SELECT WARRIOR: Haven is yours! Tap your highlighted Warrior to prepare an attack."
			else:
				var tg := GameEngine.get_attackable_targets(state, sel_u)
				if tg.size() > 0:
					target_hl = tg[0]
					tut_label.text = "TUTORIAL (5/6) · STRIKE NOW! Tap the highlighted enemy unit (red ring) to attack!"
				else:
					var cm := _get_tutorial_combat_move(sel_u)
					if cm != Vector2i(-1, -1):
						target_hl = cm
						tut_label.text = "TUTORIAL (5/6) · CLOSE IN: Tap the highlighted 'TAP' tile to move next to Nord Bot's unit!"
					else:
						tut_label.text = "TUTORIAL (5/6) · END TURN: Click 'END TURN ✓' to refresh your Warriors!"
		5:
			target_hl = Vector2i(8, 1)
			tut_label.text = "TUTORIAL (6/6) · NOW TAKE THE CITY! Move your Warriors northeast toward the highlighted Frostholm, defeat defenders, and step onto it to win!"

	board_view.tutorial_target_pos = target_hl
	board_view.queue_redraw()

func _on_resign_match() -> void:
	if state == null or state.winner_id != -1:
		setup_modal.visible = false
		return
	var my_pid: int = _online_slot if _online_slot >= 0 else 0
	var best_opp: int = -1
	var best_sc: int = -1
	for p in state.players:
		if p.id != my_pid:
			var sc := GameEngine.get_player_score(state, p.id)
			if sc > best_sc:
				best_sc = sc
				best_opp = p.id
	if best_opp == -1:
		best_opp = 1 if state.players.size() > 1 else 0
	state.winner_id = best_opp
	setup_modal.visible = false
	if _online_match_id != "":
		_online_turn_active = false
		if _online_poll_timer != null:
			_online_poll_timer.stop()
		mp_client.resign_match(_online_match_id)
	else:
		if _autosave_timer != null and not _autosave_timer.is_stopped():
			_autosave_timer.stop()
		SaveManager.clear_save()
	_refresh_selection_and_hud("%s resigned. %s wins!" % [state.players[my_pid].name, state.players[best_opp].name])

func _is_online_waiting() -> bool:
	return _online_match_id != "" and _online_slot != -1 and state != null and state.current_player_id != _online_slot

func _create_online_base_state(max_players: int = 2, size_tier: int = 1) -> GameState:
	var sz := GameTypes.get_map_size_for_players(max_players, size_tier)
	var s := GameEngine.create_new_game(sz, sz, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.CONTINENTS, GameTypes.TribeId.NORD, -1, max_players)
	for i: int in range(s.players.size()):
		s.players[i].is_ai = false
		s.players[i].name = mp_client.player_name if i == 0 else "Player %d" % (i + 1)
	return s

func _setup_online_multiplayer() -> void:
	_online_poll_timer = Timer.new()
	_online_poll_timer.wait_time = 4.0
	_online_poll_timer.one_shot = false
	add_child(_online_poll_timer)
	_online_poll_timer.timeout.connect(func():
		if _online_match_id != "" and not mp_client.is_busy() and (_is_online_waiting() or (state != null and state.turn == 1)):
			mp_client.fetch_match(_online_match_id, false)
	)

	setup_modal.online_tab_opened.connect(func():
		setup_modal.set_online_name(mp_client.player_name)
		setup_modal.set_online_status("Loading matches...")
		mp_client.list_matches()
	)
	setup_modal.online_refresh_requested.connect(func():
		setup_modal.set_online_status("Refreshing...")
		mp_client.list_matches()
	)
	setup_modal.online_host_requested.connect(func(is_public: bool, p_name: String, max_players: int, size_tier: int):
		mp_client.set_player_name(p_name)
		setup_modal.set_online_status("Creating %dP room..." % max_players)
		mp_client.host_match(is_public, _create_online_base_state(max_players, size_tier), max_players)
	)
	setup_modal.online_quick_match_requested.connect(func(p_name: String, max_players: int, size_tier: int):
		mp_client.set_player_name(p_name)
		setup_modal.set_online_status("Searching for open match...")
		mp_client.quick_match(_create_online_base_state(max_players, size_tier), max_players)
	)
	setup_modal.online_join_code_requested.connect(func(code: String, p_name: String):
		mp_client.set_player_name(p_name)
		setup_modal.set_online_status("Joining room %s..." % code.strip_edges().to_upper())
		mp_client.join_by_code(code)
	)
	setup_modal.online_resume_requested.connect(func(match_id: String):
		setup_modal.set_online_status("Opening match...")
		mp_client.fetch_match(match_id, true)
	)
	setup_modal.online_delete_requested.connect(func(match_id: String):
		setup_modal.set_online_status("Removing match...")
		mp_client.delete_match(match_id)
	)

	mp_client.matches_loaded.connect(func(items: Array):
		setup_modal.populate_online_matches(items)
		setup_modal.set_online_status("Found %d match(es)." % items.size())
	)
	mp_client.match_deleted.connect(func(_mid: String):
		setup_modal.set_online_status("Match removed.")
		mp_client.list_matches()
	)
	mp_client.request_error.connect(func(msg: String):
		setup_modal.set_online_status(msg, true)
	)
	mp_client.match_ready.connect(_on_online_match_loaded)
	mp_client.match_polled.connect(_on_online_match_polled)

func _apply_online_names(info: Dictionary) -> void:
	if state == null:
		return
	var mp_players: Array = info.get("players", [])
	for mp_p: Dictionary in mp_players:
		var slot: int = int(mp_p.get("slot", -1))
		var pname: String = str(mp_p.get("name", ""))
		if slot >= 0 and slot < state.players.size() and pname != "":
			state.players[slot].name = pname

func _on_online_match_loaded(info: Dictionary) -> void:
	_ai_playing = false
	_is_title_preview = false
	_undo_snapshot = ""
	var loaded := SaveManager.deserialize_state(str(info.get("state_json", "")))
	if loaded == null:
		setup_modal.set_online_status("Failed to load match state.", true)
		return
	state = loaded
	_apply_online_names(info)
	_online_match_id = str(info.get("match_id", ""))
	_online_code = str(info.get("code", ""))
	_online_slot = int(info.get("slot", 0))
	board_view.forced_view_player_id = _online_slot
	selected_pos = Vector2i(-1, -1)
	_victory_shown = state.winner_id != -1
	board_view.set_state(state)
	camera.set_iso_bounds(state.width, state.height, BoardView.TILE_W, BoardView.TILE_H)
	for t: TileModel in state.tiles.values():
		if t.is_capital and t.owner_id == _online_slot:
			camera.position = board_view.tile_to_world(t.pos)
			break
	setup_modal.visible = false
	if _is_online_waiting() or str(info.get("status", "")) == "WAITING":
		_online_poll_timer.start()
	else:
		_online_poll_timer.stop()
	_online_turn_remaining = float(info.get("turn_remaining_sec", 120))
	_online_turn_active = str(info.get("status", "")) == "ACTIVE" and state.winner_id == -1
	var banner := "Online [%s] — Room Code: %s (share with friend!)" % [_online_code, _online_code] if str(info.get("status", "")) == "WAITING" else "Online [%s] — Your turn!" % _online_code
	_refresh_selection_and_hud(banner)

func _on_online_match_polled(info: Dictionary) -> void:
	if state == null or str(info.get("match_id", "")) != _online_match_id or mp_client.is_submitting_turn():
		return
	_online_turn_remaining = float(info.get("turn_remaining_sec", _online_turn_remaining))
	_online_turn_active = str(info.get("status", "")) == "ACTIVE" and int(info.get("winner_id", -1)) == -1
	var new_cur: int = int(info.get("current_player_id", state.current_player_id))
	var new_turn: int = int(info.get("turn", state.turn))
	var new_win: int = int(info.get("winner_id", state.winner_id))
	var p1_joined: bool = int(info.get("player_count", 1)) > 1 and state.players.size() > 1 and state.players[1].name == "Player 2"
	if new_cur == state.current_player_id and new_turn == state.turn and new_win == state.winner_id and not p1_joined:
		_update_turn_alert_banner()
		return
	var loaded := SaveManager.deserialize_state(str(info.get("state_json", "")))
	if loaded == null:
		return
	state = loaded
	_apply_online_names(info)
	selected_pos = Vector2i(-1, -1)
	board_view.set_state(state)
	if not _is_online_waiting() and str(info.get("status", "")) != "WAITING":
		_online_poll_timer.stop()
	var msg := "%s joined [%s]!" % [state.players[1].name, _online_code] if p1_joined else "Your turn in [%s]!" % _online_code
	_refresh_selection_and_hud(msg)

func _process(delta: float) -> void:
	var modal_open := _is_any_modal_open()
	if camera != null:
		camera.input_blocked = modal_open or _is_text_input_focused()
		camera.arrow_pan_blocked = not modal_open and _has_ready_selected_unit()
	if _floating_actions_panel != null and _floating_actions_panel.visible and (modal_open or _ai_playing or _is_online_waiting() or (state != null and state.winner_id != -1)):
		_floating_actions_panel.visible = false
	if _online_match_id != "" and _online_turn_active and state != null and state.winner_id == -1:
		_online_turn_remaining = maxf(0.0, _online_turn_remaining - delta)
		_update_turn_alert_banner()
		if _online_turn_remaining <= 0.0 and not _is_online_waiting() and not mp_client.is_busy():
			while state.pending_level_ups.size() > 0:
				var entry: Dictionary = state.pending_level_ups[0]
				var cpos: Vector2i = entry["pos"]
				var reached_level: int = int(entry["level"])
				var city: TileModel = state.get_tile(cpos)
				if city == null:
					state.pending_level_ups.remove_at(0)
					continue
				var choices := GameEngine.get_level_up_choices(reached_level)
				GameEngine.apply_city_perk(state, cpos, choices[0])
			_on_end_turn_pressed()

func _setup_turn_alert_banner() -> void:
	_turn_alert_panel = PanelContainer.new()
	_turn_alert_panel.visible = false
	_turn_alert_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_alert_panel.anchor_left = 0.5
	_turn_alert_panel.anchor_right = 0.5
	_turn_alert_panel.offset_left = -220.0
	_turn_alert_panel.offset_right = 220.0
	_turn_alert_panel.offset_top = 64.0
	_turn_alert_panel.offset_bottom = 96.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.12, 0.20, 0.92)
	st.border_color = Color(0.45, 0.72, 1.0, 0.95)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(6)
	_turn_alert_panel.add_theme_stylebox_override("panel", st)
	$HUD.add_child(_turn_alert_panel)

	_turn_alert_label = Label.new()
	_turn_alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_alert_label.add_theme_font_size_override("font_size", 13)
	_turn_alert_panel.add_child(_turn_alert_label)

func _format_timer(secs: float) -> String:
	var s: int = maxi(0, int(ceil(secs)))
	return "%02d:%02d" % [s / 60, s % 60]

func _update_turn_alert_banner() -> void:
	if _turn_alert_panel == null or state == null:
		return
	if _is_tutorial_match:
		_turn_alert_panel.visible = false
		_update_surrender_offer_banner()
		return
	if _ai_playing:
		_turn_alert_panel.visible = true
		_turn_alert_label.text = "Bot (%s) is playing its turn..." % state.get_current_player().name
		_turn_alert_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.35))
		_update_surrender_offer_banner()
		return
	if _online_match_id != "" and state.winner_id == -1:
		_turn_alert_panel.visible = true
		var t_str := _format_timer(_online_turn_remaining) if _online_turn_active else "Lobby"
		if _is_online_waiting():
			_turn_alert_label.text = "Online [%s] · Waiting for %s (%s)" % [_online_code, state.get_current_player().name, t_str]
			_turn_alert_label.add_theme_color_override("font_color", Color(0.75, 0.86, 1.0))
		else:
			_turn_alert_label.text = "Online [%s] · YOUR TURN (%s)" % [_online_code, t_str]
			_turn_alert_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if _online_turn_remaining <= 15.0 else Color(0.45, 0.95, 0.60))
		_update_surrender_offer_banner()
		return
	_turn_alert_panel.visible = false
	_update_surrender_offer_banner()

func _setup_surrender_offer_banner() -> void:
	_surrender_offer_panel = PanelContainer.new()
	_surrender_offer_panel.visible = false
	_surrender_offer_panel.anchor_left = 0.5
	_surrender_offer_panel.anchor_right = 0.5
	_surrender_offer_panel.offset_left = -280.0
	_surrender_offer_panel.offset_right = 280.0
	_surrender_offer_panel.offset_top = 64.0
	_surrender_offer_panel.offset_bottom = 104.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.12, 0.20, 0.95)
	st.border_color = Color(0.92, 0.76, 0.30, 0.96)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(6)
	_surrender_offer_panel.add_theme_stylebox_override("panel", st)
	$HUD.add_child(_surrender_offer_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	_surrender_offer_panel.add_child(hbox)

	_surrender_offer_label = Label.new()
	_surrender_offer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_surrender_offer_label.text = "Rivals offer surrender"
	_surrender_offer_label.add_theme_font_size_override("font_size", 13)
	_surrender_offer_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	hbox.add_child(_surrender_offer_label)

	_surrender_accept_btn = Button.new()
	_surrender_accept_btn.text = "Accept Victory"
	_surrender_accept_btn.custom_minimum_size = Vector2(124, 30)
	_surrender_accept_btn.add_theme_font_size_override("font_size", 12)
	var acc_st := StyleBoxFlat.new()
	acc_st.bg_color = Color(0.16, 0.50, 0.28, 1.0)
	acc_st.border_color = Color(0.45, 0.92, 0.60, 1.0)
	acc_st.set_border_width_all(1)
	acc_st.set_corner_radius_all(6)
	_surrender_accept_btn.add_theme_stylebox_override("normal", acc_st)
	_surrender_accept_btn.pressed.connect(_on_accept_surrender_pressed)
	hbox.add_child(_surrender_accept_btn)

	_surrender_dismiss_btn = Button.new()
	_surrender_dismiss_btn.text = "Keep Playing"
	_surrender_dismiss_btn.custom_minimum_size = Vector2(102, 30)
	_surrender_dismiss_btn.add_theme_font_size_override("font_size", 12)
	var dis_st := StyleBoxFlat.new()
	dis_st.bg_color = Color(0.14, 0.18, 0.26, 1.0)
	dis_st.border_color = Color(0.40, 0.48, 0.60, 1.0)
	dis_st.set_border_width_all(1)
	dis_st.set_corner_radius_all(6)
	_surrender_dismiss_btn.add_theme_stylebox_override("normal", dis_st)
	_surrender_dismiss_btn.pressed.connect(func():
		_surrender_offer_dismissed = true
		_surrender_offer_panel.visible = false
	)
	hbox.add_child(_surrender_dismiss_btn)

func _update_surrender_offer_banner() -> void:
	if _surrender_offer_panel == null or state == null or state.winner_id != -1 or _ai_playing or _is_tutorial_match or _is_title_preview or _online_match_id != "" or _surrender_offer_dismissed or (_turn_alert_panel != null and _turn_alert_panel.visible):
		if _surrender_offer_panel != null:
			_surrender_offer_panel.visible = false
		return
	var info := AIController.get_surrender_offer_info(state, 0)
	if bool(info.get("can_offer", false)):
		_surrender_offer_label.text = "Rivals offer surrender (%d%% cities · %.1fx army)" % [int(info["city_share_pct"]), float(info["army_ratio"])]
		_surrender_offer_panel.visible = true
	else:
		_surrender_offer_panel.visible = false

func _on_accept_surrender_pressed() -> void:
	if state == null or state.winner_id != -1 or _ai_playing or _online_match_id != "":
		return
	_surrender_offer_panel.visible = false
	state.winner_id = 0
	if _autosave_timer != null and not _autosave_timer.is_stopped():
		_autosave_timer.stop()
	SaveManager.clear_save()
	sfx.play("victory")
	_refresh_selection_and_hud("Rivals resigned! %s wins!" % state.players[0].name)
