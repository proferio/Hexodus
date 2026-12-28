class_name PlayerState
extends RefCounted

var id: int
var name: String
var color: Color
var stars: int = 5
var is_alive: bool = true
var is_ai: bool = false
var ai_doctrine: int = GameTypes.AIDoctrine.RUSH
var tribe_id: int = GameTypes.TribeId.AZURE
var explored_tiles: Dictionary = {} # Vector2i -> bool
var unlocked_techs: Dictionary = {} # TechId -> bool
var unlocked_monuments: Dictionary = {} # MonumentId -> bool
var placed_monuments: Dictionary = {} # MonumentId -> bool
var total_kills: int = 0
var units_lost: int = 0
var cities_captured: int = 0
var peaceful_turns: int = 0
var attacked_this_turn: bool = false
var met_players: Dictionary = {} # other_player_id -> bool
var peace_treaties: Dictionary = {} # other_player_id -> bool
var embassies: Dictionary = {} # other_player_id -> bool

func _init(p_id: int, p_name: String, p_color: Color, p_stars: int = 5, p_is_ai: bool = false) -> void:
	id = p_id
	name = p_name
	color = p_color
	stars = p_stars
	is_ai = p_is_ai

func has_tech(tech_id: int) -> bool:
	if tech_id == -1:
		return true
	return unlocked_techs.get(tech_id, false)

func has_met(other_id: int) -> bool:
	return met_players.get(other_id, false)

func is_at_peace_with(other_id: int) -> bool:
	return peace_treaties.get(other_id, false)

func has_embassy_with(other_id: int) -> bool:
	return embassies.get(other_id, false)
