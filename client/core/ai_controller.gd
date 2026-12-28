class_name AIController
extends RefCounted

static func take_rush_turn(state: GameState) -> Dictionary:
	# Aggressive Rush Bot: trains units early, rushes Riding/Chivalry, and pushes villages/capitals
	var player_id := state.current_player_id
	if state.winner_id != -1:
		return {"summary": "", "events": [], "logs": []}

	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.owner_id == player_id and state.get_unit_at(tile.pos) == null:
			for u_type: int in [GameTypes.UnitType.KNIGHT, GameTypes.UnitType.RIDER, GameTypes.UnitType.WARRIOR]:
				if GameEngine.can_train_unit(state, tile.pos, u_type):
					GameEngine.train_unit(state, tile.pos, u_type)
					break

	for tech_id: int in [GameTypes.TechId.RIDING, GameTypes.TechId.CHIVALRY, GameTypes.TechId.ORGANIZATION, GameTypes.TechId.HUNTING]:
		if GameEngine.can_research_tech(state, player_id, tech_id):
			GameEngine.research_tech(state, player_id, tech_id)
			break

	return take_turn(state)

static func take_turn(state: GameState) -> Dictionary:
	var player_id := state.current_player_id
	var events: Array[Dictionary] = []
	var log_lines: Array[String] = []
	if state.winner_id != -1:
		return {"summary": "", "events": events, "logs": log_lines}

	var actions := 0
	var ai_player := state.get_current_player()
	var resign_winner := _check_ai_resign(state, player_id)
	if resign_winner != -1:
		state.winner_id = resign_winner
		var alive_ai_cnt := 0
		for p: PlayerState in state.players:
			if p.id != resign_winner and p.is_ai and (GameEngine.get_city_count(state, p.id) > 0 or GameEngine.get_unit_count(state, p.id) > 0):
				alive_ai_cnt += 1
		var resign_msg := ("Remaining rivals resigned! %s wins!" % state.players[resign_winner].name) if alive_ai_cnt > 1 else ("%s resigned! %s wins!" % [ai_player.name, state.players[resign_winner].name])
		log_lines.append(resign_msg)
		return {"summary": resign_msg, "events": events, "logs": log_lines}

	if state.mode in [GameTypes.GameMode.MIGHT, GameTypes.GameMode.DOMINATION] and state.turn >= 12 and GameEngine.get_city_count(state, player_id) == 0:
		for upos: Vector2i in state.units.keys():
			if (state.units[upos] as UnitModel).owner_id == player_id:
				state.units.erase(upos)
		GameEngine._sync_player_alive_states(state)
		if state.mode == GameTypes.GameMode.DOMINATION:
			GameEngine._check_domination_victory(state)
		var concede_msg := "%s conceded (no cities remaining)!" % ai_player.name
		log_lines.append(concede_msg)
		return {"summary": concede_msg, "events": events, "logs": log_lines}

	var doctrine: int = ai_player.ai_doctrine
	if state.turn == 1:
		log_lines.append("AI Doctrine: %s" % _get_doctrine_name(doctrine))
	var cities_owned := GameEngine.get_city_count(state, player_id)
	var unit_count := GameEngine.get_unit_count(state, player_id)
	var unit_cap := GameEngine.get_unit_capacity(state, player_id)
	var is_brutal := state.difficulty == GameTypes.Difficulty.BRUTAL
	var is_hard_plus := state.difficulty >= GameTypes.Difficulty.HARD
	var under_threat := _is_empire_threatened(state, player_id)
	var train_order: Array[int] = _get_train_priority(doctrine)

	var is_naval_map := state.map_type in [GameTypes.MapType.ARCHIPELAGO, GameTypes.MapType.WATER_WORLD]
	var need_port := false
	var port_count := 0
	var water_tiles := 0
	var has_coastal_city := false
	for tile: TileModel in state.tiles.values():
		if tile.terrain == GameTypes.Terrain.WATER:
			water_tiles += 1
		if tile.building == GameTypes.BuildingType.PORT and GameEngine._owns_tile_territory(state, tile, player_id):
			port_count += 1
		elif tile.terrain == GameTypes.Terrain.WATER and GameEngine._owns_tile_territory(state, tile, player_id):
			if not GameEngine._city_has_building(state, tile.territory_city_pos, GameTypes.BuildingType.PORT):
				need_port = true
		if tile.is_city and tile.owner_id == player_id and not has_coastal_city:
			for dir: Vector2i in GameEngine.DIRECTIONS:
				var nb: Vector2i = tile.pos + dir
				if state.in_bounds(nb) and state.get_tile(nb).terrain == GameTypes.Terrain.WATER:
					has_coastal_city = true
					break
	var has_meaningful_water: bool = is_naval_map or has_coastal_city or (float(water_tiles) / float(maxi(1, state.tiles.size())) >= 0.08)
	var naval_techs: Array[int] = [GameTypes.TechId.FISHING, GameTypes.TechId.SAILING, GameTypes.TechId.NAVIGATION]

	# On naval maps with Sailing, build a Port FIRST before spending stars on land techs/units
	if is_naval_map and ai_player.has_tech(GameTypes.TechId.SAILING) and (port_count == 0 or need_port):
		for tile: TileModel in state.tiles.values():
			if tile.terrain == GameTypes.Terrain.WATER and GameEngine.can_build_port(state, tile.pos):
				if not GameEngine._city_has_building(state, tile.territory_city_pos, GameTypes.BuildingType.PORT):
					var p_msg := GameEngine.build_port(state, tile.pos)
					if p_msg != "":
						log_lines.append(p_msg)
						actions += 1
						port_count += 1
						break

	var saving_for_first_port := is_naval_map and ai_player.has_tech(GameTypes.TechId.SAILING) and port_count == 0 and need_port and not under_threat
	var saving_for_water_world_sailing := state.map_type == GameTypes.MapType.WATER_WORLD and not ai_player.has_tech(GameTypes.TechId.SAILING) and unit_count >= 1 and not under_threat

	var target_units := mini(unit_cap, maxi(cities_owned + 3, int(float(unit_cap) * 0.72)))

	# 0. Emergency Defense Training: train defensive anti-Knight units FIRST in threatened cities, then reinforce rear cities
	if under_threat:
		var defense_order: Array[int] = [
			GameTypes.UnitType.DEFENDER, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.KNIGHT,
			GameTypes.UnitType.ARCHER, GameTypes.UnitType.RIDER, GameTypes.UnitType.WARRIOR,
		]
		var threatened_cities: Array[TileModel] = []
		for tile: TileModel in state.tiles.values():
			if tile.is_city and tile.owner_id == player_id and state.get_unit_at(tile.pos) == null and _is_city_threatened(state, tile.pos, player_id, 3):
				threatened_cities.append(tile)
		threatened_cities.sort_custom(func(a: TileModel, b: TileModel) -> bool:
			return a.is_capital and not b.is_capital
		)
		for tile: TileModel in threatened_cities:
			for u_type: int in defense_order:
				if GameEngine.can_train_unit(state, tile.pos, u_type):
					var tu := GameEngine.train_unit(state, tile.pos, u_type)
					log_lines.append("Priority Trained %s at %s" % [tu.get_display_name(), tile.city_name])
					actions += 1
					unit_count += 1
					break
		if unit_count < target_units:
			var reinforce_order: Array[int] = [
				GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.KNIGHT, GameTypes.UnitType.RIDER,
				GameTypes.UnitType.AIRSHIP, GameTypes.UnitType.ARCHER, GameTypes.UnitType.DEFENDER, GameTypes.UnitType.WARRIOR,
			]
			for tile: TileModel in state.tiles.values():
				if tile.is_city and tile.owner_id == player_id and state.get_unit_at(tile.pos) == null:
					var u_type := _pick_balanced_train_type(state, player_id, tile.pos, reinforce_order, is_naval_map, cities_owned)
					if u_type != -1:
						var tu := GameEngine.train_unit(state, tile.pos, u_type)
						log_lines.append("Priority Trained %s at %s" % [tu.get_display_name(), tile.city_name])
						actions += 1
						unit_count += 1
					if unit_count >= target_units:
						break
	elif not saving_for_first_port and not saving_for_water_world_sailing and unit_count < target_units:
		var early_tempo: Array[int] = [GameTypes.UnitType.KNIGHT, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.RIDER, GameTypes.UnitType.AIRSHIP, GameTypes.UnitType.WARRIOR]
		if state.turn <= 6 and not is_naval_map:
			early_tempo = [GameTypes.UnitType.RIDER, GameTypes.UnitType.KNIGHT, GameTypes.UnitType.WARRIOR, GameTypes.UnitType.SWORDSMAN]
		for tile: TileModel in state.tiles.values():
			if tile.is_city and tile.owner_id == player_id and state.get_unit_at(tile.pos) == null:
				var u_type := _pick_balanced_train_type(state, player_id, tile.pos, early_tempo, is_naval_map, cities_owned)
				if u_type != -1:
					var tu := GameEngine.train_unit(state, tile.pos, u_type)
					log_lines.append("Priority Trained %s at %s" % [tu.get_display_name(), tile.city_name])
					actions += 1
					unit_count += 1
				if unit_count >= target_units:
					break

	# 1. Research useful techs when affordable (driven by map type & rolled AI doctrine)
	var tech_priority: Array[int] = _get_tech_priority(state.map_type, doctrine)
	var researched_this_turn := false
	if under_threat and GameEngine.can_research_tech(state, player_id, GameTypes.TechId.SHIELDS):
		var enemy_has_cavalry := false
		for tile: TileModel in state.tiles.values():
			var eu := state.get_unit_at(tile.pos)
			if eu != null and eu.owner_id != player_id and eu.unit_type in [GameTypes.UnitType.RIDER, GameTypes.UnitType.KNIGHT]:
				enemy_has_cavalry = true
				break
		var shields_cost := GameEngine.get_tech_cost(state, player_id, GameTypes.TechId.SHIELDS)
		if (enemy_has_cavalry and ai_player.stars >= shields_cost) or ai_player.stars >= shields_cost + 3:
			var s_msg := GameEngine.research_tech(state, player_id, GameTypes.TechId.SHIELDS)
			log_lines.append(s_msg)
			actions += 1
			researched_this_turn = true
	var tech_count := ai_player.unlocked_techs.size()
	var critically_under_armied := under_threat and (unit_count == 0 or unit_count < cities_owned)
	var skip_non_core_tech := critically_under_armied or (is_hard_plus and tech_count >= 6 and ai_player.stars < 25 and unit_count < maxi(4, int(float(unit_cap) * 0.75)))
	for tech_id: int in tech_priority:
		if researched_this_turn or saving_for_first_port:
			break
		if not has_meaningful_water and tech_id in naval_techs:
			continue
		if skip_non_core_tech:
			if critically_under_armied:
				if not (tech_id in [GameTypes.TechId.SHIELDS, GameTypes.TechId.CHIVALRY]):
					continue
			elif not (tech_id in [GameTypes.TechId.CHIVALRY, GameTypes.TechId.SAILING, GameTypes.TechId.NAVIGATION]):
				continue
		if not is_naval_map and tech_id in [GameTypes.TechId.SAILING, GameTypes.TechId.NAVIGATION]:
			if cities_owned < 4 or under_threat or ai_player.stars < 14:
				continue
			if state.map_type == GameTypes.MapType.DRYLANDS and ai_player.stars < 16:
				continue
		var reserve := 0 if ((is_naval_map and tech_id in [GameTypes.TechId.FISHING, GameTypes.TechId.SAILING]) or unit_count >= unit_cap) else (4 if under_threat else (3 if (state.turn >= 3 and unit_count < cities_owned + 2) else 0))
		if GameEngine.can_research_tech(state, player_id, tech_id) and state.get_current_player().stars >= GameEngine.get_tech_cost(state, player_id, tech_id) + reserve:
			var t_msg := GameEngine.research_tech(state, player_id, tech_id)
			log_lines.append(t_msg)
			actions += 1
			researched_this_turn = true
			break
	# Fallback: spend true surplus stars on remaining non-dead techs (more eager in Perfection score race)
	var is_perfection := state.mode == GameTypes.GameMode.PERFECTION
	var allow_surplus_tech := (is_perfection and ai_player.stars >= 18) or (not under_threat and ai_player.stars >= 28 and unit_count >= mini(unit_cap, maxi(cities_owned + 2, int(float(unit_cap) * 0.65)))) or (ai_player.stars >= 45 and not critically_under_armied)
	if not researched_this_turn and not saving_for_first_port and not skip_non_core_tech and allow_surplus_tech:
		for tech_id: int in GameTypes.TechId.values():
			if not has_meaningful_water and tech_id in naval_techs:
				continue
			if GameEngine.can_research_tech(state, player_id, tech_id) and state.get_current_player().stars >= GameEngine.get_tech_cost(state, player_id, tech_id):
				var t_msg := GameEngine.research_tech(state, player_id, tech_id)
				log_lines.append(t_msg)
				actions += 1
				break

	# 1b. Build a Port on coastal water if on Archipelago, Naval doctrine, or sitting on surplus stars (>= 12)
	if is_naval_map or (doctrine == GameTypes.AIDoctrine.NAVAL and state.get_current_player().stars >= 10) or state.get_current_player().stars >= 12:
		for tile: TileModel in state.tiles.values():
			if tile.terrain == GameTypes.Terrain.WATER and GameEngine.can_build_port(state, tile.pos):
				if not GameEngine._city_has_building(state, tile.territory_city_pos, GameTypes.BuildingType.PORT):
					GameEngine.build_port(state, tile.pos)
					actions += 1
					break

	# 2. Harvest affordable resources in AI territory (cheapest first)
	var harvestables: Array[TileModel] = []
	for tile: TileModel in state.tiles.values():
		if GameEngine.can_harvest(state, tile.pos):
			harvestables.append(tile)
	harvestables.sort_custom(func(a: TileModel, b: TileModel) -> bool:
		return GameTypes.RESOURCE_INFO[a.resource]["cost"] < GameTypes.RESOURCE_INFO[b.resource]["cost"]
	)
	for tile: TileModel in harvestables:
		if GameEngine.can_harvest(state, tile.pos):
			var h_msg := GameEngine.harvest_resource(state, tile.pos)
			log_lines.append(h_msg)
			actions += 1

	var skip_econ_spam := critically_under_armied or saving_for_first_port or saving_for_water_world_sailing or ((under_threat or state.turn >= 4) and unit_count < mini(unit_cap, cities_owned * 2) and ai_player.stars < 12)
	# 2b. Build Lumber Huts if Forestry is unlocked
	if not skip_econ_spam and state.get_current_player().has_tech(GameTypes.TechId.FORESTRY):
		for tile: TileModel in state.tiles.values():
			if GameEngine.can_build_lumber_hut(state, tile.pos):
				var lh_msg := GameEngine.build_lumber_hut(state, tile.pos)
				log_lines.append(lh_msg)
				actions += 1

	# 2c. Build Synergy buildings (only when adjacent matching buildings >= 1) and place unlocked Monuments
	if GameEngine.get_available_monument(state, player_id) != -1:
		for tile: TileModel in state.tiles.values():
			if GameEngine.can_build_monument(state, tile.pos):
				var m_msg := GameEngine.build_monument(state, tile.pos)
				if m_msg != "":
					log_lines.append(m_msg)
					actions += 1
				break

	if not skip_econ_spam and (is_hard_plus or state.get_current_player().stars >= 10):
		for tile: TileModel in state.tiles.values():
			for b_type: int in [GameTypes.BuildingType.SAWMILL, GameTypes.BuildingType.FORGE, GameTypes.BuildingType.WINDMILL, GameTypes.BuildingType.MARKET]:
				if GameEngine.can_build_synergy(state, tile.pos, b_type):
					var adj_ok := true
					if b_type == GameTypes.BuildingType.SAWMILL:
						adj_ok = GameEngine._count_adjacent_building(state, tile.pos, GameTypes.BuildingType.LUMBER_HUT, -1) >= 1
					elif b_type == GameTypes.BuildingType.FORGE:
						adj_ok = GameEngine._count_adjacent_building(state, tile.pos, GameTypes.BuildingType.MINE, -1) >= 1
					elif b_type == GameTypes.BuildingType.WINDMILL:
						adj_ok = GameEngine._count_adjacent_building(state, tile.pos, GameTypes.BuildingType.FARM, -1) >= 1
					if not adj_ok:
						continue
					var syn_msg := GameEngine.build_synergy(state, tile.pos, b_type)
					log_lines.append(syn_msg)
					actions += 1
					break

	# 2d. Build Roads toward unconnected safe rear cities when Roads tech is unlocked
	unit_count = GameEngine.get_unit_count(state, player_id)
	var can_build_roads := unit_count >= mini(unit_cap, cities_owned + 2) and ai_player.has_tech(GameTypes.TechId.ROADS) and ((not under_threat and ai_player.stars >= 6) or (not critically_under_armied and ai_player.stars >= 16))
	if can_build_roads:
		var cap_tile := GameEngine.get_player_capital(state, player_id)
		if cap_tile != null:
			var max_roads := 3 if ai_player.stars >= 15 else 1
			var roads_built := 0
			for city_t: TileModel in state.tiles.values():
				if city_t.is_city and city_t.owner_id == player_id and not city_t.is_capital and not city_t.connected_to_capital:
					if _is_city_threatened(state, city_t.pos, player_id, 2):
						continue
					var road_pos := _pick_road_step_toward(state, player_id, city_t.pos, cap_tile.pos)
					if road_pos != Vector2i(-1, -1) and GameEngine.can_build_road(state, road_pos) and not _is_city_threatened(state, road_pos, player_id, 2):
						var r_msg := GameEngine.build_road(state, road_pos)
						if r_msg != "":
							log_lines.append(r_msg)
							actions += 1
							roads_built += 1
						if roads_built >= max_roads or ai_player.stars < 6:
							break

	# 2e. AI Diplomacy: build Embassies & (in 3+ player games) occasionally offer Peace to other bots
	if ai_player.has_tech(GameTypes.TechId.PHILOSOPHY) and ai_player.stars >= 8 and not under_threat:
		for other: PlayerState in state.players:
			if other.id != player_id and GameEngine.can_build_embassy(state, player_id, other.id):
				if ai_player.is_at_peace_with(other.id) or doctrine != GameTypes.AIDoctrine.RUSH:
					var e_msg := GameEngine.build_embassy(state, player_id, other.id)
					if e_msg != "":
						log_lines.append(e_msg)
						actions += 1
						break
	if state.players.size() >= 3 and state.turn >= 5 and not under_threat and doctrine in [GameTypes.AIDoctrine.BOOM, GameTypes.AIDoctrine.NAVAL]:
		for other: PlayerState in state.players:
			if other.id != player_id and other.is_ai and GameEngine.can_offer_peace(state, player_id, other.id):
				var p_msg := GameEngine.offer_peace(state, player_id, other.id)
				if p_msg != "":
					log_lines.append(p_msg)
					actions += 1
					break

	# 3. Move, heal, & attack with AI units
	var assigned_goals := {} # Vector2i -> bool so units spread out across different villages/fronts
	var scouts_assigned := 0
	var max_scouts := 1
	if state.difficulty == GameTypes.Difficulty.NORMAL:
		max_scouts = 2 if state.width >= 24 else 1
	elif is_hard_plus:
		max_scouts = maxi(3, state.width / 7) if cities_owned < 8 else 2
	var unit_positions: Array[Vector2i] = []
	for pos: Vector2i in state.units.keys():
		var u: UnitModel = state.units[pos]
		if u.owner_id == player_id:
			unit_positions.append(pos)
	if state.difficulty >= GameTypes.Difficulty.NORMAL:
		unit_positions.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var ua: UnitModel = state.get_unit_at(a)
			var ub: UnitModel = state.get_unit_at(b)
			if ua == null:
				return false
			if ub == null:
				return true
			return _unit_action_priority(ua) < _unit_action_priority(ub)
		)

	for pos: Vector2i in unit_positions:
		var unit: UnitModel = state.get_unit_at(pos)
		if unit == null or unit.owner_id != player_id or state.winner_id != -1:
			continue

		if unit.can_promote():
			unit.promote()

		if GameEngine.can_examine_ruins(state, unit):
			var ex_msg := GameEngine.examine_ruins(state, unit)
			if ex_msg != "":
				events.append({"pos": unit.pos, "text": "RUINS!", "color": Color(1.0, 0.86, 0.30)})
				log_lines.append(ex_msg)
				actions += 1
				continue

		if GameEngine.can_heal_allies(state, unit):
			var ha_msg := GameEngine.heal_adjacent_allies(state, unit)
			if ha_msg != "":
				events.append({"pos": unit.pos, "text": "+HP", "color": Color(0.4, 0.95, 0.45)})
				log_lines.append(ha_msg)
				actions += 1
				continue

		var standing_tile: TileModel = state.get_tile(unit.pos)
		var is_sieging := standing_tile.is_city and standing_tile.owner_id != player_id

		# If we can step directly onto an uncaptured city this turn, prioritize that over trading blows!
		var moves := GameEngine.get_valid_moves(state, unit)
		var city_capture_move := Vector2i(-1, -1)
		if not is_sieging:
			for m: Vector2i in moves:
				var mt := state.get_tile(m)
				if mt.is_city and mt.owner_id != player_id:
					if city_capture_move == Vector2i(-1, -1) or (mt.is_capital and mt.owner_id != -1):
						city_capture_move = m
					if mt.is_capital and mt.owner_id != -1:
						break

		if city_capture_move != Vector2i(-1, -1):
			var from_pos := unit.pos
			GameEngine.move_unit(state, unit, city_capture_move)
			events.append({"type": "move", "uid": unit.id, "from": from_pos, "pos": city_capture_move, "text": "SIEGE!", "color": Color(1.0, 0.65, 0.35)})
			log_lines.append("%s moved %s -> %s (siege)" % [unit.get_display_name(), str(from_pos), str(city_capture_move)])
			actions += 1
			continue

		var targets := GameEngine.get_attackable_targets(state, unit)
		var did_attack := false
		while targets.size() > 0 and not unit.has_attacked and state.winner_id == -1:
			var best_target := _pick_best_target(state, unit, targets)
			if best_target == Vector2i(-1, -1):
				break
			var prev := GameEngine.preview_attack(state, unit, best_target)
			var atk_msg := GameEngine.attack_unit(state, unit, best_target)
			did_attack = true
			events.append({"pos": best_target, "text": "-%d" % prev["deal"], "color": Color(1.0, 0.35, 0.35)})
			log_lines.append(atk_msg)
			actions += 1
			if unit.hp <= 0:
				break
			targets = GameEngine.get_attackable_targets(state, unit)
		if unit.hp <= 0 or unit.has_moved:
			continue
		if unit.has_attacked and not unit.escape:
			continue

		if is_sieging:
			if GameEngine.can_heal(state, unit):
				GameEngine.heal_unit(state, unit)
				actions += 1
			continue

		if unit.hp <= unit.max_hp / 2 and GameEngine.can_heal(state, unit):
			GameEngine.heal_unit(state, unit)
			events.append({"pos": unit.pos, "text": "+HP", "color": Color(0.4, 0.95, 0.45)})
			log_lines.append("%s healed at %s" % [unit.get_display_name(), str(unit.pos)])
			actions += 1
			continue

		var skip_upgrade := under_threat and unit_count < cities_owned + 2 and unit.hp > unit.max_hp / 2 and ai_player.stars < 12
		var upg_type: int = -1 if skip_upgrade else _pick_ai_upgrade(state, unit)
		if upg_type != -1:
			var upg_msg: String = GameEngine.upgrade_unit(state, unit, upg_type)
			if upg_msg != "":
				events.append({"pos": unit.pos, "text": "UPGRADE!", "color": Color(0.45, 0.85, 1.0)})
				log_lines.append(upg_msg)
				actions += 1
				continue

		# Hold garrison on a threatened friendly city; non-Defenders can step out only if we immediately train a replacement
		if standing_tile.is_city and standing_tile.owner_id == player_id and _is_city_threatened(state, standing_tile.pos, player_id, 2):
			var can_replace := unit.unit_type != GameTypes.UnitType.DEFENDER and moves.size() > 0 and GameEngine.get_city_unit_count(state, standing_tile.pos) < GameEngine.get_city_unit_cap(standing_tile)
			var rep_type := -1
			if can_replace:
				for rt: int in [GameTypes.UnitType.DEFENDER, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.KNIGHT, GameTypes.UnitType.WARRIOR]:
					var rstats: Dictionary = GameTypes.UNIT_STATS[rt]
					if ai_player.has_tech(rstats["tech"]) and ai_player.stars >= int(rstats["cost"]):
						rep_type = rt
						break
			if rep_type != -1:
				var city_pos := standing_tile.pos
				var from_pos := unit.pos
				var step_move := _pick_best_move(state, player_id, unit, moves, assigned_goals, false, port_count > 0)
				GameEngine.move_unit(state, unit, step_move)
				if unit.pos != from_pos:
					events.append({"type": "move", "uid": unit.id, "from": from_pos, "pos": step_move, "text": "Moved", "color": Color(1.0, 0.65, 0.35)})
					log_lines.append("%s stepped out %s -> %s" % [unit.get_display_name(), str(from_pos), str(step_move)])
					actions += 1
					if GameEngine.can_train_unit(state, city_pos, rep_type):
						var rep_u := GameEngine.train_unit(state, city_pos, rep_type)
						if rep_u != null:
							log_lines.append("Garrison Replaced with %s at %s" % [rep_u.get_display_name(), standing_tile.city_name])
							actions += 1
							unit_count += 1
					continue
			if GameEngine.can_heal(state, unit):
				GameEngine.heal_unit(state, unit)
				events.append({"pos": unit.pos, "text": "+HP", "color": Color(0.4, 0.95, 0.45)})
				log_lines.append("%s garrisoned & healed at %s" % [unit.get_display_name(), str(unit.pos)])
				actions += 1
			continue

		if standing_tile.terrain == GameTypes.Terrain.WATER and unit.ship_type <= GameTypes.ShipType.RAFT:
			var bombers := 0
			var scouts := 0
			var subs := 0
			for su: UnitModel in state.units.values():
				if su.owner_id == player_id:
					if su.ship_type == GameTypes.ShipType.BOMBER:
						bombers += 1
					elif su.ship_type == GameTypes.ShipType.SCOUT:
						scouts += 1
					elif su.ship_type == GameTypes.ShipType.SUBMARINE:
						subs += 1
			var ship_order: Array[int] = [GameTypes.ShipType.BOMBER, GameTypes.ShipType.SCOUT, GameTypes.ShipType.SUBMARINE]
			if scouts + subs <= bombers:
				if scouts <= subs:
					ship_order = [GameTypes.ShipType.SCOUT, GameTypes.ShipType.SUBMARINE, GameTypes.ShipType.BOMBER]
				else:
					ship_order = [GameTypes.ShipType.SUBMARINE, GameTypes.ShipType.SCOUT, GameTypes.ShipType.BOMBER]
			for st: int in ship_order:
				if GameEngine.can_upgrade_ship(state, unit, st):
					var su_msg := GameEngine.upgrade_ship(state, unit, st)
					if su_msg != "":
						events.append({"pos": unit.pos, "text": "SHIP!", "color": Color(0.45, 0.85, 1.0)})
						log_lines.append(su_msg)
						actions += 1
						break
			if unit.has_moved:
				continue

		if unit.has_moved:
			continue
		if did_attack:
			moves = GameEngine.get_valid_moves(state, unit)
		if moves.size() > 0:
			var from_pos := unit.pos
			var use_scout := scouts_assigned < max_scouts and unit_positions.size() >= 2 and (unit.movement >= 2 or not under_threat or unit_positions.size() >= 3)
			if use_scout:
				scouts_assigned += 1
			var best_move := _pick_best_move(state, player_id, unit, moves, assigned_goals, use_scout, port_count > 0)
			var move_msg := GameEngine.move_unit(state, unit, best_move)
			if unit.pos != from_pos:
				var label := "SIEGE!" if "sieging" in move_msg else "Moved"
				events.append({"type": "move", "uid": unit.id, "from": from_pos, "pos": best_move, "text": label, "color": Color(1.0, 0.65, 0.35)})
				log_lines.append("%s moved %s -> %s" % [unit.get_display_name(), str(from_pos), str(best_move)])
				actions += 1

			var after_targets := GameEngine.get_attackable_targets(state, unit)
			while after_targets.size() > 0 and not unit.has_attacked and state.winner_id == -1:
				var best_target := _pick_best_target(state, unit, after_targets)
				if best_target == Vector2i(-1, -1):
					break
				var prev := GameEngine.preview_attack(state, unit, best_target)
				var atk_msg := GameEngine.attack_unit(state, unit, best_target)
				events.append({"pos": best_target, "text": "-%d" % prev["deal"], "color": Color(1.0, 0.35, 0.35)})
				log_lines.append(atk_msg)
				actions += 1
				after_targets = GameEngine.get_attackable_targets(state, unit)

	# 4. Train units on empty friendly cities (save for Chivalry if Riding is unlocked & not threatened; save for Port/Sailing on Naval maps)
	unit_count = GameEngine.get_unit_count(state, player_id)
	var saving_for_naval := (need_port or saving_for_water_world_sailing) and unit_count >= 1
	var saving_for_chivalry := (not under_threat) and ai_player.has_tech(GameTypes.TechId.RIDING) and not ai_player.has_tech(GameTypes.TechId.CHIVALRY) and cities_owned >= 3 and unit_count >= cities_owned + 2 and ai_player.stars >= int(float(GameEngine.get_tech_cost(state, player_id, GameTypes.TechId.CHIVALRY)) * 0.55) and ai_player.stars < GameEngine.get_tech_cost(state, player_id, GameTypes.TechId.CHIVALRY)
	if not saving_for_naval and not saving_for_chivalry:
		for tile: TileModel in state.tiles.values():
			if tile.is_city and tile.owner_id == player_id and state.get_unit_at(tile.pos) == null:
				var u_type := _pick_balanced_train_type(state, player_id, tile.pos, train_order, is_naval_map, cities_owned)
				if u_type != -1:
					var tu := GameEngine.train_unit(state, tile.pos, u_type)
					log_lines.append("Trained %s at %s" % [tu.get_display_name(), tile.city_name])
					actions += 1

	# 5. Late-game surplus star sinks (Temples + Forest-to-Giant upgrades) to prevent star hoarding
	unit_count = GameEngine.get_unit_count(state, player_id)
	if not critically_under_armied:
		if ai_player.has_tech(GameTypes.TechId.SPIRITUALISM) and ((is_perfection and ai_player.stars >= 16) or ai_player.stars >= 24):
			var temples_built := 0
			for tile: TileModel in state.tiles.values():
				if temples_built >= 2 or ai_player.stars < 16:
					break
				if GameEngine.can_build_temple(state, tile.pos):
					var tp_msg := GameEngine.build_temple(state, tile.pos)
					if tp_msg != "":
						log_lines.append(tp_msg)
						actions += 1
						temples_built += 1
		if ai_player.stars >= 24:
			var pop_sinks := 0
			for tile: TileModel in state.tiles.values():
				if pop_sinks >= 2 or ai_player.stars < 10:
					break
				if ai_player.has_tech(GameTypes.TechId.CONSTRUCTION) and ai_player.has_tech(GameTypes.TechId.FARMING) and GameEngine.can_burn_forest(state, tile.pos):
					var bf_msg := GameEngine.burn_forest(state, tile.pos)
					if bf_msg != "":
						log_lines.append(bf_msg)
						actions += 1
						pop_sinks += 1
						if GameEngine.can_harvest(state, tile.pos):
							var hf_msg := GameEngine.harvest_resource(state, tile.pos)
							if hf_msg != "":
								log_lines.append(hf_msg)
								actions += 1
				elif ai_player.has_tech(GameTypes.TechId.SPIRITUALISM) and ai_player.has_tech(GameTypes.TechId.FORESTRY) and GameEngine.can_grow_forest(state, tile.pos):
					var gf_msg := GameEngine.grow_forest(state, tile.pos)
					if gf_msg != "":
						log_lines.append(gf_msg)
						actions += 1
						pop_sinks += 1
						if GameEngine.can_build_lumber_hut(state, tile.pos):
							var lh2_msg := GameEngine.build_lumber_hut(state, tile.pos)
							if lh2_msg != "":
								log_lines.append(lh2_msg)
								actions += 1

	return {"summary": "%s finished its turn (%d actions)." % [ai_player.name, actions], "events": events, "logs": log_lines}

static func _check_ai_resign(state: GameState, player_id: int) -> int:
	if not (state.mode in [GameTypes.GameMode.MIGHT, GameTypes.GameMode.DOMINATION]) or state.turn < 12 or state.width < 14:
		return -1
	var leader_id := -1
	var leader_cities := -1
	var leader_units := -1
	var leader_income := -1
	var alive_players: Array[PlayerState] = []
	for p: PlayerState in state.players:
		var pc := GameEngine.get_city_count(state, p.id)
		var pu := GameEngine.get_unit_count(state, p.id)
		if pc > 0 or pu > 0:
			alive_players.append(p)
			var pi := state.get_player_income(p.id)
			if pc > leader_cities or (pc == leader_cities and (pu > leader_units or (pu == leader_units and pi > leader_income))):
				leader_id = p.id
				leader_cities = pc
				leader_units = pu
				leader_income = pi
	if alive_players.size() < 2 or leader_id == -1 or leader_id == player_id:
		return -1
	for p: PlayerState in alive_players:
		if p.id != leader_id and not p.is_ai:
			return -1

	var rem_cities := 0
	var rem_units := 0
	var rem_income := 0
	for p: PlayerState in alive_players:
		if p.id != leader_id:
			rem_cities += GameEngine.get_city_count(state, p.id)
			rem_units += GameEngine.get_unit_count(state, p.id)
			rem_income += state.get_player_income(p.id)

	var city_share := float(leader_cities) / float(maxi(1, leader_cities + rem_cities))
	if rem_cities == 0:
		return leader_id
	if rem_cities <= 3 and rem_units <= 2 and leader_cities >= rem_cities * 3 and leader_units >= rem_units * 4 + 4:
		return leader_id
	if leader_cities >= maxi(5, rem_cities * 2) and leader_units >= maxi(10, rem_units * 3 + 3) and leader_income >= maxi(18, int(float(rem_income) * 1.75)):
		return leader_id
	if city_share >= 0.65 and leader_cities >= 8 and leader_units >= maxi(14, int(float(rem_units) * 2.2)) and leader_income >= int(float(rem_income) * 1.75):
		return leader_id
	if city_share >= 0.60 and leader_cities >= 7 and leader_units >= maxi(18, rem_units * 3) and leader_income >= int(float(rem_income) * 1.6):
		return leader_id
	return -1

static func get_surrender_offer_info(state: GameState, human_pid: int = 0) -> Dictionary:
	if state == null or state.winner_id != -1 or not (state.mode in [GameTypes.GameMode.MIGHT, GameTypes.GameMode.DOMINATION]):
		return {}
	if state.turn < 14 or state.width < 14 or human_pid < 0 or human_pid >= state.players.size():
		return {}
	var human_cities := GameEngine.get_city_count(state, human_pid)
	var human_units := GameEngine.get_unit_count(state, human_pid)
	var human_income := state.get_player_income(human_pid)
	var rem_cities := 0
	var rem_units := 0
	var rem_income := 0
	var rem_bots := 0
	for p: PlayerState in state.players:
		if p.id == human_pid:
			continue
		var pc := GameEngine.get_city_count(state, p.id)
		var pu := GameEngine.get_unit_count(state, p.id)
		if pc > 0 or pu > 0:
			if not p.is_ai:
				return {}
			rem_bots += 1
			rem_cities += pc
			rem_units += pu
			rem_income += state.get_player_income(p.id)
	if rem_bots == 0:
		return {}
	var city_share := float(human_cities) / float(maxi(1, human_cities + rem_cities))
	var army_ratio := float(human_units) / float(maxi(1, rem_units))
	if city_share >= 0.58 and human_cities >= 6 and human_units >= maxi(14, int(float(rem_units) * 1.8)) and human_income >= int(float(rem_income) * 1.55):
		return {
			"can_offer": true,
			"city_share_pct": int(round(city_share * 100.0)),
			"army_ratio": army_ratio,
			"rem_bots": rem_bots,
		}
	return {}

static func _pick_ai_upgrade(state: GameState, unit: UnitModel) -> int:
	var st: TileModel = state.get_tile(unit.pos)
	var on_own_city := st != null and st.is_city and st.owner_id == unit.owner_id
	for u_type: int in [GameTypes.UnitType.AIRSHIP, GameTypes.UnitType.KNIGHT, GameTypes.UnitType.CATAPULT, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.DEFENDER]:
		if u_type == GameTypes.UnitType.DEFENDER and not on_own_city:
			continue
		if GameEngine.can_upgrade_unit(state, unit, u_type):
			return u_type
	return -1

static func _is_city_threatened(state: GameState, city_pos: Vector2i, owner_id: int, radius: int = 2) -> bool:
	for u_pos: Vector2i in state.units.keys():
		var u: UnitModel = state.units[u_pos]
		var eff_r := radius + 1 if u.unit_type in [GameTypes.UnitType.RIDER, GameTypes.UnitType.KNIGHT, GameTypes.UnitType.AIRSHIP] else radius
		if u.owner_id != owner_id and not GameEngine.is_at_peace(state, owner_id, u.owner_id) and maxi(absi(u_pos.x - city_pos.x), absi(u_pos.y - city_pos.y)) <= eff_r:
			return true
	return false

static func _is_empire_threatened(state: GameState, player_id: int) -> bool:
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.owner_id == player_id:
			for u_pos: Vector2i in state.units.keys():
				var u: UnitModel = state.units[u_pos]
				var eff_r := 4 if u.unit_type in [GameTypes.UnitType.RIDER, GameTypes.UnitType.KNIGHT, GameTypes.UnitType.AIRSHIP] else 3
				if u.owner_id != player_id and not GameEngine.is_at_peace(state, player_id, u.owner_id) and maxi(absi(u_pos.x - tile.pos.x), absi(u_pos.y - tile.pos.y)) <= eff_r:
					return true
	return false

static func _pick_best_target(state: GameState, attacker: UnitModel, targets: Array[Vector2i]) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := -9999
	for pos: Vector2i in targets:
		var enemy: UnitModel = state.get_unit_at(pos)
		if enemy == null:
			continue
		var prev: Dictionary = GameEngine.preview_attack(state, attacker, pos)
		var deal: int = prev["deal"]
		var retal: int = prev["retaliate"]
		var kills: bool = prev["kills"]
		var is_convert: bool = prev.get("convert", false)

		if not kills and not is_convert:
			if retal >= attacker.hp:
				continue
			if attacker.unit_type == GameTypes.UnitType.DEFENDER and retal >= deal:
				continue
			if retal >= deal * 2 and (deal <= 2 or retal >= 4):
				continue

		var score: int = deal * 3 - retal * 2
		if kills or is_convert:
			score += 1000
		var enemy_tile: TileModel = state.get_tile(pos)
		if enemy_tile != null and enemy_tile.is_city and enemy_tile.owner_id == attacker.owner_id:
			score += 200
		elif enemy_tile != null and enemy_tile.is_city and enemy_tile.owner_id != attacker.owner_id:
			score += 35

		# Focus Fire: finish or weaken already-damaged targets instead of spreading damage thinly
		if enemy.hp < enemy.max_hp:
			score += 18 + int((float(enemy.max_hp - enemy.hp) / maxf(1.0, float(enemy.max_hp))) * 24.0)

		# High-Threat Priority: focus Knights, Catapults, Bombers, Giants, Airships, Mind Benders
		if enemy.unit_type in [GameTypes.UnitType.KNIGHT, GameTypes.UnitType.CATAPULT] or enemy.ship_type == GameTypes.ShipType.BOMBER:
			score += 25
		elif enemy.unit_type in [GameTypes.UnitType.GIANT, GameTypes.UnitType.AIRSHIP, GameTypes.UnitType.MIND_BENDER]:
			score += 15

		# Bomber Splash Synergy: reward hitting targets surrounded by additional hostile units
		if bool(prev.get("splash", false)):
			var splash_hits := 0
			for u_pos: Vector2i in state.units.keys():
				if maxi(absi(u_pos.x - pos.x), absi(u_pos.y - pos.y)) == 1:
					var adj_u: UnitModel = state.units[u_pos]
					if adj_u.owner_id != attacker.owner_id and not GameEngine.is_at_peace(state, attacker.owner_id, adj_u.owner_id):
						splash_hits += 1
			score += 14 * splash_hits

		# Knight Persist Setup: soften target into <= 8 HP when a ready friendly Knight can finish it off
		if attacker.unit_type != GameTypes.UnitType.KNIGHT and not kills and int(prev.get("defender_hp_after", enemy.hp)) <= 8:
			for u_pos: Vector2i in state.units.keys():
				var friendly_u: UnitModel = state.units[u_pos]
				if friendly_u.owner_id == attacker.owner_id and friendly_u.unit_type == GameTypes.UnitType.KNIGHT and not friendly_u.has_attacked:
					if maxi(absi(u_pos.x - pos.x), absi(u_pos.y - pos.y)) <= 4:
						score += 40
						break

		if score > best_score:
			best_score = score
			best = pos
	return best

static func _pick_best_move(state: GameState, player_id: int, unit: UnitModel, moves: Array[Vector2i], assigned_goals: Dictionary = {}, scout_mode: bool = false, has_port: bool = true) -> Vector2i:
	for m: Vector2i in moves:
		var t: TileModel = state.get_tile(m)
		if t.is_city and t.owner_id != player_id and not GameEngine.is_at_peace(state, player_id, t.owner_id):
			return m
	for m: Vector2i in moves:
		var t: TileModel = state.get_tile(m)
		if t.has_ruins:
			return m

	var on_water := state.get_tile(unit.pos).terrain == GameTypes.Terrain.WATER
	var is_water_world := state.map_type == GameTypes.MapType.WATER_WORLD
	var is_naval_map := state.map_type in [GameTypes.MapType.ARCHIPELAGO, GameTypes.MapType.WATER_WORLD]
	var owner := state.players[player_id]
	var can_sail := owner.has_tech(GameTypes.TechId.SAILING)
	var goals: Array[Vector2i] = []
	var has_neutral_or_ruin := false

	# Priority 1: Threatened empty friendly cities
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.owner_id == player_id and state.get_unit_at(tile.pos) == null and not assigned_goals.has(tile.pos):
			if _is_city_threatened(state, tile.pos, player_id, 3):
				goals.append(tile.pos)

	# Priority 2: Neutral villages, Ruins, and (for non-scouts) Enemy cities
	var is_airship := unit.unit_type == GameTypes.UnitType.AIRSHIP
	var has_close_neutral_or_ruin := false
	for tile: TileModel in state.tiles.values():
		if not GameEngine.is_tile_explored(state, player_id, tile.pos) or assigned_goals.has(tile.pos):
			continue
		if tile.is_city and tile.owner_id == -1 and not is_airship:
			goals.append(tile.pos)
			has_neutral_or_ruin = true
			if maxi(absi(tile.pos.x - unit.pos.x), absi(tile.pos.y - unit.pos.y)) <= 6:
				has_close_neutral_or_ruin = true
		elif tile.has_ruins:
			goals.append(tile.pos)
			has_neutral_or_ruin = true
			if maxi(absi(tile.pos.x - unit.pos.x), absi(tile.pos.y - unit.pos.y)) <= 6:
				has_close_neutral_or_ruin = true
		elif tile.resource == GameTypes.ResourceType.WHALE and can_sail and (on_water or state.map_type in [GameTypes.MapType.ARCHIPELAGO, GameTypes.MapType.WATER_WORLD]):
			goals.append(tile.pos)
			has_neutral_or_ruin = true
		elif tile.is_city and tile.owner_id != player_id and not is_airship and not scout_mode and not GameEngine.is_at_peace(state, player_id, tile.owner_id):
			goals.append(tile.pos)

	if not scout_mode:
		for u_pos: Vector2i in state.units.keys():
			var other: UnitModel = state.units[u_pos]
			if other.owner_id != player_id and not GameEngine.is_at_peace(state, player_id, other.owner_id) and GameEngine.is_tile_explored(state, player_id, u_pos):
				goals.append(u_pos)

	# Scouts (or idle units) explore fog before drifting to distant objectives or enemy cities
	if goals.is_empty() or (scout_mode and not has_close_neutral_or_ruin):
		var best_fog := Vector2i(-1, -1)
		var best_fog_score := 999999.0
		var map_center := Vector2i(state.width / 2, state.height / 2)
		for pos: Vector2i in state.tiles.keys():
			if assigned_goals.has(pos):
				continue
			if not GameEngine.is_tile_explored(state, player_id, pos):
				var ft: TileModel = state.get_tile(pos)
				if not on_water and (not can_sail or not has_port) and ft.terrain == GameTypes.Terrain.WATER:
					continue
				var d_unit := float(maxi(absi(pos.x - unit.pos.x), absi(pos.y - unit.pos.y)))
				var d_center := float(maxi(absi(pos.x - map_center.x), absi(pos.y - map_center.y))) * 0.05
				var sc := d_unit + d_center
				if sc < best_fog_score:
					best_fog_score = sc
					best_fog = pos
		if best_fog != Vector2i(-1, -1):
			goals.append(best_fog)

	if not on_water and (goals.is_empty() or is_naval_map):
		for tile: TileModel in state.tiles.values():
			if tile.building == GameTypes.BuildingType.PORT and GameEngine._owns_tile_territory(state, tile, player_id) and state.get_unit_at(tile.pos) == null:
				goals.append(tile.pos)

	if goals.is_empty():
		return moves[0]

	var best_move := moves[0]
	var best_goal := Vector2i(-1, -1)
	var best_score := 999999.0
	var eff_range: int = int(GameEngine.get_effective_stats(state, unit)["range"])
	for m: Vector2i in moves:
		var m_tile := state.get_tile(m)
		var fog_bonus := 0.0
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var nb := m + Vector2i(dx, dy)
				if state.in_bounds(nb) and not GameEngine.is_tile_explored(state, player_id, nb):
					fog_bonus += 0.12
		for g: Vector2i in goals:
			var raw_dist := float(maxi(absi(m.x - g.x), absi(m.y - g.y)))
			var dist := raw_dist - fog_bonus
			var g_tile := state.get_tile(g)
			if g_tile != null and g_tile.is_city and g_tile.owner_id == player_id:
				dist -= 1.5
			elif g_tile != null and g_tile.building == GameTypes.BuildingType.PORT and not on_water and is_naval_map:
				dist += (0.2 if is_water_world else 1.0) # Prefer land goals within reach, but embark onto Port promptly
			# Ranged units (Archers/Catapults/Scouts/Bombers) kite at max range against enemy units instead of walking adjacent
			if eff_range >= 2 and (g_tile == null or not g_tile.is_city) and state.get_unit_at(g) != null:
				dist = absf(raw_dist - float(eff_range))
				if raw_dist <= 1.0:
					dist += 3.0
			# Slight preference to disembark onto land when approaching a land goal
			if m_tile.terrain != GameTypes.Terrain.WATER and g_tile.terrain != GameTypes.Terrain.WATER:
				dist -= 0.25
			# Keep unthreatened friendly city pads clear so cities can continue training reinforcements
			if m_tile.is_city and m_tile.owner_id == player_id and not _is_city_threatened(state, m, player_id, 2):
				dist += 1.2
			# On naval maps, encourage embarking onto an empty friendly Port when distant from overseas goals
			if not on_water and can_sail and m_tile.building == GameTypes.BuildingType.PORT and is_naval_map and raw_dist >= 3.0:
				dist -= (3.5 if is_water_world else 2.0)
			if dist < best_score:
				best_score = dist
				best_move = m
				best_goal = g
	if best_goal != Vector2i(-1, -1):
		var gt := state.get_tile(best_goal)
		if gt != null and ((gt.is_city and (gt.owner_id == -1 or gt.owner_id == player_id)) or gt.has_ruins or gt.resource == GameTypes.ResourceType.WHALE or not GameEngine.is_tile_explored(state, player_id, best_goal)):
			assigned_goals[best_goal] = true
	return best_move

static func _unit_action_priority(unit: UnitModel) -> int:
	if unit == null:
		return 5
	if unit.unit_type == GameTypes.UnitType.MIND_BENDER:
		return 0
	if unit.unit_type == GameTypes.UnitType.CATAPULT or unit.ship_type == GameTypes.ShipType.BOMBER:
		return 1
	if unit.unit_type in [GameTypes.UnitType.ARCHER, GameTypes.UnitType.AIRSHIP] or unit.ship_type == GameTypes.ShipType.SCOUT:
		return 2
	if unit.unit_type in [GameTypes.UnitType.WARRIOR, GameTypes.UnitType.RIDER, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.GIANT, GameTypes.UnitType.DAGGER, GameTypes.UnitType.DEFENDER] or unit.ship_type == GameTypes.ShipType.SUBMARINE:
		return 3
	if unit.unit_type == GameTypes.UnitType.KNIGHT:
		return 4
	return 5

static func _unit_action_order(unit_type: int) -> int:
	match unit_type:
		GameTypes.UnitType.CATAPULT:
			return 0
		GameTypes.UnitType.ARCHER:
			return 1
		GameTypes.UnitType.WARRIOR, GameTypes.UnitType.RIDER:
			return 2
		GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.GIANT:
			return 3
		GameTypes.UnitType.KNIGHT:
			return 4
	return 5

static func _pick_balanced_train_type(state: GameState, player_id: int, city_pos: Vector2i, base_order: Array[int], is_naval_map: bool, cities_owned: int) -> int:
	var total := 0
	var knights := 0
	var frontline := 0
	var ranged_air := 0
	var catapults := 0
	var mind_benders := 0
	var cloaks := 0
	for u: UnitModel in state.units.values():
		if u.owner_id != player_id:
			continue
		total += 1
		if u.unit_type == GameTypes.UnitType.KNIGHT:
			knights += 1
		elif u.unit_type in [GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.DEFENDER, GameTypes.UnitType.GIANT]:
			frontline += 1
		if u.unit_type in [GameTypes.UnitType.ARCHER, GameTypes.UnitType.CATAPULT, GameTypes.UnitType.AIRSHIP]:
			ranged_air += 1
		if u.unit_type == GameTypes.UnitType.CATAPULT:
			catapults += 1
		elif u.unit_type == GameTypes.UnitType.MIND_BENDER:
			mind_benders += 1
		elif u.unit_type == GameTypes.UnitType.CLOAK:
			cloaks += 1

	var city_safe := not _is_city_threatened(state, city_pos, player_id, 2)
	if total >= 6 and mind_benders == 0 and not is_naval_map and city_safe and GameEngine.can_train_unit(state, city_pos, GameTypes.UnitType.MIND_BENDER):
		return GameTypes.UnitType.MIND_BENDER
	if total >= 6 and cloaks == 0 and city_safe and GameEngine.can_train_unit(state, city_pos, GameTypes.UnitType.CLOAK):
		return GameTypes.UnitType.CLOAK

	var order: Array[int] = base_order.duplicate()
	var player := state.players[player_id]
	var promote_front := total >= 4 and frontline < maxi(1, total / 4) and state.map_type != GameTypes.MapType.WATER_WORLD
	var promote_ranged := total >= 5 and ranged_air < maxi(1, total / 4)

	if promote_ranged:
		for rt: int in [GameTypes.UnitType.ARCHER, GameTypes.UnitType.CATAPULT, GameTypes.UnitType.AIRSHIP]:
			if rt == GameTypes.UnitType.CATAPULT and is_naval_map:
				continue
			order.erase(rt)
			order.insert(0, rt)
	if promote_front:
		for ft: int in [GameTypes.UnitType.DEFENDER, GameTypes.UnitType.SWORDSMAN]:
			order.erase(ft)
			order.insert(0, ft)

	if total >= 3 and knights >= 2 and float(knights) / float(total) >= 0.42:
		order.erase(GameTypes.UnitType.KNIGHT)
		order.append(GameTypes.UnitType.KNIGHT)

	var cap_catapults := is_naval_map or (catapults >= maxi(3, cities_owned / 2) and (player.has_tech(GameTypes.TechId.CHIVALRY) or player.has_tech(GameTypes.TechId.AERONAUTICS)))
	if cap_catapults and order.has(GameTypes.UnitType.CATAPULT):
		order.erase(GameTypes.UnitType.CATAPULT)
		order.append(GameTypes.UnitType.CATAPULT)

	for u_type: int in order:
		if GameEngine.can_train_unit(state, city_pos, u_type):
			return u_type
	return -1

static func _get_doctrine_name(doctrine: int) -> String:
	match doctrine:
		GameTypes.AIDoctrine.RUSH:
			return "Cavalry Rush"
		GameTypes.AIDoctrine.BOOM:
			return "Economic Boom"
		GameTypes.AIDoctrine.SIEGE:
			return "Fortress & Siege"
		GameTypes.AIDoctrine.NAVAL:
			return "Naval Flanker"
	return "Balanced"

static func _get_train_priority(doctrine: int) -> Array[int]:
	match doctrine:
		GameTypes.AIDoctrine.RUSH:
			return [GameTypes.UnitType.KNIGHT, GameTypes.UnitType.RIDER, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.AIRSHIP, GameTypes.UnitType.WARRIOR, GameTypes.UnitType.ARCHER, GameTypes.UnitType.DEFENDER]
		GameTypes.AIDoctrine.SIEGE:
			return [GameTypes.UnitType.CATAPULT, GameTypes.UnitType.KNIGHT, GameTypes.UnitType.DEFENDER, GameTypes.UnitType.AIRSHIP, GameTypes.UnitType.ARCHER, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.RIDER, GameTypes.UnitType.WARRIOR]
		GameTypes.AIDoctrine.BOOM:
			return [GameTypes.UnitType.KNIGHT, GameTypes.UnitType.AIRSHIP, GameTypes.UnitType.RIDER, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.ARCHER, GameTypes.UnitType.DEFENDER, GameTypes.UnitType.WARRIOR]
	return [GameTypes.UnitType.KNIGHT, GameTypes.UnitType.AIRSHIP, GameTypes.UnitType.SWORDSMAN, GameTypes.UnitType.RIDER, GameTypes.UnitType.ARCHER, GameTypes.UnitType.DEFENDER, GameTypes.UnitType.WARRIOR]

static func _get_tech_priority(map_type: int, doctrine: int) -> Array[int]:
	if map_type == GameTypes.MapType.ARCHIPELAGO or map_type == GameTypes.MapType.WATER_WORLD:
		return [
			GameTypes.TechId.FISHING, GameTypes.TechId.SAILING, GameTypes.TechId.HUNTING,
			GameTypes.TechId.ORGANIZATION, GameTypes.TechId.NAVIGATION, GameTypes.TechId.RIDING,
			GameTypes.TechId.CHIVALRY, GameTypes.TechId.ARCHERY, GameTypes.TechId.SMITHERY,
			GameTypes.TechId.AERONAUTICS, GameTypes.TechId.PHILOSOPHY,
		]
	match doctrine:
		GameTypes.AIDoctrine.RUSH:
			return [
				GameTypes.TechId.RIDING, GameTypes.TechId.HUNTING, GameTypes.TechId.ORGANIZATION,
				GameTypes.TechId.CHIVALRY, GameTypes.TechId.ROADS, GameTypes.TechId.ARCHERY,
				GameTypes.TechId.FORESTRY, GameTypes.TechId.SHIELDS, GameTypes.TechId.MINING,
				GameTypes.TechId.SMITHERY, GameTypes.TechId.FARMING, GameTypes.TechId.MATHEMATICS,
				GameTypes.TechId.AERONAUTICS, GameTypes.TechId.PHILOSOPHY, GameTypes.TechId.FISHING, GameTypes.TechId.SAILING,
			]
		GameTypes.AIDoctrine.BOOM:
			return [
				GameTypes.TechId.HUNTING, GameTypes.TechId.RIDING, GameTypes.TechId.ORGANIZATION,
				GameTypes.TechId.FORESTRY, GameTypes.TechId.CHIVALRY, GameTypes.TechId.FARMING,
				GameTypes.TechId.MINING, GameTypes.TechId.ROADS, GameTypes.TechId.SMITHERY,
				GameTypes.TechId.TRADE, GameTypes.TechId.SHIELDS, GameTypes.TechId.MATHEMATICS,
				GameTypes.TechId.PHILOSOPHY, GameTypes.TechId.AERONAUTICS, GameTypes.TechId.FISHING, GameTypes.TechId.SAILING,
			]
		GameTypes.AIDoctrine.SIEGE:
			return [
				GameTypes.TechId.RIDING, GameTypes.TechId.ARCHERY, GameTypes.TechId.HUNTING,
				GameTypes.TechId.ORGANIZATION, GameTypes.TechId.SHIELDS, GameTypes.TechId.CHIVALRY,
				GameTypes.TechId.MATHEMATICS, GameTypes.TechId.ROADS, GameTypes.TechId.AERONAUTICS,
				GameTypes.TechId.MINING, GameTypes.TechId.SMITHERY, GameTypes.TechId.FORESTRY,
				GameTypes.TechId.FARMING, GameTypes.TechId.PHILOSOPHY, GameTypes.TechId.FISHING, GameTypes.TechId.SAILING,
			]
		GameTypes.AIDoctrine.NAVAL:
			return [
				GameTypes.TechId.HUNTING, GameTypes.TechId.ORGANIZATION, GameTypes.TechId.RIDING,
				GameTypes.TechId.FISHING, GameTypes.TechId.SAILING, GameTypes.TechId.CHIVALRY,
				GameTypes.TechId.ROADS, GameTypes.TechId.FORESTRY, GameTypes.TechId.NAVIGATION,
				GameTypes.TechId.ARCHERY, GameTypes.TechId.SHIELDS, GameTypes.TechId.MINING, GameTypes.TechId.SMITHERY,
			]
	return [GameTypes.TechId.HUNTING, GameTypes.TechId.ORGANIZATION, GameTypes.TechId.RIDING, GameTypes.TechId.CHIVALRY]

static func _pick_road_step_toward(state: GameState, player_id: int, from_pos: Vector2i, to_pos: Vector2i) -> Vector2i:
	var cluster := {from_pos: true}
	var queue: Array[Vector2i] = [from_pos]
	while queue.size() > 0:
		var curr: Vector2i = queue.pop_front()
		for dir: Vector2i in GameEngine.DIRECTIONS:
			var nb: Vector2i = curr + dir
			if not state.in_bounds(nb) or cluster.has(nb):
				continue
			var nt := state.get_tile(nb)
			if nt != null and (nt.has_road or (nt.is_city and nt.owner_id == player_id)):
				cluster[nb] = true
				queue.append(nb)

	var best := Vector2i(-1, -1)
	var best_score := 999999.0
	for cpos: Vector2i in cluster.keys():
		for dir: Vector2i in GameEngine.DIRECTIONS:
			var nb: Vector2i = cpos + dir
			if not state.in_bounds(nb) or cluster.has(nb):
				continue
			if not GameEngine.can_build_road(state, nb):
				continue
			var cheb := float(maxi(absi(nb.x - to_pos.x), absi(nb.y - to_pos.y)))
			var manh := float(absi(nb.x - to_pos.x) + absi(nb.y - to_pos.y))
			var sc := cheb * 100.0 + manh
			if sc < best_score:
				best_score = sc
				best = nb
	return best
