class_name GameEngine
extends RefCounted

const DIRECTIONS := [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1,  0),                  Vector2i(1,  0),
	Vector2i(-1,  1), Vector2i(0,  1), Vector2i(1,  1),
]
const CARDINALS := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]

static func create_new_game(
	width: int = 20,
	height: int = 20,
	p_mode: int = GameTypes.GameMode.MIGHT,
	p_difficulty: int = GameTypes.Difficulty.NORMAL,
	p_tribe: int = GameTypes.TribeId.AZURE,
	p_map_type: int = GameTypes.MapType.CONTINENTS,
	p1_tribe: int = GameTypes.TribeId.NORD,
	p_map_model: int = -1,
	p_num_players: int = 2,
	p_seed: int = 0,
	p_max_turns: int = 30
) -> GameState:
	var num_players: int = clampi(p_num_players, 2, 10)
	var state := GameState.new(width, height)
	state.mode = p_mode
	state.difficulty = p_difficulty
	state.player_tribe = p_tribe
	state.map_type = p_map_type
	state.max_turns = maxi(10, p_max_turns)
	var rng := RandomNumberGenerator.new()
	if p_seed != 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	state.map_model = p_map_model if (p_map_model >= 0 and p_map_model <= 4) else rng.randi_range(0, 4)

	var tribe_keys: Array = GameTypes.TRIBE_INFO.keys()
	var ai_start_stars := 3 if p_difficulty == GameTypes.Difficulty.EASY else (12 if p_difficulty == GameTypes.Difficulty.BRUTAL else (8 if p_difficulty == GameTypes.Difficulty.HARD else 5))
	var player_tribes: Array[int] = []
	var used_colors: Array[Color] = []
	for i: int in range(num_players):
		var tid: int = p_tribe if i == 0 else (p1_tribe if i == 1 else int(tribe_keys[(i + 1) % tribe_keys.size()]))
		player_tribes.append(tid)
		var td: Dictionary = GameTypes.TRIBE_INFO[tid]
		var p_col: Color = td["color"]
		var color_taken := false
		for uc: Color in used_colors:
			if uc.is_equal_approx(p_col) or (absf(uc.r - p_col.r) + absf(uc.g - p_col.g) + absf(uc.b - p_col.b)) < 0.15:
				color_taken = true
				break
		if color_taken:
			var picked := false
			for cand_col: Color in GameTypes.PLAYER_COLORS.values():
				var clash := false
				for uc: Color in used_colors:
					if uc.is_equal_approx(cand_col) or (absf(uc.r - cand_col.r) + absf(uc.g - cand_col.g) + absf(uc.b - cand_col.b)) < 0.15:
						clash = true
						break
				if not clash:
					p_col = cand_col
					picked = true
					break
			if not picked:
				p_col = GameTypes.PLAYER_COLORS.get(i % 10, Color.WHITE)
		used_colors.append(p_col)
		var is_bot := i > 0
		var p_name: String = (td["name"] + " Tribe") if i == 0 else ("%s Bot %d" % [td["name"], i] if num_players > 2 else td["name"] + " Bot")
		var start_stars: int = ai_start_stars if is_bot else 5
		if tid == GameTypes.TribeId.KRAG:
			start_stars = maxi(start_stars, 6)
		var ps := PlayerState.new(i, p_name, p_col, start_stars, is_bot)
		ps.tribe_id = tid
		if is_bot:
			ps.ai_doctrine = rng.randi_range(0, 2 if p_map_type == GameTypes.MapType.DRYLANDS else 3)
		ps.unlocked_techs[td["tech"]] = true
		state.players.append(ps)

	var caps: Array[Vector2i] = []
	if num_players == 2:
		var cap0 := Vector2i(2, 2)
		var cap1 := Vector2i(width - 3, height - 3)
		match state.map_model:
			1:
				cap0 = Vector2i(2, height / 2)
				cap1 = Vector2i(width - 3, height / 2)
			2:
				cap0 = Vector2i(width / 2, 2)
				cap1 = Vector2i(width / 2, height - 3)
			4:
				cap0 = Vector2i(2, height - 3)
				cap1 = Vector2i(width - 3, 2)
		caps = [cap0, cap1]
	else:
		var cx := float(width - 1) * 0.5
		var cy := float(height - 1) * 0.5
		var rad := float(mini(width, height)) * 0.38
		for i: int in range(num_players):
			var angle := (TAU * float(i)) / float(num_players) - PI * 0.75
			var px := clampi(int(round(cx + cos(angle) * rad)), 2, width - 3)
			var py := clampi(int(round(cy + sin(angle) * rad)), 2, height - 3)
			var cand := Vector2i(px, py)
			if _is_near_any(cand, caps, 4):
				for attempt: int in range(24):
					var rx := rng.randi_range(2, width - 3)
					var ry := rng.randi_range(2, height - 3)
					var alt := Vector2i(rx, ry)
					if not _is_near_any(alt, caps, 4):
						cand = alt
						break
			caps.append(cand)

	# 1. Clustered Water / Land mask by MapType
	var water_seed := 0.24
	var smooth_passes := 2
	var is_water_world := p_map_type == GameTypes.MapType.WATER_WORLD
	var is_archipelago := p_map_type == GameTypes.MapType.ARCHIPELAGO
	var is_naval_map := is_water_world or is_archipelago
	if is_water_world:
		water_seed = 0.84
		smooth_passes = 1
	elif is_archipelago:
		water_seed = 0.64
		smooth_passes = 1
	elif p_map_type == GameTypes.MapType.DRYLANDS:
		water_seed = 0.06
		smooth_passes = 1

	var cap_lock_radius := 0 if is_naval_map else 1
	var water_grid := {}
	for y in range(height):
		for x in range(width):
			var pos := Vector2i(x, y)
			var near_cap := _is_near_any(pos, caps, cap_lock_radius)
			water_grid[pos] = false if near_cap else (rng.randf() < water_seed)

	for _pass in range(smooth_passes):
		var next_water := {}
		for y in range(height):
			for x in range(width):
				var pos := Vector2i(x, y)
				if _is_near_any(pos, caps, cap_lock_radius):
					next_water[pos] = false
					continue
				var w_neighbors := 0
				for dir: Vector2i in DIRECTIONS:
					var nb := pos + dir
					if not state.in_bounds(nb) or water_grid.get(nb, false):
						w_neighbors += 1
				if water_grid[pos]:
					next_water[pos] = w_neighbors >= 3
				else:
					next_water[pos] = w_neighbors >= 5
		water_grid = next_water

	# Model-specific terrain features
	if state.map_model == 1:
		# Twin Strait: vertical river/sea down the middle with 2 crossings
		var mid_x := width / 2
		for y in range(height):
			if p_map_type != GameTypes.MapType.DRYLANDS and y != height / 3 and y != (2 * height) / 3:
				water_grid[Vector2i(mid_x, y)] = true
	elif state.map_model == 2:
		# Central Basin: lake in center
		var cx := width / 2
		var cy := height / 2
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if dx * dx + dy * dy <= 5 and p_map_type != GameTypes.MapType.DRYLANDS:
					water_grid[Vector2i(cx + dx, cy + dy)] = true

	if is_naval_map:
		# Shape each capital into a compact (Water World: 4-5 tile) or medium (Archipelago: 6 tile) island surrounded by ocean
		for ci: int in range(caps.size()):
			var cpos := caps[ci]
			water_grid[cpos] = false
			var cap_nbs: Array[Vector2i] = []
			for dir: Vector2i in DIRECTIONS:
				var nb := cpos + dir
				if state.in_bounds(nb) and not (nb in caps):
					cap_nbs.append(nb)
			for k: int in range(cap_nbs.size()):
				var j := rng.randi_range(0, cap_nbs.size() - 1)
				var tmp := cap_nbs[k]
				cap_nbs[k] = cap_nbs[j]
				cap_nbs[j] = tmp
			var target_land := 5 if is_archipelago else (4 if player_tribes[ci] == GameTypes.TribeId.KRAG else 3)
			for idx: int in range(cap_nbs.size()):
				water_grid[cap_nbs[idx]] = idx >= target_land

	# 2. Clustered Terrain & Natural Resources (with tribe-themed homeland biomes within 4 tiles of capitals)
	for y in range(height):
		for x in range(width):
			var pos := Vector2i(x, y)
			var near_tribe := -1
			var near_dist := 999
			for ci: int in range(caps.size()):
				var d := maxi(absi(pos.x - caps[ci].x), absi(pos.y - caps[ci].y))
				if d < near_dist:
					near_dist = d
					near_tribe = player_tribes[ci]
			var in_homeland := near_dist <= 4

			var terrain := GameTypes.Terrain.GRASS
			if water_grid[pos]:
				terrain = GameTypes.Terrain.WATER
			else:
				var roll := rng.randf()
				var mtn_chance := 0.18 if p_map_type == GameTypes.MapType.DRYLANDS else 0.13
				var forest_top := 0.45
				if in_homeland:
					match near_tribe:
						GameTypes.TribeId.NORD:
							forest_top = 0.64
						GameTypes.TribeId.KRAG:
							mtn_chance = 0.27
							forest_top = 0.48
						GameTypes.TribeId.DUNE:
							mtn_chance = 0.06
							forest_top = 0.22
						GameTypes.TribeId.AZURE:
							forest_top = 0.50
				if state.map_model == 3 and absi((x + y) - (width - 1)) <= 1 and absi(x - width / 2) > 1 and rng.randf() < 0.65:
					terrain = GameTypes.Terrain.MOUNTAIN
				elif roll < mtn_chance:
					terrain = GameTypes.Terrain.MOUNTAIN
				elif roll < forest_top:
					terrain = GameTypes.Terrain.FOREST

			var tile := TileModel.new(pos, terrain)
			var res_roll := rng.randf()
			if terrain == GameTypes.Terrain.GRASS:
				var fruit_ch := 0.26 if (in_homeland and near_tribe == GameTypes.TribeId.AZURE) else 0.18
				var crops_top := 0.46 if (in_homeland and near_tribe == GameTypes.TribeId.DUNE) else (fruit_ch + 0.18)
				if res_roll < fruit_ch:
					tile.resource = GameTypes.ResourceType.FRUIT
				elif res_roll < crops_top:
					tile.resource = GameTypes.ResourceType.CROPS
			elif terrain == GameTypes.Terrain.FOREST:
				var anim_ch := 0.38 if (in_homeland and near_tribe == GameTypes.TribeId.NORD) else 0.24
				if res_roll < anim_ch:
					tile.resource = GameTypes.ResourceType.ANIMAL
			elif terrain == GameTypes.Terrain.MOUNTAIN:
				var ore_ch := 0.40 if (in_homeland and near_tribe == GameTypes.TribeId.KRAG) else 0.25
				if res_roll < ore_ch:
					tile.resource = GameTypes.ResourceType.ORE
			elif terrain == GameTypes.Terrain.WATER:
				var fish_ch := 0.28 if (in_homeland and near_tribe == GameTypes.TribeId.TIDE) else 0.16
				var whale_top := fish_ch + (0.10 if (in_homeland and near_tribe == GameTypes.TribeId.TIDE) else 0.07)
				if res_roll < fish_ch:
					tile.resource = GameTypes.ResourceType.FISH
				elif res_roll < whale_top and not _is_near_any(pos, caps, 1) and not _has_nearby_resource(state, pos, GameTypes.ResourceType.WHALE, 2):
					tile.resource = GameTypes.ResourceType.WHALE

			state.tiles[pos] = tile

	# Place player capitals & starting Warriors
	var placed_cities: Array[Vector2i] = []
	for i: int in range(num_players):
		var td: Dictionary = GameTypes.TRIBE_INFO[player_tribes[i]]
		var cpos: Vector2i = caps[i]
		var cap_name: String = td["capital"] if i < 2 else "%s %d" % [td["capital"], i + 1]
		_setup_city(state, cpos, i, true, cap_name)
		_ensure_starting_resources(state, cpos, td["res"], rng)
		var start_u := _spawn_unit(state, GameTypes.UnitType.WARRIOR, i, cpos)
		start_u.home_city_pos = cpos
		placed_cities.append(cpos)

	# Place well-spaced neutral villages across the map (~1 city per 20 tiles, matching Polytopia)
	var village_names := [
		"Haven", "Oakhaven", "Crestfall", "Solace", "Briarwood", "Stoneford",
		"Ashenvale", "Westmarch", "Silverton", "Redwater", "Pinecrest", "Goldvale",
		"Sunspire", "Mistwood", "Highwatch", "Riverbend", "Dawnstar", "Ironhold",
		"Cinderfell", "Clearbrook", "Stormhaven", "Wildwood", "Frostpeak", "Ambervale",
		"Thornwall", "Lakeside", "Northwatch", "Greymoor", "Barrowdowns", "Windhollow",
		"Oakenshield", "Starfall", "Deepwell", "Driftwood", "Ravenrock", "Elderbrook",
		"Brightwater", "Copperhill", "Shadowfen", "Sunridge", "Mossgrove", "Coldharbor",
		"Fernhollow", "Valenwood", "Saltmarsh", "Silverbrook", "Cragspire", "Meadowrun",
		"Timberfall", "Hearthstone", "Dunwall", "Mooncrest",
	]
	var tiles_per_city := 32 if is_water_world else (27 if is_archipelago else 20)
	var desired_total_cities := maxi(num_players + 4, int(round(float(width * height) / float(tiles_per_city))))
	var target_villages := desired_total_cities - num_players
	var v_idx := 0

	# 2a. Guarantee 1 fair "suburb" village within 3-4 tiles of each player's capital
	for ci: int in range(caps.size()):
		if v_idx >= target_villages:
			break
		var cap := caps[ci]
		var best_sub := Vector2i(-1, -1)
		var best_land_nbs := -1
		var sub_cands: Array[Vector2i] = []
		for sub_pass: int in range(2 if is_water_world else 1):
			var d_lo := (4 if sub_pass == 0 else 3) if is_water_world else 3
			var d_hi := (4 if sub_pass == 0 else 3) if is_water_world else 4
			for dy: int in range(-4, 5):
				for dx: int in range(-4, 5):
					var d := maxi(absi(dx), absi(dy))
					if d < d_lo or d > d_hi:
						continue
					var sp := cap + Vector2i(dx, dy)
					if sp.x < 2 or sp.x > width - 3 or sp.y < 2 or sp.y > height - 3:
						continue
					if _is_near_any(sp, placed_cities, 2):
						continue
					sub_cands.append(sp)
			if not sub_cands.is_empty():
				break
		# Shuffle for variety across map seeds
		for k: int in range(sub_cands.size()):
			var j := rng.randi_range(0, sub_cands.size() - 1)
			var tmp := sub_cands[k]
			sub_cands[k] = sub_cands[j]
			sub_cands[j] = tmp
		for sp: Vector2i in sub_cands:
			var st := state.get_tile(sp)
			if st.terrain == GameTypes.Terrain.WATER:
				continue
			var nbs := _count_land_neighbors(state, sp)
			if is_water_world:
				if nbs >= 2 and nbs <= 3:
					best_sub = sp
					best_land_nbs = nbs
					break
				if best_sub == Vector2i(-1, -1) and nbs <= 4:
					best_sub = sp
					best_land_nbs = nbs
			elif is_archipelago:
				if nbs >= 3 and nbs <= 5:
					best_sub = sp
					best_land_nbs = nbs
					break
				if nbs > best_land_nbs and nbs <= 6:
					best_land_nbs = nbs
					best_sub = sp
			elif nbs > best_land_nbs:
				best_land_nbs = nbs
				best_sub = sp
				if nbs >= 5:
					break
		if best_sub == Vector2i(-1, -1) and is_naval_map and not sub_cands.is_empty():
			if is_water_world:
				for sp: Vector2i in sub_cands:
					if _count_land_neighbors(state, sp) <= 3:
						best_sub = sp
						break
				if best_sub == Vector2i(-1, -1):
					best_sub = sub_cands[0]
				_grow_village_island(state, best_sub, rng, 2, 0.25, 3)
			else:
				best_sub = sub_cands[0]
				_grow_village_island(state, best_sub, rng, 3, 0.30, 5)
		elif best_sub != Vector2i(-1, -1) and is_water_world and _count_land_neighbors(state, best_sub) < 2:
			_grow_village_island(state, best_sub, rng, 2, 0.25, 3)
		if best_sub != Vector2i(-1, -1):
			var sub_name: String = village_names[v_idx] if v_idx < village_names.size() else "Outpost %d" % (v_idx + 1)
			_setup_city(state, best_sub, -1, false, sub_name)
			_ensure_starting_resources(state, best_sub, GameTypes.ResourceType.FRUIT, rng)
			placed_cities.append(best_sub)
			v_idx += 1

	# 2b. Place remaining villages on habitable land tiles (never 1-tile ocean specks)
	var attempts := 0
	while v_idx < target_villages and attempts < 1200:
		attempts += 1
		var vx := rng.randi_range(2, width - 3)
		var vy := rng.randi_range(2, height - 3)
		var candidate := Vector2i(vx, vy)
		var min_city_radius := 3 if (is_water_world and attempts < 600) else 2
		if _is_near_any(candidate, placed_cities, min_city_radius):
			continue
		var ctile := state.get_tile(candidate)
		var land_nbs := _count_land_neighbors(state, candidate)
		if is_water_world:
			if attempts < 350 and (ctile.terrain == GameTypes.Terrain.WATER or land_nbs < 2 or land_nbs > 4):
				continue
			if land_nbs > 3 and attempts < 950:
				continue
			if ctile.terrain == GameTypes.Terrain.WATER or land_nbs < 2:
				_grow_village_island(state, candidate, rng, 2, 0.25, 3)
		elif is_archipelago:
			if attempts < 600 and (ctile.terrain == GameTypes.Terrain.WATER or land_nbs < 2 or land_nbs > 5):
				continue
			if land_nbs > 5 and attempts < 950:
				continue
			if ctile.terrain == GameTypes.Terrain.WATER or land_nbs < 3:
				_grow_village_island(state, candidate, rng, 3, 0.30, 5)
		else:
			if ctile.terrain == GameTypes.Terrain.WATER or land_nbs < 4:
				continue
		var v_name: String = village_names[v_idx] if v_idx < village_names.size() else "Outpost %d" % (v_idx + 1)
		_setup_city(state, candidate, -1, false, v_name)
		_ensure_starting_resources(state, candidate, GameTypes.ResourceType.FRUIT, rng)
		placed_cities.append(candidate)
		v_idx += 1

	# Ensure capitals are connected by land (except naval maps)
	if not is_naval_map:
		for i: int in range(1, caps.size()):
			_ensure_land_connectivity(state, caps[0], caps[i])
	else:
		var main_ocean := _get_main_ocean(state)
		for cpos: Vector2i in placed_cities:
			_ensure_city_connected_to_water(state, cpos, main_ocean)

	# Keep inner 3x3 coastal ring of every city/village free of Whales so Ports are never blocked
	for cpos: Vector2i in placed_cities:
		for dir: Vector2i in DIRECTIONS:
			var nb := cpos + dir
			if state.in_bounds(nb):
				var nb_tile: TileModel = state.get_tile(nb)
				if nb_tile.resource == GameTypes.ResourceType.WHALE:
					nb_tile.resource = GameTypes.ResourceType.FISH if rng.randf() < 0.40 else GameTypes.ResourceType.NONE

	# Place ancient Ruins on passable non-city tiles (land or water) away from capitals
	var target_ruins := 5 + (num_players - 2)
	var ruins_placed := 0
	var ruin_attempts := 0
	while ruins_placed < target_ruins and ruin_attempts < 300:
		ruin_attempts += 1
		var rx := rng.randi_range(1, width - 2)
		var ry := rng.randi_range(1, height - 2)
		var rpos := Vector2i(rx, ry)
		var rtile: TileModel = state.get_tile(rpos)
		if rtile.is_city or rtile.has_ruins:
			continue
		if _is_near_any(rpos, caps, 3):
			continue
		rtile.has_ruins = true
		rtile.resource = GameTypes.ResourceType.NONE
		ruins_placed += 1

	_place_natural_wonders(state, rng, caps)

	for player in state.players:
		update_vision_for_player(state, player.id)

	record_turn_snapshot(state)
	return state

static func create_challenge_game(spec: Dictionary) -> GameState:
	var sz: int = int(spec.get("size", 16))
	var state := create_new_game(
		sz,
		sz,
		int(spec.get("mode", GameTypes.GameMode.PERFECTION)),
		int(spec.get("difficulty", GameTypes.Difficulty.HARD)),
		int(spec.get("player_tribe", GameTypes.TribeId.AZURE)),
		int(spec.get("map_type", GameTypes.MapType.CONTINENTS)),
		int(spec.get("p1_tribe", GameTypes.TribeId.NORD)),
		int(spec.get("map_model", -1)),
		int(spec.get("num_players", 4)),
		int(spec.get("seed", 0)),
		int(spec.get("max_turns", 30))
	)
	state.challenge_week = str(spec.get("week_key", ""))
	state.challenge_day = str(spec.get("day_key", ""))
	state.challenge_title = str(spec.get("title", "Daily Challenge"))
	return state

static func create_tutorial_game() -> GameState:
	var state := GameState.new(10, 10)
	state.mode = GameTypes.GameMode.MIGHT
	state.difficulty = GameTypes.Difficulty.EASY
	state.map_type = GameTypes.MapType.DRYLANDS
	state.player_tribe = GameTypes.TribeId.AZURE
	state.max_turns = 30

	var p0 := PlayerState.new(0, "Azure Tribe", GameTypes.TRIBE_INFO[GameTypes.TribeId.AZURE]["color"], 6, false)
	p0.tribe_id = GameTypes.TribeId.AZURE
	p0.unlocked_techs[GameTypes.TechId.ORGANIZATION] = true
	p0.met_players[1] = true

	var p1 := PlayerState.new(1, "Nord Bot", GameTypes.TRIBE_INFO[GameTypes.TribeId.NORD]["color"], 5, true)
	p1.tribe_id = GameTypes.TribeId.NORD
	p1.ai_doctrine = GameTypes.AIDoctrine.RUSH
	p1.unlocked_techs[GameTypes.TechId.HUNTING] = true
	p1.met_players[0] = true

	state.players.append(p0)
	state.players.append(p1)

	for y: int in range(10):
		for x: int in range(10):
			var pos := Vector2i(x, y)
			var t := TileModel.new(pos, GameTypes.Terrain.GRASS)
			state.tiles[pos] = t
			p0.explored_tiles[pos] = true
			p1.explored_tiles[pos] = true

	state.get_tile(Vector2i(4, 3)).terrain = GameTypes.Terrain.FOREST
	state.get_tile(Vector2i(5, 6)).terrain = GameTypes.Terrain.FOREST
	state.get_tile(Vector2i(2, 2)).terrain = GameTypes.Terrain.MOUNTAIN
	state.get_tile(Vector2i(7, 7)).terrain = GameTypes.Terrain.MOUNTAIN

	# Player 0 Capital & nearby Fruit (1 harvest reaches Level 2 immediately)
	_setup_city(state, Vector2i(1, 7), 0, true, "Aurelia")
	state.get_tile(Vector2i(1, 7)).population = 1
	state.get_tile(Vector2i(1, 6)).resource = GameTypes.ResourceType.FRUIT
	state.get_tile(Vector2i(2, 8)).resource = GameTypes.ResourceType.FRUIT
	var tut_u := _spawn_unit(state, GameTypes.UnitType.WARRIOR, 0, Vector2i(2, 6))
	tut_u.home_city_pos = Vector2i(1, 7)

	# Neutral Village Haven (2 turns east of starting Warrior, uncontested during capture)
	_setup_city(state, Vector2i(4, 6), -1, false, "Haven")
	state.get_tile(Vector2i(5, 6)).resource = GameTypes.ResourceType.FRUIT
	state.get_tile(Vector2i(3, 8)).has_ruins = true

	# Rival Capital & Deer (far enough that AI arrives near Haven on Turn 3 after capture)
	_setup_city(state, Vector2i(8, 1), 1, true, "Frostholm")
	state.get_tile(Vector2i(8, 2)).resource = GameTypes.ResourceType.ANIMAL
	state.get_tile(Vector2i(7, 1)).resource = GameTypes.ResourceType.ANIMAL
	_spawn_unit(state, GameTypes.UnitType.WARRIOR, 1, Vector2i(7, 2))

	record_turn_snapshot(state)
	return state

static func _place_natural_wonders(state: GameState, rng: RandomNumberGenerator, caps: Array[Vector2i]) -> void:
	var max_dim := maxi(state.width, state.height)
	var target_count := 1 if max_dim <= 16 else (2 if max_dim <= 22 else 3)
	var wonder_pool: Array[int] = [
		GameTypes.WonderType.ANCIENT_LIGHTHOUSE,
		GameTypes.WonderType.OBSIDIAN_VOLCANO,
		GameTypes.WonderType.SACRED_OASIS,
	]
	for i: int in range(wonder_pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := wonder_pool[i]
		wonder_pool[i] = wonder_pool[j]
		wonder_pool[j] = tmp
	var placed_wonders: Array[Vector2i] = []
	for w_idx: int in range(mini(target_count, wonder_pool.size())):
		var w_type: int = wonder_pool[w_idx]
		var candidates: Array[Vector2i] = []
		var fallback: Array[Vector2i] = []
		for y: int in range(1, state.height - 1):
			for x: int in range(1, state.width - 1):
				var p := Vector2i(x, y)
				var t: TileModel = state.get_tile(p)
				if t == null or t.is_city or t.has_ruins or t.wonder != GameTypes.WonderType.NONE or t.terrain == GameTypes.Terrain.WATER:
					continue
				var too_close := false
				for cp: Vector2i in caps:
					if maxi(absi(cp.x - x), absi(cp.y - y)) < 4:
						too_close = true
						break
				if too_close:
					continue
				for wp: Vector2i in placed_wonders:
					if maxi(absi(wp.x - x), absi(wp.y - y)) < 4:
						too_close = true
						break
				if too_close:
					continue
				var preferred := false
				if w_type == GameTypes.WonderType.ANCIENT_LIGHTHOUSE:
					preferred = t.terrain == GameTypes.Terrain.GRASS and _count_land_neighbors(state, p) < 8
				elif w_type == GameTypes.WonderType.OBSIDIAN_VOLCANO:
					preferred = t.terrain == GameTypes.Terrain.MOUNTAIN
				elif w_type == GameTypes.WonderType.SACRED_OASIS:
					preferred = t.terrain == GameTypes.Terrain.GRASS
				if preferred:
					candidates.append(p)
				else:
					fallback.append(p)
		var pool := candidates if not candidates.is_empty() else fallback
		if pool.is_empty():
			continue
		var chosen: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
		var wt: TileModel = state.get_tile(chosen)
		wt.wonder = w_type
		wt.resource = GameTypes.ResourceType.NONE
		placed_wonders.append(chosen)

static func is_near_controlled_wonder(state: GameState, player_id: int, pos: Vector2i, wonder_type: int) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var p := pos + Vector2i(dx, dy)
			if not state.in_bounds(p):
				continue
			var t: TileModel = state.get_tile(p)
			if t != null and t.wonder == wonder_type and t.territory_city_pos != Vector2i(-1, -1):
				var oc: TileModel = state.get_tile(t.territory_city_pos)
				if oc != null and oc.owner_id == player_id:
					return true
	return false

static func _count_land_neighbors(state: GameState, pos: Vector2i) -> int:
	var count := 0
	for dir: Vector2i in DIRECTIONS:
		var nb := pos + dir
		if state.in_bounds(nb) and state.get_tile(nb).terrain != GameTypes.Terrain.WATER:
			count += 1
	return count

static func _grow_village_island(state: GameState, center: Vector2i, rng: RandomNumberGenerator, min_land: int = 4, extra_chance: float = 0.45, max_land: int = 7) -> void:
	var dirs: Array[Vector2i] = []
	for d: Vector2i in DIRECTIONS:
		dirs.append(d)
	for k: int in range(dirs.size()):
		var j := rng.randi_range(0, dirs.size() - 1)
		var tmp := dirs[k]
		dirs[k] = dirs[j]
		dirs[j] = tmp
	var land_count := _count_land_neighbors(state, center)
	for dir: Vector2i in dirs:
		if land_count >= max_land:
			break
		var nb := center + dir
		if not state.in_bounds(nb):
			continue
		var nt := state.get_tile(nb)
		if nt.terrain == GameTypes.Terrain.WATER and (land_count < min_land or rng.randf() < extra_chance):
			nt.terrain = GameTypes.Terrain.FOREST if rng.randf() < 0.35 else GameTypes.Terrain.GRASS
			nt.resource = GameTypes.ResourceType.ANIMAL if (nt.terrain == GameTypes.Terrain.FOREST and rng.randf() < 0.35) else (GameTypes.ResourceType.FRUIT if (nt.terrain == GameTypes.Terrain.GRASS and rng.randf() < 0.30) else GameTypes.ResourceType.NONE)
			land_count += 1

static func _is_near_any(pos: Vector2i, targets: Array[Vector2i], radius: int) -> bool:
	for t: Vector2i in targets:
		if maxi(absi(pos.x - t.x), absi(pos.y - t.y)) <= radius:
			return true
	return false

static func _has_nearby_resource(state: GameState, pos: Vector2i, res_type: int, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var nb := Vector2i(pos.x + dx, pos.y + dy)
			if state.in_bounds(nb):
				var t := state.get_tile(nb)
				if t != null and t.resource == res_type:
					return true
	return false

static func _get_main_ocean(state: GameState) -> Dictionary:
	var best_ocean := {}
	var visited := {}
	for start_pos: Vector2i in state.tiles.keys():
		if visited.has(start_pos):
			continue
		var st: TileModel = state.tiles[start_pos]
		if st.terrain != GameTypes.Terrain.WATER:
			continue
		var comp := {start_pos: true}
		visited[start_pos] = true
		var queue: Array[Vector2i] = [start_pos]
		while not queue.is_empty():
			var curr: Vector2i = queue.pop_front()
			for dir: Vector2i in CARDINALS:
				var nb := curr + dir
				if state.in_bounds(nb) and not visited.has(nb):
					var nt: TileModel = state.get_tile(nb)
					if nt != null and nt.terrain == GameTypes.Terrain.WATER:
						visited[nb] = true
						comp[nb] = true
						queue.append(nb)
		if comp.size() > best_ocean.size():
			best_ocean = comp
	return best_ocean

static func _ensure_city_connected_to_water(state: GameState, city_pos: Vector2i, main_ocean: Dictionary = {}) -> void:
	if main_ocean.is_empty():
		main_ocean = _get_main_ocean(state)
	if main_ocean.is_empty():
		return
	for dir: Vector2i in DIRECTIONS:
		var nb := city_pos + dir
		if state.in_bounds(nb) and main_ocean.has(nb):
			return

	# 0-1 BFS from city_pos: prefer routing through existing inland ponds (cost 0) then shortest land cut (cost 1) to Main Ocean
	var dist := {city_pos: 0}
	var parent := {}
	var deque: Array[Vector2i] = [city_pos]
	var hit := Vector2i(-1, -1)
	while not deque.is_empty():
		var curr: Vector2i = deque.pop_front()
		if main_ocean.has(curr):
			hit = curr
			break
		var curr_d: int = int(dist[curr])
		var step_dirs: Array = DIRECTIONS if curr == city_pos else CARDINALS
		for dir: Vector2i in step_dirs:
			var nb := curr + dir
			if not state.in_bounds(nb):
				continue
			var nt: TileModel = state.get_tile(nb)
			if nt == null or nt.is_city:
				continue
			var step_cost := 0 if nt.terrain == GameTypes.Terrain.WATER else 1
			var nd := curr_d + step_cost
			if not dist.has(nb) or nd < int(dist[nb]):
				dist[nb] = nd
				parent[nb] = curr
				if step_cost == 0:
					deque.push_front(nb)
				else:
					deque.push_back(nb)

	if hit == Vector2i(-1, -1):
		return
	var cur := hit
	var added_water: Array[Vector2i] = []
	while cur != Vector2i(-1, -1) and cur != city_pos:
		var ct: TileModel = state.get_tile(cur)
		if ct.terrain != GameTypes.Terrain.WATER:
			ct.terrain = GameTypes.Terrain.WATER
			ct.resource = GameTypes.ResourceType.NONE
		if not main_ocean.has(cur):
			main_ocean[cur] = true
			added_water.append(cur)
		cur = parent.get(cur, Vector2i(-1, -1))
	while not added_water.is_empty():
		var wpos: Vector2i = added_water.pop_front()
		for dir: Vector2i in CARDINALS:
			var nb := wpos + dir
			if state.in_bounds(nb) and not main_ocean.has(nb):
				var nt: TileModel = state.get_tile(nb)
				if nt != null and nt.terrain == GameTypes.Terrain.WATER:
					main_ocean[nb] = true
					added_water.append(nb)

static func _ensure_land_connectivity(state: GameState, from_pos: Vector2i, to_pos: Vector2i) -> void:
	var visited := {from_pos: true}
	var queue: Array[Vector2i] = [from_pos]
	while queue.size() > 0:
		var curr: Vector2i = queue.pop_front()
		if curr == to_pos:
			return
		for dir: Vector2i in DIRECTIONS:
			var nb := curr + dir
			if state.in_bounds(nb) and not visited.has(nb):
				var t := state.get_tile(nb)
				if t.terrain != GameTypes.Terrain.WATER:
					visited[nb] = true
					queue.append(nb)
	# Carve a thin land bridge if completely cut off
	var p := from_pos
	while p != to_pos:
		p.x += signi(to_pos.x - p.x)
		p.y += signi(to_pos.y - p.y)
		var t := state.get_tile(p)
		if t.terrain == GameTypes.Terrain.WATER:
			t.terrain = GameTypes.Terrain.GRASS
			t.resource = GameTypes.ResourceType.NONE

static func _setup_city(state: GameState, pos: Vector2i, owner_id: int, is_capital: bool, city_name: String) -> void:
	var tile: TileModel = state.get_tile(pos)
	tile.terrain = GameTypes.Terrain.GRASS
	tile.resource = GameTypes.ResourceType.NONE
	tile.is_city = true
	tile.is_capital = is_capital
	tile.owner_id = owner_id
	tile.city_name = city_name
	tile.city_level = 1
	tile.population = 0
	tile.border_radius = 1
	if owner_id != -1:
		_claim_territory(state, pos, tile.border_radius)

static func _claim_territory(state: GameState, city_pos: Vector2i, radius: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var pos := Vector2i(city_pos.x + dx, city_pos.y + dy)
			if not state.in_bounds(pos):
				continue
			var tile: TileModel = state.get_tile(pos)
			if tile.territory_city_pos == Vector2i(-1, -1) or pos == city_pos:
				tile.territory_city_pos = city_pos

static func _ensure_starting_resources(state: GameState, city_pos: Vector2i, preferred_res: int, rng: RandomNumberGenerator = null) -> void:
	var candidates: Array[TileModel] = []
	var water_candidates: Array[TileModel] = []
	var count := 0
	for dir: Vector2i in DIRECTIONS:
		var pos: Vector2i = city_pos + dir
		if not state.in_bounds(pos):
			continue
		var tile: TileModel = state.get_tile(pos)
		if tile.resource == preferred_res:
			count += 1
		elif tile.terrain == GameTypes.Terrain.GRASS or tile.terrain == GameTypes.Terrain.FOREST:
			candidates.append(tile)
		elif tile.terrain == GameTypes.Terrain.WATER and tile.resource == GameTypes.ResourceType.NONE:
			water_candidates.append(tile)

	if rng != null:
		for k: int in range(candidates.size()):
			var j := rng.randi_range(0, candidates.size() - 1)
			var tmp := candidates[k]
			candidates[k] = candidates[j]
			candidates[j] = tmp
		for k: int in range(water_candidates.size()):
			var j := rng.randi_range(0, water_candidates.size() - 1)
			var tmp := water_candidates[k]
			water_candidates[k] = water_candidates[j]
			water_candidates[j] = tmp
	else:
		candidates.shuffle()
		water_candidates.shuffle()
	while count < 2 and (candidates.size() > 0 or (preferred_res == GameTypes.ResourceType.FISH and water_candidates.size() > 0)):
		var t: TileModel
		if preferred_res == GameTypes.ResourceType.FISH and water_candidates.size() > 0:
			t = water_candidates.pop_back()
		elif candidates.size() > 0:
			t = candidates.pop_back()
		else:
			break
		if preferred_res == GameTypes.ResourceType.ANIMAL:
			t.terrain = GameTypes.Terrain.FOREST
			t.resource = GameTypes.ResourceType.ANIMAL
		elif preferred_res == GameTypes.ResourceType.ORE:
			t.terrain = GameTypes.Terrain.MOUNTAIN
			t.resource = GameTypes.ResourceType.ORE
		elif preferred_res == GameTypes.ResourceType.FISH:
			t.terrain = GameTypes.Terrain.WATER
			t.resource = GameTypes.ResourceType.FISH
		elif preferred_res == GameTypes.ResourceType.CROPS:
			t.terrain = GameTypes.Terrain.GRASS
			t.resource = GameTypes.ResourceType.CROPS
		else:
			t.terrain = GameTypes.Terrain.GRASS
			t.resource = GameTypes.ResourceType.FRUIT
		count += 1

	# Ensure Mountain/Ore tribes also have at least 1 early Fruit in their 3x3 (like Xin-Xi)
	if preferred_res == GameTypes.ResourceType.ORE:
		var has_fruit := false
		for dir: Vector2i in DIRECTIONS:
			var pos: Vector2i = city_pos + dir
			if state.in_bounds(pos) and state.get_tile(pos).resource == GameTypes.ResourceType.FRUIT:
				has_fruit = true
				break
		if not has_fruit and candidates.size() > 0:
			var f_tile: TileModel = candidates.pop_back()
			f_tile.terrain = GameTypes.Terrain.GRASS
			f_tile.resource = GameTypes.ResourceType.FRUIT


static func _spawn_unit(state: GameState, unit_type: int, owner_id: int, pos: Vector2i) -> UnitModel:
	var unit := UnitModel.new(state.next_unit_id, unit_type, owner_id, pos)
	state.next_unit_id += 1
	state.units[pos] = unit
	return unit

static func _is_water_tile(tile: TileModel) -> bool:
	return tile != null and tile.terrain == GameTypes.Terrain.WATER and tile.building != GameTypes.BuildingType.BRIDGE

static func _sync_player_alive_states(state: GameState) -> void:
	for p: PlayerState in state.players:
		if p.is_alive and get_city_count(state, p.id) == 0 and get_unit_count(state, p.id) == 0:
			p.is_alive = false

static func _eliminate_player(state: GameState, eliminated_id: int) -> void:
	if eliminated_id < 0 or eliminated_id >= state.players.size():
		return
	var ep := state.players[eliminated_id]
	ep.is_alive = false
	ep.peace_treaties.clear()
	ep.embassies.clear()
	for p: PlayerState in state.players:
		if p.id != eliminated_id:
			p.peace_treaties.erase(eliminated_id)
			p.embassies.erase(eliminated_id)
	for u_pos: Vector2i in state.units.keys():
		if (state.units[u_pos] as UnitModel).owner_id == eliminated_id:
			state.units.erase(u_pos)
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.owner_id == eliminated_id:
			tile.owner_id = -1
			tile.has_wall = false
			tile.connected_to_capital = false

static func is_at_peace(state: GameState, pid_a: int, pid_b: int) -> bool:
	if pid_a == pid_b or pid_a < 0 or pid_b < 0 or pid_a >= state.players.size() or pid_b >= state.players.size():
		return false
	return state.players[pid_a].is_at_peace_with(pid_b)

static func can_offer_peace(state: GameState, from_pid: int, to_pid: int) -> bool:
	if from_pid == to_pid or from_pid < 0 or to_pid < 0 or from_pid >= state.players.size() or to_pid >= state.players.size():
		return false
	var fp := state.players[from_pid]
	var tp := state.players[to_pid]
	return fp.is_alive and tp.is_alive and fp.has_met(to_pid) and not fp.is_at_peace_with(to_pid)

static func offer_peace(state: GameState, from_pid: int, to_pid: int) -> String:
	if not can_offer_peace(state, from_pid, to_pid):
		return ""
	var fp := state.players[from_pid]
	var tp := state.players[to_pid]
	# AI evaluates whether to accept peace (refuses if sieging their city or Brutal Rush dominance)
	if tp.is_ai:
		for tile: TileModel in state.tiles.values():
			if tile.is_city and tile.owner_id == to_pid:
				var occ := state.get_unit_at(tile.pos)
				if occ != null and occ.owner_id == from_pid:
					return "%s refused peace (city under siege)!" % tp.name
		var c_from := get_city_count(state, from_pid)
		var c_to := get_city_count(state, to_pid)
		if tp.ai_doctrine == GameTypes.AIDoctrine.RUSH and state.difficulty >= GameTypes.Difficulty.HARD and c_to > c_from + 1:
			return "%s rejected your peace offer!" % tp.name
	fp.peace_treaties[to_pid] = true
	tp.peace_treaties[from_pid] = true
	return "Peace Treaty signed with %s!" % tp.name

static func break_peace(state: GameState, from_pid: int, to_pid: int) -> String:
	if not is_at_peace(state, from_pid, to_pid):
		return ""
	var fp := state.players[from_pid]
	var tp := state.players[to_pid]
	fp.peace_treaties.erase(to_pid)
	tp.peace_treaties.erase(from_pid)
	fp.embassies.erase(to_pid)
	tp.embassies.erase(from_pid)
	var disbanded := 0
	for u_pos: Vector2i in state.units.keys():
		var u: UnitModel = state.units[u_pos]
		if u.owner_id == from_pid:
			var ut := state.get_tile(u_pos)
			if ut != null and _owns_tile_territory(state, ut, to_pid):
				state.units.erase(u_pos)
				disbanded += 1
			else:
				u.has_moved = true
				u.has_attacked = true
	if disbanded > 0:
		_sync_player_alive_states(state)
		return "War declared on %s! (%d unit(s) in their borders disbanded, army frozen this turn.)" % [tp.name, disbanded]
	return "War declared on %s! (Units frozen this turn.)" % tp.name

const EMBASSY_COST := 5

static func get_player_capital(state: GameState, player_id: int) -> TileModel:
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.is_capital and tile.owner_id == player_id:
			return tile
	return null

static func can_build_embassy(state: GameState, from_pid: int, to_pid: int) -> bool:
	if from_pid == to_pid or from_pid < 0 or to_pid < 0 or from_pid >= state.players.size() or to_pid >= state.players.size():
		return false
	var fp := state.players[from_pid]
	var tp := state.players[to_pid]
	if not fp.is_alive or not tp.is_alive or not fp.has_met(to_pid):
		return false
	if not fp.has_tech(GameTypes.TechId.PHILOSOPHY) or fp.has_embassy_with(to_pid):
		return false
	if fp.stars < EMBASSY_COST:
		return false
	return get_player_capital(state, to_pid) != null

static func build_embassy(state: GameState, from_pid: int, to_pid: int) -> String:
	if not can_build_embassy(state, from_pid, to_pid):
		return ""
	var fp := state.players[from_pid]
	var tp := state.players[to_pid]
	var cap := get_player_capital(state, to_pid)
	fp.stars -= EMBASSY_COST
	fp.embassies[to_pid] = true
	reveal_around(state, from_pid, cap.pos, 1)
	if to_pid == 0 and from_pid != 0:
		state.pending_notices.append("%s built an Embassy in your capital (+2★/turn each)!" % fp.name)
	return "Embassy built in %s's capital (+2★/turn each & 3x3 vision)!" % tp.name

static func get_tile_defense_label(state: GameState, pos: Vector2i, owner_id: int) -> String:
	var tile: TileModel = state.get_tile(pos)
	if tile == null:
		return ""
	if tile.is_city and tile.owner_id == owner_id:
		return "4x City Wall" if tile.has_wall else "1.5x City"
	if tile.terrain == GameTypes.Terrain.MOUNTAIN:
		return "1.5x Mountain"
	if tile.terrain == GameTypes.Terrain.FOREST and owner_id >= 0 and owner_id < state.players.size() and state.players[owner_id].has_tech(GameTypes.TechId.ARCHERY):
		return "1.5x Forest"
	return ""

static func can_unit_enter_tile(state: GameState, player_id: int, tile: TileModel, from_water: bool = false, is_flying: bool = false) -> bool:
	var player := state.players[player_id]
	if is_flying:
		if tile.is_city and tile.owner_id != player_id:
			return false # Airships cannot siege or capture unowned/enemy cities
		return true
	if tile.is_city and tile.owner_id != -1 and tile.owner_id != player_id and is_at_peace(state, player_id, tile.owner_id):
		return false
	if _is_water_tile(tile):
		if from_water:
			return true
		return tile.building == GameTypes.BuildingType.PORT
	if tile.terrain == GameTypes.Terrain.MOUNTAIN:
		return player.has_tech(GameTypes.TechId.CLIMBING)
	return true

static func get_effective_stats(state: GameState, unit: UnitModel) -> Dictionary:
	var tile: TileModel = state.get_tile(unit.pos)
	var owner := state.players[unit.owner_id]
	var ship_mov_bonus := 1 if owner.tribe_id == GameTypes.TribeId.TIDE else 0
	var storm_range_pen := 1 if (GameTypes.SEASONS_ENABLED and state.season == GameTypes.Season.STORM) else 0

	if _is_water_tile(tile) and unit.unit_type != GameTypes.UnitType.AIRSHIP:
		var stype := unit.ship_type if unit.ship_type != GameTypes.ShipType.NONE else GameTypes.ShipType.RAFT
		var sinfo: Dictionary = GameTypes.SHIP_INFO.get(stype, GameTypes.SHIP_INFO[GameTypes.ShipType.RAFT])
		var rng_s: int = sinfo["range"]
		if rng_s > 1:
			rng_s = maxi(1, rng_s - storm_range_pen)
		return {
			"name": sinfo["name"],
			"attack": sinfo["attack"],
			"defense": sinfo["defense"],
			"movement": int(sinfo["movement"]) + ship_mov_bonus,
			"range": rng_s,
			"dash": sinfo["dash"],
			"escape": false,
			"persist": false,
			"splash": sinfo["splash"],
			"static": sinfo["static"],
			"scout": sinfo["scout"],
		}

	var atk := unit.attack
	if owner.tribe_id == GameTypes.TribeId.DUNE and unit.unit_type in [GameTypes.UnitType.RIDER, GameTypes.UnitType.KNIGHT] and tile != null and tile.terrain == GameTypes.Terrain.GRASS:
		atk += 1
	elif owner.tribe_id == GameTypes.TribeId.KRAG and tile != null and tile.terrain == GameTypes.Terrain.MOUNTAIN:
		atk += 1
	if is_near_controlled_wonder(state, unit.owner_id, unit.pos, GameTypes.WonderType.OBSIDIAN_VOLCANO):
		atk += 1

	var rng_val := unit.attack_range
	if rng_val > 1:
		rng_val = maxi(1, rng_val - storm_range_pen)

	return {
		"name": unit.get_display_name(),
		"attack": atk,
		"defense": unit.defense,
		"movement": unit.movement,
		"range": rng_val,
		"dash": unit.dash,
		"escape": unit.escape,
		"persist": unit.persist,
		"splash": false,
		"surprise": unit.unit_type == GameTypes.UnitType.DAGGER,
	}

static func get_valid_moves(state: GameState, unit: UnitModel, ignore_turn_flags: bool = false) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if unit == null:
		return result
	if not ignore_turn_flags and (unit.has_moved or unit.owner_id != state.current_player_id):
		return result

	var eff := get_effective_stats(state, unit)
	var is_cloak := unit.unit_type == GameTypes.UnitType.CLOAK
	var is_flying := unit.unit_type == GameTypes.UnitType.AIRSHIP
	var best_cost := {unit.pos: 0.0}
	var queue: Array[Vector2i] = [unit.pos]

	while queue.size() > 0:
		var current: Vector2i = queue.pop_front()
		var current_cost: float = best_cost[current]
		var current_tile: TileModel = state.get_tile(current)

		for dir: Vector2i in DIRECTIONS:
			var next_pos: Vector2i = current + dir
			if not state.in_bounds(next_pos):
				continue
			if _fog_blocks_tile(state, unit.owner_id, next_pos):
				continue
			var tile: TileModel = state.get_tile(next_pos)
			var from_water := _is_water_tile(current_tile)
			if not can_unit_enter_tile(state, unit.owner_id, tile, from_water, is_flying):
				continue
			var occupant: UnitModel = state.get_unit_at(next_pos)
			if occupant != null and occupant.owner_id != unit.owner_id and not is_cloak and not is_flying:
				continue

			var step_cost: float = 1.0 if (is_cloak or is_flying) else float(GameTypes.TERRAIN_MOVE_COST[tile.terrain])
			if not is_cloak and not is_flying and (current_tile.has_road or current_tile.is_city) and (tile.has_road or tile.is_city):
				step_cost = 0.5
			var new_cost: float = current_cost + step_cost
			if new_cost <= float(eff["movement"]) + 0.001 and (not best_cost.has(next_pos) or new_cost < best_cost[next_pos]):
				best_cost[next_pos] = new_cost
				var crossed_shore := (not is_flying) and (from_water != _is_water_tile(tile))
				var stops_on_terrain := (not is_flying) and (tile.terrain == GameTypes.Terrain.MOUNTAIN or (tile.terrain == GameTypes.Terrain.FOREST and not tile.has_road))
				if not crossed_shore and (is_cloak or is_flying or (not stops_on_terrain and not _is_adjacent_to_enemy(state, unit.owner_id, next_pos))):
					queue.append(next_pos)

	for pos: Vector2i in best_cost.keys():
		if pos != unit.pos and state.get_unit_at(pos) == null:
			var pt := state.get_tile(pos)
			if is_cloak and pt != null and pt.is_city and pt.owner_id != -1 and pt.owner_id != unit.owner_id:
				continue # Cloaks infiltrate enemy cities instead of stepping onto them directly
			result.append(pos)
	return result

static func get_threat_preview(state: GameState, unit: UnitModel) -> Dictionary:
	var moves: Array[Vector2i] = []
	var attacks: Array[Vector2i] = []
	if unit == null:
		return {"moves": moves, "attacks": attacks}
	var eff := get_effective_stats(state, unit)
	moves = get_valid_moves(state, unit, true)
	var move_set := {unit.pos: true}
	for m: Vector2i in moves:
		move_set[m] = true
	var attack_set := {}
	if int(eff["attack"]) > 0 or unit.unit_type in [GameTypes.UnitType.MIND_BENDER, GameTypes.UnitType.CLOAK]:
		var origins: Array[Vector2i] = [unit.pos]
		if eff["dash"]:
			for m: Vector2i in moves:
				origins.append(m)
		var rng_val: int = int(eff["range"])
		for orig: Vector2i in origins:
			for dy: int in range(-rng_val, rng_val + 1):
				for dx: int in range(-rng_val, rng_val + 1):
					if dx == 0 and dy == 0:
						continue
					var p := orig + Vector2i(dx, dy)
					if state.in_bounds(p) and not move_set.has(p):
						attack_set[p] = true
	for p: Vector2i in attack_set.keys():
		attacks.append(p)
	return {"moves": moves, "attacks": attacks}

static func _is_adjacent_to_enemy(state: GameState, player_id: int, pos: Vector2i) -> bool:
	for dir: Vector2i in DIRECTIONS:
		var adj: Vector2i = pos + dir
		if state.in_bounds(adj):
			var u: UnitModel = state.get_unit_at(adj)
			if u != null and u.owner_id != player_id and not u.is_hidden and not is_at_peace(state, player_id, u.owner_id):
				return true
	return false

static func get_attackable_targets(state: GameState, unit: UnitModel) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if unit == null or unit.has_attacked or unit.owner_id != state.current_player_id:
		return result
	var eff := get_effective_stats(state, unit)
	if unit.has_moved and not eff["dash"]:
		return result
	var on_water := _is_water_tile(state.get_tile(unit.pos))
	if unit.unit_type == GameTypes.UnitType.CLOAK:
		if on_water:
			return result
		for dir: Vector2i in DIRECTIONS:
			var adj: Vector2i = unit.pos + dir
			if state.in_bounds(adj) and not _fog_blocks_tile(state, unit.owner_id, adj):
				var ct := state.get_tile(adj)
				if ct != null and ct.is_city and ct.owner_id != -1 and ct.owner_id != unit.owner_id and not is_at_peace(state, unit.owner_id, ct.owner_id):
					result.append(adj)
		return result
	if eff["attack"] <= 0 and unit.unit_type != GameTypes.UnitType.MIND_BENDER:
		return result
	if unit.unit_type == GameTypes.UnitType.MIND_BENDER and on_water and eff["attack"] <= 0:
		return result

	for pos: Vector2i in state.units.keys():
		var target: UnitModel = state.units[pos]
		if target.owner_id != unit.owner_id and not target.is_hidden and not is_at_peace(state, unit.owner_id, target.owner_id) and not _fog_blocks_tile(state, unit.owner_id, pos):
			var dist := maxi(absi(pos.x - unit.pos.x), absi(pos.y - unit.pos.y))
			if dist <= eff["range"]:
				result.append(pos)
	return result

static func move_unit(state: GameState, unit: UnitModel, target_pos: Vector2i) -> String:
	if target_pos not in get_valid_moves(state, unit):
		return ""
	var from_tile: TileModel = state.get_tile(unit.pos)
	var was_on_water := _is_water_tile(from_tile)
	state.units.erase(unit.pos)
	unit.pos = target_pos
	unit.has_moved = true
	var tile: TileModel = state.get_tile(target_pos)
	var is_flying := unit.unit_type == GameTypes.UnitType.AIRSHIP
	if not is_flying and _is_water_tile(tile):
		if unit.ship_type == GameTypes.ShipType.NONE:
			unit.ship_type = GameTypes.ShipType.RAFT
	else:
		unit.ship_type = GameTypes.ShipType.NONE
	var crossed_shore := (not is_flying) and (was_on_water != _is_water_tile(tile))
	var eff := get_effective_stats(state, unit)
	if crossed_shore or not eff["dash"]:
		unit.has_attacked = true
	state.units[target_pos] = unit
	var vision_rad := 2 if (tile.terrain == GameTypes.Terrain.MOUNTAIN or (_is_water_tile(tile) and eff.get("scout", false)) or unit.unit_type == GameTypes.UnitType.CLOAK or is_flying) else 1
	reveal_around(state, unit.owner_id, target_pos, vision_rad)

	# Reveal adjacent hidden enemy Cloaks; Cloak hides if not adjacent to non-peace enemy
	for dir: Vector2i in DIRECTIONS:
		var adj: Vector2i = target_pos + dir
		if state.in_bounds(adj):
			var adj_u: UnitModel = state.get_unit_at(adj)
			if adj_u != null and adj_u.owner_id != unit.owner_id and adj_u.is_hidden and not is_at_peace(state, unit.owner_id, adj_u.owner_id):
				adj_u.is_hidden = false
	if unit.unit_type == GameTypes.UnitType.CLOAK:
		unit.is_hidden = not _is_water_tile(tile) and not _is_adjacent_to_enemy(state, unit.owner_id, target_pos)
	else:
		unit.is_hidden = false

	if tile.has_ruins:
		return "Standing on %s! Examine next turn to claim." % ("Treasure" if tile.terrain == GameTypes.Terrain.WATER else "Ruins")

	if tile.resource == GameTypes.ResourceType.WHALE:
		return "Standing on Whale (+10★)! Tap 'Hunt Whale' next turn to claim."

	if tile.is_city and tile.owner_id != unit.owner_id:
		return "%s is sieging %s! Survive until next turn to capture." % [unit.get_display_name(), tile.city_name]
	return ""

static func _claim_ruins(state: GameState, player_id: int, tile: TileModel) -> String:
	var player := state.players[player_id]
	var avail_techs: Array[int] = []
	for tech_id: int in GameTypes.TECH_INFO.keys():
		var info: Dictionary = GameTypes.TECH_INFO[tech_id]
		if not player.has_tech(tech_id) and player.has_tech(info["prereq"]):
			avail_techs.append(tech_id)

	var from_water := tile.terrain == GameTypes.Terrain.WATER
	var spawn_pos := Vector2i(-1, -1)
	for dir: Vector2i in DIRECTIONS:
		var adj: Vector2i = tile.pos + dir
		if state.in_bounds(adj) and state.get_unit_at(adj) == null and can_unit_enter_tile(state, player_id, state.get_tile(adj), from_water):
			spawn_pos = adj
			break

	var options: Array[String] = ["stars"]
	if avail_techs.size() > 0:
		options.append("tech")
	if spawn_pos != Vector2i(-1, -1):
		options.append("unit")

	var target_city: TileModel = null
	for ct: TileModel in state.tiles.values():
		if ct.is_city and ct.owner_id == player_id:
			if target_city == null or ct.is_capital or (not target_city.is_capital and ct.city_level > target_city.city_level):
				target_city = ct
	if target_city != null:
		options.append("pop")

	var has_fog_5x5 := false
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var fp := tile.pos + Vector2i(dx, dy)
			if state.in_bounds(fp) and not is_tile_explored(state, player_id, fp):
				has_fog_5x5 = true
				break
		if has_fog_5x5:
			break
	if has_fog_5x5:
		options.append("explorer")

	var dune_suffix := ""
	if player.tribe_id == GameTypes.TribeId.DUNE:
		player.stars += 2
		dune_suffix = " (+2★ Dune)"

	var choice: String = options[randi() % options.size()]
	if choice == "tech":
		var chosen_tech: int = avail_techs[randi() % avail_techs.size()]
		player.unlocked_techs[chosen_tech] = true
		var tech_name: String = GameTypes.TECH_INFO[chosen_tech]["name"]
		return "Ruins explored! Discovered %s!%s" % [tech_name, dune_suffix]
	elif choice == "unit":
		_spawn_unit(state, GameTypes.UnitType.SWORDSMAN, player_id, spawn_pos)
		reveal_around(state, player_id, spawn_pos, 1)
		if state.get_tile(spawn_pos).terrain == GameTypes.Terrain.WATER:
			return "Ruins explored! A Naval Swordsman joined your fleet!%s" % dune_suffix
		return "Ruins explored! A Swordsman joined your tribe!%s" % dune_suffix
	elif choice == "pop":
		_add_population_to_city(state, target_city, 3)
		return "Ruins explored! +3 Population to %s!%s" % [target_city.city_name, dune_suffix]
	elif choice == "explorer":
		reveal_around(state, player_id, tile.pos, 3)
		return "Ruins explored! An Explorer mapped the region!%s" % dune_suffix

	player.stars += 10
	return "Ruins explored! Found +10 Stars!%s" % dune_suffix

static func preview_attack(state: GameState, attacker: UnitModel, defender_pos: Vector2i) -> Dictionary:
	if attacker == null:
		return {"deal": 0, "retaliate": 0, "kills": false, "convert": false, "infiltrate": false, "def_bonus": 1.0, "def_label": "", "defender_hp_after": 0, "attacker_dies": false, "splash": false}
	var att_tile: TileModel = state.get_tile(attacker.pos)
	var def_tile: TileModel = state.get_tile(defender_pos)
	if attacker.unit_type == GameTypes.UnitType.CLOAK and def_tile != null and def_tile.is_city and def_tile.owner_id != attacker.owner_id and not _is_water_tile(att_tile):
		return {"deal": 0, "retaliate": 0, "kills": false, "convert": false, "infiltrate": true, "def_bonus": 1.0, "def_label": "", "defender_hp_after": 0, "attacker_dies": false, "splash": false}
	var defender: UnitModel = state.get_unit_at(defender_pos)
	if defender == null:
		return {"deal": 0, "retaliate": 0, "kills": false, "convert": false, "infiltrate": false, "def_bonus": 1.0, "def_label": "", "defender_hp_after": 0, "attacker_dies": false, "splash": false}

	if attacker.unit_type == GameTypes.UnitType.MIND_BENDER and not _is_water_tile(att_tile):
		return {"deal": 0, "retaliate": 0, "kills": false, "convert": true, "infiltrate": false, "def_bonus": 1.0, "def_label": "", "defender_hp_after": defender.hp, "attacker_dies": false, "splash": false}

	var att_eff := get_effective_stats(state, attacker)
	var def_eff := get_effective_stats(state, defender)

	var def_bonus: float = GameTypes.TERRAIN_DEFENSE_BONUS[def_tile.terrain]
	if def_tile.terrain == GameTypes.Terrain.FOREST and not state.players[defender.owner_id].has_tech(GameTypes.TechId.ARCHERY):
		def_bonus = 1.0
	elif def_tile.terrain == GameTypes.Terrain.FOREST and state.players[defender.owner_id].tribe_id == GameTypes.TribeId.NORD:
		def_bonus = 1.65
	if def_tile.is_city and def_tile.owner_id == defender.owner_id:
		def_bonus = 4.0 if def_tile.has_wall else 1.5

	var def_label := ""
	if def_tile.is_city and def_tile.owner_id == defender.owner_id:
		def_label = "4x Wall" if def_tile.has_wall else "1.5x City"
	elif def_tile.terrain == GameTypes.Terrain.FOREST and def_bonus > 1.0:
		def_label = "1.65x Nord Forest" if def_bonus > 1.55 else "1.5x Forest"
	elif def_tile.terrain == GameTypes.Terrain.MOUNTAIN:
		def_label = "1.5x Mtn"

	var attack_force: float = float(att_eff["attack"]) * (float(attacker.hp) / float(attacker.max_hp))
	var defense_force: float = float(def_eff["defense"]) * (float(defender.hp) / float(defender.max_hp)) * def_bonus
	var total_force: float = maxf(attack_force + defense_force, 0.1)

	var deal: int = maxi(1, roundi((attack_force / total_force) * float(att_eff["attack"]) * 4.5))
	var kills := (defender.hp - deal) <= 0
	var ret := 0
	if not kills and not def_eff.get("static", false) and not att_eff.get("surprise", false):
		var dist := maxi(absi(attacker.pos.x - defender.pos.x), absi(attacker.pos.y - defender.pos.y))
		if dist <= def_eff["range"] and def_eff["defense"] > 0:
			ret = maxi(1, roundi((defense_force / total_force) * float(def_eff["defense"]) * 4.5))

	return {
		"deal": deal,
		"retaliate": ret,
		"kills": kills,
		"convert": false,
		"infiltrate": false,
		"def_bonus": def_bonus,
		"def_label": def_label,
		"defender_hp_after": maxi(0, defender.hp - deal),
		"attacker_dies": ret >= attacker.hp,
		"splash": bool(att_eff.get("splash", false)),
	}

static func attack_unit(state: GameState, attacker: UnitModel, defender_pos: Vector2i) -> String:
	if defender_pos not in get_attackable_targets(state, attacker):
		return ""
	var preview := preview_attack(state, attacker, defender_pos)
	state.players[attacker.owner_id].attacked_this_turn = true
	attacker.is_hidden = false
	if preview.get("infiltrate", false):
		var city := state.get_tile(defender_pos)
		var garrison := state.get_unit_at(defender_pos)
		state.units.erase(attacker.pos)
		if garrison != null:
			garrison.hp -= 4
			if garrison.hp <= 0:
				state.units.erase(defender_pos)
				_sync_player_alive_states(state)
		var spawned := 0
		var max_daggers := mini(city.city_level, 4)
		var spawn_spots: Array[Vector2i] = []
		if state.get_unit_at(defender_pos) == null:
			spawn_spots.append(defender_pos)
		for dir: Vector2i in DIRECTIONS:
			var adj: Vector2i = defender_pos + dir
			if state.in_bounds(adj) and state.get_unit_at(adj) == null and state.get_tile(adj).terrain != GameTypes.Terrain.WATER:
				spawn_spots.append(adj)
		for sp: Vector2i in spawn_spots:
			if spawned >= max_daggers:
				break
			var dag := _spawn_unit(state, GameTypes.UnitType.DAGGER, attacker.owner_id, sp)
			dag.has_moved = true
			dag.has_attacked = true
			reveal_around(state, attacker.owner_id, sp, 1)
			spawned += 1
		return "Cloak infiltrated %s! Spawned %d Dagger(s)!" % [city.city_name, spawned]

	var defender: UnitModel = state.get_unit_at(defender_pos)
	if defender == null:
		return ""
	if preview["convert"]:
		defender.owner_id = attacker.owner_id
		defender.home_city_pos = Vector2i(-1, -1)
		defender.has_moved = true
		defender.has_attacked = true
		attacker.has_moved = true
		attacker.has_attacked = true
		reveal_around(state, attacker.owner_id, defender.pos, 1)
		return "Mind Bender converted enemy %s!" % defender.get_display_name()

	var att_eff := get_effective_stats(state, attacker)
	var damage_to_defender: int = preview["deal"]
	var ret_damage: int = preview["retaliate"]
	attacker.attacks_this_turn += 1
	defender.hp -= damage_to_defender

	# Splash damage (Bomber Ship)
	if att_eff["splash"]:
		var splash_dmg := maxi(1, damage_to_defender / 2)
		for dir: Vector2i in DIRECTIONS:
			var adj: Vector2i = defender_pos + dir
			if state.in_bounds(adj):
				var adj_u: UnitModel = state.get_unit_at(adj)
				if adj_u != null and adj_u.owner_id != attacker.owner_id and not is_at_peace(state, attacker.owner_id, adj_u.owner_id):
					adj_u.hp -= splash_dmg
					if adj_u.hp <= 0:
						state.units.erase(adj)
						state.players[adj_u.owner_id].units_lost += 1
						_sync_player_alive_states(state)
						attacker.kills += 1
						state.players[attacker.owner_id].total_kills += 1
						check_monuments(state, attacker.owner_id)
						if state.mode == GameTypes.GameMode.DOMINATION:
							_check_domination_victory(state)

	var killed := defender.hp <= 0
	if killed:
		state.units.erase(defender_pos)
		state.players[defender.owner_id].units_lost += 1
		_sync_player_alive_states(state)
		attacker.kills += 1
		state.players[attacker.owner_id].total_kills += 1
		check_monuments(state, attacker.owner_id)
		if state.mode == GameTypes.GameMode.DOMINATION:
			_check_domination_victory(state)

		# Melee units (effective range == 1) advance onto the defeated enemy's tile if passable
		var def_tile: TileModel = state.get_tile(defender_pos)
		var from_water := _is_water_tile(state.get_tile(attacker.pos))
		var can_advance: bool = att_eff["range"] == 1 and can_unit_enter_tile(state, attacker.owner_id, def_tile, from_water)
		if can_advance:
			state.units.erase(attacker.pos)
			attacker.pos = defender_pos
			state.units[defender_pos] = attacker
			if _is_water_tile(def_tile):
				if attacker.ship_type == GameTypes.ShipType.NONE:
					attacker.ship_type = GameTypes.ShipType.RAFT
			else:
				attacker.ship_type = GameTypes.ShipType.NONE
			var vis_rad := 2 if def_tile.terrain == GameTypes.Terrain.MOUNTAIN else 1
			reveal_around(state, attacker.owner_id, defender_pos, vis_rad)

		if att_eff["persist"] and attacker.attacks_this_turn < 3:
			attacker.has_attacked = false
			attacker.has_moved = true
			var rem := 3 - attacker.attacks_this_turn
			return "%s crushed %s! (Persist: %d attack%s left)" % [att_eff["name"], defender.get_display_name(), rem, "s" if rem > 1 else ""]

	attacker.has_attacked = true
	if not att_eff["escape"]:
		attacker.has_moved = true

	if killed:
		return "%s defeated enemy %s!" % [att_eff["name"], defender.get_display_name()]

	if ret_damage > 0:
		attacker.hp -= ret_damage
		if attacker.hp <= 0:
			state.units.erase(attacker.pos)
			state.players[attacker.owner_id].units_lost += 1
			_sync_player_alive_states(state)
			if state.mode == GameTypes.GameMode.DOMINATION:
				_check_domination_victory(state)
			return "%s was defeated by retaliation!" % att_eff["name"]
		return "%s dealt %d dmg (took %d retaliation)." % [att_eff["name"], damage_to_defender, ret_damage]

	return "%s dealt %d dmg." % [att_eff["name"], damage_to_defender]

static func can_heal_allies(state: GameState, unit: UnitModel) -> bool:
	if unit == null or unit.owner_id != state.current_player_id or unit.unit_type != GameTypes.UnitType.MIND_BENDER:
		return false
	if unit.has_moved or unit.has_attacked or _is_water_tile(state.get_tile(unit.pos)):
		return false
	for dir: Vector2i in DIRECTIONS:
		var adj: Vector2i = unit.pos + dir
		if state.in_bounds(adj):
			var u: UnitModel = state.get_unit_at(adj)
			if u != null and u.owner_id == unit.owner_id and u.hp < u.max_hp:
				return true
	return false

static func heal_adjacent_allies(state: GameState, unit: UnitModel) -> String:
	if not can_heal_allies(state, unit):
		return ""
	var count := 0
	for dir: Vector2i in DIRECTIONS:
		var adj: Vector2i = unit.pos + dir
		if state.in_bounds(adj):
			var u: UnitModel = state.get_unit_at(adj)
			if u != null and u.owner_id == unit.owner_id and u.hp < u.max_hp:
				u.hp = mini(u.max_hp, u.hp + 4)
				count += 1

	unit.has_moved = true
	unit.has_attacked = true
	return "Mind Bender healed %d adjacent ally unit(s) (+4 HP)." % count

static func can_disband(state: GameState, unit: UnitModel) -> bool:
	if unit == null or unit.owner_id != state.current_player_id:
		return false
	return not unit.has_moved and not unit.has_attacked

static func disband_unit(state: GameState, unit: UnitModel) -> String:
	if not can_disband(state, unit):
		return ""
	var cost: int = GameTypes.UNIT_STATS[unit.unit_type]["cost"]
	var refund := maxi(1, cost / 2)
	state.get_current_player().stars += refund
	state.units.erase(unit.pos)
	_sync_player_alive_states(state)
	return "Disbanded %s (+%d★ refunded)." % [unit.get_display_name(), refund]

static func get_upgrade_cost(from_type: int, to_type: int) -> int:
	var from_cost: int = GameTypes.UNIT_STATS[from_type]["cost"]
	var to_cost: int = GameTypes.UNIT_STATS[to_type]["cost"]
	return maxi(1, to_cost - from_cost + 1)

static func _is_unit_upgrade_eligible(state: GameState, unit: UnitModel) -> bool:
	if unit == null or unit.owner_id != state.current_player_id:
		return false
	if unit.has_moved or unit.has_attacked:
		return false
	if not GameTypes.UNIT_UPGRADES.has(unit.unit_type):
		return false
	var tile: TileModel = state.get_tile(unit.pos)
	if tile == null or _is_water_tile(tile):
		return false
	return _owns_tile_territory(state, tile, unit.owner_id)

static func get_available_upgrades(state: GameState, unit: UnitModel) -> Array[int]:
	var result: Array[int] = []
	if not _is_unit_upgrade_eligible(state, unit):
		return result
	var player: PlayerState = state.get_current_player()
	var targets: Array = GameTypes.UNIT_UPGRADES[unit.unit_type]
	for t: int in targets:
		var req_tech: int = GameTypes.UNIT_STATS[t]["tech"]
		if req_tech == -1 or player.has_tech(req_tech):
			result.append(t)
	return result

static func can_upgrade_unit(state: GameState, unit: UnitModel, to_type: int) -> bool:
	if not (to_type in get_available_upgrades(state, unit)):
		return false
	return state.get_current_player().stars >= get_upgrade_cost(unit.unit_type, to_type)

static func upgrade_unit(state: GameState, unit: UnitModel, to_type: int) -> String:
	if not can_upgrade_unit(state, unit, to_type):
		return ""
	var old_name: String = unit.get_display_name()
	var cost: int = get_upgrade_cost(unit.unit_type, to_type)
	state.get_current_player().stars -= cost
	unit.apply_unit_type(to_type, true)
	unit.has_moved = true
	unit.has_attacked = true
	return "Upgraded %s -> %s (-%d★)." % [old_name, unit.get_display_name(), cost]

static func get_available_ship_upgrades(state: GameState, unit: UnitModel) -> Array[int]:
	var result: Array[int] = []
	if unit == null or unit.owner_id != state.current_player_id or unit.has_attacked:
		return result
	var tile: TileModel = state.get_tile(unit.pos)
	if tile == null or not _is_water_tile(tile):
		return result
	var in_own_or_port := _owns_tile_territory(state, tile, unit.owner_id)
	if not in_own_or_port:
		for dir: Vector2i in DIRECTIONS:
			var nb := unit.pos + dir
			if state.in_bounds(nb):
				var nt := state.get_tile(nb)
				if nt.building == GameTypes.BuildingType.PORT and _owns_tile_territory(state, nt, unit.owner_id):
					in_own_or_port = true
					break
	if not in_own_or_port:
		return result
	if unit.ship_type > GameTypes.ShipType.RAFT:
		return result
	var owner := state.players[unit.owner_id]
	for st: int in [GameTypes.ShipType.SCOUT, GameTypes.ShipType.SUBMARINE, GameTypes.ShipType.BOMBER]:
		var sinfo: Dictionary = GameTypes.SHIP_INFO[st]
		if owner.has_tech(sinfo["tech"]):
			result.append(st)
	return result

static func can_upgrade_ship(state: GameState, unit: UnitModel, to_ship: int) -> bool:
	if not (to_ship in get_available_ship_upgrades(state, unit)):
		return false
	var sinfo: Dictionary = GameTypes.SHIP_INFO[to_ship]
	return state.get_current_player().stars >= int(sinfo["cost"])

static func upgrade_ship(state: GameState, unit: UnitModel, to_ship: int) -> String:
	if not can_upgrade_ship(state, unit, to_ship):
		return ""
	var sinfo: Dictionary = GameTypes.SHIP_INFO[to_ship]
	var cost: int = int(sinfo["cost"])
	state.get_current_player().stars -= cost
	unit.ship_type = to_ship
	unit.has_moved = true
	unit.has_attacked = true
	if sinfo["scout"]:
		reveal_around(state, unit.owner_id, unit.pos, 2)
	return "Upgraded ship to %s (-%d★)!" % [sinfo["name"], cost]

static func can_examine_ruins(state: GameState, unit: UnitModel) -> bool:
	if unit == null or unit.owner_id != state.current_player_id:
		return false
	if unit.has_moved or unit.has_attacked:
		return false
	var tile: TileModel = state.get_tile(unit.pos)
	return tile != null and tile.has_ruins

static func examine_ruins(state: GameState, unit: UnitModel) -> String:
	if not can_examine_ruins(state, unit):
		return ""
	var tile: TileModel = state.get_tile(unit.pos)
	tile.has_ruins = false
	unit.has_moved = true
	unit.has_attacked = true
	return _claim_ruins(state, unit.owner_id, tile)

static func can_heal(state: GameState, unit: UnitModel) -> bool:
	if unit == null or unit.owner_id != state.current_player_id:
		return false
	return not unit.has_moved and not unit.has_attacked and unit.hp < unit.max_hp

static func get_heal_amount(state: GameState, unit: UnitModel) -> int:
	if unit == null:
		return 0
	var tile: TileModel = state.get_tile(unit.pos)
	var in_friendly := false
	if tile != null and tile.territory_city_pos != Vector2i(-1, -1):
		var owner_city := state.get_tile(tile.territory_city_pos)
		if owner_city != null and owner_city.owner_id == unit.owner_id:
			in_friendly = true
	var heal_amt := 4 if in_friendly else 2
	if state.players[unit.owner_id].tribe_id == GameTypes.TribeId.NORD:
		heal_amt += 1
	elif state.players[unit.owner_id].tribe_id == GameTypes.TribeId.TIDE and tile != null and tile.terrain == GameTypes.Terrain.WATER:
		heal_amt += 2
	if is_near_controlled_wonder(state, unit.owner_id, unit.pos, GameTypes.WonderType.SACRED_OASIS):
		heal_amt += 2
	return heal_amt

static func heal_unit(state: GameState, unit: UnitModel) -> String:
	if not can_heal(state, unit):
		return ""
	var heal_amt := get_heal_amount(state, unit)
	var old_hp := unit.hp
	unit.hp = mini(unit.max_hp, unit.hp + heal_amt)
	unit.has_moved = true
	unit.has_attacked = true
	return "%s recovered +%d HP." % [unit.get_display_name(), unit.hp - old_hp]

static func get_city_count(state: GameState, player_id: int) -> int:
	var count := 0
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.owner_id == player_id:
			count += 1

	return count

static func get_tech_cost(state: GameState, player_id: int, tech_id: int) -> int:
	var tier: int = GameTypes.TECH_INFO[tech_id]["tier"]
	var player := state.players[player_id]
	var base := tier * get_city_count(state, player_id) + 4 + int(GameTypes.TECH_INFO[tech_id].get("extra_cost", 0))
	if player.tribe_id == GameTypes.TribeId.AZURE:
		base = maxi(3, base - 1)
	if player.has_tech(GameTypes.TechId.PHILOSOPHY):
		return maxi(3, roundi(float(base) * 0.8))
	return base

static func can_research_tech(state: GameState, player_id: int, tech_id: int) -> bool:
	var player := state.players[player_id]
	if player.has_tech(tech_id):
		return false
	var prereq: int = GameTypes.TECH_INFO[tech_id]["prereq"]
	if not player.has_tech(prereq):
		return false
	return player.stars >= get_tech_cost(state, player_id, tech_id)

static func research_tech(state: GameState, player_id: int, tech_id: int) -> String:
	if not can_research_tech(state, player_id, tech_id):
		return ""
	var player := state.players[player_id]
	var cost := get_tech_cost(state, player_id, tech_id)
	player.stars -= cost
	player.unlocked_techs[tech_id] = true
	check_monuments(state, player_id)
	return "Researched %s!" % GameTypes.TECH_INFO[tech_id]["name"]

static func get_city_unit_cap(tile: TileModel) -> int:
	if tile == null or not tile.is_city:
		return 0
	return tile.city_level + 1 + (2 if tile.city_level >= 7 else (1 if tile.city_level >= 5 else 0))

static func get_unit_capacity(state: GameState, player_id: int) -> int:
	var cap := 0
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.owner_id == player_id:
			cap += get_city_unit_cap(tile)
	return cap

static func get_unit_count(state: GameState, player_id: int) -> int:
	var count := 0
	for unit: UnitModel in state.units.values():
		if unit.owner_id == player_id:
			count += 1

	return count

static func get_city_unit_count(state: GameState, city_pos: Vector2i) -> int:
	var count := 0
	for u: UnitModel in state.units.values():
		if u.home_city_pos == city_pos:
			count += 1
	return count

static func get_ready_units(state: GameState, player_id: int) -> Array[UnitModel]:
	var ready: Array[UnitModel] = []
	for unit: UnitModel in state.units.values():
		if unit.owner_id != player_id or unit.auto_explore:
			continue
		if not unit.has_moved or get_attackable_targets(state, unit).size() > 0:
			ready.append(unit)
	return ready

static func can_train_unit(state: GameState, city_pos: Vector2i, unit_type: int) -> bool:
	if unit_type == GameTypes.UnitType.GIANT or unit_type == GameTypes.UnitType.DAGGER:
		return false
	var stats: Dictionary = GameTypes.UNIT_STATS[unit_type]
	if not state.get_current_player().has_tech(stats["tech"]):
		return false
	var tile: TileModel = state.get_tile(city_pos)
	if tile == null or not tile.is_city or tile.owner_id != state.current_player_id:
		return false
	if state.get_unit_at(city_pos) != null:
		return false
	if get_city_unit_count(state, city_pos) >= get_city_unit_cap(tile):
		return false
	return state.get_current_player().stars >= stats["cost"]

static func train_unit(state: GameState, city_pos: Vector2i, unit_type: int) -> UnitModel:
	if not can_train_unit(state, city_pos, unit_type):
		return null
	var cost: int = GameTypes.UNIT_STATS[unit_type]["cost"]
	state.get_current_player().stars -= cost
	var unit := _spawn_unit(state, unit_type, state.current_player_id, city_pos)
	unit.home_city_pos = city_pos
	unit.has_moved = true
	unit.has_attacked = true
	reveal_around(state, state.current_player_id, city_pos, 1)
	return unit

static func get_resource_cost(_state: GameState, player: PlayerState, res_type: int) -> int:
	if res_type == GameTypes.ResourceType.ORE and player != null and player.tribe_id == GameTypes.TribeId.KRAG:
		return 4
	return int(GameTypes.RESOURCE_INFO[res_type]["cost"])

static func can_harvest(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.resource == GameTypes.ResourceType.NONE:
		return false
	if _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	var info: Dictionary = GameTypes.RESOURCE_INFO[tile.resource]
	if not state.get_current_player().has_tech(info["tech"]):
		return false
	if tile.resource == GameTypes.ResourceType.WHALE:
		var wu: UnitModel = state.get_unit_at(tile_pos)
		if wu == null or wu.owner_id != state.current_player_id or wu.has_moved or wu.has_attacked:
			return false
		return state.get_current_player().stars >= get_resource_cost(state, state.get_current_player(), tile.resource)
	if tile.territory_city_pos == Vector2i(-1, -1):
		return false
	var city: TileModel = state.get_tile(tile.territory_city_pos)
	if city == null or city.owner_id != state.current_player_id:
		return false
	return state.get_current_player().stars >= get_resource_cost(state, state.get_current_player(), tile.resource)

static func harvest_resource(state: GameState, tile_pos: Vector2i) -> String:
	if not can_harvest(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	var was_whale := tile.resource == GameTypes.ResourceType.WHALE
	var was_animal := tile.resource == GameTypes.ResourceType.ANIMAL
	var info: Dictionary = GameTypes.RESOURCE_INFO[tile.resource]
	state.get_current_player().stars -= get_resource_cost(state, state.get_current_player(), tile.resource)
	tile.resource = GameTypes.ResourceType.NONE
	if was_whale:
		var wu: UnitModel = state.get_unit_at(tile_pos)
		if wu != null:
			wu.has_moved = true
			wu.has_attacked = true
	if info["building"] != GameTypes.BuildingType.NONE:
		tile.building = info["building"]

	var city: TileModel = state.get_tile(tile.territory_city_pos)
	var stars_reward: int = info.get("stars_reward", 0)
	if stars_reward > 0:
		if GameTypes.SEASONS_ENABLED and state.season == GameTypes.Season.STORM:
			stars_reward += 1
		state.get_current_player().stars += stars_reward
		return "%s! Gained +%d★!" % [info["action"], stars_reward]

	var total_pop: int = info["pop"]
	if GameTypes.SEASONS_ENABLED and state.season == GameTypes.Season.HARVEST_MOON:
		total_pop += 1
	var nord_bonus := ""
	if was_animal and state.get_current_player().tribe_id == GameTypes.TribeId.NORD:
		state.get_current_player().stars += 1
		nord_bonus = " (+1★ Nord)"
	var leveled := _add_population_to_city(state, city, total_pop)
	var syn_bonus := 0
	var syn_label := ""
	if info["building"] == GameTypes.BuildingType.FARM:
		syn_bonus = _apply_adjacent_synergy_pop(state, tile_pos, GameTypes.BuildingType.WINDMILL, 1)
		syn_label = "Windmill"
	elif info["building"] == GameTypes.BuildingType.MINE:
		syn_bonus = _apply_adjacent_synergy_pop(state, tile_pos, GameTypes.BuildingType.FORGE, 2)
		syn_label = "Forge"
	var syn_suffix := (", +%d %s bonus" % [syn_bonus, syn_label]) if syn_bonus > 0 else ""
	if leveled:
		return "%s! %s reached Level %d!%s%s" % [info["action"], city.city_name, city.city_level, nord_bonus, syn_suffix]
	return "%s (+%d pop to %s%s)%s." % [info["action"], total_pop, city.city_name, syn_suffix, nord_bonus]

static func _owns_tile_territory(state: GameState, tile: TileModel, player_id: int) -> bool:
	if tile == null or tile.territory_city_pos == Vector2i(-1, -1):
		return false
	var city: TileModel = state.get_tile(tile.territory_city_pos)
	return city != null and city.owner_id == player_id

static func _is_tile_occupied_by_enemy(state: GameState, pos: Vector2i, player_id: int) -> bool:
	var u: UnitModel = state.get_unit_at(pos)
	if u == null or u.owner_id == player_id or u.is_hidden or is_at_peace(state, player_id, u.owner_id):
		return false
	return true

static func _is_tile_blocked_for_work(state: GameState, tile: TileModel, player_id: int) -> bool:
	return tile == null or _is_tile_occupied_by_enemy(state, tile.pos, player_id)

static func can_build_lumber_hut(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.terrain != GameTypes.Terrain.FOREST or tile.building != GameTypes.BuildingType.NONE:
		return false
	if not _owns_tile_territory(state, tile, state.current_player_id) or _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	return state.get_current_player().has_tech(GameTypes.TechId.FORESTRY) and state.get_current_player().stars >= 3

static func build_lumber_hut(state: GameState, tile_pos: Vector2i) -> String:
	if not can_build_lumber_hut(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	state.get_current_player().stars -= 3
	tile.building = GameTypes.BuildingType.LUMBER_HUT
	var city := state.get_tile(tile.territory_city_pos)
	_add_population_to_city(state, city, 1)
	var bonus := _apply_adjacent_synergy_pop(state, tile_pos, GameTypes.BuildingType.SAWMILL, 1)
	if bonus > 0:
		return "Built Lumber Hut (+1 pop to %s, +%d Sawmill bonus)." % [city.city_name, bonus]
	return "Built Lumber Hut (+1 pop to %s)." % city.city_name

static func _count_adjacent_building(state: GameState, pos: Vector2i, b_type: int, player_id: int = -1) -> int:
	var count := 0
	for dir: Vector2i in DIRECTIONS:
		var adj: Vector2i = pos + dir
		if not state.in_bounds(adj):
			continue
		var t: TileModel = state.get_tile(adj)
		if t.building == b_type and (player_id == -1 or _owns_tile_territory(state, t, player_id)):
			count += 1

	return count

static func _apply_adjacent_synergy_pop(state: GameState, source_pos: Vector2i, synergy_btype: int, pop_delta: int) -> int:
	var same_player_bonus := 0
	for dir: Vector2i in DIRECTIONS:
		var adj: Vector2i = source_pos + dir
		if not state.in_bounds(adj):
			continue
		var t: TileModel = state.get_tile(adj)
		if t.building != synergy_btype or t.territory_city_pos == Vector2i(-1, -1):
			continue
		var syn_city: TileModel = state.get_tile(t.territory_city_pos)
		if syn_city == null or not syn_city.is_city or syn_city.owner_id == -1:
			continue
		if pop_delta > 0:
			if syn_city.owner_id == state.current_player_id or state.players[syn_city.owner_id].is_ai:
				_add_population_to_city(state, syn_city, pop_delta)
			else:
				syn_city.population += pop_delta
			if syn_city.owner_id == state.current_player_id:
				same_player_bonus += pop_delta
		elif pop_delta < 0:
			syn_city.population += pop_delta
	return same_player_bonus

static func _city_has_building(state: GameState, city_pos: Vector2i, b_type: int) -> bool:
	var city: TileModel = state.get_tile(city_pos)
	if city == null:
		return false
	var r := city.border_radius
	for dy: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var pos := city_pos + Vector2i(dx, dy)
			if not state.in_bounds(pos):
				continue
			var t: TileModel = state.get_tile(pos)
			if t != null and t.territory_city_pos == city_pos and t.building == b_type:
				return true
	return false

static func can_build_synergy(state: GameState, tile_pos: Vector2i, b_type: int) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.is_city or tile.terrain != GameTypes.Terrain.GRASS or tile.resource != GameTypes.ResourceType.NONE or tile.building != GameTypes.BuildingType.NONE:
		return false
	if not _owns_tile_territory(state, tile, state.current_player_id) or _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	if _city_has_building(state, tile.territory_city_pos, b_type):
		return false
	var req_tech := -1
	match b_type:
		GameTypes.BuildingType.SAWMILL:
			req_tech = GameTypes.TechId.MATHEMATICS
		GameTypes.BuildingType.WINDMILL:
			req_tech = GameTypes.TechId.CONSTRUCTION
		GameTypes.BuildingType.FORGE:
			req_tech = GameTypes.TechId.SMITHERY
		GameTypes.BuildingType.MARKET:
			req_tech = GameTypes.TechId.TRADE
			var has_adj_syn := false
			var pid := state.current_player_id
			for dir: Vector2i in DIRECTIONS:
				var adj: Vector2i = tile_pos + dir
				if state.in_bounds(adj):
					var at: TileModel = state.get_tile(adj)
					if at.building in [GameTypes.BuildingType.SAWMILL, GameTypes.BuildingType.WINDMILL, GameTypes.BuildingType.FORGE, GameTypes.BuildingType.PORT] and _owns_tile_territory(state, at, pid):
						has_adj_syn = true
						break
			if not has_adj_syn:
				return false
		_:
			return false
	return state.get_current_player().has_tech(req_tech) and state.get_current_player().stars >= 5

static func build_synergy(state: GameState, tile_pos: Vector2i, b_type: int) -> String:
	if not can_build_synergy(state, tile_pos, b_type):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	state.get_current_player().stars -= 5
	tile.building = b_type
	var city := state.get_tile(tile.territory_city_pos)

	match b_type:
		GameTypes.BuildingType.SAWMILL:
			var pop := _count_adjacent_building(state, tile_pos, GameTypes.BuildingType.LUMBER_HUT, -1)
			if pop > 0:
				_add_population_to_city(state, city, pop)
			return "Built Sawmill (+%d pop from adjacent Huts)." % pop
		GameTypes.BuildingType.WINDMILL:
			var pop := _count_adjacent_building(state, tile_pos, GameTypes.BuildingType.FARM, -1)
			if pop > 0:
				_add_population_to_city(state, city, pop)
			return "Built Windmill (+%d pop from adjacent Farms)." % pop
		GameTypes.BuildingType.FORGE:
			var pop := _count_adjacent_building(state, tile_pos, GameTypes.BuildingType.MINE, -1) * 2
			if pop > 0:
				_add_population_to_city(state, city, pop)
			return "Built Forge (+%d pop from adjacent Mines)." % pop
		GameTypes.BuildingType.MARKET:
			var bonus := get_market_bonus(state, tile_pos)
			return "Built Market (+%d★/turn from adjacent Synergies)!" % bonus
	return ""

static func get_market_bonus(state: GameState, market_pos: Vector2i) -> int:
	var market_tile := state.get_tile(market_pos)
	if market_tile == null or market_tile.territory_city_pos == Vector2i(-1, -1):
		return 0
	var owner_city := state.get_tile(market_tile.territory_city_pos)
	if owner_city == null or owner_city.owner_id == -1:
		return 0
	var pid := owner_city.owner_id
	var total_levels := 0
	for dir: Vector2i in DIRECTIONS:
		var adj: Vector2i = market_pos + dir
		if not state.in_bounds(adj):
			continue
		var t: TileModel = state.get_tile(adj)
		if not _owns_tile_territory(state, t, pid):
			continue
		if t.building == GameTypes.BuildingType.SAWMILL:
			total_levels += _count_adjacent_building(state, adj, GameTypes.BuildingType.LUMBER_HUT, -1)
		elif t.building == GameTypes.BuildingType.WINDMILL:
			total_levels += _count_adjacent_building(state, adj, GameTypes.BuildingType.FARM, -1)
		elif t.building == GameTypes.BuildingType.FORGE:
			total_levels += _count_adjacent_building(state, adj, GameTypes.BuildingType.MINE, -1)
		elif t.building == GameTypes.BuildingType.PORT:
			total_levels += 2

	return mini(10, total_levels)

static func can_clear_forest(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.terrain != GameTypes.Terrain.FOREST or tile.building != GameTypes.BuildingType.NONE:
		return false
	if not _owns_tile_territory(state, tile, state.current_player_id) or _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	return state.get_current_player().has_tech(GameTypes.TechId.FORESTRY)

static func clear_forest(state: GameState, tile_pos: Vector2i) -> String:
	if not can_clear_forest(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	tile.terrain = GameTypes.Terrain.GRASS
	tile.resource = GameTypes.ResourceType.NONE
	state.get_current_player().stars += 1
	return "Cleared Forest (+1★)."

static func can_grow_forest(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.is_city or tile.terrain != GameTypes.Terrain.GRASS or tile.resource != GameTypes.ResourceType.NONE or tile.building != GameTypes.BuildingType.NONE:
		return false
	if not _owns_tile_territory(state, tile, state.current_player_id) or _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	return state.get_current_player().has_tech(GameTypes.TechId.SPIRITUALISM) and state.get_current_player().stars >= 5

static func grow_forest(state: GameState, tile_pos: Vector2i) -> String:
	if not can_grow_forest(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	state.get_current_player().stars -= 5
	tile.terrain = GameTypes.Terrain.FOREST
	return "Grew Forest (5★)!"

static func can_build_bridge(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.terrain != GameTypes.Terrain.WATER or tile.building != GameTypes.BuildingType.NONE:
		return false
	if tile.territory_city_pos != Vector2i(-1, -1) and not _owns_tile_territory(state, tile, state.current_player_id):
		return false
	if _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	if not state.get_current_player().has_tech(GameTypes.TechId.ROADS) or state.get_current_player().stars < 5:
		return false
	var land_neighbors := 0
	for dir: Vector2i in DIRECTIONS:
		var nb := tile_pos + dir
		if state.in_bounds(nb) and state.get_tile(nb).terrain != GameTypes.Terrain.WATER:
			land_neighbors += 1
	return land_neighbors >= 2

static func build_bridge(state: GameState, tile_pos: Vector2i) -> String:
	if not can_build_bridge(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	state.get_current_player().stars -= 5
	tile.building = GameTypes.BuildingType.BRIDGE
	tile.has_road = true
	var connected := _update_road_connections(state, state.current_player_id)
	if connected > 0:
		return "Built Bridge — %d city connected to Capital (+1 pop & +1★/t)!" % connected
	return "Built Bridge (5★)!"

static func check_monuments(state: GameState, player_id: int) -> Array[int]:
	var p := state.players[player_id]
	var newly: Array[int] = []
	if not p.unlocked_monuments.has(GameTypes.MonumentId.PARK_OF_FORTUNE):
		for t: TileModel in state.tiles.values():
			if t.is_city and t.owner_id == player_id and t.city_level >= 5:
				p.unlocked_monuments[GameTypes.MonumentId.PARK_OF_FORTUNE] = true
				newly.append(GameTypes.MonumentId.PARK_OF_FORTUNE)
				break
	if not p.unlocked_monuments.has(GameTypes.MonumentId.GATE_OF_POWER) and p.total_kills >= 5:
		p.unlocked_monuments[GameTypes.MonumentId.GATE_OF_POWER] = true
		newly.append(GameTypes.MonumentId.GATE_OF_POWER)
	if not p.unlocked_monuments.has(GameTypes.MonumentId.ALTAR_OF_PEACE) and p.has_tech(GameTypes.TechId.PHILOSOPHY) and p.peaceful_turns >= 3:
		p.unlocked_monuments[GameTypes.MonumentId.ALTAR_OF_PEACE] = true
		newly.append(GameTypes.MonumentId.ALTAR_OF_PEACE)
	if not p.unlocked_monuments.has(GameTypes.MonumentId.TOWER_OF_WISDOM) and p.unlocked_techs.size() >= 10:
		p.unlocked_monuments[GameTypes.MonumentId.TOWER_OF_WISDOM] = true
		newly.append(GameTypes.MonumentId.TOWER_OF_WISDOM)
	if not p.unlocked_monuments.has(GameTypes.MonumentId.EYE_OF_GOD):
		if p.explored_tiles.size() >= int(float(state.width * state.height) * 0.75):
			p.unlocked_monuments[GameTypes.MonumentId.EYE_OF_GOD] = true
			newly.append(GameTypes.MonumentId.EYE_OF_GOD)
	if not p.unlocked_monuments.has(GameTypes.MonumentId.EMPERORS_TOMB) and p.has_tech(GameTypes.TechId.TRADE) and p.stars >= 100:
		p.unlocked_monuments[GameTypes.MonumentId.EMPERORS_TOMB] = true
		newly.append(GameTypes.MonumentId.EMPERORS_TOMB)
	if not p.unlocked_monuments.has(GameTypes.MonumentId.GRAND_BAZAAR):
		var conn_count := 0
		for t: TileModel in state.tiles.values():
			if t.is_city and t.owner_id == player_id and t.connected_to_capital:
				conn_count += 1
		if conn_count >= 5:
			p.unlocked_monuments[GameTypes.MonumentId.GRAND_BAZAAR] = true
			newly.append(GameTypes.MonumentId.GRAND_BAZAAR)
	return newly

static func get_available_monument(state: GameState, player_id: int) -> int:
	var p := state.players[player_id]
	for mid: int in p.unlocked_monuments.keys():
		if not p.placed_monuments.has(mid):
			return mid
	return -1

static func can_build_monument(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.is_city or tile.terrain != GameTypes.Terrain.GRASS or tile.resource != GameTypes.ResourceType.NONE or tile.building != GameTypes.BuildingType.NONE:
		return false
	if not _owns_tile_territory(state, tile, state.current_player_id) or _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	return get_available_monument(state, state.current_player_id) != -1

static func build_monument(state: GameState, tile_pos: Vector2i) -> String:
	if not can_build_monument(state, tile_pos):
		return ""
	var mid := get_available_monument(state, state.current_player_id)
	var tile: TileModel = state.get_tile(tile_pos)
	tile.building = GameTypes.BuildingType.MONUMENT
	tile.monument_id = mid
	state.get_current_player().placed_monuments[mid] = true
	var city := state.get_tile(tile.territory_city_pos)
	_add_population_to_city(state, city, 3)
	return "Built %s (+3 pop to %s & +400 pts)!" % [GameTypes.MONUMENT_NAMES[mid], city.city_name]

static func can_burn_forest(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.terrain != GameTypes.Terrain.FOREST or tile.building != GameTypes.BuildingType.NONE:
		return false
	if not _owns_tile_territory(state, tile, state.current_player_id) or _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	return state.get_current_player().has_tech(GameTypes.TechId.CONSTRUCTION) and state.get_current_player().stars >= 2

static func burn_forest(state: GameState, tile_pos: Vector2i) -> String:
	if not can_burn_forest(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	state.get_current_player().stars -= 2
	tile.terrain = GameTypes.Terrain.GRASS
	tile.resource = GameTypes.ResourceType.CROPS
	return "Burned Forest -> Crops ready for Farming!"

static func can_destroy_building(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.building == GameTypes.BuildingType.NONE or tile.building == GameTypes.BuildingType.MONUMENT:
		return false
	if not state.get_current_player().has_tech(GameTypes.TechId.CONSTRUCTION):
		return false
	return _owns_tile_territory(state, tile, state.current_player_id) and not _is_tile_blocked_for_work(state, tile, state.current_player_id)

static func can_build_temple(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.is_city or tile.terrain == GameTypes.Terrain.WATER or tile.terrain == GameTypes.Terrain.MOUNTAIN:
		return false
	if tile.building != GameTypes.BuildingType.NONE or not _owns_tile_territory(state, tile, state.current_player_id) or _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	return state.get_current_player().has_tech(GameTypes.TechId.SPIRITUALISM) and state.get_current_player().stars >= 15

static func build_temple(state: GameState, tile_pos: Vector2i) -> String:
	if not can_build_temple(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	state.get_current_player().stars -= 15
	tile.building = GameTypes.BuildingType.TEMPLE
	tile.temple_level = 1
	tile.temple_turns = 0
	var city := state.get_tile(tile.territory_city_pos)
	_add_population_to_city(state, city, 1)
	return "Built Temple (+1 pop & +100 pts, grows every 2 turns)!"

static func destroy_building(state: GameState, tile_pos: Vector2i) -> String:
	if not can_destroy_building(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	var b_type := tile.building
	var pop_lost := 0
	match b_type:
		GameTypes.BuildingType.LUMBER_HUT:
			pop_lost = 1
			_apply_adjacent_synergy_pop(state, tile_pos, GameTypes.BuildingType.SAWMILL, -1)
		GameTypes.BuildingType.FARM:
			pop_lost = 2
			_apply_adjacent_synergy_pop(state, tile_pos, GameTypes.BuildingType.WINDMILL, -1)
		GameTypes.BuildingType.MINE:
			pop_lost = 2
			_apply_adjacent_synergy_pop(state, tile_pos, GameTypes.BuildingType.FORGE, -2)
		GameTypes.BuildingType.PORT:
			pop_lost = 1
		GameTypes.BuildingType.TEMPLE:
			pop_lost = 1
			tile.temple_level = 0
			tile.temple_turns = 0
		GameTypes.BuildingType.SAWMILL:
			pop_lost = _count_adjacent_building(state, tile_pos, GameTypes.BuildingType.LUMBER_HUT, -1)
		GameTypes.BuildingType.WINDMILL:
			pop_lost = _count_adjacent_building(state, tile_pos, GameTypes.BuildingType.FARM, -1)
		GameTypes.BuildingType.FORGE:
			pop_lost = _count_adjacent_building(state, tile_pos, GameTypes.BuildingType.MINE, -1) * 2
		GameTypes.BuildingType.BRIDGE:
			tile.has_road = false

	tile.building = GameTypes.BuildingType.NONE
	if pop_lost > 0 and tile.territory_city_pos != Vector2i(-1, -1):
		var city := state.get_tile(tile.territory_city_pos)
		if city != null and city.is_city:
			city.population -= pop_lost
	return "Demolished building (tile cleared)."

static func get_port_cost(player: PlayerState) -> int:
	if player != null and player.tribe_id == GameTypes.TribeId.TIDE:
		return 5
	return 7

static func can_build_port(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.terrain != GameTypes.Terrain.WATER or tile.building != GameTypes.BuildingType.NONE:
		return false
	if not _owns_tile_territory(state, tile, state.current_player_id) or _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	var player := state.get_current_player()
	return player.has_tech(GameTypes.TechId.SAILING) and player.stars >= get_port_cost(player)

static func build_port(state: GameState, tile_pos: Vector2i) -> String:
	if not can_build_port(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	var player := state.get_current_player()
	player.stars -= get_port_cost(player)
	tile.building = GameTypes.BuildingType.PORT
	tile.resource = GameTypes.ResourceType.NONE
	var city := state.get_tile(tile.territory_city_pos)
	_add_population_to_city(state, city, 1)
	var connected_count := _update_road_connections(state, state.current_player_id)
	if connected_count > 0:
		return "Built Port (+1 pop to %s) — %d city connected to Capital (+1★/t)!" % [city.city_name, connected_count]
	return "Built Port (+1 pop to %s)." % city.city_name

static func get_road_cost(player: PlayerState) -> int:
	if player != null and player.tribe_id == GameTypes.TribeId.DUNE:
		return 2
	return 3

static func can_build_road(state: GameState, tile_pos: Vector2i) -> bool:
	var tile: TileModel = state.get_tile(tile_pos)
	if tile == null or tile.is_city or tile.has_road or tile.terrain == GameTypes.Terrain.WATER or tile.terrain == GameTypes.Terrain.MOUNTAIN:
		return false
	if tile.territory_city_pos != Vector2i(-1, -1) and not _owns_tile_territory(state, tile, state.current_player_id):
		return false
	if _is_tile_blocked_for_work(state, tile, state.current_player_id):
		return false
	var player := state.get_current_player()
	return player.has_tech(GameTypes.TechId.ROADS) and player.stars >= get_road_cost(player)

static func build_road(state: GameState, tile_pos: Vector2i) -> String:
	if not can_build_road(state, tile_pos):
		return ""
	var tile: TileModel = state.get_tile(tile_pos)
	var player := state.get_current_player()
	var cost := get_road_cost(player)
	player.stars -= cost
	tile.has_road = true
	var connected_count := _update_road_connections(state, state.current_player_id)
	if connected_count > 0:
		return "Built Road — %d city connected to Capital (+1 pop & +1★/t)!" % connected_count
	return "Built Road (%d★)." % cost

static func _update_road_connections(state: GameState, player_id: int) -> int:
	var capital: TileModel = null
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.is_capital and tile.owner_id == player_id:
			capital = tile
			break
	if capital == null:
		return 0

	var visited := {capital.pos: true}
	var queue: Array[Vector2i] = [capital.pos]
	var newly_connected := 0

	while queue.size() > 0:
		var curr: Vector2i = queue.pop_front()
		var curr_tile: TileModel = state.get_tile(curr)
		# Ports connect across explored water to other friendly Ports
		if curr_tile != null and curr_tile.building == GameTypes.BuildingType.PORT and _owns_tile_territory(state, curr_tile, player_id):
			var sea_vis := {curr: true}
			var sea_q: Array[Vector2i] = [curr]
			while sea_q.size() > 0:
				var sp: Vector2i = sea_q.pop_front()
				for dir: Vector2i in DIRECTIONS:
					var sn: Vector2i = sp + dir
					if not state.in_bounds(sn) or sea_vis.has(sn) or not is_tile_explored(state, player_id, sn):
						continue
					var st: TileModel = state.get_tile(sn)
					if st != null and st.terrain == GameTypes.Terrain.WATER:
						sea_vis[sn] = true
						sea_q.append(sn)
						if st.building == GameTypes.BuildingType.PORT and _owns_tile_territory(state, st, player_id) and not visited.has(sn):
							visited[sn] = true
							queue.append(sn)

		for dir: Vector2i in DIRECTIONS:
			var nxt: Vector2i = curr + dir
			if not state.in_bounds(nxt) or visited.has(nxt):
				continue
			var t: TileModel = state.get_tile(nxt)
			var is_link := t.has_road or (t.is_city and t.owner_id == player_id) or (t.building == GameTypes.BuildingType.PORT and _owns_tile_territory(state, t, player_id))
			if is_link:
				visited[nxt] = true
				queue.append(nxt)
				if t.is_city and not t.is_capital and t.owner_id == player_id and not t.connected_to_capital:
					t.connected_to_capital = true
					_add_population_to_city(state, t, 1)
					_add_population_to_city(state, capital, 1)
					newly_connected += 1
	return newly_connected

static func _add_population_to_city(state: GameState, city: TileModel, amount: int) -> bool:
	city.population += amount
	var leveled := false
	while city.population >= city.get_pop_needed():
		city.population -= city.get_pop_needed()
		city.city_level += 1
		leveled = true
		var owner := state.players[city.owner_id]
		if owner.is_ai:
			var choices := get_level_up_choices(city.city_level)
			apply_city_perk(state, city.pos, choices[0])
		else:
			state.pending_level_ups.append({"pos": city.pos, "level": city.city_level})
	return leveled

static func get_level_up_choices(new_level: int) -> Array[int]:
	match new_level:
		2:
			return [GameTypes.CityPerk.WORKSHOP, GameTypes.CityPerk.EXPLORER]
		3:
			return [GameTypes.CityPerk.CITY_WALL, GameTypes.CityPerk.RESOURCES_5]
		4:
			return [GameTypes.CityPerk.BORDER_GROWTH, GameTypes.CityPerk.POP_GROWTH]
		6:
			return [GameTypes.CityPerk.GRAND_BORDER, GameTypes.CityPerk.METROPOLIS_POP]
		_:
			return [GameTypes.CityPerk.GIANT, GameTypes.CityPerk.PARK]

static func get_perk_label(perk: int) -> String:
	match perk:
		GameTypes.CityPerk.WORKSHOP:
			return "Workshop (+1★/turn)"
		GameTypes.CityPerk.EXPLORER:
			return "Explorer (Reveal 3-tile radius)"
		GameTypes.CityPerk.CITY_WALL:
			return "City Wall (4x Defense)"
		GameTypes.CityPerk.RESOURCES_5:
			return "Resources (+5★ now)"
		GameTypes.CityPerk.BORDER_GROWTH:
			return "Border Growth (5x5 Territory)"
		GameTypes.CityPerk.POP_GROWTH:
			return "Population (+3 Pop)"
		GameTypes.CityPerk.PARK:
			return "Park (+1★/turn, +250 pts)"
		GameTypes.CityPerk.GIANT:
			return "Super Unit (Spawn Giant)"
		GameTypes.CityPerk.GRAND_BORDER:
			return "Grand Borders (7x7 Territory)"
		GameTypes.CityPerk.METROPOLIS_POP:
			return "Metropolis (+4 Pop)"
		_:
			return "Perk"

static func apply_city_perk(state: GameState, city_pos: Vector2i, perk: int) -> String:
	var city: TileModel = state.get_tile(city_pos)
	if city == null or not city.is_city:
		return ""

	for i: int in range(state.pending_level_ups.size()):
		if state.pending_level_ups[i]["pos"] == city_pos:
			state.pending_level_ups.remove_at(i)
			break
	match perk:
		GameTypes.CityPerk.WORKSHOP:
			city.bonus_income += 1
			return "%s built a Workshop (+1★/turn)!" % city.city_name
		GameTypes.CityPerk.EXPLORER:
			reveal_around(state, city.owner_id, city_pos, 3)
			return "%s sent out an Explorer!" % city.city_name
		GameTypes.CityPerk.CITY_WALL:
			city.has_wall = true
			return "%s built a City Wall!" % city.city_name
		GameTypes.CityPerk.RESOURCES_5:
			state.players[city.owner_id].stars += 5
			return "%s gathered +5★!" % city.city_name
		GameTypes.CityPerk.BORDER_GROWTH:
			city.border_radius = 2
			_claim_territory(state, city_pos, 2)
			reveal_around(state, city.owner_id, city_pos, 2)
			return "%s expanded borders to 5x5!" % city.city_name
		GameTypes.CityPerk.POP_GROWTH:
			_add_population_to_city(state, city, 3)
			return "%s gained +3 Population!" % city.city_name
		GameTypes.CityPerk.PARK:
			city.bonus_income += 1
			city.parks += 1
			return "%s built a Park (+1★/turn, +300 pts)!" % city.city_name
		GameTypes.CityPerk.GIANT:
			_spawn_giant_at_city(state, city_pos, city.owner_id)
			return "%s summoned a Giant!" % city.city_name
		GameTypes.CityPerk.GRAND_BORDER:
			city.border_radius = 3
			_claim_territory(state, city_pos, 3)
			reveal_around(state, city.owner_id, city_pos, 3)
			return "%s expanded borders to 7x7!" % city.city_name
		GameTypes.CityPerk.METROPOLIS_POP:
			_add_population_to_city(state, city, 4)
			return "%s gained +4 Metropolis Population!" % city.city_name
	return ""

static func _spawn_giant_at_city(state: GameState, city_pos: Vector2i, owner_id: int) -> void:
	var existing: UnitModel = state.get_unit_at(city_pos)
	if existing != null:
		var pushed := false
		for dir: Vector2i in DIRECTIONS:
			var adj: Vector2i = city_pos + dir
			if state.in_bounds(adj) and can_unit_enter_tile(state, owner_id, state.get_tile(adj)) and state.get_unit_at(adj) == null:
				state.units.erase(city_pos)
				existing.pos = adj
				state.units[adj] = existing
				pushed = true
				break
		if not pushed:
			state.units.erase(city_pos)
	_spawn_unit(state, GameTypes.UnitType.GIANT, owner_id, city_pos)

static func end_turn(state: GameState) -> Array[String]:
	var events: Array[String] = []
	if state.winner_id != -1:
		return events
	var prev_player := state.get_current_player()
	# Auto-recover damaged units that rested (neither moved nor attacked) this turn
	for unit: UnitModel in state.units.values():
		if unit.owner_id == prev_player.id and can_heal(state, unit):
			heal_unit(state, unit)
	if prev_player.attacked_this_turn:
		prev_player.peaceful_turns = 0
	else:
		prev_player.peaceful_turns += 1
	prev_player.attacked_this_turn = false
	check_monuments(state, prev_player.id)

	_sync_player_alive_states(state)
	var prev_idx := state.current_player_id
	for _step: int in range(state.players.size()):
		state.current_player_id = (state.current_player_id + 1) % state.players.size()
		if state.current_player_id == 0:
			state.turn += 1
			record_turn_snapshot(state)
			if GameTypes.SEASONS_ENABLED:
				var mod_t := state.turn % 10
				if mod_t == 5:
					state.season = GameTypes.Season.HARVEST_MOON
					events.append("Harvest Moon! (+1★/city & +1 Pop on harvests)")
				elif mod_t == 0:
					state.season = GameTypes.Season.STORM
					events.append("Storm! (-1 Ranged distance, +1★ Whales)")
				else:
					state.season = GameTypes.Season.CLEAR
			else:
				state.season = GameTypes.Season.CLEAR
		var cand := state.players[state.current_player_id]
		if (cand.is_alive and (get_city_count(state, cand.id) > 0 or get_unit_count(state, cand.id) > 0)) or state.current_player_id == prev_idx:
			break

	var active_player := state.get_current_player()

	# Resolve siege captures for units that survived on a neutral/enemy city
	var unit_snapshot: Array = state.units.values().duplicate()
	for unit_var in unit_snapshot:
		var unit: UnitModel = unit_var
		if state.get_unit_at(unit.pos) != unit:
			continue
		if unit.owner_id == active_player.id:
			var tile: TileModel = state.get_tile(unit.pos)
			if tile.is_city and tile.owner_id != active_player.id:
				var was_capital := tile.is_capital
				var old_owner := tile.owner_id
				tile.owner_id = active_player.id
				tile.has_wall = false
				tile.connected_to_capital = false
				for hu: UnitModel in state.units.values():
					if hu.home_city_pos == tile.pos:
						hu.home_city_pos = Vector2i(-1, -1)
				if active_player.tribe_id == GameTypes.TribeId.AZURE:
					active_player.stars += 2
				active_player.cities_captured += 1
				_claim_territory(state, tile.pos, tile.border_radius)
				reveal_around(state, active_player.id, tile.pos, tile.border_radius)
				_update_road_connections(state, active_player.id)
				var eliminated_owner := false
				if was_capital and old_owner != -1 and get_player_capital(state, old_owner) == null:
					_eliminate_player(state, old_owner)
					eliminated_owner = true
				if state.mode == GameTypes.GameMode.MIGHT and was_capital and old_owner != -1 and _check_might_victory(state, active_player.id):
					state.winner_id = active_player.id
					events.append("%s captured all capitals and won!" % active_player.name)
				elif state.mode == GameTypes.GameMode.DOMINATION and _check_domination_victory(state):
					events.append("%s conquered the map and won!" % active_player.name)
				elif eliminated_owner:
					var any_human_exists := false
					var any_human_alive := false
					for p: PlayerState in state.players:
						if not p.is_ai:
							any_human_exists = true
							if p.is_alive:
								any_human_alive = true
					if any_human_exists and not any_human_alive and state.winner_id == -1:
						state.winner_id = active_player.id
						events.append("%s captured %s — %s eliminated! %s wins!" % [active_player.name, tile.city_name, state.players[old_owner].name, active_player.name])
					else:
						var elim_msg := "%s captured %s — %s eliminated!" % [active_player.name, tile.city_name, state.players[old_owner].name]
						events.append(elim_msg)
						state.pending_notices.append(elim_msg)
				else:
					events.append("%s captured %s!" % [active_player.name, tile.city_name])
	_sync_player_alive_states(state)

	if state.mode == GameTypes.GameMode.PERFECTION and state.turn > state.max_turns and state.winner_id == -1:
		var best_pid := 0
		var best_score := -1
		for p in state.players:
			var sc := get_player_score(state, p.id)
			if sc > best_score:
				best_score = sc
				best_pid = p.id
		state.winner_id = best_pid
		events.append("Turn %d reached! %s wins Perfection (%d pts)!" % [state.max_turns, state.players[best_pid].name, best_score])

	var income := state.get_player_income(active_player.id)
	if active_player.is_ai and state.difficulty == GameTypes.Difficulty.BRUTAL:
		income += 5
	elif active_player.is_ai and state.difficulty == GameTypes.Difficulty.HARD:
		income += 3
	elif active_player.is_ai and state.difficulty == GameTypes.Difficulty.EASY:
		income = maxi(1, income - 1)
	active_player.stars += income

	for unit: UnitModel in state.units.values():
		if unit.owner_id == active_player.id:
			unit.reset_turn_flags()

	# Grow Temples owned by active_player every 2 turns (max level 5)
	for tile: TileModel in state.tiles.values():
		if tile.building == GameTypes.BuildingType.TEMPLE and _owns_tile_territory(state, tile, active_player.id):
			if tile.temple_level < 5:
				tile.temple_turns += 1
				if tile.temple_turns >= 2:
					tile.temple_turns = 0
					tile.temple_level += 1
	if state.winner_id != -1:
		record_turn_snapshot(state)
	return events

static func record_turn_snapshot(state: GameState) -> void:
	if state == null:
		return
	var scores := {}
	var incomes := {}
	for p: PlayerState in state.players:
		scores[p.id] = get_player_score(state, p.id)
		incomes[p.id] = state.get_player_income(p.id)
	var snap := {
		"turn": state.turn,
		"scores": scores,
		"incomes": incomes,
	}
	if not state.score_history.is_empty() and int(state.score_history[-1].get("turn", -1)) == state.turn:
		state.score_history[-1] = snap
	else:
		state.score_history.append(snap)

static func calculate_match_rating(state: GameState, player_id: int) -> Dictionary:
	if state == null or player_id < 0 or player_id >= state.players.size():
		return {"won": false, "raw_score": 0, "final_score": 0, "diff_mult": 1.0, "speed_pct": 0, "battle_pct": 0, "score_pct": 0, "rating_pct": 0, "stars": 0}
	var p := state.players[player_id]
	var won := state.winner_id == player_id
	var raw_score := get_player_score(state, player_id)
	var diff_mult := 1.0
	match state.difficulty:
		GameTypes.Difficulty.EASY:
			diff_mult = 0.85
		GameTypes.Difficulty.NORMAL:
			diff_mult = 1.0
		GameTypes.Difficulty.HARD:
			diff_mult = 1.15
		GameTypes.Difficulty.BRUTAL:
			diff_mult = 1.30
	diff_mult += float(maxi(0, state.players.size() - 2)) * 0.05
	var final_score := roundi(float(raw_score) * diff_mult)

	var speed_pct := 100
	if state.mode == GameTypes.GameMode.PERFECTION:
		speed_pct = 100 if won else clampi(roundi(float(state.turn) / float(maxi(1, state.max_turns)) * 100.0), 15, 95)
	else:
		var par_turns := 14 + maxi(0, state.players.size() - 2) * 3
		speed_pct = clampi(100 - maxi(0, state.turn - par_turns) * 3, 40, 100) if won else 25

	var battle_pct := clampi(roundi(float(p.total_kills + 1) / float(p.total_kills + p.units_lost + 1) * 100.0), 15, 100)
	var score_target := 3600.0 if state.mode == GameTypes.GameMode.PERFECTION else 1800.0
	var score_pct := clampi(roundi(float(final_score) / score_target * 100.0), 15, 100)
	var rating_pct := clampi(roundi(0.35 * float(speed_pct) + 0.35 * float(battle_pct) + 0.30 * float(score_pct)), 0, 100)

	var stars := 0
	if won:
		stars = 3 if rating_pct >= 92 else (2 if rating_pct >= 72 else 1)
	elif state.mode == GameTypes.GameMode.PERFECTION and rating_pct >= 75:
		stars = 1

	return {
		"won": won,
		"raw_score": raw_score,
		"final_score": final_score,
		"diff_mult": diff_mult,
		"speed_pct": speed_pct,
		"battle_pct": battle_pct,
		"score_pct": score_pct,
		"rating_pct": rating_pct,
		"stars": stars,
	}

static func _check_might_victory(state: GameState, capturer_id: int) -> bool:
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.is_capital and tile.owner_id != capturer_id:
			return false
	return true

static func _check_domination_victory(state: GameState) -> bool:
	var alive_ids: Array[int] = []
	for p in state.players:
		if get_city_count(state, p.id) > 0 or get_unit_count(state, p.id) > 0:
			alive_ids.append(p.id)
	if alive_ids.size() == 1:
		state.winner_id = alive_ids[0]
		return true
	return false

static func get_player_score(state: GameState, player_id: int) -> int:
	var score := 0
	for tile: TileModel in state.tiles.values():
		if _owns_tile_territory(state, tile, player_id):
			score += 20
		if tile.is_city and tile.owner_id == player_id:
			var tall_bonus := (tile.city_level - 3) * 100 if tile.city_level >= 4 else 0
			score += 100 + tile.city_level * 50 + tile.population * 10 + tile.parks * 300 + tall_bonus
		elif tile.building == GameTypes.BuildingType.TEMPLE and _owns_tile_territory(state, tile, player_id):
			score += 100 + tile.temple_level * 100
		elif tile.building == GameTypes.BuildingType.MONUMENT and _owns_tile_territory(state, tile, player_id):
			score += 400
	var player := state.players[player_id]
	score += player.explored_tiles.size() * 5
	for tech_id: int in player.unlocked_techs.keys():
		if player.unlocked_techs[tech_id]:
			score += GameTypes.TECH_INFO[tech_id]["tier"] * 100
	for unit: UnitModel in state.units.values():
		if unit.owner_id == player_id:
			var u_cost: int = int(GameTypes.UNIT_STATS[unit.unit_type]["cost"])
			score += u_cost * 5 + unit.kills * 15
	return score

static func reveal_around(state: GameState, player_id: int, center: Vector2i, radius: int = 1) -> void:
	if player_id < 0 or player_id >= state.players.size():
		return
	var player := state.players[player_id]
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var pos := Vector2i(center.x + dx, center.y + dy)
			if state.in_bounds(pos):
				player.explored_tiles[pos] = true
				var u: UnitModel = state.get_unit_at(pos)
				var other_pid: int = -1
				if u != null and u.owner_id != player_id:
					other_pid = u.owner_id
				else:
					var t: TileModel = state.get_tile(pos)
					if t != null and t.is_city and t.owner_id != -1 and t.owner_id != player_id:
						other_pid = t.owner_id
				if other_pid != -1 and other_pid < state.players.size() and not player.has_met(other_pid):
					var other := state.players[other_pid]
					if other.is_alive:
						player.met_players[other_pid] = true
						other.met_players[player_id] = true
						player.stars += 3
						if player_id == 0:
							state.pending_notices.append("First Contact with %s! (+3★)" % other.name)

static func update_vision_for_player(state: GameState, player_id: int) -> void:
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.owner_id == player_id:
			reveal_around(state, player_id, tile.pos, tile.border_radius)
		elif tile.wonder == GameTypes.WonderType.ANCIENT_LIGHTHOUSE and tile.territory_city_pos != Vector2i(-1, -1):
			var oc: TileModel = state.get_tile(tile.territory_city_pos)
			if oc != null and oc.owner_id == player_id:
				reveal_around(state, player_id, tile.pos, 3)
	for unit: UnitModel in state.units.values():
		if unit.owner_id == player_id:
			reveal_around(state, player_id, unit.pos, 1)

static func _fog_blocks_tile(state: GameState, player_id: int, pos: Vector2i) -> bool:
	if player_id < 0 or player_id >= state.players.size():
		return false
	var exp_map: Dictionary = state.players[player_id].explored_tiles
	if exp_map.is_empty():
		return false
	return not bool(exp_map.get(pos, false))

static func is_tile_explored(state: GameState, player_id: int, pos: Vector2i) -> bool:
	if player_id < 0 or player_id >= state.players.size():
		return false
	return state.players[player_id].explored_tiles.get(pos, false)
