class_name TileModel
extends RefCounted

var pos: Vector2i
var terrain: int = GameTypes.Terrain.GRASS
var resource: int = GameTypes.ResourceType.NONE
var building: int = GameTypes.BuildingType.NONE
var has_road: bool = false
var connected_to_capital: bool = false
var owner_id: int = -1 # -1 = neutral (for cities)
var territory_city_pos: Vector2i = Vector2i(-1, -1)

var is_city: bool = false
var is_capital: bool = false
var has_ruins: bool = false
var city_level: int = 1
var city_name: String = ""
var population: int = 0
var border_radius: int = 1
var has_wall: bool = false
var bonus_income: int = 0
var parks: int = 0
var temple_level: int = 0
var temple_turns: int = 0
var monument_id: int = -1
var wonder: int = GameTypes.WonderType.NONE

func _init(p_pos: Vector2i, p_terrain: int = GameTypes.Terrain.GRASS) -> void:
	pos = p_pos
	terrain = p_terrain

func is_passable() -> bool:
	return terrain != GameTypes.Terrain.WATER

func get_pop_needed() -> int:
	return city_level + 1
