class_name GameTypes
extends RefCounted

enum Terrain {
	GRASS,
	FOREST,
	MOUNTAIN,
	WATER,
}

const TERRAIN_NAMES := {
	Terrain.GRASS: "Plains",
	Terrain.FOREST: "Forest",
	Terrain.MOUNTAIN: "Mountain",
	Terrain.WATER: "Water",
}

enum GameMode {
	MIGHT,
	DOMINATION,
	PERFECTION,
}

enum Difficulty {
	EASY,
	NORMAL,
	HARD,
	BRUTAL,
}

enum AIDoctrine {
	RUSH,
	BOOM,
	SIEGE,
	NAVAL,
}

enum MapType {
	CONTINENTS,
	ARCHIPELAGO,
	DRYLANDS,
	WATER_WORLD,
}

enum TribeId {
	AZURE,
	NORD,
	DUNE,
	KRAG,
	TIDE,
}

const SEASONS_ENABLED := false

enum Season {
	CLEAR,
	HARVEST_MOON,
	STORM,
}

enum ResourceType {
	NONE,
	FRUIT,
	ANIMAL,
	ORE,
	FISH,
	CROPS,
	WHALE,
}

const RESOURCE_NAMES := {
	ResourceType.NONE: "",
	ResourceType.FRUIT: "Fruit",
	ResourceType.ANIMAL: "Game",
	ResourceType.ORE: "Ore",
	ResourceType.FISH: "Fish",
	ResourceType.CROPS: "Crops",
	ResourceType.WHALE: "Whale",
}

enum BuildingType {
	NONE,
	LUMBER_HUT,
	FARM,
	MINE,
	PORT,
	SAWMILL,
	WINDMILL,
	FORGE,
	MARKET,
	TEMPLE,
	BRIDGE,
	MONUMENT,
}

enum WonderType {
	NONE,
	ANCIENT_LIGHTHOUSE,
	OBSIDIAN_VOLCANO,
	SACRED_OASIS,
}

const WONDER_INFO := {
	WonderType.ANCIENT_LIGHTHOUSE: {
		"name": "Ancient Lighthouse",
		"short": "+2★/t · +3 Vision",
		"color": Color(0.32, 0.92, 1.0),
		"income": 2,
	},
	WonderType.OBSIDIAN_VOLCANO: {
		"name": "Obsidian Volcano",
		"short": "+2★/t · +1 Adj Atk",
		"color": Color(1.0, 0.42, 0.24),
		"income": 2,
	},
	WonderType.SACRED_OASIS: {
		"name": "Sacred Oasis",
		"short": "+2★/t · +2 Adj Heal",
		"color": Color(0.36, 0.96, 0.56),
		"income": 2,
	},
}

const BUILDING_NAMES := {
	BuildingType.NONE: "",
	BuildingType.LUMBER_HUT: "Lumber Hut",
	BuildingType.FARM: "Farm",
	BuildingType.MINE: "Mine",
	BuildingType.PORT: "Port",
	BuildingType.SAWMILL: "Sawmill",
	BuildingType.WINDMILL: "Windmill",
	BuildingType.FORGE: "Forge",
	BuildingType.MARKET: "Market",
	BuildingType.TEMPLE: "Temple",
	BuildingType.BRIDGE: "Bridge",
	BuildingType.MONUMENT: "Monument",
}

enum MonumentId {
	PARK_OF_FORTUNE,
	GATE_OF_POWER,
	ALTAR_OF_PEACE,
	TOWER_OF_WISDOM,
	EYE_OF_GOD,
	EMPERORS_TOMB,
	GRAND_BAZAAR,
}

enum TechId {
	ORGANIZATION,
	HUNTING,
	RIDING,
	CLIMBING,
	FISHING,
	ARCHERY,
	MINING,
	SHIELDS,
	FORESTRY,
	FARMING,
	ROADS,
	SAILING,
	SMITHERY,
	CHIVALRY,
	MATHEMATICS,
	CONSTRUCTION,
	TRADE,
	NAVIGATION,
	PHILOSOPHY,
	SPIRITUALISM,
	AERONAUTICS,
}

enum UnitType {
	WARRIOR,
	RIDER,
	ARCHER,
	DEFENDER,
	SWORDSMAN,
	KNIGHT,
	CATAPULT,
	MIND_BENDER,
	GIANT,
	CLOAK,
	DAGGER,
	AIRSHIP,
}

enum ShipType {
	NONE,
	RAFT,
	SCOUT,
	SUBMARINE,
	BOMBER,
}

const SHIP_INFO := {
	ShipType.RAFT: {"name": "Raft", "cost": 0, "tech": -1, "attack": 0, "defense": 1, "movement": 2, "range": 1, "dash": false, "splash": false, "static": true, "scout": false},
	ShipType.SCOUT: {"name": "Scout", "cost": 5, "tech": TechId.SAILING, "attack": 2, "defense": 2, "movement": 3, "range": 2, "dash": true, "splash": false, "static": false, "scout": true},
	ShipType.SUBMARINE: {"name": "Submarine", "cost": 5, "tech": TechId.SAILING, "attack": 3, "defense": 3, "movement": 3, "range": 1, "dash": true, "splash": false, "static": false, "scout": false},
	ShipType.BOMBER: {"name": "Bomber", "cost": 12, "tech": TechId.NAVIGATION, "attack": 4, "defense": 2, "movement": 2, "range": 3, "dash": false, "splash": true, "static": true, "scout": false},
}

enum CityPerk {
	WORKSHOP,
	EXPLORER,
	CITY_WALL,
	RESOURCES_5,
	BORDER_GROWTH,
	POP_GROWTH,
	PARK,
	GIANT,
	GRAND_BORDER,
	METROPOLIS_POP,
}

const TECH_INFO := {
	TechId.ORGANIZATION: {"name": "Organization", "tier": 1, "prereq": -1, "desc": "Harvest Fruit (+1 Pop)"},
	TechId.HUNTING: {"name": "Hunting", "tier": 1, "prereq": -1, "desc": "Hunt Deer in Forests (+1 Pop)"},
	TechId.RIDING: {"name": "Riding", "tier": 1, "prereq": -1, "desc": "Unlock Rider (Fast, Escape)"},
	TechId.CLIMBING: {"name": "Climbing", "tier": 1, "prereq": -1, "desc": "Move onto Mountains"},
	TechId.FISHING: {"name": "Fishing", "tier": 1, "prereq": -1, "desc": "Catch Fish in Water (+1 Pop)"},
	TechId.SHIELDS: {"name": "Shields", "tier": 2, "prereq": TechId.ORGANIZATION, "desc": "Unlock Defender (High Def)"},
	TechId.FARMING: {"name": "Farming", "tier": 2, "prereq": TechId.ORGANIZATION, "desc": "Build Farm on Crops (+2 Pop)"},
	TechId.ARCHERY: {"name": "Archery", "tier": 2, "prereq": TechId.HUNTING, "desc": "Unlock Archer (Range 2)"},
	TechId.FORESTRY: {"name": "Forestry", "tier": 2, "prereq": TechId.HUNTING, "desc": "Lumber Hut & Clear Forest"},
	TechId.ROADS: {"name": "Roads", "tier": 2, "prereq": TechId.RIDING, "desc": "Build Roads & Bridges (+1★/t per connected city)"},
	TechId.MINING: {"name": "Mining", "tier": 2, "prereq": TechId.CLIMBING, "desc": "Build Mine on Ore (+2 Pop)"},
	TechId.SAILING: {"name": "Sailing", "tier": 2, "prereq": TechId.FISHING, "desc": "Port, Whale, Scout & Submarine (5★)"},
	TechId.SMITHERY: {"name": "Smithery", "tier": 3, "prereq": TechId.MINING, "desc": "Swordsman & Forge (+2 Pop/Mine)"},
	TechId.CHIVALRY: {"name": "Chivalry", "tier": 3, "prereq": TechId.RIDING, "desc": "Unlock Knight (Persist)"},
	TechId.MATHEMATICS: {"name": "Mathematics", "tier": 3, "prereq": TechId.ARCHERY, "desc": "Catapult & Sawmill (+1 Pop/Hut)"},
	TechId.CONSTRUCTION: {"name": "Construction", "tier": 3, "prereq": TechId.FARMING, "desc": "Windmill, Burn Forest & Demolish"},
	TechId.TRADE: {"name": "Trade", "tier": 3, "prereq": TechId.ROADS, "desc": "Market (+2★/turn per Synergy)"},
	TechId.NAVIGATION: {"name": "Navigation", "tier": 3, "prereq": TechId.SAILING, "desc": "Bomber Ship Upgrade (12★, Splash)"},
	TechId.PHILOSOPHY: {"name": "Philosophy", "tier": 3, "prereq": TechId.SHIELDS, "desc": "Mind Bender, Cloak, Embassy & -20% Tech Cost"},
	TechId.SPIRITUALISM: {"name": "Spiritualism", "tier": 3, "prereq": TechId.FORESTRY, "desc": "Temple (15★) & Grow Forest (5★)"},
	TechId.AERONAUTICS: {"name": "Aeronautics", "tier": 3, "prereq": TechId.ARCHERY, "extra_cost": 4, "desc": "Airship (Flies, Range 2)"},
}

const RESOURCE_INFO := {
	ResourceType.FRUIT: {"name": "Fruit", "action": "Harvest Fruit", "cost": 2, "pop": 1, "tech": TechId.ORGANIZATION, "building": BuildingType.NONE},
	ResourceType.ANIMAL: {"name": "Deer", "action": "Hunt Deer", "cost": 2, "pop": 1, "tech": TechId.HUNTING, "building": BuildingType.NONE},
	ResourceType.FISH: {"name": "Fish", "action": "Catch Fish", "cost": 2, "pop": 1, "tech": TechId.FISHING, "building": BuildingType.NONE},
	ResourceType.CROPS: {"name": "Crops", "action": "Build Farm", "cost": 5, "pop": 2, "tech": TechId.FARMING, "building": BuildingType.FARM},
	ResourceType.ORE: {"name": "Metal Ore", "action": "Build Mine", "cost": 5, "pop": 2, "tech": TechId.MINING, "building": BuildingType.MINE},
	ResourceType.WHALE: {"name": "Whale", "action": "Hunt Whale", "cost": 0, "pop": 0, "stars_reward": 10, "tech": TechId.SAILING, "building": BuildingType.NONE},
}

const UNIT_STATS := {
	UnitType.WARRIOR: {
		"name": "Warrior", "cost": 2, "max_hp": 10, "attack": 2, "defense": 2,
		"movement": 1, "range": 1, "tech": -1, "dash": true, "escape": false, "persist": false,
	},
	UnitType.RIDER: {
		"name": "Rider", "cost": 3, "max_hp": 10, "attack": 2, "defense": 1,
		"movement": 2, "range": 1, "tech": TechId.RIDING, "dash": true, "escape": true, "persist": false,
	},
	UnitType.ARCHER: {
		"name": "Archer", "cost": 3, "max_hp": 10, "attack": 2, "defense": 1,
		"movement": 1, "range": 2, "tech": TechId.ARCHERY, "dash": true, "escape": false, "persist": false,
	},
	UnitType.DEFENDER: {
		"name": "Defender", "cost": 3, "max_hp": 15, "attack": 1, "defense": 3,
		"movement": 1, "range": 1, "tech": TechId.SHIELDS, "dash": false, "escape": false, "persist": false,
	},
	UnitType.SWORDSMAN: {
		"name": "Swordsman", "cost": 5, "max_hp": 15, "attack": 3, "defense": 3,
		"movement": 1, "range": 1, "tech": TechId.SMITHERY, "dash": true, "escape": false, "persist": false,
	},
	UnitType.KNIGHT: {
		"name": "Knight", "cost": 8, "max_hp": 10, "attack": 4, "defense": 1,
		"movement": 3, "range": 1, "tech": TechId.CHIVALRY, "dash": true, "escape": false, "persist": true,
	},
	UnitType.CATAPULT: {
		"name": "Catapult", "cost": 8, "max_hp": 10, "attack": 4, "defense": 0,
		"movement": 1, "range": 3, "tech": TechId.MATHEMATICS, "dash": false, "escape": false, "persist": false,
	},
	UnitType.MIND_BENDER: {
		"name": "Mind Bender", "cost": 5, "max_hp": 10, "attack": 0, "defense": 1,
		"movement": 1, "range": 1, "tech": TechId.PHILOSOPHY, "dash": false, "escape": false, "persist": false,
	},
	UnitType.GIANT: {
		"name": "Giant", "cost": 10, "max_hp": 40, "attack": 5, "defense": 4,
		"movement": 1, "range": 1, "tech": -1, "dash": false, "escape": false, "persist": false,
	},
	UnitType.CLOAK: {
		"name": "Cloak", "cost": 8, "max_hp": 5, "attack": 0, "defense": 1,
		"movement": 2, "range": 1, "tech": TechId.PHILOSOPHY, "dash": true, "escape": false, "persist": false,
	},
	UnitType.DAGGER: {
		"name": "Dagger", "cost": 2, "max_hp": 10, "attack": 2, "defense": 2,
		"movement": 1, "range": 1, "tech": -1, "dash": true, "escape": false, "persist": false,
	},
	UnitType.AIRSHIP: {
		"name": "Airship", "cost": 10, "max_hp": 12, "attack": 3, "defense": 1,
		"movement": 3, "range": 2, "tech": TechId.AERONAUTICS, "dash": true, "escape": false, "persist": false,
	},
}

const UNIT_UPGRADES := {
	UnitType.WARRIOR: [UnitType.DEFENDER, UnitType.SWORDSMAN],
	UnitType.RIDER: [UnitType.KNIGHT],
	UnitType.ARCHER: [UnitType.CATAPULT],
	UnitType.CATAPULT: [UnitType.AIRSHIP],
}

const TERRAIN_MOVE_COST := {
	Terrain.GRASS: 1,
	Terrain.FOREST: 1,
	Terrain.MOUNTAIN: 1,
	Terrain.WATER: 1,
}

const TERRAIN_DEFENSE_BONUS := {
	Terrain.GRASS: 1.0,
	Terrain.FOREST: 1.5,
	Terrain.MOUNTAIN: 1.5,
	Terrain.WATER: 1.0,
}

const PLAYER_COLORS := {
	0: Color(0.20, 0.55, 0.95),
	1: Color(0.90, 0.28, 0.28),
	2: Color(0.24, 0.76, 0.44),
	3: Color(0.95, 0.74, 0.20),
	4: Color(0.68, 0.42, 0.90),
	5: Color(0.16, 0.80, 0.84),
	6: Color(0.96, 0.50, 0.18),
	7: Color(0.92, 0.38, 0.68),
	8: Color(0.62, 0.84, 0.24),
	9: Color(0.70, 0.76, 0.86),
}

static func get_map_size_for_players(num_players: int, size_tier: int = 1) -> int:
	var base := 20
	if num_players <= 2:
		base = 20
	elif num_players <= 4:
		base = 24
	elif num_players <= 6:
		base = 28
	elif num_players <= 8:
		base = 32
	else:
		base = 36
	if size_tier <= 0:
		return maxi(14, base - 4)
	if size_tier >= 2:
		return base + 6
	return base

static func get_max_bots_for_map_size(map_size: int) -> int:
	if map_size <= 12:
		return 2
	if map_size <= 16:
		return 3
	if map_size <= 20:
		return 5
	if map_size <= 26:
		return 7
	return 8

static func get_min_map_size_for_bots(bot_count: int) -> int:
	if bot_count <= 2:
		return 12
	if bot_count <= 3:
		return 16
	if bot_count <= 5:
		return 20
	if bot_count <= 7:
		return 26
	return 32

const PLAYER_NAMES := {
	0: "Azure Tribe",
	1: "Crimson Bot",
}

const TRIBE_INFO := {
	TribeId.AZURE: {
		"name": "Azure", "color": Color(0.20, 0.55, 0.95),
		"tech": TechId.ORGANIZATION, "res": ResourceType.FRUIT, "capital": "Aurelia",
		"perk": "+2★ on City Capture & -1★ Tech cost",
	},
	TribeId.NORD: {
		"name": "Nord", "color": Color(0.28, 0.72, 0.45),
		"tech": TechId.HUNTING, "res": ResourceType.ANIMAL, "capital": "Frostholm",
		"perk": "+1★ Deer, +1 HP Recover & +15% Forest Def",
	},
	TribeId.DUNE: {
		"name": "Dune", "color": Color(0.92, 0.70, 0.22),
		"tech": TechId.RIDING, "res": ResourceType.CROPS, "capital": "Solis",
		"perk": "Riders/Knights +1 Grass Atk, 2★ Roads & +2★ Ruins",
	},
	TribeId.KRAG: {
		"name": "Krag", "color": Color(0.68, 0.45, 0.88),
		"tech": TechId.CLIMBING, "res": ResourceType.ORE, "capital": "Ironpeak",
		"perk": "Starts 6★, 4★ Mines, +1 Mtn Atk & +1★ Forges",
	},
	TribeId.TIDE: {
		"name": "Tide", "color": Color(0.18, 0.80, 0.82),
		"tech": TechId.FISHING, "res": ResourceType.FISH, "capital": "Coralis",
		"perk": "Ships +1 Move, 5★ Ports & +2 Water Recover",
	},
}

const MAP_MODEL_NAMES := [
	"Classic Corners",
	"Twin Strait",
	"Central Basin",
	"Highland Divide",
	"Reverse Crossing",
]

const MONUMENT_NAMES := {
	MonumentId.PARK_OF_FORTUNE: "Park of Fortune",
	MonumentId.GATE_OF_POWER: "Gate of Power",
	MonumentId.ALTAR_OF_PEACE: "Altar of Peace",
	MonumentId.TOWER_OF_WISDOM: "Tower of Wisdom",
	MonumentId.EYE_OF_GOD: "Eye of God",
	MonumentId.EMPERORS_TOMB: "Emperor's Tomb",
	MonumentId.GRAND_BAZAAR: "Grand Bazaar",
}

const ABILITY_GLOSSARY := {
	"Dash": "Attack right after moving.",
	"Escape": "Move again after attacking.",
	"Persist": "Chain attacks on kills (up to 3/turn).",
	"Static": "Cannot move and attack on the same turn.",
	"Splash": "Deals half damage to enemies adjacent to target.",
	"Scout": "Reveals wider 2-tile fog vision around ship.",
	"Creep": "Moves full speed through Forests & Mountains; hides away from enemies.",
	"Fly": "Flies freely over Water and Mountains without embarking.",
	"Heal": "Heals adjacent friendly units (+4 HP) and converts adjacent enemies.",
}

static func get_unit_abilities(unit_type: int, ship_type: int = ShipType.NONE) -> Array[String]:
	var res: Array[String] = []
	if ship_type != ShipType.NONE:
		var si: Dictionary = SHIP_INFO.get(ship_type, {})
		if bool(si.get("dash", false)):
			res.append("Dash")
		if bool(si.get("static", false)):
			res.append("Static")
		if bool(si.get("splash", false)):
			res.append("Splash")
		if bool(si.get("scout", false)):
			res.append("Scout")
		return res
	var us: Dictionary = UNIT_STATS.get(unit_type, {})
	if bool(us.get("dash", false)):
		res.append("Dash")
	if bool(us.get("escape", false)):
		res.append("Escape")
	if bool(us.get("persist", false)):
		res.append("Persist")
	if unit_type == UnitType.CATAPULT or unit_type == UnitType.DEFENDER:
		res.append("Static")
	if unit_type == UnitType.CLOAK:
		res.append("Creep")
	if unit_type == UnitType.AIRSHIP:
		res.append("Fly")
	if unit_type == UnitType.MIND_BENDER:
		res.append("Heal")
	return res

static func get_tech_detail_text(tech_id: int) -> String:
	if not TECH_INFO.has(tech_id):
		return ""
	var info: Dictionary = TECH_INFO[tech_id]
	var lines: Array[String] = []
	lines.append("%s (Tier %d) — %s" % [info["name"], int(info["tier"]), info["desc"]])
	var abilities_seen: Array[String] = []

	for u_type: int in UNIT_STATS.keys():
		var us: Dictionary = UNIT_STATS[u_type]
		if int(us.get("tech", -1)) == tech_id:
			var abs_list := get_unit_abilities(u_type)
			for ab: String in abs_list:
				if not (ab in abilities_seen):
					abilities_seen.append(ab)
			var ab_str := (" · [%s]" % ", ".join(abs_list)) if not abs_list.is_empty() else ""
			lines.append("%s (%d★): HP %d · Atk %d · Def %d · Mov %d · Rng %d%s" % [
				us["name"], int(us["cost"]), int(us["max_hp"]), int(us["attack"]),
				int(us["defense"]), int(us["movement"]), int(us["range"]), ab_str
			])

	for s_type: int in SHIP_INFO.keys():
		var si: Dictionary = SHIP_INFO[s_type]
		if int(si.get("tech", -1)) == tech_id:
			var abs_list := get_unit_abilities(UnitType.WARRIOR, s_type)
			for ab: String in abs_list:
				if not (ab in abilities_seen):
					abilities_seen.append(ab)
			var ab_str := (" · [%s]" % ", ".join(abs_list)) if not abs_list.is_empty() else ""
			lines.append("%s Ship (%d★): Atk %d · Def %d · Mov %d · Rng %d%s" % [
				si["name"], int(si["cost"]), int(si["attack"]),
				int(si["defense"]), int(si["movement"]), int(si["range"]), ab_str
			])

	var econ_notes := {
		TechId.ORGANIZATION: "Allows harvesting Fruit (2★ -> +1 Pop) inside your borders.",
		TechId.HUNTING: "Allows hunting Deer on Forest tiles (2★ -> +1 Pop).",
		TechId.FISHING: "Allows catching Fish on coastal Water tiles (2★ -> +1 Pop).",
		TechId.CLIMBING: "Units can climb onto Mountains (1.5x defense bonus).",
		TechId.ARCHERY: "All friendly units gain a 1.5x defense bonus while standing in Forests.",
		TechId.FORESTRY: "Build Lumber Huts (2★ -> +1 Pop) or Clear Forests (+2★).",
		TechId.FARMING: "Build Farms on Crops (5★ -> +2 Pop).",
		TechId.MINING: "Build Mines on Metal Ore (5★ -> +2 Pop).",
		TechId.ROADS: "Build Roads (3★, Dune 2★) & Bridges (5★); connected cities grant +1★/t & +1 Pop.",
		TechId.SAILING: "Build Ports (7★, Tide 5★), hunt ocean Whales (+10★), and upgrade Rafts.",
		TechId.MATHEMATICS: "Unlocks Sawmill (+1 Pop per adjacent Lumber Hut).",
		TechId.CONSTRUCTION: "Unlocks Windmill (+1 Pop per adjacent Farm), Burn Forest, and Demolish buildings.",
		TechId.SMITHERY: "Unlocks Forge (+2 Pop per adjacent Mine).",
		TechId.TRADE: "Unlocks Market (+2★/t per adjacent Sawmill/Windmill/Forge/Port, up to 10★/t).",
		TechId.PHILOSOPHY: "Reduces future Tech costs by 20% & unlocks Embassies (5★ -> +2★/t).",
		TechId.SPIRITUALISM: "Unlocks Temples (15★ -> +1 Pop + 100-300 pts) & Grow Forest (5★).",
	}
	if econ_notes.has(tech_id):
		lines.append(econ_notes[tech_id])

	if not abilities_seen.is_empty():
		var gl_parts: Array[String] = []
		for ab: String in abilities_seen.slice(0, 2):
			if ABILITY_GLOSSARY.has(ab):
				gl_parts.append("%s: %s" % [ab, ABILITY_GLOSSARY[ab]])
		if not gl_parts.is_empty():
			lines.append(" · ".join(gl_parts))

	return "\n".join(lines)
