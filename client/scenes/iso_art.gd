class_name IsoArtAtlas
extends RefCounted

var textures: Dictionary = {}
var _terrain_id_to_key: Dictionary = {}
var _resource_id_to_key: Dictionary = {}
var _unit_id_to_key: Dictionary = {}

func _init() -> void:
	textures.merge(IsoArtTerrain.build_all(), true)
	textures.merge(IsoArtBuildings.build_all(), true)
	textures.merge(IsoArtUnits.build_all(), true)
	if textures.has("city_1") and not textures.has("city"):
		textures["city"] = textures["city_1"]

	_terrain_id_to_key = {
		GameTypes.Terrain.GRASS: "grass",
		GameTypes.Terrain.FOREST: "forest",
		GameTypes.Terrain.MOUNTAIN: "mountain",
		GameTypes.Terrain.WATER: "water",
	}
	_resource_id_to_key = {
		GameTypes.ResourceType.FRUIT: "fruit",
		GameTypes.ResourceType.ANIMAL: "animal",
		GameTypes.ResourceType.ORE: "ore",
		GameTypes.ResourceType.FISH: "fish",
		GameTypes.ResourceType.CROPS: "crops",
		GameTypes.ResourceType.WHALE: "whale",
	}
	_unit_id_to_key = {
		GameTypes.UnitType.WARRIOR: "warrior",
		GameTypes.UnitType.RIDER: "rider",
		GameTypes.UnitType.ARCHER: "archer",
		GameTypes.UnitType.DEFENDER: "defender",
		GameTypes.UnitType.SWORDSMAN: "swordsman",
		GameTypes.UnitType.KNIGHT: "knight",
		GameTypes.UnitType.CATAPULT: "catapult",
		GameTypes.UnitType.MIND_BENDER: "mind_bender",
		GameTypes.UnitType.GIANT: "giant",
		GameTypes.UnitType.CLOAK: "cloak",
		GameTypes.UnitType.DAGGER: "dagger",
		GameTypes.UnitType.AIRSHIP: "airship",
	}

func get_terrain(terrain_id: int) -> Texture2D:
	return textures.get(_terrain_id_to_key.get(terrain_id, "grass"), null)

func get_terrain_variant(terrain_id: int, pos: Vector2i) -> Texture2D:
	var base: String = _terrain_id_to_key.get(terrain_id, "grass")
	var v: int = absi(pos.x * 73 + pos.y * 137) % 3
	return textures.get("%s_%d" % [base, v], textures.get(base, null))

func get_fog_variant(pos: Vector2i) -> Texture2D:
	var v: int = absi(pos.x * 31 + pos.y * 97) % 2
	return textures.get("fog_%d" % v, textures.get("fog", null))

func get_resource(res_id: int) -> Texture2D:
	return textures.get(_resource_id_to_key.get(res_id, ""), null)

func get_unit(unit_type: int, on_water: bool = false) -> Texture2D:
	if on_water:
		return textures.get("boat", null)
	return textures.get(_unit_id_to_key.get(unit_type, "warrior"), null)

func get_unit_colored(unit_key: String, tribe_color: Color, dimmed: bool = false) -> Texture2D:
	return IsoArtUnits.get_tinted(unit_key, tribe_color, dimmed)

func get_unit_key(unit_type: int) -> String:
	return _unit_id_to_key.get(unit_type, "warrior")

func get_named(key: String) -> Texture2D:
	return textures.get(key, null)
