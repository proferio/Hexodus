class_name SaveManager
extends RefCounted

const AUTOSAVE_PATH := "user://autosave.json"

static func serialize_state(state: GameState) -> String:
	if state == null:
		return ""

	var players_arr := []
	for p in state.players:
		var exp_arr := []
		for pos: Vector2i in p.explored_tiles.keys():
			if p.explored_tiles[pos]:
				exp_arr.append([pos.x, pos.y])
		var tech_arr := []
		for tid: int in p.unlocked_techs.keys():
			if p.unlocked_techs[tid]:
				tech_arr.append(tid)
		players_arr.append({
			"id": p.id, "name": p.name, "color": p.color.to_html(),
			"stars": p.stars, "is_alive": p.is_alive, "is_ai": p.is_ai,
			"ai_doctrine": p.ai_doctrine,
			"tribe_id": p.tribe_id, "explored": exp_arr, "techs": tech_arr,
			"total_kills": p.total_kills, "units_lost": p.units_lost, "cities_captured": p.cities_captured,
			"peaceful_turns": p.peaceful_turns,
			"attacked_this_turn": p.attacked_this_turn,
			"unlocked_monuments": p.unlocked_monuments.keys(),
			"placed_monuments": p.placed_monuments.keys(),
			"met_players": p.met_players.keys(),
			"peace_treaties": p.peace_treaties.keys(),
			"embassies": p.embassies.keys(),
		})

	var tiles_arr := []
	for t: TileModel in state.tiles.values():
		tiles_arr.append({
			"x": t.pos.x, "y": t.pos.y, "terrain": t.terrain,
			"resource": t.resource, "building": t.building,
			"has_road": t.has_road, "connected": t.connected_to_capital,
			"owner_id": t.owner_id,
			"tx": t.territory_city_pos.x, "ty": t.territory_city_pos.y,
			"is_city": t.is_city, "is_capital": t.is_capital, "has_ruins": t.has_ruins,
			"wonder": t.wonder,
			"city_level": t.city_level, "city_name": t.city_name,
			"population": t.population, "border_radius": t.border_radius,
			"has_wall": t.has_wall, "bonus_income": t.bonus_income, "parks": t.parks,
			"temple_level": t.temple_level, "temple_turns": t.temple_turns,
			"monument_id": t.monument_id,
		})

	var units_arr := []
	for u: UnitModel in state.units.values():
		units_arr.append({
			"id": u.id, "type": u.unit_type, "owner_id": u.owner_id,
			"x": u.pos.x, "y": u.pos.y, "hp": u.hp, "max_hp": u.max_hp,
			"has_moved": u.has_moved, "has_attacked": u.has_attacked,
			"attacks_this_turn": u.attacks_this_turn,
			"kills": u.kills, "is_veteran": u.is_veteran, "is_hidden": u.is_hidden,
			"ship_type": u.ship_type,
			"hx": u.home_city_pos.x, "hy": u.home_city_pos.y,
			"auto_explore": u.auto_explore,
		})

	var pending_arr := []
	for entry: Dictionary in state.pending_level_ups:
		var cp: Vector2i = entry["pos"]
		pending_arr.append([cp.x, cp.y, int(entry["level"])])

	var data := {
		"width": state.width, "height": state.height,
		"mode": state.mode, "difficulty": state.difficulty,
		"map_type": state.map_type, "map_model": state.map_model,
		"player_tribe": state.player_tribe, "season": state.season,
		"max_turns": state.max_turns, "turn": state.turn,
		"current_player_id": state.current_player_id,
		"winner_id": state.winner_id, "next_unit_id": state.next_unit_id,
		"players": players_arr, "tiles": tiles_arr,
		"units": units_arr, "pending": pending_arr,
		"score_history": state.score_history,
		"challenge_week": state.challenge_week,
		"challenge_day": state.challenge_day,
		"challenge_title": state.challenge_title,
	}
	return JSON.stringify(data)

static func clear_save() -> void:
	if FileAccess.file_exists(AUTOSAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTOSAVE_PATH))

static func save_game(state: GameState) -> bool:
	if state != null and state.winner_id != -1:
		clear_save()
		return true
	var raw := serialize_state(state)
	if raw == "":
		return false
	var f := FileAccess.open(AUTOSAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(raw)
	f.close()
	return true

static func load_game() -> GameState:
	if not FileAccess.file_exists(AUTOSAVE_PATH):
		return null
	var f := FileAccess.open(AUTOSAVE_PATH, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	return deserialize_state(text)

static func deserialize_state(text: String) -> GameState:
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return null
	var d: Dictionary = parsed

	var state := GameState.new(int(d["width"]), int(d["height"]))
	state.mode = int(d["mode"])
	state.difficulty = int(d["difficulty"])
	state.map_type = int(d.get("map_type", 0))
	state.map_model = int(d.get("map_model", 0))
	state.player_tribe = int(d.get("player_tribe", 0))
	state.season = int(d.get("season", 0)) if GameTypes.SEASONS_ENABLED else GameTypes.Season.CLEAR
	state.max_turns = int(d["max_turns"])
	state.turn = int(d["turn"])
	state.current_player_id = int(d["current_player_id"])
	state.winner_id = int(d["winner_id"])
	state.next_unit_id = int(d["next_unit_id"])
	state.challenge_week = str(d.get("challenge_week", ""))
	state.challenge_day = str(d.get("challenge_day", ""))
	state.challenge_title = str(d.get("challenge_title", ""))

	for pd: Dictionary in d["players"]:
		var p := PlayerState.new(int(pd["id"]), str(pd["name"]), Color.from_string(str(pd["color"]), Color.WHITE), int(pd["stars"]), bool(pd["is_ai"]))
		p.is_alive = bool(pd["is_alive"])
		p.ai_doctrine = int(pd.get("ai_doctrine", 0))
		p.tribe_id = int(pd.get("tribe_id", 0))
		p.total_kills = int(pd.get("total_kills", 0))
		p.units_lost = int(pd.get("units_lost", 0))
		p.cities_captured = int(pd.get("cities_captured", 0))
		p.peaceful_turns = int(pd.get("peaceful_turns", 0))
		p.attacked_this_turn = bool(pd.get("attacked_this_turn", false))
		for mid: int in pd.get("unlocked_monuments", []):
			p.unlocked_monuments[int(mid)] = true
		for mid: int in pd.get("placed_monuments", []):
			p.placed_monuments[int(mid)] = true
		for mp_id: int in pd.get("met_players", []):
			p.met_players[int(mp_id)] = true
		for pt_id: int in pd.get("peace_treaties", []):
			p.peace_treaties[int(pt_id)] = true
		for emb_id: int in pd.get("embassies", []):
			p.embassies[int(emb_id)] = true
		for ep: Array in pd["explored"]:
			p.explored_tiles[Vector2i(int(ep[0]), int(ep[1]))] = true
		for tid: int in pd["techs"]:
			p.unlocked_techs[int(tid)] = true
		state.players.append(p)

	for td: Dictionary in d["tiles"]:
		var pos := Vector2i(int(td["x"]), int(td["y"]))
		var t := TileModel.new(pos, int(td["terrain"]))
		t.resource = int(td["resource"])
		t.building = int(td["building"])
		t.has_road = bool(td["has_road"])
		t.connected_to_capital = bool(td["connected"])
		t.owner_id = int(td["owner_id"])
		t.territory_city_pos = Vector2i(int(td["tx"]), int(td["ty"]))
		t.is_city = bool(td["is_city"])
		t.is_capital = bool(td["is_capital"])
		t.has_ruins = bool(td["has_ruins"])
		t.wonder = int(td.get("wonder", 0))
		t.city_level = int(td["city_level"])
		t.city_name = str(td["city_name"])
		t.population = int(td["population"])
		t.border_radius = int(td["border_radius"])
		t.has_wall = bool(td["has_wall"])
		t.bonus_income = int(td["bonus_income"])
		t.parks = int(td.get("parks", 0))
		t.temple_level = int(td.get("temple_level", 0))
		t.temple_turns = int(td.get("temple_turns", 0))
		t.monument_id = int(td.get("monument_id", -1))
		state.tiles[pos] = t

	for ud: Dictionary in d["units"]:
		var pos := Vector2i(int(ud["x"]), int(ud["y"]))
		var u := UnitModel.new(int(ud["id"]), int(ud["type"]), int(ud["owner_id"]), pos)
		u.hp = int(ud["hp"])
		u.max_hp = int(ud["max_hp"])
		u.has_moved = bool(ud["has_moved"])
		u.has_attacked = bool(ud["has_attacked"])
		u.attacks_this_turn = int(ud.get("attacks_this_turn", 0))
		u.kills = int(ud["kills"])
		u.is_veteran = bool(ud["is_veteran"])
		u.is_hidden = bool(ud.get("is_hidden", false))
		u.ship_type = int(ud.get("ship_type", 0))
		u.home_city_pos = Vector2i(int(ud.get("hx", -1)), int(ud.get("hy", -1)))
		u.auto_explore = bool(ud.get("auto_explore", false))
		state.units[pos] = u

	for cp: Array in d["pending"]:
		var cpos := Vector2i(int(cp[0]), int(cp[1]))
		var clvl: int = int(cp[2]) if cp.size() >= 3 else (state.get_tile(cpos).city_level if state.get_tile(cpos) != null else 2)
		state.pending_level_ups.append({"pos": cpos, "level": clvl})

	for h_raw: Variant in d.get("score_history", []):
		if not (h_raw is Dictionary):
			continue
		var hd: Dictionary = h_raw
		var scores_map := {}
		for k: Variant in hd.get("scores", {}).keys():
			scores_map[int(k)] = int(hd["scores"][k])
		var incomes_map := {}
		for k: Variant in hd.get("incomes", {}).keys():
			incomes_map[int(k)] = int(hd["incomes"][k])
		state.score_history.append({
			"turn": int(hd.get("turn", 1)),
			"scores": scores_map,
			"incomes": incomes_map,
		})

	return state
