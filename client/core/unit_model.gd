class_name UnitModel
extends RefCounted

var id: int
var unit_type: int
var owner_id: int
var pos: Vector2i
var hp: int
var max_hp: int
var attack: int
var defense: int
var movement: int
var attack_range: int
var dash: bool = false
var escape: bool = false
var persist: bool = false
var has_moved: bool = false
var has_attacked: bool = false
var attacks_this_turn: int = 0
var kills: int = 0
var is_veteran: bool = false
var is_hidden: bool = false
var ship_type: int = GameTypes.ShipType.NONE
var home_city_pos: Vector2i = Vector2i(-1, -1)
var auto_explore: bool = false

func _init(p_id: int, p_type: int, p_owner: int, p_pos: Vector2i) -> void:
	id = p_id
	owner_id = p_owner
	pos = p_pos
	apply_unit_type(p_type, false)

## Applies stats for `new_type`, preserving veteran max-HP bonus and scaling current HP when requested.
func apply_unit_type(new_type: int, preserve_hp_ratio: bool = false) -> void:
	var old_max_hp: int = max_hp
	unit_type = new_type
	var stats: Dictionary = GameTypes.UNIT_STATS[new_type]
	var base_max_hp: int = stats["max_hp"]
	max_hp = base_max_hp + (5 if is_veteran else 0)
	if preserve_hp_ratio and old_max_hp > 0:
		hp = clampi(int(round(float(hp) * float(max_hp) / float(old_max_hp))), 1, max_hp)
	else:
		hp = max_hp
	attack = stats["attack"]
	defense = stats["defense"]
	movement = stats["movement"]
	attack_range = stats["range"]
	dash = stats["dash"]
	escape = stats["escape"]
	persist = stats["persist"]

func get_display_name() -> String:
	return GameTypes.UNIT_STATS[unit_type]["name"]

func reset_turn_flags() -> void:
	has_moved = false
	has_attacked = false
	attacks_this_turn = 0

func can_promote() -> bool:
	return not is_veteran and unit_type != GameTypes.UnitType.GIANT and kills >= 3

func promote() -> void:
	if not can_promote():
		return
	is_veteran = true
	max_hp += 5
	hp = max_hp
