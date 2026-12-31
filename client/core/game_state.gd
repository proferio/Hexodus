class_name GameState
extends RefCounted

var width: int
var height: int
var mode: int = GameTypes.GameMode.MIGHT
var difficulty: int = GameTypes.Difficulty.NORMAL
var map_type: int = GameTypes.MapType.CONTINENTS
var map_model: int = 0
var player_tribe: int = GameTypes.TribeId.AZURE
var season: int = GameTypes.Season.CLEAR
var max_turns: int = 30
var turn: int = 1
var current_player_id: int = 0
var winner_id: int = -1

var tiles: Dictionary = {} # Vector2i -> TileModel
var units: Dictionary = {} # Vector2i -> UnitModel
var players: Array[PlayerState] = []
var next_unit_id: int = 1
var pending_level_ups: Array[Dictionary] = []
var pending_notices: Array[String] = []
var score_history: Array[Dictionary] = [] # [{"turn": int, "scores": {pid: int}, "incomes": {pid: int}}]
var challenge_week: String = ""
var challenge_day: String = ""
var challenge_title: String = ""

func _init(p_width: int = 20, p_height: int = 20) -> void:
	width = p_width
	height = p_height

func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < width and pos.y >= 0 and pos.y < height

func get_tile(pos: Vector2i) -> TileModel:
	return tiles.get(pos, null)

func get_unit_at(pos: Vector2i) -> UnitModel:
	return units.get(pos, null)

func get_current_player() -> PlayerState:
	return players[current_player_id]

func get_player_income(player_id: int) -> int:
	var income := 0
	for tile: TileModel in tiles.values():
		if tile.is_city and tile.owner_id == player_id:
			var occupant := get_unit_at(tile.pos)
			if occupant != null and occupant.owner_id != player_id:
				continue # City under siege yields 0 stars
			var prosperity := 2 if tile.city_level >= 7 else (1 if tile.city_level >= 5 else 0)
			income += tile.city_level + (1 if tile.is_capital else 0) + tile.bonus_income + prosperity
			if not tile.is_capital and tile.connected_to_capital:
				income += 1
			if GameTypes.SEASONS_ENABLED and season == GameTypes.Season.HARVEST_MOON:
				income += 1
		elif tile.building == GameTypes.BuildingType.MARKET and tile.territory_city_pos != Vector2i(-1, -1):
			var owner_city: TileModel = get_tile(tile.territory_city_pos)
			if owner_city != null and owner_city.owner_id == player_id:
				var m_occ := get_unit_at(owner_city.pos)
				if m_occ == null or m_occ.owner_id == player_id:
					income += GameEngine.get_market_bonus(self, tile.pos)
		elif tile.building == GameTypes.BuildingType.FORGE and tile.territory_city_pos != Vector2i(-1, -1):
			if player_id >= 0 and player_id < players.size() and players[player_id].tribe_id == GameTypes.TribeId.KRAG:
				var f_city: TileModel = get_tile(tile.territory_city_pos)
				if f_city != null and f_city.owner_id == player_id:
					var f_occ := get_unit_at(f_city.pos)
					if f_occ == null or f_occ.owner_id == player_id:
						income += 1
		if tile.wonder != GameTypes.WonderType.NONE and tile.territory_city_pos != Vector2i(-1, -1):
			var w_city: TileModel = get_tile(tile.territory_city_pos)
			if w_city != null and w_city.owner_id == player_id:
				var w_occ := get_unit_at(w_city.pos)
				if w_occ == null or w_occ.owner_id == player_id:
					var w_info: Dictionary = GameTypes.WONDER_INFO.get(tile.wonder, {})
					income += int(w_info.get("income", 2))
	if player_id >= 0 and player_id < players.size():
		var ps := players[player_id]
		if ps.has_tech(GameTypes.TechId.PHILOSOPHY):
			for other_id: int in ps.peace_treaties.keys():
				if ps.peace_treaties[other_id] and other_id >= 0 and other_id < players.size() and players[other_id].is_alive:
					income += 1
		var my_cap := GameEngine.get_player_capital(self, player_id)
		for other_id: int in ps.embassies.keys():
			if ps.embassies[other_id] and other_id >= 0 and other_id < players.size() and players[other_id].is_alive:
				if GameEngine.get_player_capital(self, other_id) != null:
					income += 2
		if my_cap != null:
			for other_p: PlayerState in players:
				if other_p.id != player_id and other_p.is_alive and other_p.has_embassy_with(player_id):
					income += 2
	return income
