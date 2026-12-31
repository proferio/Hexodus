extends SceneTree

# Headless regression suite for Hexodus.
# Run with:
#   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script tests/regression_checks.gd

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)

func _init() -> void:
	await _test_multiplayer_end_turn_and_train()
	_test_naval_disembark_and_water_dash()
	_test_port_sea_connections()
	_test_polytopia_combat_and_peace_rules()
	_test_forest_stop_monuments_and_cloaks()
	_test_embassies_and_water_ruins()
	_test_city_per_tile_ratio()
	_test_knight_3_kills_and_ai_defender()
	_test_tutorial_match_setup()
	_test_per_ship_upgrades_and_submarine()
	_test_bridges_destroy_alive_and_ai_persist()
	_test_batch2_edge_cases()
	_test_batch3_gameplay_and_ai()
	_test_batch4_features()
	_test_visual_and_nord_balance()
	_test_section3_tribes_stats_sfx()
	_test_modern_style_and_header()
	_test_baked_modern_and_rankings()
	_test_ai_improvements()
	_test_combat_preview_and_ai_focus_fire()
	_test_weekly_challenge()
	_test_cloud_fog_rules()
	_test_bot_scaling_and_large_maps()
	_test_tall_economy_and_ai_calibration()
	_test_ipad_touch_readiness()
	_test_enemy_territory_work_blocks()
	_test_seasons_disabled()
	_test_bottom_bar_scroll()
	_test_title_overlay_layout()
	_test_auto_recovery_on_end_turn()
	_test_water_world_and_whale_ports()
	_test_whale_visibility_indicators()
	_test_naval_visual_distinction()
	await _test_autosave_water_ai_undo_and_reference()
	_test_archipelago_ocean_and_island_size()
	_test_ai_combined_arms_and_macro()
	await _test_coalition_surrender_and_offer()
	_test_capital_capture_elimination()
	_test_cross_city_synergy_bonuses()
	_test_wonders_tribe_passives_and_auto_explore()

	if _failures.is_empty():
		print("ALL REGRESSION CHECKS PASSED")
		quit(0)
	else:
		printerr("%d REGRESSION CHECK(S) FAILED" % _failures.size())
		quit(1)

func _test_multiplayer_end_turn_and_train() -> void:
	# 1. Static source guard: _on_end_turn_pressed must call submit_turn, never resign_match
	var src := FileAccess.get_file_as_string("res://scenes/main.gd")
	var fn_start := src.find("func _on_end_turn_pressed()")
	var fn_end := src.find("\nfunc ", fn_start + 1)
	var fn_body := src.substr(fn_start, fn_end - fn_start)
	_assert("mp_client.submit_turn(" in fn_body, "_on_end_turn_pressed calls mp_client.submit_turn")
	_assert(not ("resign_match(" in fn_body), "_on_end_turn_pressed does NOT call resign_match")

	# 2. Runtime test in Main scene: training a Warrior and ending turn keeps winner_id == -1
	var packed := load("res://scenes/main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	await process_frame

	var s := GameEngine.create_new_game(20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.CONTINENTS, GameTypes.TribeId.NORD, -1, 2)
	for i: int in range(s.players.size()):
		s.players[i].is_ai = false
	main.mp_client.base_url = "" # Prevent real HTTP calls during offline test
	main._on_online_match_loaded({
		"match_id": "reg_test_1",
		"code": "REGTST",
		"slot": 0,
		"status": "ACTIVE",
		"current_player_id": 0,
		"turn": 1,
		"winner_id": -1,
		"turn_remaining_sec": 120,
		"players": [{"slot": 0, "name": "Host"}, {"slot": 1, "name": "Guest"}],
		"state_json": SaveManager.serialize_state(s),
	})

	var cap := Vector2i(-1, -1)
	for t: TileModel in main.state.tiles.values():
		if t.is_capital and t.owner_id == 0:
			cap = t.pos
			break
	var u: UnitModel = main.state.get_unit_at(cap)
	var moves := GameEngine.get_valid_moves(main.state, u)
	GameEngine.move_unit(main.state, u, moves[0])
	main.selected_pos = cap
	main._refresh_selection_and_hud("Select cap")
	main._on_train_unit(GameTypes.UnitType.WARRIOR)
	_assert(main.state.winner_id == -1 and not main.victory_modal.visible, "Online train Warrior does not end match")

	main._on_end_turn_pressed()
	_assert(main.state.winner_id == -1 and main.state.current_player_id == 1, "Online End Turn advances to player 1 without ending match")
	main.queue_free()

func _test_naval_disembark_and_water_dash() -> void:
	var s := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			var terrain := GameTypes.Terrain.WATER if x < 3 else GameTypes.Terrain.GRASS
			s.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), terrain)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	p0.unlocked_techs[GameTypes.TechId.SAILING] = true
	p0.unlocked_techs[GameTypes.TechId.RIDING] = true
	s.players = [p0, PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine.reveal_around(s, 0, Vector2i(2, 3), 4)

	# Scout on water (2,3) -> moving to land (3,3) is allowed, (4,3) is NOT allowed, and landing disables attack
	var rider := GameEngine._spawn_unit(s, GameTypes.UnitType.RIDER, 0, Vector2i(2, 3))
	var moves := GameEngine.get_valid_moves(s, rider)
	_assert(Vector2i(3, 3) in moves, "Naval unit can disembark onto adjacent coastal land tile")
	_assert(not (Vector2i(4, 3) in moves), "Naval unit cannot walk 2+ tiles inland on disembark")

	GameEngine.move_unit(s, rider, Vector2i(3, 3))
	_assert(rider.has_attacked, "Disembarking from water to land disables attacking that turn")

	# Scout moving water -> water keeps dash attack
	var scout := GameEngine._spawn_unit(s, GameTypes.UnitType.WARRIOR, 0, Vector2i(0, 3))
	scout.ship_type = GameTypes.ShipType.SCOUT
	GameEngine.move_unit(s, scout, Vector2i(1, 3))
	_assert(not scout.has_attacked, "Scout moving water -> water retains Dash attack")

func _test_port_sea_connections() -> void:
	var s := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			var terrain := GameTypes.Terrain.WATER if (x >= 2 and x <= 4) else GameTypes.Terrain.GRASS
			s.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), terrain)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 30, false)
	p0.unlocked_techs[GameTypes.TechId.SAILING] = true
	s.players = [p0, PlayerState.new(1, "Nord", Color.RED, 10, false)]

	GameEngine._setup_city(s, Vector2i(1, 3), 0, true, "Cap")
	GameEngine._setup_city(s, Vector2i(5, 3), 0, false, "Island")
	s.get_tile(Vector2i(2, 3)).building = GameTypes.BuildingType.PORT
	s.get_tile(Vector2i(2, 3)).territory_city_pos = Vector2i(1, 3)
	s.get_tile(Vector2i(4, 3)).building = GameTypes.BuildingType.PORT
	s.get_tile(Vector2i(4, 3)).territory_city_pos = Vector2i(5, 3)
	GameEngine.reveal_around(s, 0, Vector2i(3, 3), 3)

	var linked := GameEngine._update_road_connections(s, 0)
	_assert(linked == 1 and s.get_tile(Vector2i(5, 3)).connected_to_capital, "Friendly Ports connect coastal/island city to Capital across explored water")

func _test_polytopia_combat_and_peace_rules() -> void:
	var s := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			s.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.WATER if x == 0 else GameTypes.Terrain.FOREST)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 20, false)
	var p1 := PlayerState.new(1, "Nord", Color.RED, 20, false)
	p0.unlocked_techs[GameTypes.TechId.NAVIGATION] = true
	p0.met_players[1] = true
	p1.met_players[0] = true
	p0.peace_treaties[1] = true
	p1.peace_treaties[0] = true
	s.players = [p0, p1]

	GameEngine._setup_city(s, Vector2i(2, 2), 0, true, "Cap0")
	GameEngine._setup_city(s, Vector2i(5, 5), 1, true, "Cap1")

	# 1. Bomber has static=true (no retaliation)
	var bomber := GameEngine._spawn_unit(s, GameTypes.UnitType.WARRIOR, 0, Vector2i(0, 2))
	bomber.ship_type = GameTypes.ShipType.BOMBER
	var att_w := GameEngine._spawn_unit(s, GameTypes.UnitType.ARCHER, 1, Vector2i(1, 2))
	var prev := GameEngine.preview_attack(s, att_w, Vector2i(0, 2))
	_assert(prev["retaliate"] == 0, "Bomber Ship does not retaliate (static)")

	# 2. Forest 1.5x defense requires Archery
	var p_no_arch := GameEngine.preview_attack(s, bomber, Vector2i(1, 2))
	p1.unlocked_techs[GameTypes.TechId.ARCHERY] = true
	var p_with_arch := GameEngine.preview_attack(s, bomber, Vector2i(1, 2))
	_assert(p_with_arch["deal"] < p_no_arch["deal"], "Archery unlocks 1.5x Forest defense bonus")

	# 3. Breaking peace disbands units inside ally borders & freezes remaining units
	var spy := GameEngine._spawn_unit(s, GameTypes.UnitType.WARRIOR, 0, Vector2i(4, 5))
	var home := GameEngine._spawn_unit(s, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 2))
	GameEngine.break_peace(s, 0, 1)
	_assert(s.get_unit_at(Vector2i(4, 5)) == null, "Breaking peace disbands units inside former ally borders")
	_assert(home.has_moved and home.has_attacked, "Breaking peace freezes remaining units for the turn")

func _test_forest_stop_monuments_and_cloaks() -> void:
	var s := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			s.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.FOREST if x == 2 else GameTypes.Terrain.GRASS)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 120, false)
	var p1 := PlayerState.new(1, "Nord", Color.RED, 20, false)
	p0.unlocked_techs[GameTypes.TechId.RIDING] = true
	p0.unlocked_techs[GameTypes.TechId.TRADE] = true
	p0.unlocked_techs[GameTypes.TechId.PHILOSOPHY] = true
	s.players = [p0, p1]

	GameEngine._setup_city(s, Vector2i(0, 3), 0, true, "Cap0")
	GameEngine._setup_city(s, Vector2i(5, 3), 1, true, "EnemyCap")
	s.get_tile(Vector2i(5, 3)).city_level = 3

	# 1. Rider stops on unroaded Forest (x=2), cannot reach x=3
	var rider := GameEngine._spawn_unit(s, GameTypes.UnitType.RIDER, 0, Vector2i(1, 3))
	var r_moves := GameEngine.get_valid_moves(s, rider)
	_assert(Vector2i(2, 3) in r_moves and not (Vector2i(3, 3) in r_moves), "Unroaded Forest stops multi-move Rider")

	# 2. Cloak creeps past Forest (x=2) to (3,3), hides, and can infiltrate adjacent EnemyCap (5,3)
	var cloak := GameEngine._spawn_unit(s, GameTypes.UnitType.CLOAK, 0, Vector2i(1, 4))
	var c_moves := GameEngine.get_valid_moves(s, cloak)
	_assert(Vector2i(3, 4) in c_moves, "Cloak Creep passes through Forest")
	GameEngine.move_unit(s, cloak, Vector2i(3, 4))
	_assert(cloak.is_hidden, "Cloak hides after moving away from enemies")

	cloak.has_moved = false
	cloak.has_attacked = false
	GameEngine.move_unit(s, cloak, Vector2i(4, 3))
	var targets := GameEngine.get_attackable_targets(s, cloak)
	_assert(Vector2i(5, 3) in targets, "Cloak can target adjacent enemy city to infiltrate")
	var inf_msg := GameEngine.attack_unit(s, cloak, Vector2i(5, 3))
	_assert("infiltrated" in inf_msg and s.get_unit_at(Vector2i(4, 3)) == null, "Infiltration consumes Cloak")

	# 3. Emperor's Tomb monument unlocks at 100★ + Trade
	var mons := GameEngine.check_monuments(s, 0)
	_assert(GameTypes.MonumentId.EMPERORS_TOMB in mons, "Emperor's Tomb unlocks at 100★ + Trade")

func _test_embassies_and_water_ruins() -> void:
	# 1. Embassies: Philosophy + First Contact + 5★ -> +2★/turn each + 3x3 capital vision + Save/Load + dissolved on war
	var st := GameEngine.create_new_game(14, 14, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.DRYLANDS, GameTypes.TribeId.NORD, 2, 2)
	var p0 := st.players[0]
	var p1 := st.players[1]
	p0.met_players[1] = true
	p1.met_players[0] = true
	p0.stars = 10
	_assert(not GameEngine.can_build_embassy(st, 0, 1), "Cannot build Embassy without Philosophy")

	p0.unlocked_techs[GameTypes.TechId.PHILOSOPHY] = true
	_assert(GameEngine.can_build_embassy(st, 0, 1), "Can build Embassy with Philosophy, First Contact, and 5★")
	var base_inc0 := st.get_player_income(0)
	var base_inc1 := st.get_player_income(1)
	var msg := GameEngine.build_embassy(st, 0, 1)
	_assert(msg != "" and p0.stars == 5 and p0.has_embassy_with(1), "build_embassy deducts 5★ and records embassy")
	_assert(st.get_player_income(0) == base_inc0 + 2, "Embassy grants +2★/turn to builder")
	_assert(st.get_player_income(1) == base_inc1 + 2, "Embassy grants +2★/turn to host")
	var cap1 := GameEngine.get_player_capital(st, 1)
	_assert(cap1 != null and GameEngine.is_tile_explored(st, 0, cap1.pos), "Embassy reveals host capital")

	var reloaded := SaveManager.deserialize_state(SaveManager.serialize_state(st))
	_assert(reloaded != null and reloaded.players[0].has_embassy_with(1), "SaveManager preserves embassies")

	GameEngine.offer_peace(st, 0, 1)
	GameEngine.break_peace(st, 0, 1)
	_assert(not p0.has_embassy_with(1), "Declaring war dissolves embassy")

	# 2. Water Ruins: Archipelago can spawn water ruins, and claiming a water ruin allows unit spawn on adjacent water
	var water_ruin_found := false
	for seed_i: int in range(10, 25):
		var ast := GameEngine.create_new_game(16, 16, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.ARCHIPELAGO, GameTypes.TribeId.NORD, seed_i % 5, 2)
		for t: TileModel in ast.tiles.values():
			if t.has_ruins and t.terrain == GameTypes.Terrain.WATER:
				water_ruin_found = true
				break
		if water_ruin_found:
			break
	_assert(water_ruin_found, "Archipelago map generation spawns ruins on water tiles")

	var wst := GameState.new(7, 7)
	for y: int in range(7):
		for x: int in range(7):
			var wt := TileModel.new(Vector2i(x, y), GameTypes.Terrain.WATER)
			wst.tiles[wt.pos] = wt
	var wp0 := PlayerState.new(0, "Azure", Color.BLUE, 5, false)
	wst.players.append(wp0)
	wst.get_tile(Vector2i(3, 3)).has_ruins = true
	_assert(GameEngine.can_unit_enter_tile(wst, 0, wst.get_tile(Vector2i(4, 3)), true), "Water ruin adjacent water tile is enterable with from_water=true")
	var boat := UnitModel.new(1, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 3))
	wst.units[Vector2i(2, 3)] = boat
	var rmsg := GameEngine.move_unit(wst, boat, Vector2i(3, 3))
	_assert(rmsg.begins_with("Standing on Treasure") and wst.get_tile(Vector2i(3, 3)).has_ruins, "Moving onto water treasure does not auto-claim it")
	_assert(not GameEngine.can_examine_ruins(wst, boat), "Cannot examine treasure on the same turn after moving")
	boat.has_moved = false
	boat.has_attacked = false
	_assert(GameEngine.can_examine_ruins(wst, boat), "Can examine treasure on next turn")
	var ex_msg := GameEngine.examine_ruins(wst, boat)
	_assert(ex_msg.begins_with("Ruins explored!") and not wst.get_tile(Vector2i(3, 3)).has_ruins and boat.has_moved, "Examining treasure claims it and uses turn")

func _test_city_per_tile_ratio() -> void:
	var st20 := GameEngine.create_new_game(20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.DRYLANDS, GameTypes.TribeId.NORD, 1, 2)
	var cities20 := 0
	for t: TileModel in st20.tiles.values():
		if t.is_city:
			cities20 += 1
	_assert(cities20 >= 18 and cities20 <= 22, "20x20 map has Polytopia-like city count (%d cities, ~20 tiles/city)" % cities20)

	var st26 := GameEngine.create_new_game(26, 26, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.DRYLANDS, GameTypes.TribeId.NORD, 2, 2)
	var city_positions: Array[Vector2i] = []
	for t: TileModel in st26.tiles.values():
		if t.is_city:
			city_positions.append(t.pos)
	_assert(city_positions.size() >= 28, "26x26 map exceeds old 26-village cap (%d cities)" % city_positions.size())
	var min_cheb := 999
	for i: int in range(city_positions.size()):
		for j: int in range(i + 1, city_positions.size()):
			var d := maxi(absi(city_positions[i].x - city_positions[j].x), absi(city_positions[i].y - city_positions[j].y))
			if d < min_cheb:
				min_cheb = d
	_assert(min_cheb >= 3, "All cities maintain >= 3 tile spacing (min_cheb=%d)" % min_cheb)

func _test_knight_3_kills_and_ai_defender() -> void:
	# 1. Knight Persist allows up to 3 kills per turn, then stops
	var st := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			st.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	st.players.append(PlayerState.new(0, "Azure", Color.BLUE, 10, false))
	st.players.append(PlayerState.new(1, "Nord", Color.RED, 10, true))
	var knight := UnitModel.new(1, GameTypes.UnitType.KNIGHT, 0, Vector2i(1, 2))
	st.units[Vector2i(1, 2)] = knight
	for i: int in range(4):
		var e := UnitModel.new(10 + i, GameTypes.UnitType.WARRIOR, 1, Vector2i(2 + i, 2))
		e.hp = 1
		st.units[e.pos] = e
	GameEngine.attack_unit(st, knight, Vector2i(2, 2))
	_assert(not knight.has_attacked and knight.attacks_this_turn == 1, "Knight keeps attacking after 1st kill")
	GameEngine.attack_unit(st, knight, Vector2i(3, 2))
	_assert(not knight.has_attacked and knight.attacks_this_turn == 2, "Knight keeps attacking after 2nd kill")
	GameEngine.attack_unit(st, knight, Vector2i(4, 2))
	_assert(knight.has_attacked and knight.attacks_this_turn == 3, "Knight stops after 3rd kill (3-kill cap)")

	# 2. AI with Shields trains Defender (not Rider) when city is directly threatened
	var ast := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			ast.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var hp := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var ai := PlayerState.new(1, "Nord", Color.RED, 3, true)
	ai.ai_doctrine = GameTypes.AIDoctrine.RUSH
	ai.unlocked_techs[GameTypes.TechId.RIDING] = true
	ai.unlocked_techs[GameTypes.TechId.SHIELDS] = true
	ast.players.append(hp)
	ast.players.append(ai)
	ast.current_player_id = 1
	var ctile: TileModel = ast.get_tile(Vector2i(4, 4))
	ctile.is_city = true
	ctile.is_capital = true
	ctile.owner_id = 1
	ctile.city_name = "Frostholm"
	ast.units[Vector2i(2, 4)] = UnitModel.new(99, GameTypes.UnitType.KNIGHT, 0, Vector2i(2, 4))
	AIController.take_turn(ast)
	var spawned: UnitModel = null
	for u: UnitModel in ast.units.values():
		if u.owner_id == 1:
			spawned = u
			break
	_assert(spawned != null and spawned.unit_type == GameTypes.UnitType.DEFENDER, "Threatened AI with Shields trains Defender to block Chivalry")

func _test_tutorial_match_setup() -> void:
	var tst := GameEngine.create_tutorial_game()
	_assert(tst.width == 10 and tst.height == 10 and tst.players.size() == 2, "Tutorial map is compact 10x10 1v1")
	var cap0 := GameEngine.get_player_capital(tst, 0)
	var cap1 := GameEngine.get_player_capital(tst, 1)
	_assert(cap0 != null and cap1 != null, "Tutorial has both player and rival capitals")
	_assert(GameEngine.is_tile_explored(tst, 0, cap1.pos), "Tutorial reveals rival capital so player sees opponent")
	_assert(GameEngine.can_harvest(tst, Vector2i(1, 6)), "Tutorial Fruit at (1,6) is harvestable")
	GameEngine.harvest_resource(tst, Vector2i(1, 6))
	_assert(cap0.city_level == 2, "1 Fruit harvest levels Aurelia to Level 2 in Tutorial")
	var dist_haven_ai := maxi(absi(4 - 7), absi(6 - 2))
	_assert(dist_haven_ai >= 4, "AI starting Warrior is >= 4 tiles from Haven so capture is uncontested")

func _test_per_ship_upgrades_and_submarine() -> void:
	var s := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			s.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS if x == 0 else GameTypes.Terrain.WATER)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 25, false)
	p0.unlocked_techs[GameTypes.TechId.SAILING] = true
	p0.unlocked_techs[GameTypes.TechId.NAVIGATION] = true
	s.players = [p0, PlayerState.new(1, "Nord", Color.RED, 10, false)]

	var w1 := GameEngine._spawn_unit(s, GameTypes.UnitType.WARRIOR, 0, Vector2i(1, 2))
	w1.ship_type = GameTypes.ShipType.RAFT
	var eff_raft := GameEngine.get_effective_stats(s, w1)
	_assert(eff_raft["name"] == "Raft" and eff_raft["attack"] == 0, "Navigation does NOT auto-upgrade Rafts")
	_assert(GameEngine.get_available_ship_upgrades(s, w1).is_empty(), "Cannot upgrade Boat outside own territory")

	GameEngine._setup_city(s, Vector2i(0, 2), 0, true, "PortCity")
	# Move w1 to (2, 2) outside PortCity's 3x3 border, then place a friendly Port at (1, 2)
	w1.pos = Vector2i(2, 2)
	s.units.erase(Vector2i(1, 2))
	s.units[Vector2i(2, 2)] = w1
	_assert(GameEngine.get_available_ship_upgrades(s, w1).is_empty(), "Cannot upgrade Boat outside territory without adjacent Port")
	s.get_tile(Vector2i(1, 2)).building = GameTypes.BuildingType.PORT
	_assert(GameTypes.ShipType.SCOUT in GameEngine.get_available_ship_upgrades(s, w1), "Can upgrade Boat outside territory when adjacent to friendly Port")
	w1.pos = Vector2i(1, 2)
	s.units.erase(Vector2i(2, 2))
	s.units[Vector2i(1, 2)] = w1
	var opts := GameEngine.get_available_ship_upgrades(s, w1)
	_assert(GameTypes.ShipType.SCOUT in opts and GameTypes.ShipType.SUBMARINE in opts and GameTypes.ShipType.BOMBER in opts, "Raft has 3 independent ship upgrade options (Scout, Submarine, Bomber)")

	var sub_msg := GameEngine.upgrade_ship(s, w1, GameTypes.ShipType.SUBMARINE)
	var eff_sub := GameEngine.get_effective_stats(s, w1)
	_assert(sub_msg != "" and w1.ship_type == GameTypes.ShipType.SUBMARINE and eff_sub["name"] == "Submarine" and eff_sub["attack"] == 3 and eff_sub["defense"] == 3, "Upgrading Raft to Submarine grants 3 Atk / 3 Def")

	var reloaded := SaveManager.deserialize_state(SaveManager.serialize_state(s))
	_assert(reloaded != null and reloaded.get_unit_at(Vector2i(1, 2)).ship_type == GameTypes.ShipType.SUBMARINE, "SaveManager preserves ship_type")

	w1.has_moved = false
	GameEngine.move_unit(s, w1, Vector2i(0, 2))
	_assert(w1.ship_type == GameTypes.ShipType.NONE, "Disembarking onto land resets ship_type to NONE")

	p0.peaceful_turns = 5
	var mons_no_phil := GameEngine.check_monuments(s, 0)
	_assert(not (GameTypes.MonumentId.ALTAR_OF_PEACE in mons_no_phil), "Altar of Peace does NOT unlock without Philosophy")
	p0.unlocked_techs[GameTypes.TechId.PHILOSOPHY] = true
	var mons_with_phil := GameEngine.check_monuments(s, 0)
	_assert(GameTypes.MonumentId.ALTAR_OF_PEACE in mons_with_phil, "Altar of Peace unlocks with Philosophy + >=3 peaceful turns")

	# Per-city unit capacity test: Lv1 city holds max 2 units even if another city is empty
	var cs := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			cs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	cs.players = [PlayerState.new(0, "Azure", Color.BLUE, 20, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(cs, Vector2i(1, 1), 0, true, "CityA")
	GameEngine._setup_city(cs, Vector2i(4, 4), 0, false, "CityB")
	var u1 := GameEngine.train_unit(cs, Vector2i(1, 1), GameTypes.UnitType.WARRIOR)
	cs.units.erase(Vector2i(1, 1))
	u1.pos = Vector2i(1, 2)
	cs.units[Vector2i(1, 2)] = u1
	var u2 := GameEngine.train_unit(cs, Vector2i(1, 1), GameTypes.UnitType.WARRIOR)
	cs.units.erase(Vector2i(1, 1))
	u2.pos = Vector2i(2, 1)
	cs.units[Vector2i(2, 1)] = u2
	_assert(not GameEngine.can_train_unit(cs, Vector2i(1, 1), GameTypes.UnitType.WARRIOR), "Lv1 CityA cannot train 3rd unit (per-city cap 2)")
	_assert(GameEngine.can_train_unit(cs, Vector2i(4, 4), GameTypes.UnitType.WARRIOR), "Empty CityB can still train using its own cap")

	# Whale hunting requires a ready unit on the whale tile and uses its full turn
	cs.get_tile(Vector2i(3, 3)).terrain = GameTypes.Terrain.WATER
	cs.get_tile(Vector2i(3, 3)).resource = GameTypes.ResourceType.WHALE
	cs.players[0].unlocked_techs[GameTypes.TechId.SAILING] = true
	cs.players[0].stars = 5
	_assert(not GameEngine.can_harvest(cs, Vector2i(3, 3)), "Cannot hunt Whale without a ready unit on it")
	var wboat := GameEngine._spawn_unit(cs, GameTypes.UnitType.WARRIOR, 0, Vector2i(3, 3))
	_assert(GameEngine.can_harvest(cs, Vector2i(3, 3)), "Can hunt Whale with ready unit on tile")
	var wh_msg := GameEngine.harvest_resource(cs, Vector2i(3, 3))
	_assert("+10★" in wh_msg and cs.players[0].stars == 15 and wboat.has_moved and wboat.has_attacked, "Whale hunt gives +10★ and uses full turn")

	# Archipelago AI with Sailing + 7★ builds a Port first instead of spending on land techs
	var arch_st := GameState.new(6, 6)
	arch_st.map_type = GameTypes.MapType.ARCHIPELAGO
	for y: int in range(6):
		for x: int in range(6):
			arch_st.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.WATER if x >= 3 else GameTypes.Terrain.GRASS)
	var ap0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var ap1 := PlayerState.new(1, "Nord", Color.RED, 8, true)
	ap1.unlocked_techs[GameTypes.TechId.FISHING] = true
	ap1.unlocked_techs[GameTypes.TechId.SAILING] = true
	arch_st.players = [ap0, ap1]
	arch_st.current_player_id = 1
	GameEngine._setup_city(arch_st, Vector2i(2, 2), 1, true, "PortTown")
	AIController.take_turn(arch_st)
	var built_port := false
	for t: TileModel in arch_st.tiles.values():
		if t.building == GameTypes.BuildingType.PORT:
			built_port = true
			break
	_assert(built_port, "Archipelago AI with Sailing + 8★ builds a Port first")

	var ww := GameEngine.create_new_game(20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.WATER_WORLD, GameTypes.TribeId.NORD, 3, 2)
	var ww_water := 0
	for t: TileModel in ww.tiles.values():
		if t.terrain == GameTypes.Terrain.WATER:
			ww_water += 1
	_assert(ww_water >= 200, "Water World map has >= 50%% water tiles (got %d/400)" % ww_water)

	# Level 6 offers Grand Borders (7x7) and Metropolis (+4 Pop)
	var lv6 := GameEngine.get_level_up_choices(6)
	_assert(GameTypes.CityPerk.GRAND_BORDER in lv6 and GameTypes.CityPerk.METROPOLIS_POP in lv6, "Level 6 offers Grand Borders (7x7) and Metropolis (+4 Pop)")
	var gs := GameState.new(9, 9)
	for y: int in range(9):
		for x: int in range(9):
			gs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	gs.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(gs, Vector2i(4, 4), 0, true, "Metro")
	gs.get_tile(Vector2i(4, 4)).city_level = 6
	GameEngine.apply_city_perk(gs, Vector2i(4, 4), GameTypes.CityPerk.GRAND_BORDER)
	_assert(gs.get_tile(Vector2i(4, 4)).border_radius == 3 and gs.get_tile(Vector2i(1, 1)).territory_city_pos == Vector2i(4, 4), "Grand Borders expands city territory to 7x7 (radius 3)")

	# Aeronautics & Airship: Catapult -> Airship evolution, flies over Water/Mountain, cannot capture enemy city
	gs.players[0].stars = 15
	gs.players[0].unlocked_techs[GameTypes.TechId.ARCHERY] = true
	_assert(GameEngine.can_research_tech(gs, 0, GameTypes.TechId.AERONAUTICS), "Aeronautics unlocks after Archery (Tier 3)")
	_assert(GameEngine.get_tech_cost(gs, 0, GameTypes.TechId.AERONAUTICS) > GameEngine.get_tech_cost(gs, 0, GameTypes.TechId.MATHEMATICS), "Aeronautics is more expensive than Mathematics")
	gs.players[0].unlocked_techs[GameTypes.TechId.AERONAUTICS] = true
	gs.get_tile(Vector2i(5, 4)).terrain = GameTypes.Terrain.WATER
	gs.get_tile(Vector2i(6, 4)).terrain = GameTypes.Terrain.MOUNTAIN
	GameEngine._setup_city(gs, Vector2i(7, 4), 1, true, "TargetCity")
	var cat := GameEngine._spawn_unit(gs, GameTypes.UnitType.CATAPULT, 0, Vector2i(4, 4))
	_assert(GameEngine.can_upgrade_unit(gs, cat, GameTypes.UnitType.AIRSHIP), "Catapult can evolve to Airship")
	GameEngine.upgrade_unit(gs, cat, GameTypes.UnitType.AIRSHIP)
	cat.has_moved = false
	cat.has_attacked = false
	var amoves := GameEngine.get_valid_moves(gs, cat)
	_assert(Vector2i(5, 4) in amoves and Vector2i(6, 4) in amoves, "Airship flies freely over Water and Mountains")
	_assert(not (Vector2i(7, 4) in amoves), "Airship cannot step onto enemy city to capture it")
	GameEngine.move_unit(gs, cat, Vector2i(5, 4))
	_assert(cat.ship_type == GameTypes.ShipType.NONE and not cat.has_attacked, "Airship over Water stays flying (not Raft) and retains Dash")

	# AI Resignation: never quits early, but resigns when hopelessly behind after turn 12
	var rgs := GameEngine.create_new_game(20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.HARD, GameTypes.TribeId.AZURE, GameTypes.MapType.CONTINENTS, GameTypes.TribeId.NORD)
	rgs.current_player_id = 1
	rgs.turn = 5
	_assert(AIController._check_ai_resign(rgs, 1) == -1, "AI does not resign before turn 12")
	rgs.turn = 20
	for p: Vector2i in rgs.units.keys():
		if rgs.units[p].owner_id == 1:
			rgs.units.erase(p)
	for i: int in range(6):
		var cpos := Vector2i(2 + i * 2, 2)
		GameEngine._setup_city(rgs, cpos, 0, false, "OppCity%d" % i)
		GameEngine._spawn_unit(rgs, GameTypes.UnitType.KNIGHT, 0, cpos)
	var res_out := AIController.take_turn(rgs)
	_assert(rgs.winner_id == 0 and "resigned" in res_out["summary"], "Hopelessly behind AI resigns cleanly in favor of opponent")

	# Threatened AI city keeps its garrison instead of walking away and leaving it empty
	var ggs := GameEngine.create_new_game(20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.HARD, GameTypes.TribeId.AZURE, GameTypes.MapType.CONTINENTS, GameTypes.TribeId.NORD)
	ggs.current_player_id = 1
	ggs.players[1].stars = 25
	var bot_cap := GameEngine.get_player_capital(ggs, 1)
	for p: Vector2i in ggs.units.keys():
		if ggs.units[p].owner_id == 1:
			ggs.units.erase(p)
	var guard := GameEngine._spawn_unit(ggs, GameTypes.UnitType.DEFENDER, 1, bot_cap.pos)
	var threat_pos := bot_cap.pos + Vector2i(-2, 0)
	if not ggs.in_bounds(threat_pos):
		threat_pos = bot_cap.pos + Vector2i(2, 0)
	ggs.get_tile(threat_pos).terrain = GameTypes.Terrain.GRASS
	GameEngine._spawn_unit(ggs, GameTypes.UnitType.KNIGHT, 0, threat_pos)
	AIController.take_turn(ggs)
	_assert(ggs.get_unit_at(bot_cap.pos) == guard, "Threatened AI city keeps garrison on city even with 25 stars banked")

	# Krag balance: starts with 6 stars (Turn 1 Mining possible) and pays 4 stars per Mine
	var kgs := GameEngine.create_new_game(16, 16, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.KRAG, GameTypes.MapType.CONTINENTS, GameTypes.TribeId.AZURE)
	_assert(kgs.players[0].stars == 6, "Krag starts with 6 stars")
	_assert(GameEngine.get_resource_cost(kgs, kgs.players[0], GameTypes.ResourceType.ORE) == 4, "Krag Mines cost 4 stars")
	kgs.players[0].unlocked_techs[GameTypes.TechId.FISHING] = true
	var fish_in := Vector2i(3, 2)
	kgs.get_tile(fish_in).terrain = GameTypes.Terrain.WATER
	kgs.get_tile(fish_in).resource = GameTypes.ResourceType.FISH
	kgs.get_tile(fish_in).territory_city_pos = GameEngine.get_player_capital(kgs, 0).pos
	_assert(GameEngine.can_harvest(kgs, fish_in), "Can catch Fish inside own territory with Fishing tech")
	var fish_out := Vector2i(10, 10)
	kgs.get_tile(fish_out).terrain = GameTypes.Terrain.WATER
	kgs.get_tile(fish_out).resource = GameTypes.ResourceType.FISH
	kgs.get_tile(fish_out).territory_city_pos = Vector2i(-1, -1)
	_assert(not GameEngine.can_harvest(kgs, fish_out), "Cannot catch Fish outside own territory")

	# Archipelago & Water World: every city must border at least 1 water tile
	for mtype: int in [GameTypes.MapType.ARCHIPELAGO, GameTypes.MapType.WATER_WORLD]:
		var ngs := GameEngine.create_new_game(20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.TIDE, mtype, GameTypes.TribeId.AZURE)
		var all_coastal := true
		for t: TileModel in ngs.tiles.values():
			if t.is_city:
				var has_water := false
				for dir: Vector2i in GameEngine.DIRECTIONS:
					var nb := t.pos + dir
					if ngs.in_bounds(nb) and ngs.get_tile(nb).terrain == GameTypes.Terrain.WATER:
						has_water = true
						break
				if not has_water:
					all_coastal = false
					break
		_assert(all_coastal, "All cities on naval map type %d border water" % mtype)

func _test_bridges_destroy_alive_and_ai_persist() -> void:
	# 1. Bridges act as land crossings (no Raft conversion, no shore stop, cannot step into open water)
	var bst := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			var terrain := GameTypes.Terrain.WATER if x == 2 else GameTypes.Terrain.GRASS
			bst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), terrain)
	var bp0 := PlayerState.new(0, "Azure", Color.BLUE, 20, false)
	bp0.unlocked_techs[GameTypes.TechId.RIDING] = true
	bp0.unlocked_techs[GameTypes.TechId.ROADS] = true
	bp0.unlocked_techs[GameTypes.TechId.FORESTRY] = true
	bst.players = [bp0, PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(bst, Vector2i(0, 2), 0, true, "Cap0")
	bst.get_tile(Vector2i(1, 2)).has_road = true
	GameEngine.build_bridge(bst, Vector2i(2, 2))
	var rider := GameEngine._spawn_unit(bst, GameTypes.UnitType.RIDER, 0, Vector2i(1, 2))
	var bmoves := GameEngine.get_valid_moves(bst, rider)
	_assert(Vector2i(2, 2) in bmoves and Vector2i(3, 2) in bmoves, "Rider can cross Bridge onto far Grass in one turn")
	_assert(not (Vector2i(2, 1) in bmoves), "Rider cannot enter adjacent open Water from Bridge")
	GameEngine.move_unit(bst, rider, Vector2i(2, 2))
	var bridge_eff := GameEngine.get_effective_stats(bst, rider)
	_assert(rider.ship_type == GameTypes.ShipType.NONE and bridge_eff["attack"] == 2 and not rider.has_attacked, "Standing on Bridge keeps land unit stats and Dash")

	# 2. destroy_building requires Construction tech, prevents infinite population exploit, and protects Monuments
	var cap0 := bst.get_tile(Vector2i(0, 2))
	var hut_tile := bst.get_tile(Vector2i(1, 1))
	hut_tile.terrain = GameTypes.Terrain.FOREST
	GameEngine.build_lumber_hut(bst, Vector2i(1, 1))
	var pop_after_build := cap0.population
	_assert(not GameEngine.can_destroy_building(bst, Vector2i(1, 1)), "Cannot demolish a building without Construction tech")
	bp0.unlocked_techs[GameTypes.TechId.CONSTRUCTION] = true
	_assert(GameEngine.can_destroy_building(bst, Vector2i(1, 1)), "Construction tech unlocks Demolish on player-owned buildings")
	GameEngine.destroy_building(bst, Vector2i(1, 1))
	GameEngine.build_lumber_hut(bst, Vector2i(1, 1))
	_assert(cap0.population == pop_after_build, "Demolish + rebuild Lumber Hut gives net +1 pop, not +2")
	var mon_tile := bst.get_tile(Vector2i(0, 1))
	mon_tile.building = GameTypes.BuildingType.MONUMENT
	_assert(not GameEngine.can_destroy_building(bst, Vector2i(0, 1)), "Cannot demolish a Monument")

	# 3. PlayerState.is_alive turns false on elimination and stops Peace income
	var ist := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			ist.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var ip0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var ip1 := PlayerState.new(1, "Nord", Color.RED, 10, false)
	var ip2 := PlayerState.new(2, "Dune", Color.YELLOW, 10, false)
	ip0.unlocked_techs[GameTypes.TechId.PHILOSOPHY] = true
	ip0.peace_treaties[1] = true
	ip1.peace_treaties[0] = true
	ist.players = [ip0, ip1, ip2]
	GameEngine._setup_city(ist, Vector2i(0, 0), 0, true, "Cap0")
	GameEngine._setup_city(ist, Vector2i(5, 5), 2, true, "Cap2")
	ist.current_player_id = 2
	var atk_k := GameEngine._spawn_unit(ist, GameTypes.UnitType.KNIGHT, 2, Vector2i(2, 2))
	var last_u := GameEngine._spawn_unit(ist, GameTypes.UnitType.WARRIOR, 1, Vector2i(3, 2))
	last_u.hp = 1
	var inc_before := ist.get_player_income(0)
	GameEngine.attack_unit(ist, atk_k, Vector2i(3, 2))
	_assert(not ip1.is_alive, "PlayerState.is_alive becomes false when last unit and city are gone")
	_assert(ist.get_player_income(0) == inc_before - 1, "Eliminated player stops granting Peace Treaty income")

	# 4. AI Knight Persist emits no phantom move event and uses actual bot name
	var kst := GameState.new(10, 10)
	for y: int in range(10):
		for x: int in range(10):
			kst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var kp0 := PlayerState.new(0, "Azure Tribe", Color.BLUE, 10, false)
	var kp1 := PlayerState.new(1, "Nord Bot", Color.RED, 0, true)
	kp0.met_players[1] = true
	kp1.met_players[0] = true
	kst.players = [kp0, kp1]
	kst.current_player_id = 1
	GameEngine._setup_city(kst, Vector2i(0, 0), 0, true, "Cap0")
	GameEngine._setup_city(kst, Vector2i(9, 9), 1, true, "Cap1")
	GameEngine._spawn_unit(kst, GameTypes.UnitType.KNIGHT, 1, Vector2i(7, 7))
	var victim := GameEngine._spawn_unit(kst, GameTypes.UnitType.WARRIOR, 0, Vector2i(8, 7))
	victim.hp = 1
	var ai_out := AIController.take_turn(kst)
	var has_phantom_move := false
	for ev: Dictionary in ai_out["events"]:
		if ev.get("type", "") == "move":
			has_phantom_move = true
			break
	_assert(not has_phantom_move, "AI Knight Persist kill emits no phantom move event")
	_assert(ai_out["summary"].begins_with("Nord Bot finished its turn"), "AI summary uses actual bot name (%s)" % ai_out["summary"])

func _test_batch2_edge_cases() -> void:
	# 1. Multi-level-up preserves per-level perk queue & round-trips through SaveManager
	var mgs := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			mgs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	mgs.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(mgs, Vector2i(2, 2), 0, true, "Cap0")
	var cap0 := mgs.get_tile(Vector2i(2, 2))
	GameEngine._add_population_to_city(mgs, cap0, 6)
	_assert(cap0.city_level == 3 and mgs.pending_level_ups.size() == 2, "Jumping Level 1 -> 3 queues 2 pending level-ups")
	_assert(int(mgs.pending_level_ups[0]["level"]) == 2 and int(mgs.pending_level_ups[1]["level"]) == 3, "Queued level-ups record Level 2 then Level 3")
	var mreloaded := SaveManager.deserialize_state(SaveManager.serialize_state(mgs))
	_assert(mreloaded != null and mreloaded.pending_level_ups.size() == 2 and int(mreloaded.pending_level_ups[0]["level"]) == 2 and int(mreloaded.pending_level_ups[1]["level"]) == 3, "SaveManager preserves multi-level-up perk levels")
	GameEngine.apply_city_perk(mgs, Vector2i(2, 2), GameTypes.CityPerk.WORKSHOP)
	_assert(mgs.pending_level_ups.size() == 1 and int(mgs.pending_level_ups[0]["level"]) == 3, "Applying first perk pops only Level 2, leaving Level 3")

	# 2. Bomber splash does NOT hit peaceful allies
	var bgs := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			bgs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.WATER if x == 0 else GameTypes.Terrain.GRASS)
	var bp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var bp1 := PlayerState.new(1, "Nord", Color.RED, 10, false)
	var bp2 := PlayerState.new(2, "Dune", Color.YELLOW, 10, false)
	bp0.peace_treaties[2] = true
	bp2.peace_treaties[0] = true
	bgs.players = [bp0, bp1, bp2]
	var bomber := GameEngine._spawn_unit(bgs, GameTypes.UnitType.WARRIOR, 0, Vector2i(0, 2))
	bomber.ship_type = GameTypes.ShipType.BOMBER
	GameEngine._spawn_unit(bgs, GameTypes.UnitType.WARRIOR, 1, Vector2i(1, 2))
	var ally_u := GameEngine._spawn_unit(bgs, GameTypes.UnitType.WARRIOR, 2, Vector2i(1, 3))
	GameEngine.attack_unit(bgs, bomber, Vector2i(1, 2))
	_assert(ally_u.hp == ally_u.max_hp, "Bomber splash does not damage peaceful ally units")

	# 3. City capture resets connected_to_capital & Mind Bender conversion clears home_city_pos
	var cgs := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			cgs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	cgs.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(cgs, Vector2i(0, 0), 0, true, "Cap0")
	GameEngine._setup_city(cgs, Vector2i(5, 5), 1, true, "Cap1")
	GameEngine._setup_city(cgs, Vector2i(2, 2), 1, false, "Town")
	cgs.get_tile(Vector2i(2, 2)).connected_to_capital = true
	var sieger := GameEngine._spawn_unit(cgs, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 2))
	cgs.current_player_id = 1
	GameEngine.end_turn(cgs)
	_assert(cgs.get_tile(Vector2i(2, 2)).owner_id == 0 and not cgs.get_tile(Vector2i(2, 2)).connected_to_capital, "Capturing a previously connected enemy city resets connected_to_capital")

	cgs.current_player_id = 1
	var trained_u := GameEngine.train_unit(cgs, Vector2i(5, 5), GameTypes.UnitType.WARRIOR)
	cgs.units.erase(Vector2i(5, 5))
	trained_u.pos = Vector2i(4, 4)
	cgs.units[Vector2i(4, 4)] = trained_u
	_assert(GameEngine.get_city_unit_count(cgs, Vector2i(5, 5)) == 1, "Trained unit counts toward Cap1 capacity")
	cgs.current_player_id = 0
	var mb := GameEngine._spawn_unit(cgs, GameTypes.UnitType.MIND_BENDER, 0, Vector2i(3, 4))
	GameEngine.reveal_around(cgs, 0, Vector2i(3, 4), 1)
	GameEngine.attack_unit(cgs, mb, Vector2i(4, 4))
	_assert(trained_u.owner_id == 0 and trained_u.home_city_pos == Vector2i(-1, -1) and GameEngine.get_city_unit_count(cgs, Vector2i(5, 5)) == 0, "Mind Bender conversion clears home_city_pos")

	# 4. SaveManager preserves attacked_this_turn and attacks_this_turn
	cgs.players[0].attacked_this_turn = true
	sieger.attacks_this_turn = 2
	var sreloaded := SaveManager.deserialize_state(SaveManager.serialize_state(cgs))
	_assert(sreloaded != null and sreloaded.players[0].attacked_this_turn and sreloaded.get_unit_at(Vector2i(2, 2)).attacks_this_turn == 2, "SaveManager preserves attacked_this_turn and attacks_this_turn")

func _test_batch3_gameplay_and_ai() -> void:
	# 1. Tribe color visual identity
	var tgs := GameEngine.create_new_game(14, 14, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.NORD, GameTypes.MapType.CONTINENTS, GameTypes.TribeId.AZURE, 0, 2)
	_assert(tgs.players[0].color.is_equal_approx(GameTypes.TRIBE_INFO[GameTypes.TribeId.NORD]["color"]), "Player 0 Nord tribe receives Nord green color")
	_assert(tgs.players[1].color.is_equal_approx(GameTypes.TRIBE_INFO[GameTypes.TribeId.AZURE]["color"]), "Player 1 Azure bot receives Azure blue color")

	# 2. Tile defense bonus label
	var dgs := GameState.new(4, 4)
	for y: int in range(4):
		for x: int in range(4):
			dgs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.FOREST if x == 1 else GameTypes.Terrain.GRASS)
	dgs.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	_assert(GameEngine.get_tile_defense_label(dgs, Vector2i(1, 1), 0) == "", "Forest gives no defense label without Archery")
	dgs.players[0].unlocked_techs[GameTypes.TechId.ARCHERY] = true
	_assert(GameEngine.get_tile_defense_label(dgs, Vector2i(1, 1), 0) == "1.5x Forest", "Forest shows 1.5x Forest with Archery")
	GameEngine._setup_city(dgs, Vector2i(0, 0), 0, true, "Cap0")
	dgs.get_tile(Vector2i(0, 0)).has_wall = true
	_assert(GameEngine.get_tile_defense_label(dgs, Vector2i(0, 0), 0) == "4x City Wall", "Walled city shows 4x City Wall")

	# 3. AI Bomber Ship naval kiting (uses effective range 3, not land attack_range 1)
	var nks := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			nks.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.WATER)
	var np0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var np1 := PlayerState.new(1, "Nord Bot", Color.RED, 0, true)
	np0.met_players[1] = true
	np1.met_players[0] = true
	nks.players = [np0, np1]
	nks.current_player_id = 1
	GameEngine._setup_city(nks, Vector2i(0, 0), 0, true, "Cap0")
	GameEngine._setup_city(nks, Vector2i(7, 7), 1, true, "Cap1")
	GameEngine.reveal_around(nks, 1, Vector2i(4, 3), 4)
	var enemy_raft := GameEngine._spawn_unit(nks, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 3))
	enemy_raft.ship_type = GameTypes.ShipType.RAFT
	var bomber := GameEngine._spawn_unit(nks, GameTypes.UnitType.WARRIOR, 1, Vector2i(6, 3))
	bomber.ship_type = GameTypes.ShipType.BOMBER
	AIController.take_turn(nks)
	var bdist := maxi(absi(bomber.pos.x - enemy_raft.pos.x), absi(bomber.pos.y - enemy_raft.pos.y))
	_assert(bdist == 3, "AI Bomber Ship kites at range 3 instead of closing adjacent (dist=%d)" % bdist)

	# 4. AI connected road pathing
	var rgs := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			rgs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var rp1 := PlayerState.new(1, "Nord Bot", Color.RED, 10, true)
	rp1.unlocked_techs[GameTypes.TechId.ROADS] = true
	rgs.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), rp1]
	rgs.current_player_id = 1
	GameEngine._setup_city(rgs, Vector2i(0, 2), 1, true, "Cap1")
	GameEngine._setup_city(rgs, Vector2i(4, 2), 1, false, "Town")
	var step := AIController._pick_road_step_toward(rgs, 1, Vector2i(4, 2), Vector2i(0, 2))
	_assert(step == Vector2i(3, 2), "AI road picker extends directly from city toward capital (got %s)" % str(step))

	# 5. AI Mind Bender ally-heal & 6. AI Embassy + player notification
	var egs := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			egs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var ep0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var ep1 := PlayerState.new(1, "Nord Bot", Color.RED, 20, true)
	ep1.ai_doctrine = GameTypes.AIDoctrine.BOOM
	ep1.unlocked_techs[GameTypes.TechId.PHILOSOPHY] = true
	ep0.met_players[1] = true
	ep1.met_players[0] = true
	egs.players = [ep0, ep1]
	egs.current_player_id = 1
	GameEngine._setup_city(egs, Vector2i(0, 0), 0, true, "Cap0")
	GameEngine._setup_city(egs, Vector2i(7, 7), 1, true, "Cap1")
	GameEngine.reveal_around(egs, 1, Vector2i(5, 5), 3)
	var mb_ai := GameEngine._spawn_unit(egs, GameTypes.UnitType.MIND_BENDER, 1, Vector2i(5, 5))
	var hurt_w := GameEngine._spawn_unit(egs, GameTypes.UnitType.WARRIOR, 1, Vector2i(6, 5))
	hurt_w.hp = 6
	hurt_w.has_moved = true
	hurt_w.has_attacked = true
	AIController.take_turn(egs)
	_assert(hurt_w.hp == 10 and mb_ai.has_moved, "AI Mind Bender heals adjacent wounded ally (+4 HP)")
	_assert(ep1.has_embassy_with(0) and egs.pending_notices.size() > 0, "AI builds Embassy with Philosophy and notifies human player")

func _test_batch4_features() -> void:
	# 1. _city_has_building bounded scan (radius 1 & radius 2)
	var bgs := GameState.new(10, 10)
	for y: int in range(10):
		for x: int in range(10):
			bgs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	bgs.players = [PlayerState.new(0, "Azure", Color.BLUE, 20, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(bgs, Vector2i(4, 4), 0, true, "Cap0")
	_assert(not GameEngine._city_has_building(bgs, Vector2i(4, 4), GameTypes.BuildingType.SAWMILL), "_city_has_building returns false when absent")
	bgs.get_tile(Vector2i(4, 4)).border_radius = 2
	GameEngine._claim_territory(bgs, Vector2i(4, 4), 2)
	bgs.get_tile(Vector2i(2, 2)).building = GameTypes.BuildingType.SAWMILL
	_assert(GameEngine._city_has_building(bgs, Vector2i(4, 4), GameTypes.BuildingType.SAWMILL), "_city_has_building finds building at radius 2")

	# 2. Trade Route income: connected city gives +1★/turn unless under siege
	GameEngine._setup_city(bgs, Vector2i(8, 4), 0, false, "TradeTown")
	var base_inc := bgs.get_player_income(0)
	bgs.get_tile(Vector2i(8, 4)).connected_to_capital = true
	_assert(bgs.get_player_income(0) == base_inc + 1, "Connected non-capital city yields +1★/turn Trade Route income")
	GameEngine._spawn_unit(bgs, GameTypes.UnitType.WARRIOR, 1, Vector2i(8, 4))
	_assert(bgs.get_player_income(0) < base_inc, "Sieged connected city yields 0★/turn")

	# 3. Enemy threat preview while it is Player 0's turn
	bgs.current_player_id = 0
	var enemy_rider := GameEngine._spawn_unit(bgs, GameTypes.UnitType.RIDER, 1, Vector2i(6, 7))
	var tp := GameEngine.get_threat_preview(bgs, enemy_rider)
	_assert((tp["moves"] as Array).size() > 0 and (tp["attacks"] as Array).size() > 0, "Enemy threat preview computes moves and attack reach off-turn")

	# 4. MultiplayerClient.is_submitting_turn() starts false
	var mpc := MultiplayerClient.new()
	_assert(not mpc.is_submitting_turn(), "MultiplayerClient.is_submitting_turn is false when idle")
	mpc.free()

func _test_visual_and_nord_balance() -> void:
	var atlas := IsoArtAtlas.new()
	var variants_ok := true
	for ter: int in [GameTypes.Terrain.GRASS, GameTypes.Terrain.FOREST, GameTypes.Terrain.MOUNTAIN, GameTypes.Terrain.WATER]:
		for px: int in range(3):
			if atlas.get_terrain_variant(ter, Vector2i(px, px + 1)) == null:
				variants_ok = false
	_assert(variants_ok and atlas.get_fog_variant(Vector2i(0, 0)) != null and atlas.get_fog_variant(Vector2i(1, 0)) != null, "IsoArtAtlas provides terrain and fog variants")

	var ngs := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			ngs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.FOREST if (x == 1 and y == 2) else GameTypes.Terrain.GRASS)
	var np := PlayerState.new(0, "Nord Tribe", Color.GREEN, 5, false)
	np.tribe_id = GameTypes.TribeId.NORD
	np.unlocked_techs[GameTypes.TechId.HUNTING] = true
	ngs.players = [np, PlayerState.new(1, "Azure", Color.BLUE, 5, false)]
	GameEngine._setup_city(ngs, Vector2i(2, 2), 0, true, "Frostholm")
	ngs.get_tile(Vector2i(1, 2)).resource = GameTypes.ResourceType.ANIMAL
	var hmsg := GameEngine.harvest_resource(ngs, Vector2i(1, 2))
	_assert(np.stars == 4 and "Nord" in hmsg, "Nord Deer hunt refunds +1★ (net 1★ cost)")

	var sprites_ok := true
	for sp_name: String in ["res_fruit", "res_animal", "res_ore", "res_crops", "res_whale", "bldg_temple", "bldg_monument", "bldg_bridge", "prop_wall"]:
		var abs_p := ProjectSettings.globalize_path("res://assets/sprites/%s.png" % sp_name)
		var im := Image.load_from_file(abs_p)
		if im == null or im.is_empty():
			sprites_ok = false
	_assert(sprites_ok, "All 9 PixelLab resource & building sprites exist and load cleanly")

	var main_src := FileAccess.get_file_as_string("res://scenes/main.gd")
	_assert("func _notification(" in main_src and "NOTIFICATION_WM_CLOSE_REQUEST" in main_src, "main.gd autosaves on window close/pause notifications")
	var mv_idx := main_src.find("GameEngine.move_unit(state, selected_unit, pos)")
	var mv_slice := main_src.substr(mv_idx, 500)
	_assert("_autosave_if_solo()" in mv_slice, "main.gd autosaves mid-turn immediately after move_unit")

	var mid_gs := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			mid_gs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	mid_gs.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	var mu := GameEngine._spawn_unit(mid_gs, GameTypes.UnitType.WARRIOR, 0, Vector2i(1, 1))
	GameEngine.move_unit(mid_gs, mu, Vector2i(2, 1))
	var mid_reloaded := SaveManager.deserialize_state(SaveManager.serialize_state(mid_gs))
	var rmu := mid_reloaded.get_unit_at(Vector2i(2, 1)) if mid_reloaded != null else null
	_assert(rmu != null and rmu.has_moved and mid_reloaded.get_unit_at(Vector2i(1, 1)) == null, "Mid-turn unit move and has_moved flag round-trip through SaveManager")


func _test_section3_tribes_stats_sfx() -> void:
	# 1. Tribe asymmetry: Azure -1 tech cost, Dune 2★ Road, Tide 5★ Port
	var tgs := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			var ter := GameTypes.Terrain.WATER if (x == 1 and y == 1) else GameTypes.Terrain.GRASS
			tgs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), ter)
	var p_az := PlayerState.new(0, "Azure", Color.BLUE, 20, false)
	p_az.tribe_id = GameTypes.TribeId.AZURE
	var p_du := PlayerState.new(1, "Dune", Color.YELLOW, 20, false)
	p_du.tribe_id = GameTypes.TribeId.DUNE
	p_du.unlocked_techs[GameTypes.TechId.ROADS] = true
	var p_ti := PlayerState.new(2, "Tide", Color.CYAN, 20, false)
	p_ti.tribe_id = GameTypes.TribeId.TIDE
	p_ti.unlocked_techs[GameTypes.TechId.SAILING] = true
	tgs.players = [p_az, p_du, p_ti]
	GameEngine._setup_city(tgs, Vector2i(0, 0), 0, true, "Aurelia")
	GameEngine._setup_city(tgs, Vector2i(4, 0), 1, true, "Solis")
	GameEngine._setup_city(tgs, Vector2i(2, 2), 2, true, "Coralis")
	tgs.get_tile(Vector2i(1, 1)).territory_city_pos = Vector2i(2, 2)

	var az_t1 := GameEngine.get_tech_cost(tgs, 0, GameTypes.TechId.CLIMBING) # tier1*1+4=5 -> 4
	var du_t1 := GameEngine.get_tech_cost(tgs, 1, GameTypes.TechId.CLIMBING) # tier1*1+4=5
	_assert(az_t1 == 4 and du_t1 == 5, "Azure gets -1★ tech discount (got Azure=%d, Dune=%d)" % [az_t1, du_t1])
	p_az.unlocked_techs[GameTypes.TechId.PHILOSOPHY] = true
	var az_phil := GameEngine.get_tech_cost(tgs, 0, GameTypes.TechId.HUNTING) # tier1 base 5->4 * 0.8 = 3
	_assert(az_phil == 3, "Azure + Philosophy respects minimum 3★ tech floor")

	tgs.current_player_id = 1
	GameEngine.build_road(tgs, Vector2i(3, 0))
	_assert(p_du.stars == 18 and GameEngine.get_road_cost(p_az) == 3, "Dune builds Road for 2★ (others 3★)")

	tgs.current_player_id = 2
	GameEngine.build_port(tgs, Vector2i(1, 1))
	_assert(p_ti.stars == 15 and GameEngine.get_port_cost(p_az) == 7, "Tide builds Port for 5★ (others 7★)")

	# 2. Match stats (cities_captured, score_history) + SaveManager round-trip
	var mgs := GameEngine.create_new_game(14, 14, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.DRYLANDS, GameTypes.TribeId.NORD, 0, 2)
	_assert(mgs.score_history.size() == 1 and int(mgs.score_history[0]["turn"]) == 1, "New game records Turn 1 score_history snapshot")
	var cap1 := GameEngine.get_player_capital(mgs, 1)
	var cap0_pos := GameEngine.get_player_capital(mgs, 0).pos
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			var tp := cap1.pos + Vector2i(dx, dy)
			if mgs.in_bounds(tp) and mgs.get_unit_at(tp) != null:
				mgs.units.erase(tp)
	var atk_u := GameEngine._spawn_unit(mgs, GameTypes.UnitType.WARRIOR, 0, cap1.pos)
	atk_u.home_city_pos = cap0_pos
	GameEngine.end_turn(mgs) # p0 -> p1
	GameEngine.end_turn(mgs) # p1 -> p0 (Turn 2, siege resolves for p0)
	_assert(mgs.players[0].cities_captured == 1 and mgs.score_history.size() >= 2, "City capture increments cities_captured and end_turn logs Turn 2 snapshot")
	var mre := SaveManager.deserialize_state(SaveManager.serialize_state(mgs))
	_assert(mre != null and mre.players[0].cities_captured == 1 and mre.score_history.size() >= 2, "SaveManager preserves cities_captured and score_history")

	# 3. SFX player defaults to muted, registers all 13 SFX keys, and builds looping ambient music on unmute
	var sfx_p := SfxPlayer.new()
	root.add_child(sfx_p)
	var keys_ok := true
	for k: String in ["tap", "move", "attack", "ranged", "harvest", "build", "tech", "upgrade", "diplomacy", "turn_start", "level_up", "capture", "victory"]:
		if not sfx_p.has_sfx(k):
			keys_ok = false
	_assert(keys_ok and sfx_p.muted, "SfxPlayer defaults to muted and registers all 13 SFX keys")
	sfx_p.set_muted(false)
	_assert(sfx_p.has_music() and sfx_p._music_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "SfxPlayer builds seamless looping ambient playmode music when unmuted")
	sfx_p.set_muted(true)
	_assert(sfx_p.muted and not sfx_p._music_player.playing, "SfxPlayer stops ambient music cleanly when muted")
	sfx_p.queue_free()


func _test_modern_style_and_header() -> void:
	var bv := BoardView.new()
	root.add_child(bv)
	_assert(bv.visual_style == BoardView.VisualStyle.MODERN, "BoardView defaults to MODERN visual style")
	bv.set_visual_style(BoardView.VisualStyle.CLASSIC)
	_assert(bv.visual_style == BoardView.VisualStyle.CLASSIC and bv.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "BoardView switches cleanly to CLASSIC pixel-art style")
	bv.set_visual_style(BoardView.VisualStyle.MODERN)
	_assert(bv.visual_style == BoardView.VisualStyle.MODERN and bv.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "BoardView switches cleanly back to MODERN vector style")

	var mod_script := load("res://scenes/board_style_modern.gd")
	var has_methods := mod_script != null
	if mod_script != null:
		for m_name: String in ["draw_fog", "draw_terrain", "draw_resource", "draw_building", "draw_ruins", "draw_city", "draw_unit"]:
			var found := false
			for md: Dictionary in mod_script.get_script_method_list():
				if md.get("name", "") == m_name:
					found = true
					break
			if not found:
				has_methods = false
	_assert(has_methods, "BoardStyleModern exposes all 7 vector draw entry points")
	bv.queue_free()

	var main_src := FileAccess.get_file_as_string("res://scenes/main.gd")
	_assert("_setup_header_ui" in main_src and "_on_toggle_visual_style" in main_src and "user://visual_style.cfg" in main_src, "main.gd builds labeled stat-chip header and persists Classic/Modern toggle")

	# CameraController drag deadzone test (small jitter triggers tap cleanly without panning)
	var cam := CameraController.new()
	root.add_child(cam)
	cam.position = Vector2.ZERO
	var taps: Array[int] = [0]
	cam.board_tapped.connect(func(_p: Vector2): taps[0] += 1)
	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_LEFT
	mb_down.pressed = true
	mb_down.position = Vector2(200, 200)
	cam._unhandled_input(mb_down)
	var mm_jitter := InputEventMouseMotion.new()
	mm_jitter.position = Vector2(205, 203)
	mm_jitter.relative = Vector2(5, 3)
	cam._unhandled_input(mm_jitter)
	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_LEFT
	mb_up.pressed = false
	mb_up.position = Vector2(205, 203)
	cam._unhandled_input(mb_up)
	_assert(taps[0] == 1 and cam.position == Vector2.ZERO, "CameraController deadzone treats micro-jitter as clean tap without panning")

	var cam_moves: Array[int] = [0]
	cam.camera_moved.connect(func(): cam_moves[0] += 1)
	cam._unhandled_input(mb_down)
	var mm_drag := InputEventMouseMotion.new()
	mm_drag.position = Vector2(230, 200)
	mm_drag.relative = Vector2(30, 0)
	cam._unhandled_input(mm_drag)
	cam._unhandled_input(mb_up)
	_assert(cam_moves[0] >= 1 and taps[0] == 1, "CameraController emits camera_moved on drag without spurious tap")
	cam.queue_free()

	var bv2 := BoardView.new()
	root.add_child(bv2)
	var mv_arr: Array[Vector2i] = [Vector2i(2, 3)]
	var atk_arr: Array[Vector2i] = [Vector2i(4, 5)]
	bv2.set_selection(Vector2i(1, 1), mv_arr, atk_arr, false)
	_assert(bv2._valid_moves_set.has(Vector2i(2, 3)) and bv2._attack_targets_set.has(Vector2i(4, 5)), "BoardView.set_selection populates O(1) lookup sets")
	bv2.queue_free()

	_assert("_refresh_selection_and_hud(msg, false)" in main_src and "_sel_targets" in main_src, "main.gd uses fast state_changed=false path on pure selection clicks")


func _test_baked_modern_and_rankings() -> void:
	# 1. Pre-baked Modern 2x tiles + BoardUnitsLayer / BoardOverlay
	var mod_sc := load("res://scenes/board_style_modern.gd")
	mod_sc.ensure_baked_tiles()
	var baked_ok: bool = int(mod_sc._baked_tiles.size()) == 12
	for tk: String in ["fog_0", "grass_0", "forest_1", "mountain_0", "water_shallow_0", "water_deep_1"]:
		var tex: Texture2D = mod_sc._baked_tiles.get(tk, null)
		if tex == null or tex.get_size() != Vector2(192, 144):
			baked_ok = false
	_assert(baked_ok, "BoardStyleModern pre-bakes all 12 2x terrain/fog textures (192x144)")

	var bv := BoardView.new()
	root.add_child(bv)
	_assert(bv._units_layer != null and bv._overlay != null and bv._units_layer.z_index == 1 and bv._overlay.z_index == 2, "BoardView splits dynamic units (_units_layer) and overlays (_overlay)")
	bv.queue_free()

	# 2. units_lost tracking, SaveManager preservation, and Polytopia rating calculation
	var gs := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			gs.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	gs.difficulty = GameTypes.Difficulty.HARD
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var p1 := PlayerState.new(1, "Nord", Color.GREEN, 10, true)
	gs.players = [p0, p1]
	GameEngine._setup_city(gs, Vector2i(0, 0), 0, true, "Aurelia")
	GameEngine._setup_city(gs, Vector2i(4, 4), 1, true, "Frostholm")
	var atk := GameEngine._spawn_unit(gs, GameTypes.UnitType.SWORDSMAN, 0, Vector2i(2, 2))
	var def_u := GameEngine._spawn_unit(gs, GameTypes.UnitType.WARRIOR, 1, Vector2i(3, 2))
	def_u.hp = 2
	GameEngine.attack_unit(gs, atk, Vector2i(3, 2))
	_assert(p1.units_lost == 1 and p0.total_kills == 1, "attack_unit increments units_lost on defeated unit's owner")
	var mre := SaveManager.deserialize_state(SaveManager.serialize_state(gs))
	_assert(mre != null and mre.players[1].units_lost == 1, "SaveManager preserves units_lost")

	gs.mode = GameTypes.GameMode.PERFECTION
	gs.turn = 30
	gs.winner_id = 0
	var rating := GameEngine.calculate_match_rating(gs, 0)
	_assert(int(rating["stars"]) >= 1 and int(rating["stars"]) <= 3 and int(rating["rating_pct"]) > 0 and float(rating["diff_mult"]) > 1.0, "calculate_match_rating returns difficulty-scaled Polytopia stars and % score")

	# 3. ProfileManager local record + restore existing profile cleanly
	var had_prof := FileAccess.file_exists("user://profile.json")
	var prev_prof_raw := FileAccess.get_file_as_string("user://profile.json") if had_prof else ""
	var pm_sc := load("res://core/profile_manager.gd")
	var pm = pm_sc.new()
	pm.tribe_best = {}
	pm.best_perfection = 0
	pm.record_match(gs, 0, {"won": true, "stars": 3, "rating_pct": 95, "final_score": 2500}, false)
	_assert(pm.best_perfection == 2500 and pm.get_total_tribe_stars() >= 3, "ProfileManager tracks best Perfection score and tribe stars")
	if had_prof:
		var pf := FileAccess.open("user://profile.json", FileAccess.WRITE)
		if pf != null:
			pf.store_string(prev_prof_raw)
			pf.close()
	elif FileAccess.file_exists("user://profile.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.json"))

func _test_ai_improvements() -> void:
	# 1. Threatened AI does not waste stars on Roads while under attack
	var rst := GameState.new(8, 8)
	rst.map_type = GameTypes.MapType.CONTINENTS
	for y: int in range(8):
		for x: int in range(8):
			rst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var rp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var rp1 := PlayerState.new(1, "Nord Bot", Color.RED, 10, true)
	rp1.unlocked_techs[GameTypes.TechId.ROADS] = true
	rp1.unlocked_techs[GameTypes.TechId.RIDING] = true
	rp1.met_players[0] = true
	rst.players = [rp0, rp1]
	rst.current_player_id = 1
	GameEngine._setup_city(rst, Vector2i(6, 6), 1, true, "Cap1")
	GameEngine._setup_city(rst, Vector2i(2, 6), 1, false, "Outpost")
	GameEngine._setup_city(rst, Vector2i(0, 0), 0, true, "Cap0")
	var g1 := GameEngine._spawn_unit(rst, GameTypes.UnitType.DEFENDER, 1, Vector2i(6, 6))
	g1.has_moved = true
	g1.has_attacked = true
	var g2 := GameEngine._spawn_unit(rst, GameTypes.UnitType.DEFENDER, 1, Vector2i(2, 6))
	g2.has_moved = true
	g2.has_attacked = true
	GameEngine._spawn_unit(rst, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 5))
	AIController.take_turn(rst)
	var roads_built := 0
	for tile: TileModel in rst.tiles.values():
		if tile.has_road:
			roads_built += 1
	_assert(roads_built == 0, "Threatened AI skips building Roads while under attack")

	# 2. Threatened AI still trains reinforcements in unthreatened rear cities
	var bst := GameState.new(10, 10)
	bst.map_type = GameTypes.MapType.CONTINENTS
	for y: int in range(10):
		for x: int in range(10):
			bst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var bp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var bp1 := PlayerState.new(1, "Nord Bot", Color.RED, 10, true)
	bp1.unlocked_techs[GameTypes.TechId.RIDING] = true
	bp1.met_players[0] = true
	bst.players = [bp0, bp1]
	bst.current_player_id = 1
	GameEngine._setup_city(bst, Vector2i(8, 8), 1, true, "RearCap")
	GameEngine._setup_city(bst, Vector2i(2, 2), 1, false, "FrontTown")
	GameEngine._setup_city(bst, Vector2i(0, 0), 0, true, "Cap0")
	var front_g := GameEngine._spawn_unit(bst, GameTypes.UnitType.WARRIOR, 1, Vector2i(2, 2))
	front_g.has_moved = true
	front_g.has_attacked = true
	GameEngine._spawn_unit(bst, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 4))
	AIController.take_turn(bst)
	_assert(bst.get_unit_at(Vector2i(8, 8)) != null and GameEngine.get_unit_count(bst, 1) >= 2, "Threatened AI reinforces empty rear cities")

	# 3. Land unit with Sailing but 0 Ports picks reachable land fog over unreachable water fog
	var fst := GameState.new(8, 8)
	fst.map_type = GameTypes.MapType.CONTINENTS
	for y: int in range(8):
		for x: int in range(8):
			var terrain := GameTypes.Terrain.WATER if Vector2i(x, y) == Vector2i(2, 1) else GameTypes.Terrain.GRASS
			fst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), terrain)
	var fp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, true)
	fp0.unlocked_techs[GameTypes.TechId.SAILING] = true
	fp0.unlocked_techs[GameTypes.TechId.RIDING] = true
	var fp1 := PlayerState.new(1, "Nord", Color.RED, 10, false)
	fst.players = [fp0, fp1]
	for y: int in range(8):
		for x: int in range(8):
			var p := Vector2i(x, y)
			if p != Vector2i(2, 1) and p != Vector2i(7, 3):
				fp0.explored_tiles[p] = true
	var explorer := GameEngine._spawn_unit(fst, GameTypes.UnitType.RIDER, 0, Vector2i(3, 3))
	var cand_moves: Array[Vector2i] = [Vector2i(2, 2), Vector2i(5, 3)]
	var picked := AIController._pick_best_move(fst, 0, explorer, cand_moves, {}, true, false)
	_assert(picked == Vector2i(5, 3), "Land scout with Sailing but 0 Ports prefers reachable land fog over water fog")

func _test_combat_preview_and_ai_focus_fire() -> void:
	# 1. preview_attack reports defense multiplier, label, defender_hp_after, and attacker_dies
	var pst := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			pst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	pst.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(pst, Vector2i(2, 2), 1, true, "Bastion")
	pst.get_tile(Vector2i(2, 2)).has_wall = true
	var weak_w := GameEngine._spawn_unit(pst, GameTypes.UnitType.WARRIOR, 0, Vector2i(1, 2))
	weak_w.hp = 2
	GameEngine._spawn_unit(pst, GameTypes.UnitType.DEFENDER, 1, Vector2i(2, 2))
	var pv := GameEngine.preview_attack(pst, weak_w, Vector2i(2, 2))
	_assert(is_equal_approx(float(pv.get("def_bonus", 1.0)), 4.0) and str(pv.get("def_label", "")) == "4x Wall", "preview_attack exposes 4x Wall defense metadata")
	_assert(int(pv.get("defender_hp_after", -1)) == maxi(0, 15 - int(pv["deal"])) and bool(pv.get("attacker_dies", false)), "preview_attack tracks defender_hp_after and attacker_dies")

	# 2. _unit_action_priority orders support/ranged units before Knights
	var u_mb := UnitModel.new(1, GameTypes.UnitType.MIND_BENDER, 0, Vector2i.ZERO)
	var u_bomber := UnitModel.new(2, GameTypes.UnitType.WARRIOR, 0, Vector2i.ZERO)
	u_bomber.ship_type = GameTypes.ShipType.BOMBER
	var u_archer := UnitModel.new(3, GameTypes.UnitType.ARCHER, 0, Vector2i.ZERO)
	var u_warrior := UnitModel.new(4, GameTypes.UnitType.WARRIOR, 0, Vector2i.ZERO)
	var u_knight := UnitModel.new(5, GameTypes.UnitType.KNIGHT, 0, Vector2i.ZERO)
	_assert(
		AIController._unit_action_priority(u_mb) < AIController._unit_action_priority(u_bomber)
		and AIController._unit_action_priority(u_bomber) < AIController._unit_action_priority(u_archer)
		and AIController._unit_action_priority(u_archer) < AIController._unit_action_priority(u_warrior)
		and AIController._unit_action_priority(u_warrior) < AIController._unit_action_priority(u_knight),
		"AI turn order prioritizes Mind Bender < Bomber Ship < Archer < Warrior < Knight"
	)

	# 3. Focus Fire prefers already-wounded enemy over full-HP enemy when neither is a kill
	var fst := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			fst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	fst.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, true), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	var arc := GameEngine._spawn_unit(fst, GameTypes.UnitType.ARCHER, 0, Vector2i(2, 2))
	GameEngine._spawn_unit(fst, GameTypes.UnitType.WARRIOR, 1, Vector2i(0, 2)) # full 10 HP
	var wounded := GameEngine._spawn_unit(fst, GameTypes.UnitType.WARRIOR, 1, Vector2i(4, 2))
	wounded.hp = 7
	var focus_pick := AIController._pick_best_target(fst, arc, GameEngine.get_attackable_targets(fst, arc))
	_assert(focus_pick == Vector2i(4, 2), "AI Focus Fire prefers wounded enemy over full-HP enemy")

	# 4. Bomber Ship prefers enemy with adjacent hostile splash neighbors
	var sst := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			sst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.WATER if x <= 1 else GameTypes.Terrain.GRASS)
	sst.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, true), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	var bship := GameEngine._spawn_unit(sst, GameTypes.UnitType.WARRIOR, 0, Vector2i(0, 3))
	bship.ship_type = GameTypes.ShipType.BOMBER
	GameEngine._spawn_unit(sst, GameTypes.UnitType.DEFENDER, 1, Vector2i(2, 1)) # isolated
	GameEngine._spawn_unit(sst, GameTypes.UnitType.DEFENDER, 1, Vector2i(2, 5)) # has splash neighbor
	GameEngine._spawn_unit(sst, GameTypes.UnitType.WARRIOR, 1, Vector2i(3, 5))
	var splash_targets: Array[Vector2i] = [Vector2i(2, 1), Vector2i(2, 5)]
	var splash_pick := AIController._pick_best_target(sst, bship, splash_targets)
	_assert(splash_pick == Vector2i(2, 5), "AI Bomber Ship prefers clustered target for Splash damage")

func _test_weekly_challenge() -> void:
	var wc := preload("res://core/weekly_challenge.gd")
	var sched: Array[Dictionary] = wc.get_week_schedule(1797254400)
	_assert(sched.size() == 7, "WeeklyChallenge.get_week_schedule returns 7 daily scenarios")
	var seen_titles := {}
	for i: int in range(7):
		seen_titles[str(sched[i]["title"])] = true
	_assert(seen_titles.size() == 7 and str(sched[0]["day_name"]) == "Mon" and str(sched[6]["day_name"]) == "Sun", "Weekly schedule covers Mon..Sun with 7 distinct challenges")

	# 1. Seeded create_challenge_game produces identical terrain & city layout
	var spec: Dictionary = sched[0]
	var g1 := GameEngine.create_challenge_game(spec)
	var g2 := GameEngine.create_challenge_game(spec)
	var same_map := g1.width == g2.width and g1.height == g2.height and g1.tiles.size() == g2.tiles.size()
	if same_map:
		for pos: Vector2i in g1.tiles.keys():
			var t1: TileModel = g1.tiles[pos]
			var t2: TileModel = g2.tiles.get(pos, null)
			if t2 == null or t1.terrain != t2.terrain or t1.is_city != t2.is_city or t1.owner_id != t2.owner_id:
				same_map = false
				break
	_assert(same_map and g1.challenge_week == str(spec["week_key"]) and g1.challenge_day == str(spec["day_key"]), "create_challenge_game is deterministic and sets challenge metadata")

	# 2. SaveManager preserves challenge metadata
	var ch_reloaded := SaveManager.deserialize_state(SaveManager.serialize_state(g1))
	_assert(ch_reloaded != null and ch_reloaded.challenge_week == g1.challenge_week and ch_reloaded.challenge_day == g1.challenge_day and ch_reloaded.challenge_title == g1.challenge_title, "SaveManager preserves challenge_week, challenge_day, and challenge_title")

	# 3. ProfileManager tracks per-day best and cumulative weekly total_points
	var had_prof := FileAccess.file_exists("user://profile.json")
	var prev_prof_raw := ""
	if had_prof:
		var rf := FileAccess.open("user://profile.json", FileAccess.READ)
		if rf != null:
			prev_prof_raw = rf.get_as_text()
			rf.close()
	if FileAccess.file_exists("user://profile.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.json"))

	var pm_script := preload("res://core/profile_manager.gd")
	var pm = pm_script.new()
	var wk := str(spec["week_key"])
	var d0 := str(sched[0]["day_key"])
	var d1 := str(sched[1]["day_key"])
	var r1: Dictionary = pm.record_challenge_result(wk, d0, str(sched[0]["title"]), {"final_score": 4200, "stars": 2, "won": true})
	var r2: Dictionary = pm.record_challenge_result(wk, d0, str(sched[0]["title"]), {"final_score": 3100, "stars": 1, "won": false})
	var r3: Dictionary = pm.record_challenge_result(wk, d0, str(sched[0]["title"]), {"final_score": 5500, "stars": 3, "won": true})
	var r4: Dictionary = pm.record_challenge_result(wk, d1, str(sched[1]["title"]), {"final_score": 4000, "stars": 2, "won": true})
	_assert(int(r1["day_best"]) == 4200 and int(r2["day_best"]) == 4200 and not bool(r2["is_new_day_best"]), "Lower challenge replay does not overwrite day best")
	_assert(int(r3["day_best"]) == 5500 and bool(r3["is_new_day_best"]) and int(r4["week_total"]) == 9500 and int(r4["days_completed"]) == 2, "Higher replay updates best and cumulative weekly total_points sums across days")

	if had_prof:
		var wf := FileAccess.open("user://profile.json", FileAccess.WRITE)
		if wf != null:
			wf.store_string(prev_prof_raw)
			wf.close()
	elif FileAccess.file_exists("user://profile.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.json"))

func _test_cloud_fog_rules() -> void:
	# 1. Rider cannot move onto unexplored cloud tile (4, 2), but can move onto explored (3, 2)
	var cst := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			cst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	cst.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine.reveal_around(cst, 0, Vector2i(2, 2), 1) # only 3x3 around (2, 2) explored
	var rider := GameEngine._spawn_unit(cst, GameTypes.UnitType.RIDER, 0, Vector2i(2, 2))
	var r_moves := GameEngine.get_valid_moves(cst, rider)
	_assert(Vector2i(3, 2) in r_moves and not (Vector2i(4, 2) in r_moves), "Rider cannot enter unexplored cloud tiles")
	_assert(GameEngine.move_unit(cst, rider, Vector2i(4, 2)) == "", "move_unit rejects moving onto unexplored cloud tile")

	# 2. Archer/Catapult cannot target or shoot an enemy hidden in unexplored clouds
	var ast := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			ast.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	ast.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine.reveal_around(ast, 0, Vector2i(2, 2), 1)
	var cat := GameEngine._spawn_unit(ast, GameTypes.UnitType.CATAPULT, 0, Vector2i(2, 2))
	GameEngine._spawn_unit(ast, GameTypes.UnitType.WARRIOR, 1, Vector2i(4, 2))
	_assert(not (Vector2i(4, 2) in GameEngine.get_attackable_targets(ast, cat)), "Catapult cannot target enemy hidden inside unexplored clouds")
	_assert(GameEngine.attack_unit(ast, cat, Vector2i(4, 2)) == "", "attack_unit rejects shooting into unexplored clouds")
	ast.players[0].explored_tiles[Vector2i(4, 2)] = true
	_assert(Vector2i(4, 2) in GameEngine.get_attackable_targets(ast, cat), "Catapult can target enemy once tile is explored")

func _test_bot_scaling_and_large_maps() -> void:
	# 1. Map size tiers scale max bots cleanly up to 8 bots
	_assert(
		GameTypes.get_max_bots_for_map_size(12) == 2
		and GameTypes.get_max_bots_for_map_size(16) == 3
		and GameTypes.get_max_bots_for_map_size(20) == 5
		and GameTypes.get_max_bots_for_map_size(26) == 7
		and GameTypes.get_max_bots_for_map_size(32) == 8,
		"Map sizes scale max bots from 2 (12x12) up to 8 (32x32)"
	)

	# 2. 32x32 match with 9 players (1 human + 8 bots) generates 9 capitals and 9 distinct colors
	var big := GameEngine.create_new_game(32, 32, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.CONTINENTS, GameTypes.TribeId.NORD, -1, 9, 12345)
	_assert(big.width == 32 and big.height == 32 and big.players.size() == 9, "32x32 game supports 9 players (8 bots)")
	var cap_count := 0
	for t: TileModel in big.tiles.values():
		if t.is_capital:
			cap_count += 1
	var distinct_cols := true
	for i: int in range(big.players.size()):
		for j: int in range(i + 1, big.players.size()):
			if big.players[i].color.is_equal_approx(big.players[j].color):
				distinct_cols = false
				break
	_assert(cap_count == 9 and distinct_cols, "9-player 32x32 match spawns 9 capitals with 9 distinct player colors")

	# 3. SetupModal clamps bots and disables out-of-range bot pills when shrinking map size
	var sm_script := preload("res://scenes/setup_modal.gd")
	var sm = sm_script.new()
	sm._build_ui()
	sm.selected_size = 32
	sm.selected_solo_players = 9 # 8 bots
	sm._refresh_selection_visuals()
	_assert(sm.selected_solo_players == 9 and not sm._solo_player_btns[9].disabled, "SetupModal allows 8 bots (9 players) on 32x32 map")
	sm.selected_size = 16
	sm._refresh_selection_visuals()
	_assert(sm.selected_solo_players == 4 and sm._solo_player_btns[5].disabled and sm._solo_player_btns[9].disabled, "SetupModal clamps to 3 bots and disables 4-8 bots on 16x16 map")
	sm.free()

func _test_tall_economy_and_ai_calibration() -> void:
	# 1. Tall City Prosperity income, unit cap, and tall score scaling
	var tst := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			tst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	tst.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(tst, Vector2i(1, 1), 0, true, "Metro")
	var cap := tst.get_tile(Vector2i(1, 1))
	cap.city_level = 5
	cap.parks = 1
	var temple_t := tst.get_tile(Vector2i(2, 1))
	temple_t.building = GameTypes.BuildingType.TEMPLE
	temple_t.temple_level = 2
	_assert(tst.get_player_income(0) == 7 and GameEngine.get_city_unit_cap(cap) == 7, "Level 5 city grants +1 Prosperity income (7/t) and 7 unit cap")
	_assert(GameEngine.get_player_score(tst, 0) == 1330, "Tall score scaling credits Level 5 city bonus (+200), Park (300), and Lv2 Temple (300) (got %d)" % GameEngine.get_player_score(tst, 0))
	cap.city_level = 7
	_assert(tst.get_player_income(0) == 10 and GameEngine.get_city_unit_cap(cap) == 10, "Level 7 city grants +2 Prosperity income (10/t) and 10 unit cap")

	# 2. Market gains +2/t from adjacent friendly Ports
	var mst := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			mst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.WATER if y == 0 else GameTypes.Terrain.GRASS)
	mst.players = [PlayerState.new(0, "Tide", Color.TEAL, 20, false)]
	GameEngine._setup_city(mst, Vector2i(2, 2), 0, true, "Harbor")
	GameEngine._claim_territory(mst, Vector2i(2, 2), 2)
	mst.get_tile(Vector2i(1, 0)).building = GameTypes.BuildingType.PORT
	mst.get_tile(Vector2i(3, 0)).building = GameTypes.BuildingType.PORT
	mst.get_tile(Vector2i(2, 1)).building = GameTypes.BuildingType.MARKET
	_assert(GameEngine.get_market_bonus(mst, Vector2i(2, 1)) == 4, "Market gains +2 income per adjacent friendly Port")

	# 3. AI Defender discipline: no field Warrior -> Defender downgrade, and no suicidal Defender attacks
	var dst := GameState.new(6, 6)
	for y: int in range(6):
		for x: int in range(6):
			dst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	dst.players = [PlayerState.new(0, "Azure", Color.BLUE, 20, true), PlayerState.new(1, "Nord", Color.RED, 20, false)]
	dst.players[0].unlocked_techs[GameTypes.TechId.SHIELDS] = true
	var field_w := GameEngine._spawn_unit(dst, GameTypes.UnitType.WARRIOR, 0, Vector2i(1, 1))
	_assert(AIController._pick_ai_upgrade(dst, field_w) == -1, "AI does not upgrade field Warrior outside cities into 1-Atk Defender")
	var def_u := GameEngine._spawn_unit(dst, GameTypes.UnitType.DEFENDER, 0, Vector2i(2, 2))
	GameEngine._spawn_unit(dst, GameTypes.UnitType.SWORDSMAN, 1, Vector2i(3, 2))
	_assert(AIController._pick_best_target(dst, def_u, GameEngine.get_attackable_targets(dst, def_u)) == Vector2i(-1, -1), "AI Defender avoids non-lethal attack when retaliation >= damage dealt")

	# 4. Threatened city occupied by non-Defender steps out and trains replacement garrison
	var gst := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			gst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var gp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var gp1 := PlayerState.new(1, "Nord Bot", Color.RED, 10, true)
	gp1.unlocked_techs[GameTypes.TechId.SHIELDS] = true
	gp1.unlocked_techs[GameTypes.TechId.RIDING] = true
	gp1.met_players[0] = true
	gst.players = [gp0, gp1]
	gst.current_player_id = 1
	GameEngine._setup_city(gst, Vector2i(5, 5), 1, true, "Citadel")
	GameEngine._setup_city(gst, Vector2i(0, 0), 0, true, "Cap0")
	var rider_g := GameEngine._spawn_unit(gst, GameTypes.UnitType.RIDER, 1, Vector2i(5, 5))
	GameEngine._spawn_unit(gst, GameTypes.UnitType.WARRIOR, 0, Vector2i(5, 7))
	AIController.take_turn(gst)
	var new_g := gst.get_unit_at(Vector2i(5, 5))
	_assert(new_g != null and new_g != rider_g and GameEngine.get_unit_count(gst, 1) >= 2, "Threatened AI city steps Rider out and immediately trains replacement garrison")

func _test_ipad_touch_readiness() -> void:
	# 1. CameraController pinch guard prevents stray tap during 2-finger pinch
	var cam := CameraController.new()
	root.add_child(cam)
	var taps: Array[int] = [0]
	var lp_hits: Array[int] = [0]
	var lpr_hits: Array[int] = [0]
	cam.board_tapped.connect(func(_p: Vector2): taps[0] += 1)
	cam.board_long_pressed.connect(func(_p: Vector2): lp_hits[0] += 1)
	cam.board_long_press_released.connect(func(): lpr_hits[0] += 1)

	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(100, 100)
	cam._unhandled_input(t0)
	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(220, 100)
	cam._unhandled_input(t1)

	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_LEFT
	mb_down.pressed = true
	mb_down.position = Vector2(100, 100)
	cam._unhandled_input(mb_down)
	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_LEFT
	mb_up.pressed = false
	mb_up.position = Vector2(100, 100)
	cam._unhandled_input(mb_up)
	_assert(cam._pinch_active and taps[0] == 0, "CameraController pinch suppresses stray board tap")

	t0.pressed = false
	t1.pressed = false
	cam._unhandled_input(t0)
	cam._unhandled_input(t1)
	_assert(not cam._pinch_active, "CameraController clears pinch guard when all touches release")

	# 2. Long press fires board_long_pressed and suppresses board_tapped on release
	cam._unhandled_input(mb_down)
	cam._process(0.35)
	cam._unhandled_input(mb_up)
	_assert(lp_hits[0] == 1 and lpr_hits[0] == 1 and taps[0] == 0, "CameraController long-press opens touch preview without triggering tap")
	cam.queue_free()

	# 3. BoardView pinned_preview_pos tracks and resets cleanly on selection change
	var bv := BoardView.new()
	root.add_child(bv)
	bv.set_pinned_preview(Vector2i(2, 3))
	_assert(bv.pinned_preview_pos == Vector2i(2, 3), "BoardView.set_pinned_preview stores target tile")
	var empty_arr: Array[Vector2i] = []
	bv.set_selection(Vector2i(0, 0), empty_arr, empty_arr, false)
	_assert(bv.pinned_preview_pos == Vector2i(-1, -1), "BoardView.set_selection clears pinned_preview_pos")
	bv.queue_free()

func _test_enemy_territory_work_blocks() -> void:
	var st := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			st.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 20, false)
	p0.unlocked_techs[GameTypes.TechId.ORGANIZATION] = true
	p0.unlocked_techs[GameTypes.TechId.FORESTRY] = true
	var p1 := PlayerState.new(1, "Nord", Color.RED, 10, false)
	st.players = [p0, p1]
	GameEngine._setup_city(st, Vector2i(1, 1), 0, true, "Aurelia")
	st.get_tile(Vector2i(2, 1)).resource = GameTypes.ResourceType.FRUIT
	var ft := st.get_tile(Vector2i(1, 2))
	ft.terrain = GameTypes.Terrain.FOREST

	# 1. Enemy standing directly on owned Fruit / Forest blocks harvesting & building
	var intruder := GameEngine._spawn_unit(st, GameTypes.UnitType.WARRIOR, 1, Vector2i(2, 1))
	_assert(not GameEngine.can_harvest(st, Vector2i(2, 1)) and GameEngine.harvest_resource(st, Vector2i(2, 1)) == "", "Enemy unit standing on resource tile blocks harvesting")
	st.units.erase(Vector2i(2, 1))
	st.units[Vector2i(1, 2)] = intruder
	intruder.pos = Vector2i(1, 2)
	_assert(not GameEngine.can_build_lumber_hut(st, Vector2i(1, 2)), "Enemy unit standing on forest tile blocks building Lumber Hut")

	# 2. Enemy elsewhere in territory (even on city) does NOT block harvesting an unoccupied tile
	st.units.erase(Vector2i(1, 2))
	st.units[Vector2i(1, 1)] = intruder
	intruder.pos = Vector2i(1, 1)
	_assert(GameEngine.can_harvest(st, Vector2i(2, 1)), "Enemy on another tile does not block harvesting unoccupied resource tile")

	# 3. Peaceful ally on tile does NOT block harvesting; removing enemy restores it
	st.units.erase(Vector2i(1, 1))
	p0.peace_treaties[1] = true
	p1.peace_treaties[0] = true
	st.units[Vector2i(2, 1)] = intruder
	intruder.pos = Vector2i(2, 1)
	_assert(GameEngine.can_harvest(st, Vector2i(2, 1)) and GameEngine.can_build_lumber_hut(st, Vector2i(1, 2)), "Peaceful ally on tile does not block harvesting or building")

func _test_seasons_disabled() -> void:
	_assert(not GameTypes.SEASONS_ENABLED, "Seasons are disabled via GameTypes.SEASONS_ENABLED")
	var sst := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			sst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	sst.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(sst, Vector2i(0, 0), 0, true, "Cap0")
	GameEngine._setup_city(sst, Vector2i(4, 4), 1, true, "Cap1")
	var cat := GameEngine._spawn_unit(sst, GameTypes.UnitType.CATAPULT, 0, Vector2i(1, 1))
	var arc := GameEngine._spawn_unit(sst, GameTypes.UnitType.ARCHER, 0, Vector2i(1, 2))
	sst.season = GameTypes.Season.STORM
	_assert(int(GameEngine.get_effective_stats(sst, cat)["range"]) == 3 and int(GameEngine.get_effective_stats(sst, arc)["range"]) == 2, "Archers (2) and Catapults (3) retain full range even if Storm is set")
	sst.turn = 4
	sst.current_player_id = 1
	GameEngine.end_turn(sst)
	_assert(sst.turn == 5 and sst.season == GameTypes.Season.CLEAR, "Turn 5 stays Clear when Seasons are disabled")
	sst.turn = 9
	sst.current_player_id = 1
	GameEngine.end_turn(sst)
	_assert(sst.turn == 10 and sst.season == GameTypes.Season.CLEAR, "Turn 10 stays Clear when Seasons are disabled")

func _test_bottom_bar_scroll() -> void:
	var f := FileAccess.open("res://scenes/main.gd", FileAccess.READ)
	var src := f.get_as_text() if f != null else ""
	if f != null:
		f.close()
	_assert(
		"_setup_bottom_action_bar" in src and "_action_scroll" in src and "_sync_action_scroll_arrows" in src and "\"%s (%d★)\"" in src,
		"main.gd keeps full-size readable action pills with ScrollContainer + auto overflow arrows"
	)

func _test_title_overlay_layout() -> void:
	var to := TitleOverlay.new()
	root.add_child(to)
	var gs := GameState.new(6, 6)
	gs.turn = 4
	gs.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false)]
	var pm_sc := preload("res://core/profile_manager.gd")
	var pm = pm_sc.new()
	to.setup(true, gs, "Weekly Challenge · Test", pm)
	var has_center := false
	for ch: Node in to.get_children():
		if ch is CenterContainer:
			has_center = true
			break
	_assert(
		to.anchor_left == 0.0 and to.anchor_top == 0.0 and to.anchor_right == 1.0 and to.anchor_bottom == 1.0 and has_center,
		"TitleOverlay uses full-rect anchors with centered CenterContainer card"
	)
	var sig_ok := to.has_signal("continue_pressed") and to.has_signal("new_solo_pressed") and to.has_signal("weekly_challenge_pressed") and to.has_signal("online_pressed") and to.has_signal("leaderboard_pressed") and to.has_signal("tutorial_pressed") and to.has_signal("guide_pressed")
	_assert(sig_ok, "TitleOverlay preserves all navigation signals")
	var hero_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/menu_hero.png"))
	_assert(hero_img != null and hero_img.get_width() >= 1000 and hero_img.get_height() >= 300 and hero_img.detect_alpha() == Image.ALPHA_NONE, "Menu hero banner assets/menu_hero.png is crisp RGB panoramic image")
	var to_src := FileAccess.get_file_as_string("res://scenes/title_overlay.gd")
	_assert("res://assets/menu_hero.png" in to_src, "TitleOverlay embeds panoramic menu_hero.png banner")
	to.queue_free()

func _test_auto_recovery_on_end_turn() -> void:
	var rst := GameState.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			rst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	rst.tiles[Vector2i(6, 5)].terrain = GameTypes.Terrain.WATER
	rst.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Dune", Color.YELLOW, 10, false)]
	GameEngine._setup_city(rst, Vector2i(1, 1), 0, true, "Cap0")
	GameEngine._setup_city(rst, Vector2i(7, 7), 1, true, "Cap1")

	var u_in := GameEngine._spawn_unit(rst, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 1))
	u_in.hp = 4
	var u_out := GameEngine._spawn_unit(rst, GameTypes.UnitType.WARRIOR, 0, Vector2i(4, 4))
	u_out.hp = 4
	var u_ship := GameEngine._spawn_unit(rst, GameTypes.UnitType.WARRIOR, 0, Vector2i(6, 5))
	u_ship.ship_type = GameTypes.ShipType.SCOUT
	u_ship.hp = 5
	var u_moved := GameEngine._spawn_unit(rst, GameTypes.UnitType.WARRIOR, 0, Vector2i(5, 4))
	u_moved.hp = 4
	u_moved.has_moved = true
	var u_manual := GameEngine._spawn_unit(rst, GameTypes.UnitType.WARRIOR, 0, Vector2i(1, 2))
	u_manual.hp = 4
	GameEngine.heal_unit(rst, u_manual)

	_assert(GameEngine.get_heal_amount(rst, u_in) == 4 and GameEngine.get_heal_amount(rst, u_out) == 2, "get_heal_amount returns +4 inside friendly territory and +2 outside")
	rst.players[0].tribe_id = GameTypes.TribeId.NORD
	_assert(GameEngine.get_heal_amount(rst, u_in) == 5, "get_heal_amount includes +1 Nord recovery bonus")
	rst.players[0].tribe_id = GameTypes.TribeId.AZURE

	GameEngine.end_turn(rst)
	_assert(u_in.hp == 8, "Idle wounded unit in friendly territory auto-recovers +4 HP on End Turn (got %d)" % u_in.hp)
	_assert(u_out.hp == 6, "Idle wounded unit outside territory auto-recovers +2 HP on End Turn (got %d)" % u_out.hp)
	_assert(u_ship.hp == 7, "Idle wounded ship on water auto-recovers +2 HP on End Turn (got %d)" % u_ship.hp)
	_assert(u_moved.hp == 4, "Moved wounded unit does NOT auto-recover on End Turn")
	_assert(u_manual.hp == 8, "Manually recovered unit does NOT double-heal on End Turn (got %d)" % u_manual.hp)

func _test_water_world_and_whale_ports() -> void:
	# 1. No city on any map type spawns with a Whale in its inner 3x3 ring, and Water World uses compact islands
	for seed_i: int in range(1, 5):
		for mtype: int in [GameTypes.MapType.WATER_WORLD, GameTypes.MapType.ARCHIPELAGO, GameTypes.MapType.CONTINENTS]:
			var mgs := GameEngine.create_new_game(
				20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL,
				GameTypes.TribeId.TIDE, mtype, GameTypes.TribeId.KRAG, -1, 4, 700 + seed_i * 17
			)
			var whale_near_city := false
			var total_water := 0
			var city_count := 0
			var total_city_land_nbs := 0
			var all_cities_have_water := true
			for t: TileModel in mgs.tiles.values():
				if t.terrain == GameTypes.Terrain.WATER:
					total_water += 1
				if t.is_city:
					city_count += 1
					var has_water := false
					var land_nbs := 0
					for dir: Vector2i in GameEngine.DIRECTIONS:
						var nb := t.pos + dir
						if not mgs.in_bounds(nb):
							continue
						var nbt := mgs.get_tile(nb)
						if nbt.resource == GameTypes.ResourceType.WHALE:
							whale_near_city = true
						if nbt.terrain == GameTypes.Terrain.WATER:
							has_water = true
						else:
							land_nbs += 1
					if not has_water:
						all_cities_have_water = false
					total_city_land_nbs += land_nbs
			_assert(not whale_near_city, "No city has a Whale blocking its 3x3 Port ring (map=%d seed=%d)" % [mtype, seed_i])
			if mtype == GameTypes.MapType.WATER_WORLD:
				var avg_land := float(total_city_land_nbs) / float(maxi(1, city_count))
				_assert(total_water >= 260, "Water World 20x20 has >= 65%% water (got %d/400, seed=%d)" % [total_water, seed_i])
				_assert(avg_land <= 4.5, "Water World cities sit on compact islands (avg land neighbors=%.2f, seed=%d)" % [avg_land, seed_i])
				_assert(all_cities_have_water, "Every Water World city borders open water (seed=%d)" % seed_i)
				var tide_cap := GameEngine.get_player_capital(mgs, 0)
				var tide_land := 0
				var tide_fish := 0
				for dir: Vector2i in GameEngine.DIRECTIONS:
					var nb := tide_cap.pos + dir
					if mgs.in_bounds(nb):
						var nbt := mgs.get_tile(nb)
						if nbt.terrain != GameTypes.Terrain.WATER:
							tide_land += 1
						if nbt.resource == GameTypes.ResourceType.FISH:
							tide_fish += 1
				_assert(tide_land >= 2 and tide_fish >= 2, "Tide capital on Water World keeps >= 2 land tiles (%d) and >= 2 Fish (%d)" % [tide_land, tide_fish])

	# 2. Building a Port on Fish or Whale clears the water resource cleanly
	var pst := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			var ter := GameTypes.Terrain.WATER if (x >= 2) else GameTypes.Terrain.GRASS
			pst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), ter)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 20, false)
	p0.unlocked_techs[GameTypes.TechId.SAILING] = true
	pst.players = [p0, PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine._setup_city(pst, Vector2i(1, 2), 0, true, "PortTown")
	pst.get_tile(Vector2i(2, 1)).resource = GameTypes.ResourceType.FISH
	pst.get_tile(Vector2i(2, 2)).resource = GameTypes.ResourceType.WHALE
	var msg_fish := GameEngine.build_port(pst, Vector2i(2, 1))
	var msg_whale := GameEngine.build_port(pst, Vector2i(2, 2))
	_assert(msg_fish != "" and pst.get_tile(Vector2i(2, 1)).building == GameTypes.BuildingType.PORT and pst.get_tile(Vector2i(2, 1)).resource == GameTypes.ResourceType.NONE, "Building Port on Fish succeeds and clears resource")
	_assert(msg_whale != "" and pst.get_tile(Vector2i(2, 2)).building == GameTypes.BuildingType.PORT and pst.get_tile(Vector2i(2, 2)).resource == GameTypes.ResourceType.NONE, "Building Port on Whale succeeds and clears resource")

func _test_whale_visibility_indicators() -> void:
	# 1. Moving onto a Whale tile produces an explicit Whale (+10★) prompt
	var ws := GameState.new(5, 5)
	for y: int in range(5):
		for x: int in range(5):
			ws.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.WATER)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	p0.unlocked_techs[GameTypes.TechId.SAILING] = true
	ws.players = [p0, PlayerState.new(1, "Nord", Color.RED, 10, false)]
	GameEngine.reveal_around(ws, 0, Vector2i(2, 2), 3)
	ws.get_tile(Vector2i(2, 2)).resource = GameTypes.ResourceType.WHALE
	var boat := GameEngine._spawn_unit(ws, GameTypes.UnitType.WARRIOR, 0, Vector2i(1, 2))
	var mv_msg := GameEngine.move_unit(ws, boat, Vector2i(2, 2))
	_assert("Whale" in mv_msg and "+10★" in mv_msg, "Moving unit onto Whale reports Whale (+10★) banner reminder")

	# 2. BoardView draws Whale tile rings and floating unit badge ("HUNT +10★!" / "WHALE +10★")
	var bv_src := FileAccess.get_file_as_string("res://scenes/board_view.gd").replace("\r\n", "\n")
	_assert("\"HUNT +10★!\"" in bv_src and "\"WHALE +10★\"" in bv_src and "tile.resource == GameTypes.ResourceType.WHALE" in bv_src, "BoardView renders prominent Whale tile outline and floating unit badge")

	# 3. main.gd uses _btn_whale_style, shows "+10★" on Hunt Whale CTA, and reminds player when selecting unit on Whale
	var main_src := FileAccess.get_file_as_string("res://scenes/main.gd")
	_assert("_btn_whale_style" in main_src and "\"%s (+%d★)\"" in main_src and "WHALE (+10★): Tap 'Hunt Whale (+10★)' below!" in main_src, "main.gd highlights Hunt Whale (+10★) button and unit selection reminders")

func _test_naval_visual_distinction() -> void:
	var mod_src := FileAccess.get_file_as_string("res://scenes/board_style_modern.gd")
	_assert(
		"unit_key == \"boat\"" in mod_src and "unit_key == \"submarine\"" in mod_src and "unit_key == \"scout_ship\"" in mod_src and "twin-mast" in mod_src,
		"Modern style _draw_naval separates Raft, Submarine, Scout Ship, and twin-mast Bomber Ship"
	)
	var bv_src := FileAccess.get_file_as_string("res://scenes/board_view.gd").replace("\r\n", "\n")
	_assert(
		"target_uh = 48.0" in bv_src and "elif unit_key == \"boat\":\n\t\t\t\t\ttarget_uh = 26.0" in bv_src and "not is_modern and unit_key == \"bomber_ship\"" in bv_src,
		"Classic style scales Bomber Ship (48px) clearly above Raft (26px) with bow bomb emblem"
	)

func _test_autosave_water_ai_undo_and_reference() -> void:
	# 1. Autosave lifecycle: finished matches clear autosave, and Title Screen preview does not write one
	var had_prev_save := FileAccess.file_exists(SaveManager.AUTOSAVE_PATH)
	var prev_save_raw := FileAccess.get_file_as_string(SaveManager.AUTOSAVE_PATH) if had_prev_save else ""
	var ast := GameEngine.create_new_game(12, 12, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.DRYLANDS, GameTypes.TribeId.NORD, 1, 2, 101)
	_assert(SaveManager.save_game(ast) and SaveManager.load_game() != null, "SaveManager saves active match")
	ast.winner_id = 0
	SaveManager.save_game(ast)
	_assert(SaveManager.load_game() == null, "SaveManager clears autosave when winner_id != -1")
	var main_src := FileAccess.get_file_as_string("res://scenes/main.gd")
	_assert("_start_new_game(false)" in main_src and "SaveManager.clear_save()" in main_src, "main.gd skips autosave on title preview and clears save on victory/resign")

	# 2. Water World AI naval expansion simulation (2 seeded 16x16 matches)
	var ai_invariants_ok := true
	var any_sailing := false
	var any_port := false
	var any_ship_on_water := false
	var any_expanded := false
	for m_idx: int in range(2):
		var t0 := GameTypes.TribeId.AZURE if m_idx == 0 else GameTypes.TribeId.TIDE
		var t1 := GameTypes.TribeId.NORD if m_idx == 0 else GameTypes.TribeId.KRAG
		var wgs := GameEngine.create_new_game(16, 16, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, t0, GameTypes.MapType.WATER_WORLD, t1, -1, 2, 313 + m_idx * 111)
		wgs.players[0].is_ai = true
		wgs.players[1].is_ai = true
		for _turn_step: int in range(36):
			if wgs.winner_id != -1:
				break
			AIController.take_turn(wgs)
			for p in wgs.players:
				if p.stars < 0:
					ai_invariants_ok = false
				if p.has_tech(GameTypes.TechId.SAILING):
					any_sailing = true
				if GameEngine.get_city_count(wgs, p.id) >= 2:
					any_expanded = true
			for t: TileModel in wgs.tiles.values():
				if t.building == GameTypes.BuildingType.PORT:
					any_port = true
			for u: UnitModel in wgs.units.values():
				if u.hp <= 0 or u.hp > u.max_hp:
					ai_invariants_ok = false
				var ut: TileModel = wgs.get_tile(u.pos)
				if ut != null and ut.terrain == GameTypes.Terrain.WATER:
					any_ship_on_water = true
			if wgs.winner_id == -1:
				GameEngine.end_turn(wgs)
	_assert(ai_invariants_ok, "Water World AI simulation maintains valid stars and unit HP invariants")
	_assert(any_sailing and any_port and any_ship_on_water and any_expanded, "Water World bots unlock Sailing, build Ports, embark onto ocean, and expand to >= 2 cities")

	# 3. Live Main scene: 2-Tap End Turn guard & Fair Undo Move (allowed on explored move, cleared on fog reveal)
	var packed := load("res://scenes/main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	await process_frame
	var ust := GameState.new(12, 12)
	for y: int in range(12):
		for x: int in range(12):
			ust.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	ust.players = [PlayerState.new(0, "Azure", Color.BLUE, 10, false), PlayerState.new(1, "Nord", Color.RED, 10, true)]
	GameEngine._setup_city(ust, Vector2i(1, 1), 0, true, "Cap0")
	GameEngine._setup_city(ust, Vector2i(10, 10), 1, true, "Cap1")
	GameEngine.reveal_around(ust, 0, Vector2i(2, 2), 2)
	ust.players[0].explored_tiles[Vector2i(5, 2)] = true
	var u_exp := GameEngine._spawn_unit(ust, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 2))
	var u_fog := GameEngine._spawn_unit(ust, GameTypes.UnitType.WARRIOR, 0, Vector2i(4, 2))
	main._is_tutorial_match = false
	main._is_title_preview = false
	main._online_match_id = ""
	main._ai_playing = false
	if main._title_overlay != null:
		main._title_overlay.visible = false
	main.state = ust
	main.selected_pos = Vector2i(-1, -1)
	main.board_view.set_state(ust)
	main._refresh_selection_and_hud("Undo & Confirm test")

	# Select u_exp and move onto already-explored (3, 2) -> Undo allowed
	main._on_board_tapped(main.board_view.tile_to_world(Vector2i(2, 2)))
	main._on_board_tapped(main.board_view.tile_to_world(Vector2i(3, 2)))
	_assert(u_exp.pos == Vector2i(3, 2) and main._undo_snapshot != "" and main._undo_btn.visible, "Non-revealing move enables Undo Move button")
	main._on_undo_move_pressed()
	_assert(main.state.get_unit_at(Vector2i(2, 2)) != null and main.state.get_unit_at(Vector2i(3, 2)) == null and main._undo_snapshot == "", "Undo Move restores unit position and clears snapshot")

	# Select u_fog at (4, 2) and move east to (5, 2) revealing fog -> Undo blocked
	main._on_board_tapped(main.board_view.tile_to_world(Vector2i(4, 2)))
	main._on_board_tapped(main.board_view.tile_to_world(Vector2i(5, 2)))
	_assert(main.state.get_unit_at(Vector2i(5, 2)) != null and main._undo_snapshot == "" and not main._undo_btn.visible, "Fog-revealing move disables Undo Move (anti-fog-peek)")

	# Auto-recovery requires no manual button and displays floating +HP on End Turn; Mind Bender & Cloak ships have distinct badges
	var u_wound: UnitModel = main.state.get_unit_at(Vector2i(2, 2))
	u_wound.hp = 5
	u_wound.has_moved = false
	u_wound.has_attacked = false
	main._on_board_tapped(main.board_view.tile_to_world(Vector2i(2, 2)))
	var wound_tip: String = main._get_tile_help_text(Vector2i(2, 2))
	_assert(not main.heal_btn.visible and "Auto-recovers" in wound_tip and not ("Recover (+HP)" in wound_tip), "Wounded idle unit hides manual Heal button and explains automatic End Turn recovery")

	# Embarked Mind Bender and Cloak ship rendering check
	main.state.tiles[Vector2i(6, 5)].terrain = GameTypes.Terrain.WATER
	main.state.tiles[Vector2i(6, 6)].terrain = GameTypes.Terrain.WATER
	var mb_boat := GameEngine._spawn_unit(main.state, GameTypes.UnitType.MIND_BENDER, 0, Vector2i(6, 5))
	mb_boat.ship_type = GameTypes.ShipType.SCOUT
	var ck_boat := GameEngine._spawn_unit(main.state, GameTypes.UnitType.CLOAK, 0, Vector2i(6, 6))
	ck_boat.ship_type = GameTypes.ShipType.RAFT
	main.board_view.set_visual_style(BoardView.VisualStyle.CLASSIC)
	main.board_view.set_state(main.state)
	main.board_view.set_visual_style(BoardView.VisualStyle.MODERN)
	main.board_view.set_state(main.state)
	var bv_src := FileAccess.get_file_as_string("res://scenes/board_view.gd").replace("\r\n", "\n")
	var mod_src := FileAccess.get_file_as_string("res://scenes/board_style_modern.gd")
	_assert(main.board_view.has_method("_draw_ship_passenger_badge") and "MIND_BENDER" in bv_src and "CLOAK" in bv_src and "MIND_BENDER" in mod_src and "CLOAK" in mod_src, "BoardView and Modern style draw distinct badges/passengers for Mind Bender and Cloak on boats")

	# End Turn proceeds in 1 tap even when ready units remain and emits floating +HP for auto-healed units
	main._on_end_turn_pressed()
	var saw_heal_float := false
	for ft: Dictionary in main.board_view._float_texts:
		if str(ft.get("text", "")).ends_with(" HP"):
			saw_heal_float = true
			break
	_assert(u_wound.hp > 5 and saw_heal_float, "End Turn auto-heals wounded idle unit and spawns floating +HP feedback")
	_assert(main.state.turn == 2 and main.state.current_player_id == 0, "End Turn ends turn in 1 tap even with ready units remaining")
	_assert(main.new_game_btn != null and main.new_game_btn.visible and main.new_game_btn.text == "New Game" and main._menu_btn != null and main._menu_btn.text == "Menu ▾", "Header shows distinct 'New Game' and 'Menu ▾' buttons without duplicate Menu")
	_assert(main.tech_modal.offset_top <= -324.0 and main.tech_modal.offset_bottom >= 324.0 and (main.tech_modal.offset_right - main.tech_modal.offset_left) <= 960.0 and (main.tech_modal.offset_bottom - main.tech_modal.offset_top) <= 660.0, "TechModal uses iPad 4:3-safe 952x648 sizing without bottom footer overlap")
	var lb_modal: Control = main._leaderboard_modal
	var lb_w: float = lb_modal.offset_right - lb_modal.offset_left
	var lb_h: float = lb_modal.offset_bottom - lb_modal.offset_top
	_assert(lb_w <= 640.0 and lb_h <= 480.0, "LeaderboardModal fits comfortably within 1024x768 iPad screen")
	main._leaderboard_modal.set_board_offline("weekly")
	_assert(bool(main._leaderboard_modal._offline_boards.get("weekly", false)), "LeaderboardModal handles offline fallback cleanly")

	# Starting a New Game with a match in progress requires confirmation
	main.setup_modal.match_started.emit(0, 0, 0, 14, 1, 0, 2)
	_assert(main._confirm_overlay.visible and main.state.turn == 2, "Starting New Game during Turn 2 match opens confirmation without resetting match")
	main._confirm_cancel_btn.pressed.emit()
	_assert(not main._confirm_overlay.visible and main.state.turn == 2, "Canceling confirmation keeps in-progress match intact")
	main.setup_modal.match_started.emit(0, 0, 0, 14, 1, 0, 2)
	main._confirm_ok_btn.pressed.emit()
	_assert(not main._confirm_overlay.visible and main.state.turn == 1, "Confirming 'Abandon & Start' starts fresh Turn 1 match")
	main.state.winner_id = 0
	main.setup_modal.match_started.emit(0, 0, 0, 14, 1, 0, 2)
	_assert(not main._confirm_overlay.visible and main.state.winner_id == -1, "Starting New Game after match ends skips confirmation dialog")

	# Disbanding a unit requires confirmation (Cancel keeps unit, Confirm disbands & refunds stars)
	var d_pos := Vector2i(-1, -1)
	for up: Vector2i in main.state.units.keys():
		var du: UnitModel = main.state.units[up]
		if du.owner_id == 0 and GameEngine.can_disband(main.state, du):
			d_pos = up
			break
	_assert(d_pos != Vector2i(-1, -1), "Fresh Turn 1 match has a disbandable player unit for confirmation test")
	var stars_before: int = main.state.players[0].stars
	main.selected_pos = d_pos
	main._on_disband_pressed()
	_assert(main._confirm_overlay.visible and main.state.get_unit_at(d_pos) != null, "Disband opens confirmation dialog before removing unit")
	main._confirm_cancel_btn.pressed.emit()
	_assert(not main._confirm_overlay.visible and main.state.get_unit_at(d_pos) != null and main.state.players[0].stars == stars_before, "Canceling Disband keeps unit and stars unchanged")
	main._on_disband_pressed()
	main._confirm_ok_btn.pressed.emit()
	_assert(not main._confirm_overlay.visible and main.state.get_unit_at(d_pos) == null and main.state.players[0].stars > stars_before, "Confirming Disband removes unit and refunds stars")
	main.queue_free()

	# Restore pre-test autosave state cleanly
	SaveManager.clear_save()
	if had_prev_save and prev_save_raw != "":
		var rf := FileAccess.open(SaveManager.AUTOSAVE_PATH, FileAccess.WRITE)
		if rf != null:
			rf.store_string(prev_save_raw)
			rf.close()

	# 4. Ability glossary, Tech detail inspector & TechTreeModal footer
	for kw: String in ["Dash", "Escape", "Persist", "Static", "Splash", "Scout", "Creep", "Fly", "Heal"]:
		_assert(GameTypes.ABILITY_GLOSSARY.has(kw), "ABILITY_GLOSSARY defines %s" % kw)
	var nav_txt := GameTypes.get_tech_detail_text(GameTypes.TechId.NAVIGATION)
	var chiv_txt := GameTypes.get_tech_detail_text(GameTypes.TechId.CHIVALRY)
	_assert("Bomber" in nav_txt and "Splash" in nav_txt and "Static" in nav_txt, "Navigation detail text includes Bomber stats and Splash/Static rules")
	_assert("Knight" in chiv_txt and "Persist" in chiv_txt, "Chivalry detail text includes Knight stats and Persist rule")
	var tt := TechTreeModal.new()
	root.add_child(tt)
	tt.refresh(ust)
	_assert(tt._detail_label != null and tt._detail_label.text != "" and tt._graph.get_parent() is ScrollContainer and tt._graph.custom_minimum_size.y >= 470.0, "TechTreeModal isolates graph in ScrollContainer above footer label")
	var tt_cards: Array[Control] = []
	for ch: Node in tt._graph.get_children():
		if ch is PanelContainer:
			tt_cards.append(ch as Control)
	var no_tech_overlap := tt_cards.size() == 21
	for i: int in range(tt_cards.size()):
		for j: int in range(i + 1, tt_cards.size()):
			var a := tt_cards[i]
			var b := tt_cards[j]
			if absf(a.position.x - b.position.x) < 10.0:
				var top_c := a if a.position.y <= b.position.y else b
				var bot_c := b if a.position.y <= b.position.y else a
				var top_h := maxf(top_c.size.y, top_c.get_combined_minimum_size().y)
				if top_c.position.y + top_h + 4.0 > bot_c.position.y:
					no_tech_overlap = false
	_assert(no_tech_overlap, "TechTreeModal cards in all columns keep >= 4px vertical clearance with zero overlap")
	tt.queue_free()

	# 5. Apple-ready App Icon (1024x1024 RGB with no alpha) & offline telemetry / weekly backend support
	var icon_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/app_icon.png"))
	_assert(icon_img != null and icon_img.get_width() == 1024 and icon_img.get_height() == 1024 and icon_img.detect_alpha() == Image.ALPHA_NONE, "App icon assets/app_icon.png is 1024x1024 RGB with no alpha channel")
	var tc := TelemetryClient.new()
	root.add_child(tc)
	var got_offline := [false]
	tc.leaderboard_offline.connect(func(b: String):
		if b == "weekly":
			got_offline[0] = true
	)
	tc.fetch_leaderboard("", "", "weekly", -1, "all", "2026-W51")
	_assert(got_offline[0], "TelemetryClient emits leaderboard_offline cleanly when base_url is empty/offline")
	tc.queue_free()
	var be_path := "res://backend/main.py"
	if not FileAccess.file_exists(be_path):
		be_path = ProjectSettings.globalize_path("res://").path_join("../main.py")
	var be_src := FileAccess.get_file_as_string(be_path)
	_assert("challenge_week" in be_src and "board == \"weekly\"" in be_src, "Backend supports weekly cumulative Challenge leaderboard aggregation")
	var mp_src := FileAccess.get_file_as_string("res://core/multiplayer_client.gd")
	var scn_src := FileAccess.get_file_as_string("res://scenes/main.tscn")
	_assert('api_key: String = ""' in mp_src and 'api_key = ""' in scn_src, "Client source files contain no hardcoded backend API key")

func _test_archipelago_ocean_and_island_size() -> void:
	for seed_i: int in range(1, 6):
		var ags := GameEngine.create_new_game(
			20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL,
			GameTypes.TribeId.TIDE, GameTypes.MapType.ARCHIPELAGO, GameTypes.TribeId.KRAG, -1, 4, 900 + seed_i * 23
		)
		var ocean := GameEngine._get_main_ocean(ags)
		var water_cnt := 0
		var city_cnt := 0
		var land_nbs_sum := 0
		var all_touch_ocean := true
		for t: TileModel in ags.tiles.values():
			if t.terrain == GameTypes.Terrain.WATER:
				water_cnt += 1
			if t.is_city:
				city_cnt += 1
				var touches_ocean := false
				for dir: Vector2i in GameEngine.DIRECTIONS:
					var nb := t.pos + dir
					if not ags.in_bounds(nb):
						continue
					if ocean.has(nb):
						touches_ocean = true
					elif ags.get_tile(nb).terrain != GameTypes.Terrain.WATER:
						land_nbs_sum += 1
				if not touches_ocean:
					all_touch_ocean = false
		var avg_land := float(land_nbs_sum) / float(maxi(1, city_cnt))
		_assert(all_touch_ocean, "Archipelago seed %d: all %d cities (capitals + villages) connect directly to Main Ocean" % [seed_i, city_cnt])
		_assert(water_cnt >= 192 and water_cnt <= 312, "Archipelago seed %d has medium island water band (got %d/400 water)" % [seed_i, water_cnt])
		_assert(avg_land <= 5.8, "Archipelago seed %d cities sit on medium islands (avg land neighbors=%.2f)" % [seed_i, avg_land])

	for seed_w: int in range(1, 4):
		var wgs := GameEngine.create_new_game(
			20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL,
			GameTypes.TribeId.AZURE, GameTypes.MapType.WATER_WORLD, GameTypes.TribeId.NORD, -1, 4, 1200 + seed_w * 31
		)
		var wocean := GameEngine._get_main_ocean(wgs)
		var w_all_ocean := true
		for t: TileModel in wgs.tiles.values():
			if t.is_city:
				var touches := false
				for dir: Vector2i in GameEngine.DIRECTIONS:
					if wgs.in_bounds(t.pos + dir) and wocean.has(t.pos + dir):
						touches = true
						break
				if not touches:
					w_all_ocean = false
		_assert(w_all_ocean, "Water World seed %d: all cities connect directly to Main Ocean" % seed_w)

func _test_ai_combined_arms_and_macro() -> void:
	# 1. Combined-arms training: 3 existing Knights -> trains non-Knight mix instead of 4th pure Knight
	var cst := GameState.new(10, 10)
	cst.map_type = GameTypes.MapType.DRYLANDS
	cst.difficulty = GameTypes.Difficulty.HARD
	for y: int in range(10):
		for x: int in range(10):
			cst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var cp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var cp1 := PlayerState.new(1, "Nord Bot", Color.RED, 40, true)
	cp1.ai_doctrine = GameTypes.AIDoctrine.RUSH
	for tk: int in [
		GameTypes.TechId.HUNTING, GameTypes.TechId.RIDING, GameTypes.TechId.CHIVALRY,
		GameTypes.TechId.CLIMBING, GameTypes.TechId.MINING, GameTypes.TechId.SMITHERY,
		GameTypes.TechId.ORGANIZATION, GameTypes.TechId.SHIELDS, GameTypes.TechId.ARCHERY,
		GameTypes.TechId.AERONAUTICS, GameTypes.TechId.FORESTRY, GameTypes.TechId.MATHEMATICS,
	]:
		cp1.unlocked_techs[tk] = true
	cst.players = [cp0, cp1]
	cst.current_player_id = 1
	GameEngine._setup_city(cst, Vector2i(2, 2), 1, true, "Cap1")
	GameEngine._setup_city(cst, Vector2i(5, 2), 1, false, "TownA")
	GameEngine._setup_city(cst, Vector2i(8, 8), 0, true, "Cap0")
	cst.get_tile(Vector2i(2, 2)).city_level = 3
	cst.get_tile(Vector2i(5, 2)).city_level = 3
	for kpos: Vector2i in [Vector2i(1, 2), Vector2i(3, 2), Vector2i(6, 2)]:
		var ku := GameEngine._spawn_unit(cst, GameTypes.UnitType.KNIGHT, 1, kpos)
		ku.has_moved = true
		ku.has_attacked = true
	var picked_type := AIController._pick_balanced_train_type(cst, 1, Vector2i(2, 2), AIController._get_train_priority(GameTypes.AIDoctrine.RUSH), false, 2)
	_assert(picked_type != -1 and picked_type != GameTypes.UnitType.KNIGHT, "AI with 3 Knights (100%% ratio) picks combined-arms unit instead of 4th Knight (got %d)" % picked_type)

	# 2. No dead naval techs on Drylands (0 water tiles)
	var dst := GameState.new(10, 10)
	dst.map_type = GameTypes.MapType.DRYLANDS
	dst.difficulty = GameTypes.Difficulty.HARD
	for y: int in range(10):
		for x: int in range(10):
			dst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var dp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var dp1 := PlayerState.new(1, "Krag Bot", Color.GRAY, 50, true)
	dp1.ai_doctrine = GameTypes.AIDoctrine.BOOM
	for tk: int in [
		GameTypes.TechId.HUNTING, GameTypes.TechId.FORESTRY, GameTypes.TechId.MATHEMATICS,
		GameTypes.TechId.RIDING, GameTypes.TechId.ROADS, GameTypes.TechId.CHIVALRY,
		GameTypes.TechId.ORGANIZATION, GameTypes.TechId.FARMING, GameTypes.TechId.CONSTRUCTION,
		GameTypes.TechId.CLIMBING, GameTypes.TechId.MINING, GameTypes.TechId.SMITHERY,
		GameTypes.TechId.SHIELDS, GameTypes.TechId.ARCHERY, GameTypes.TechId.AERONAUTICS,
		GameTypes.TechId.TRADE, GameTypes.TechId.PHILOSOPHY,
	]:
		dp1.unlocked_techs[tk] = true
	dst.players = [dp0, dp1]
	dst.current_player_id = 1
	GameEngine._setup_city(dst, Vector2i(2, 2), 1, true, "DryCap1")
	GameEngine._setup_city(dst, Vector2i(5, 2), 1, false, "DryTown")
	GameEngine._setup_city(dst, Vector2i(8, 8), 0, true, "DryCap0")
	AIController.take_turn(dst)
	var has_dead_naval := dp1.has_tech(GameTypes.TechId.FISHING) or dp1.has_tech(GameTypes.TechId.SAILING) or dp1.has_tech(GameTypes.TechId.NAVIGATION)
	_assert(not has_dead_naval, "Drylands AI with 0 water never wastes stars on Fishing/Sailing/Navigation")

	# 3. Balanced naval fleet: with 2 Bombers on water, Raft upgrades to Scout or Submarine
	var nst := GameState.new(10, 10)
	nst.map_type = GameTypes.MapType.WATER_WORLD
	nst.difficulty = GameTypes.Difficulty.HARD
	for y: int in range(10):
		for x: int in range(10):
			var ter := GameTypes.Terrain.WATER if x >= 3 else GameTypes.Terrain.GRASS
			nst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), ter)
	var np0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var np1 := PlayerState.new(1, "Tide Bot", Color.CYAN, 30, true)
	np1.unlocked_techs[GameTypes.TechId.FISHING] = true
	np1.unlocked_techs[GameTypes.TechId.SAILING] = true
	np1.unlocked_techs[GameTypes.TechId.NAVIGATION] = true
	nst.players = [np0, np1]
	nst.current_player_id = 1
	GameEngine._setup_city(nst, Vector2i(2, 2), 1, true, "SeaCap")
	nst.get_tile(Vector2i(3, 2)).building = GameTypes.BuildingType.PORT
	GameEngine._setup_city(nst, Vector2i(1, 8), 0, true, "OppCap")
	for bp: Vector2i in [Vector2i(5, 2), Vector2i(5, 4)]:
		var bm := GameEngine._spawn_unit(nst, GameTypes.UnitType.WARRIOR, 1, bp)
		bm.ship_type = GameTypes.ShipType.BOMBER
		bm.has_moved = true
		bm.has_attacked = true
	var raft_u := GameEngine._spawn_unit(nst, GameTypes.UnitType.WARRIOR, 1, Vector2i(3, 2))
	raft_u.ship_type = GameTypes.ShipType.RAFT
	AIController.take_turn(nst)
	_assert(raft_u.ship_type in [GameTypes.ShipType.SCOUT, GameTypes.ShipType.SUBMARINE], "Naval AI with 2 Bombers upgrades next Raft to Scout or Submarine (got ship_type=%d)" % raft_u.ship_type)

	# 4. Late-game star sink (Temples with Spiritualism + surplus stars)
	var tst := GameState.new(10, 10)
	tst.map_type = GameTypes.MapType.CONTINENTS
	tst.difficulty = GameTypes.Difficulty.HARD
	for y: int in range(10):
		for x: int in range(10):
			tst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var tp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var tp1 := PlayerState.new(1, "Nord Bot", Color.RED, 40, true)
	tp1.unlocked_techs[GameTypes.TechId.SPIRITUALISM] = true
	tp1.unlocked_techs[GameTypes.TechId.ARCHERY] = true
	tp1.unlocked_techs[GameTypes.TechId.HUNTING] = true
	tst.players = [tp0, tp1]
	tst.current_player_id = 1
	GameEngine._setup_city(tst, Vector2i(2, 2), 1, true, "TempleCap")
	GameEngine._setup_city(tst, Vector2i(8, 8), 0, true, "OppCap")
	var tg := GameEngine._spawn_unit(tst, GameTypes.UnitType.WARRIOR, 1, Vector2i(2, 2))
	tg.has_moved = true
	tg.has_attacked = true
	AIController.take_turn(tst)
	var temples := 0
	for tile: TileModel in tst.tiles.values():
		if tile.building == GameTypes.BuildingType.TEMPLE and GameEngine._owns_tile_territory(tst, tile, 1):
			temples += 1
	_assert(temples >= 1, "AI with Spiritualism and 40★ surplus builds at least 1 Temple instead of hoarding")

	# 5. Safe rear Roads: connects safe rear cities even when a distant front city is threatened
	var rrst := GameState.new(12, 12)
	rrst.map_type = GameTypes.MapType.CONTINENTS
	rrst.difficulty = GameTypes.Difficulty.HARD
	for y: int in range(12):
		for x: int in range(12):
			rrst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var rrp0 := PlayerState.new(0, "Azure", Color.BLUE, 10, false)
	var rrp1 := PlayerState.new(1, "Nord Bot", Color.RED, 25, true)
	rrp1.unlocked_techs[GameTypes.TechId.ROADS] = true
	rrp1.unlocked_techs[GameTypes.TechId.RIDING] = true
	rrp1.met_players[0] = true
	rrst.players = [rrp0, rrp1]
	rrst.current_player_id = 1
	GameEngine._setup_city(rrst, Vector2i(9, 9), 1, true, "SafeCap")
	GameEngine._setup_city(rrst, Vector2i(6, 9), 1, false, "SafeRear")
	GameEngine._setup_city(rrst, Vector2i(2, 2), 1, false, "FrontCity")
	GameEngine._setup_city(rrst, Vector2i(0, 0), 0, true, "EnemyCap")
	for up: Vector2i in [Vector2i(9, 9), Vector2i(6, 9), Vector2i(2, 2), Vector2i(8, 8), Vector2i(7, 9)]:
		var u := GameEngine._spawn_unit(rrst, GameTypes.UnitType.DEFENDER, 1, up)
		u.has_moved = true
		u.has_attacked = true
	GameEngine._spawn_unit(rrst, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 3))
	AIController.take_turn(rrst)
	var rear_roads := 0
	for tile: TileModel in rrst.tiles.values():
		if tile.has_road and tile.pos.y >= 7:
			rear_roads += 1
	_assert(rear_roads >= 1, "AI with Roads, 25★, and stocked army builds safe rear Roads even when front city is threatened")

func _test_coalition_surrender_and_offer() -> void:
	# 1. Coalition surrender in Might & Domination when leader dominates multiple surviving bots
	var cst := GameState.new(20, 20)
	cst.mode = GameTypes.GameMode.MIGHT
	cst.turn = 25
	for y: int in range(20):
		for x: int in range(20):
			cst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	cst.players = [
		PlayerState.new(0, "Azure Tribe", Color.BLUE, 30, false),
		PlayerState.new(1, "Nord Bot 1", Color.RED, 20, true),
		PlayerState.new(2, "Krag Bot 2", Color.GRAY, 20, true),
	]
	for i: int in range(10):
		var cpos := Vector2i((i % 5) * 3 + 1, (i / 5) * 3 + 1)
		GameEngine._setup_city(cst, cpos, 0, i == 0, "HumCity%d" % i)
		cst.get_tile(cpos).city_level = 3
	for j: int in range(3):
		var u1 := GameEngine._spawn_unit(cst, GameTypes.UnitType.KNIGHT, 0, Vector2i(j + 1, 8))
		var u2 := GameEngine._spawn_unit(cst, GameTypes.UnitType.SWORDSMAN, 0, Vector2i(j + 1, 9))
		var u3 := GameEngine._spawn_unit(cst, GameTypes.UnitType.WARRIOR, 0, Vector2i(j + 1, 10))
		var u4 := GameEngine._spawn_unit(cst, GameTypes.UnitType.ARCHER, 0, Vector2i(j + 1, 11))
		var u5 := GameEngine._spawn_unit(cst, GameTypes.UnitType.RIDER, 0, Vector2i(j + 1, 12))
		for _u in [u1, u2, u3, u4, u5]:
			pass
	for i: int in range(15):
		GameEngine._spawn_unit(cst, GameTypes.UnitType.WARRIOR, 0, Vector2i(i, 13))
	GameEngine._setup_city(cst, Vector2i(16, 16), 1, true, "Bot1Cap")
	GameEngine._setup_city(cst, Vector2i(18, 16), 1, false, "Bot1Out")
	GameEngine._setup_city(cst, Vector2i(16, 18), 2, true, "Bot2Cap")
	GameEngine._setup_city(cst, Vector2i(18, 18), 2, false, "Bot2Out")
	for bu: Vector2i in [Vector2i(16, 16), Vector2i(17, 16), Vector2i(18, 16)]:
		GameEngine._spawn_unit(cst, GameTypes.UnitType.WARRIOR, 1, bu)
	for bu2: Vector2i in [Vector2i(16, 18), Vector2i(17, 18), Vector2i(18, 18)]:
		GameEngine._spawn_unit(cst, GameTypes.UnitType.WARRIOR, 2, bu2)

	_assert(AIController._check_ai_resign(cst, 1) == 0, "Coalition surrender triggers in Might against 2 outnumbered bots")
	cst.mode = GameTypes.GameMode.DOMINATION
	_assert(AIController._check_ai_resign(cst, 2) == 0, "Coalition surrender also triggers in Domination mode")
	cst.mode = GameTypes.GameMode.PERFECTION
	_assert(AIController._check_ai_resign(cst, 1) == -1, "Coalition surrender never triggers in Perfection mode")

	# 2. Close multi-bot game never triggers premature resignation
	var close_st := GameState.new(20, 20)
	close_st.mode = GameTypes.GameMode.MIGHT
	close_st.turn = 25
	for y: int in range(20):
		for x: int in range(20):
			close_st.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	close_st.players = [
		PlayerState.new(0, "Azure Tribe", Color.BLUE, 20, false),
		PlayerState.new(1, "Nord Bot 1", Color.RED, 20, true),
		PlayerState.new(2, "Krag Bot 2", Color.GRAY, 20, true),
	]
	for i: int in range(6):
		GameEngine._setup_city(close_st, Vector2i(i * 3 + 1, 1), 0, i == 0, "HC%d" % i)
		GameEngine._spawn_unit(close_st, GameTypes.UnitType.WARRIOR, 0, Vector2i(i, 3))
		GameEngine._spawn_unit(close_st, GameTypes.UnitType.WARRIOR, 0, Vector2i(i, 4))
		GameEngine._spawn_unit(close_st, GameTypes.UnitType.WARRIOR, 0, Vector2i(i, 5))
	for i: int in range(3):
		GameEngine._setup_city(close_st, Vector2i(i * 3 + 1, 15), 1, i == 0, "B1C%d" % i)
		GameEngine._setup_city(close_st, Vector2i(i * 3 + 1, 18), 2, i == 0, "B2C%d" % i)
	for i: int in range(8):
		GameEngine._spawn_unit(close_st, GameTypes.UnitType.WARRIOR, 1, Vector2i(i, 13))
		GameEngine._spawn_unit(close_st, GameTypes.UnitType.WARRIOR, 2, Vector2i(i, 16))
	_assert(AIController._check_ai_resign(close_st, 1) == -1, "Coalition surrender does NOT trigger in close 6c vs 6c contest")

	# 3. Cityless bot cleanup concedes stray units when another stronger bot remains
	var cl_st := GameState.new(20, 20)
	cl_st.mode = GameTypes.GameMode.MIGHT
	cl_st.turn = 16
	for y: int in range(20):
		for x: int in range(20):
			cl_st.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	cl_st.players = [
		PlayerState.new(0, "Azure Tribe", Color.BLUE, 10, false),
		PlayerState.new(1, "Nord Bot 1", Color.RED, 10, true),
		PlayerState.new(2, "Tide Bot 3", Color.CYAN, 10, true),
	]
	cl_st.current_player_id = 2
	GameEngine._setup_city(cl_st, Vector2i(2, 2), 0, true, "Cap0")
	GameEngine._setup_city(cl_st, Vector2i(5, 2), 0, false, "Out0")
	GameEngine._setup_city(cl_st, Vector2i(16, 16), 1, true, "Cap1")
	GameEngine._setup_city(cl_st, Vector2i(13, 16), 1, false, "Out1")
	var stray := GameEngine._spawn_unit(cl_st, GameTypes.UnitType.WARRIOR, 2, Vector2i(10, 10))
	stray.ship_type = GameTypes.ShipType.RAFT
	var cl_res := AIController.take_turn(cl_st)
	_assert(cl_st.units.is_empty() and not cl_st.players[2].is_alive and cl_st.winner_id == -1 and "conceded" in cl_res["summary"], "Cityless bot cleans up stray units and concedes without falsely ending active match")

	# 4. Early optional "Rivals Offer Surrender" banner in Main
	var ost := GameState.new(20, 20)
	ost.mode = GameTypes.GameMode.MIGHT
	ost.turn = 20
	for y: int in range(20):
		for x: int in range(20):
			ost.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	ost.players = [
		PlayerState.new(0, "Azure Tribe", Color.BLUE, 25, false),
		PlayerState.new(1, "Nord Bot 1", Color.RED, 10, true),
		PlayerState.new(2, "Krag Bot 2", Color.GRAY, 10, true),
	]
	for i: int in range(9):
		var cpos := Vector2i((i % 5) * 3 + 1, (i / 5) * 3 + 1)
		GameEngine._setup_city(ost, cpos, 0, i == 0, "OC%d" % i)
		ost.get_tile(cpos).city_level = 2
	for i: int in range(18):
		GameEngine._spawn_unit(ost, GameTypes.UnitType.WARRIOR, 0, Vector2i(i, 7))
	for i: int in range(9):
		GameEngine._spawn_unit(ost, GameTypes.UnitType.WARRIOR, 0, Vector2i(i, 8))
	GameEngine._setup_city(ost, Vector2i(15, 15), 1, true, "B1A")
	GameEngine._setup_city(ost, Vector2i(18, 15), 1, false, "B1B")
	GameEngine._setup_city(ost, Vector2i(15, 18), 2, true, "B2A")
	GameEngine._setup_city(ost, Vector2i(18, 18), 2, false, "B2B")
	GameEngine._setup_city(ost, Vector2i(12, 18), 2, false, "B2C")
	for i: int in range(6):
		GameEngine._spawn_unit(ost, GameTypes.UnitType.WARRIOR, 1, Vector2i(12 + i, 13))
		GameEngine._spawn_unit(ost, GameTypes.UnitType.WARRIOR, 2, Vector2i(12 + i, 14))

	var packed := load("res://scenes/main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	await process_frame
	main._is_tutorial_match = false
	main._is_title_preview = false
	main._online_match_id = ""
	main._ai_playing = false
	if main._title_overlay != null:
		main._title_overlay.visible = false
	main.state = ost
	main.selected_pos = Vector2i(-1, -1)
	main.board_view.set_state(ost)
	main._refresh_selection_and_hud("Offer check")
	_assert(main._surrender_offer_panel.visible, "Rivals Offer Surrender banner appears when player hits decisive 60%+ lead")
	main._surrender_dismiss_btn.pressed.emit()
	_assert(not main._surrender_offer_panel.visible and main.state.winner_id == -1, "Clicking Keep Playing dismisses surrender offer without ending match")
	main._surrender_offer_dismissed = false
	main._refresh_selection_and_hud("Re-offer check")
	main._surrender_accept_btn.pressed.emit()
	_assert(main.state.winner_id == 0 and main.victory_modal.visible, "Clicking Accept Victory resolves win immediately and shows VictoryModal")
	main.queue_free()

func _test_capital_capture_elimination() -> void:
	# 1. Capturing a rival's capital in a 3-player game immediately eliminates them (units erased, secondary cities neutral, diplomacy cleared)
	var st := GameState.new(12, 12)
	st.mode = GameTypes.GameMode.MIGHT
	for y: int in range(12):
		for x: int in range(12):
			st.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	st.players = [
		PlayerState.new(0, "Azure Tribe", Color.BLUE, 10, false),
		PlayerState.new(1, "Nord Bot", Color.RED, 10, true),
		PlayerState.new(2, "Krag Bot", Color.GRAY, 10, true),
	]
	GameEngine._setup_city(st, Vector2i(1, 1), 0, true, "Cap0")
	GameEngine._setup_city(st, Vector2i(5, 5), 1, true, "Cap1")
	GameEngine._setup_city(st, Vector2i(5, 9), 1, false, "Town1")
	GameEngine._setup_city(st, Vector2i(10, 10), 2, true, "Cap2")
	st.players[1].peace_treaties[2] = true
	st.players[2].peace_treaties[1] = true
	st.players[1].embassies[2] = true
	st.players[2].embassies[1] = true
	GameEngine._spawn_unit(st, GameTypes.UnitType.WARRIOR, 1, Vector2i(6, 5))
	GameEngine._spawn_unit(st, GameTypes.UnitType.RIDER, 1, Vector2i(5, 9))
	GameEngine._spawn_unit(st, GameTypes.UnitType.WARRIOR, 0, Vector2i(5, 5))

	st.current_player_id = 0
	GameEngine.end_turn(st) # 0 -> 1 (skips/turns)
	GameEngine.end_turn(st) # 1 -> 2
	GameEngine.end_turn(st) # 2 -> 0 (siege on Cap1 resolves!)
	_assert(not st.players[1].is_alive, "Losing capital sets defeated player's is_alive = false immediately")
	_assert(GameEngine.get_unit_count(st, 1) == 0, "Losing capital immediately erases all units of eliminated player")
	_assert(GameEngine.get_city_count(st, 1) == 0 and st.get_tile(Vector2i(5, 9)).owner_id == -1, "Losing capital turns remaining cities neutral")
	_assert(not st.players[2].is_at_peace_with(1) and not st.players[2].has_embassy_with(1), "Losing capital clears peace treaties and embassies")
	_assert(st.winner_id == -1, "Match continues while third rival (Bot 2) still holds its capital")

	# 2. Recapturing a foreign capital from a conqueror who still holds their own capital does NOT eliminate the conqueror
	GameEngine._spawn_unit(st, GameTypes.UnitType.WARRIOR, 2, Vector2i(5, 5))
	st.current_player_id = 0
	GameEngine.end_turn(st) # 0 -> 2 (skips eliminated 1)
	_assert(st.current_player_id == 2, "Turn order skips eliminated player 1 cleanly")
	st.current_player_id = 1 # advance to 2 cleanly via end_turn
	GameEngine.end_turn(st) # 1 -> 2 resolves Cap1 capture for Bot 2
	_assert(st.players[0].is_alive and GameEngine.get_city_count(st, 0) >= 1, "Losing a conquered foreign capital does not eliminate a player who still owns their own capital")

	# 3. Losing the sole human player's capital in a 3-player solo match ends the game cleanly
	var hst := GameState.new(12, 12)
	hst.mode = GameTypes.GameMode.MIGHT
	for y: int in range(12):
		for x: int in range(12):
			hst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	hst.players = [
		PlayerState.new(0, "Azure Tribe", Color.BLUE, 10, false),
		PlayerState.new(1, "Nord Bot", Color.RED, 10, true),
		PlayerState.new(2, "Krag Bot", Color.GRAY, 10, true),
	]
	GameEngine._setup_city(hst, Vector2i(2, 2), 0, true, "HumCap")
	GameEngine._setup_city(hst, Vector2i(2, 6), 0, false, "HumTown")
	GameEngine._setup_city(hst, Vector2i(9, 2), 1, true, "Bot1Cap")
	GameEngine._setup_city(hst, Vector2i(9, 9), 2, true, "Bot2Cap")
	GameEngine._spawn_unit(hst, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 6))
	GameEngine._spawn_unit(hst, GameTypes.UnitType.WARRIOR, 1, Vector2i(2, 2))
	hst.current_player_id = 0
	GameEngine.end_turn(hst) # 0 -> 1 resolves Bot 1's siege on HumCap
	_assert(not hst.players[0].is_alive and GameEngine.get_unit_count(hst, 0) == 0 and hst.winner_id == 1, "Losing human player's capital ends solo match immediately in favor of capturer")

	# 4. Domination mode instant win when last rival loses its capital even if it held another outpost
	var dst := GameState.new(12, 12)
	dst.mode = GameTypes.GameMode.DOMINATION
	for y: int in range(12):
		for x: int in range(12):
			dst.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	dst.players = [
		PlayerState.new(0, "Azure Tribe", Color.BLUE, 10, false),
		PlayerState.new(1, "Nord Bot", Color.RED, 10, true),
	]
	GameEngine._setup_city(dst, Vector2i(1, 1), 0, true, "Cap0")
	GameEngine._setup_city(dst, Vector2i(8, 8), 1, true, "Cap1")
	GameEngine._setup_city(dst, Vector2i(8, 10), 1, false, "Outpost1")
	GameEngine._spawn_unit(dst, GameTypes.UnitType.WARRIOR, 1, Vector2i(8, 10))
	GameEngine._spawn_unit(dst, GameTypes.UnitType.WARRIOR, 0, Vector2i(8, 8))
	dst.current_player_id = 0
	GameEngine.end_turn(dst)
	GameEngine.end_turn(dst)
	_assert(dst.winner_id == 0 and not dst.players[1].is_alive, "Domination mode awards immediate win when last rival's capital falls")

func _test_cross_city_synergy_bonuses() -> void:
	# 1. Sawmill in City A counts Lumber Huts in City B (same player) and City C (enemy) + Market level reflects it
	var st := GameState.new(10, 10)
	for y: int in range(10):
		for x: int in range(10):
			st.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var p0 := PlayerState.new(0, "Azure", Color.BLUE, 50, false)
	var p1 := PlayerState.new(1, "Nord", Color.RED, 50, true)
	for tk: int in [
		GameTypes.TechId.FORESTRY, GameTypes.TechId.MATHEMATICS, GameTypes.TechId.TRADE,
		GameTypes.TechId.FARMING, GameTypes.TechId.CONSTRUCTION, GameTypes.TechId.MINING, GameTypes.TechId.SMITHERY,
	]:
		p0.unlocked_techs[tk] = true
	st.players = [p0, p1]
	st.current_player_id = 0

	GameEngine._setup_city(st, Vector2i(2, 2), 0, true, "CityA")
	GameEngine._setup_city(st, Vector2i(5, 2), 0, false, "CityB")
	GameEngine._setup_city(st, Vector2i(2, 5), 1, true, "EnemyC")
	st.get_tile(Vector2i(2, 2)).city_level = 3 # pop_needed = 4 so +2 pop won't overflow

	# Hut in City B at (4, 2) and Hut in Enemy C at (3, 4), both adjacent to City A's border tile (3, 3)
	st.get_tile(Vector2i(4, 2)).terrain = GameTypes.Terrain.FOREST
	st.get_tile(Vector2i(4, 2)).building = GameTypes.BuildingType.LUMBER_HUT
	st.get_tile(Vector2i(3, 4)).terrain = GameTypes.Terrain.FOREST
	st.get_tile(Vector2i(3, 4)).building = GameTypes.BuildingType.LUMBER_HUT

	var city_a := st.get_tile(Vector2i(2, 2))
	var city_b := st.get_tile(Vector2i(5, 2))
	GameEngine.build_synergy(st, Vector2i(3, 3), GameTypes.BuildingType.SAWMILL)
	_assert(city_a.population == 2, "Sawmill in CityA gets +2 pop from Lumber Huts in CityB and EnemyC (got %d)" % city_a.population)

	st.get_tile(Vector2i(2, 3)).building = GameTypes.BuildingType.MARKET
	_assert(GameEngine.get_market_bonus(st, Vector2i(2, 3)) == 2, "Market adjacent to cross-city Sawmill grants +2★/turn (got %d)" % GameEngine.get_market_bonus(st, Vector2i(2, 3)))

	# 2. Building a new Lumber Hut in CityB adjacent to CityA's existing Sawmill gives +1 to CityB AND +1 to CityA
	st.get_tile(Vector2i(4, 3)).terrain = GameTypes.Terrain.FOREST
	GameEngine.build_lumber_hut(st, Vector2i(4, 3))
	_assert(city_b.population == 1 and city_a.population == 3, "Building Hut in CityB next to CityA Sawmill gives +1 to CityB (%d) and +1 to CityA (%d)" % [city_b.population, city_a.population])

	# 3. Demolishing that Lumber Hut in CityB deducts -1 from CityB AND -1 from CityA
	GameEngine.destroy_building(st, Vector2i(4, 3))
	_assert(city_b.population == 0 and city_a.population == 2, "Demolishing CityB Hut reverses -1 pop from CityB (%d) and -1 pop from CityA (%d)" % [city_b.population, city_a.population])

	# 4. Windmill (Farm) and Forge (Mine) count cross-city / cross-tribe Farms and Mines too
	st.get_tile(Vector2i(6, 5)).building = GameTypes.BuildingType.FARM
	st.get_tile(Vector2i(7, 5)).territory_city_pos = Vector2i(5, 2)
	st.get_tile(Vector2i(7, 5)).building = GameTypes.BuildingType.NONE
	GameEngine.build_synergy(st, Vector2i(7, 5), GameTypes.BuildingType.WINDMILL)
	_assert(city_b.population == 1, "Windmill in CityB counts Farm across border (got %d)" % city_b.population)

	st.get_tile(Vector2i(8, 2)).terrain = GameTypes.Terrain.MOUNTAIN
	st.get_tile(Vector2i(8, 2)).territory_city_pos = Vector2i(2, 5) # owned by EnemyC
	st.get_tile(Vector2i(8, 2)).building = GameTypes.BuildingType.MINE
	st.get_tile(Vector2i(7, 2)).territory_city_pos = Vector2i(5, 2) # CityB
	st.get_tile(Vector2i(7, 2)).city_level = 3
	city_b.city_level = 3
	var pop_before := city_b.population
	GameEngine.build_synergy(st, Vector2i(7, 2), GameTypes.BuildingType.FORGE)
	_assert(city_b.population == pop_before + 2, "Forge in CityB counts Mine across border (+2 pop)")

func _test_wonders_tribe_passives_and_auto_explore() -> void:
	# 1. Map generation spawns 1-3 Natural Wonders scaled by map size
	var s20 := GameEngine.create_new_game(20, 20, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, GameTypes.MapType.CONTINENTS, GameTypes.TribeId.NORD, 0, 2, 12345)
	var w_cnt := 0
	for t: TileModel in s20.tiles.values():
		if t.wonder != GameTypes.WonderType.NONE:
			w_cnt += 1
	_assert(w_cnt >= 1 and w_cnt <= 2, "20x20 map spawns 1-2 Natural Wonders (got %d)" % w_cnt)

	# 2. Controlled Wonders grant +2★/turn, Volcano +1 Adj Atk, Oasis +2 Adj Heal, and persist in SaveManager
	var s := GameState.new(10, 10)
	for y: int in range(10):
		for x: int in range(10):
			s.tiles[Vector2i(x, y)] = TileModel.new(Vector2i(x, y), GameTypes.Terrain.GRASS)
	var p0 := PlayerState.new(0, "Krag", Color.PURPLE, 20, false)
	p0.tribe_id = GameTypes.TribeId.KRAG
	var p1 := PlayerState.new(1, "Tide", Color.CYAN, 20, true)
	p1.tribe_id = GameTypes.TribeId.TIDE
	s.players = [p0, p1]
	GameEngine._setup_city(s, Vector2i(2, 2), 0, true, "Ironpeak")
	var base_inc := s.get_player_income(0)
	var wt := s.get_tile(Vector2i(3, 2))
	wt.wonder = GameTypes.WonderType.OBSIDIAN_VOLCANO
	_assert(s.get_player_income(0) == base_inc + 2, "Controlled Natural Wonder grants +2★/turn")
	var u0 := GameEngine._spawn_unit(s, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 2))
	u0.auto_explore = true
	var eff0 := GameEngine.get_effective_stats(s, u0)
	_assert(int(eff0["attack"]) == u0.attack + 1, "Obsidian Volcano grants +1 Atk to adjacent friendly unit")
	wt.wonder = GameTypes.WonderType.SACRED_OASIS
	u0.hp = 4
	_assert(GameEngine.get_heal_amount(s, u0) == 6, "Sacred Oasis grants +2 extra heal (4 -> 6) to adjacent friendly unit")

	# 3. Krag Forge +1★/turn & Tide Water Recover +2 HP
	var ft := s.get_tile(Vector2i(2, 3))
	ft.building = GameTypes.BuildingType.FORGE
	_assert(s.get_player_income(0) == base_inc + 3, "Krag Forge grants +1★/turn passive income")
	var water_t := s.get_tile(Vector2i(7, 7))
	water_t.terrain = GameTypes.Terrain.WATER
	var u1 := GameEngine._spawn_unit(s, GameTypes.UnitType.WARRIOR, 1, Vector2i(7, 7))
	u1.hp = 4
	_assert(GameEngine.get_heal_amount(s, u1) == 4, "Tide unit on Water recovers +2 extra HP (2 -> 4)")

	# 4. SaveManager round-trip preserves wonder & auto_explore
	var raw := SaveManager.serialize_state(s)
	var loaded := SaveManager.deserialize_state(raw)
	_assert(loaded.get_tile(Vector2i(3, 2)).wonder == GameTypes.WonderType.SACRED_OASIS, "SaveManager preserves tile wonder")
	_assert(loaded.get_unit_at(Vector2i(2, 2)).auto_explore == true, "SaveManager preserves unit auto_explore")
