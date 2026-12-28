class_name WeeklyChallenge
extends RefCounted

const DAY_NAMES := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
const MAP_TYPE_NAMES := {
	GameTypes.MapType.CONTINENTS: "Continents",
	GameTypes.MapType.ARCHIPELAGO: "Archipelago",
	GameTypes.MapType.DRYLANDS: "Drylands",
	GameTypes.MapType.WATER_WORLD: "Water World",
}
const MODE_NAMES := {
	GameTypes.GameMode.MIGHT: "Might",
	GameTypes.GameMode.DOMINATION: "Domination",
	GameTypes.GameMode.PERFECTION: "Perfection",
}
const DIFFICULTY_NAMES := {
	GameTypes.Difficulty.EASY: "Easy",
	GameTypes.Difficulty.NORMAL: "Normal",
	GameTypes.Difficulty.HARD: "Hard",
	GameTypes.Difficulty.BRUTAL: "Brutal",
}

static func _now_unix(unix_override: int = -1) -> int:
	if unix_override >= 0:
		return unix_override
	return int(Time.get_unix_time_from_system())

static func get_day_key(unix_override: int = -1) -> String:
	var dt := Time.get_datetime_dict_from_unix_time(_now_unix(unix_override))
	return "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]

static func get_day_of_week_index(unix_override: int = -1) -> int:
	var dt := Time.get_datetime_dict_from_unix_time(_now_unix(unix_override))
	return (int(dt["weekday"]) + 6) % 7 # 0 = Mon .. 6 = Sun

static func get_week_monday_unix(unix_override: int = -1) -> int:
	var ts := _now_unix(unix_override)
	var dow := get_day_of_week_index(ts)
	var dt := Time.get_datetime_dict_from_unix_time(ts)
	var day_start := ts - (int(dt["hour"]) * 3600 + int(dt["minute"]) * 60 + int(dt["second"]))
	return day_start - dow * 86400

static func _is_leap_year(year: int) -> bool:
	return (year % 4 == 0 and year % 100 != 0) or (year % 400 == 0)

static func get_week_key(unix_override: int = -1) -> String:
	var mon_unix := get_week_monday_unix(unix_override)
	var dt := Time.get_datetime_dict_from_unix_time(mon_unix)
	var yr := int(dt["year"])
	var mo := int(dt["month"])
	var da := int(dt["day"])
	var mdays := [31, 29 if _is_leap_year(yr) else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var doy := da
	for m: int in range(mo - 1):
		doy += mdays[m]
	return "%04d-W%02d" % [yr, int((doy - 1) / 7) + 1]

static func _get_archetypes() -> Array[Dictionary]:
	return [
		{
			"title": "Island Blockade",
			"size": 14,
			"map_type": GameTypes.MapType.ARCHIPELAGO,
			"num_players": 4,
			"difficulty": GameTypes.Difficulty.HARD,
			"mode": GameTypes.GameMode.PERFECTION,
			"max_turns": 25,
			"player_tribe": GameTypes.TribeId.TIDE,
			"strategy": "Rush Ports & Scout/Bomber Ships to control sea lanes and claim water ruins.",
		},
		{
			"title": "Desert Blitz",
			"size": 16,
			"map_type": GameTypes.MapType.DRYLANDS,
			"num_players": 5,
			"difficulty": GameTypes.Difficulty.HARD,
			"mode": GameTypes.GameMode.MIGHT,
			"max_turns": 30,
			"player_tribe": GameTypes.TribeId.DUNE,
			"strategy": "Chain cheap Roads & Riders across open dunes to overrun rivals before they wall up.",
		},
		{
			"title": "Mountain Bastion",
			"size": 14,
			"map_type": GameTypes.MapType.CONTINENTS,
			"num_players": 3,
			"difficulty": GameTypes.Difficulty.BRUTAL,
			"mode": GameTypes.GameMode.DOMINATION,
			"max_turns": 30,
			"player_tribe": GameTypes.TribeId.KRAG,
			"strategy": "Mine ore early for Swordsmen & Catapults to crack fortified choke points.",
		},
		{
			"title": "Twin-Front Scholar",
			"size": 20,
			"map_type": GameTypes.MapType.CONTINENTS,
			"num_players": 5,
			"difficulty": GameTypes.Difficulty.HARD,
			"mode": GameTypes.GameMode.PERFECTION,
			"max_turns": 25,
			"player_tribe": GameTypes.TribeId.AZURE,
			"strategy": "Use Azure's tech discount to rush Trade & Philosophy while holding two fronts.",
		},
		{
			"title": "Frostland Ambush",
			"size": 16,
			"map_type": GameTypes.MapType.CONTINENTS,
			"num_players": 4,
			"difficulty": GameTypes.Difficulty.HARD,
			"mode": GameTypes.GameMode.MIGHT,
			"max_turns": 30,
			"player_tribe": GameTypes.TribeId.NORD,
			"strategy": "Snowball early Deer refunds into city levels and hold forests with Archers.",
		},
		{
			"title": "Armada Crossing",
			"size": 18,
			"map_type": GameTypes.MapType.WATER_WORLD,
			"num_players": 6,
			"difficulty": GameTypes.Difficulty.NORMAL,
			"mode": GameTypes.GameMode.PERFECTION,
			"max_turns": 30,
			"player_tribe": GameTypes.TribeId.TIDE,
			"strategy": "Expand across scattered islands with cheap Ports and escort trade lanes with Submarines.",
		},
		{
			"title": "Grand Championship",
			"size": 22,
			"map_type": GameTypes.MapType.CONTINENTS,
			"num_players": 6,
			"difficulty": GameTypes.Difficulty.BRUTAL,
			"mode": GameTypes.GameMode.PERFECTION,
			"max_turns": 30,
			"player_tribe": -1,
			"strategy": "Six-tribe endurance finale—balance rapid expansion, Monuments, and Knight chains for max points.",
		},
	]

static func get_week_schedule(unix_override: int = -1) -> Array[Dictionary]:
	var ts := _now_unix(unix_override)
	var week_key := get_week_key(ts)
	var today_key := get_day_key(ts)
	var today_idx := get_day_of_week_index(ts)
	var mon_unix := get_week_monday_unix(ts)
	var archetypes := _get_archetypes()
	var week_offset := int(abs(week_key.hash())) % 6
	var finale_tribes := [
		GameTypes.TribeId.AZURE, GameTypes.TribeId.NORD, GameTypes.TribeId.DUNE,
		GameTypes.TribeId.KRAG, GameTypes.TribeId.TIDE,
	]

	var out: Array[Dictionary] = []
	for i: int in range(7):
		var arch_idx: int = 6 if i == 6 else ((i + week_offset) % 6)
		var base: Dictionary = archetypes[arch_idx]
		var day_ts: int = mon_unix + i * 86400
		var day_key: String = get_day_key(day_ts)
		var title: String = str(base["title"])
		var p_tribe: int = int(base["player_tribe"])
		if p_tribe < 0:
			p_tribe = finale_tribes[int(abs(week_key.hash())) % finale_tribes.size()]
		var seed_val: int = (int(abs((week_key + ":" + day_key + ":" + title).hash())) % 2147483000) + 1
		var spec := {
			"week_key": week_key,
			"day_key": day_key,
			"day_index": i,
			"day_name": DAY_NAMES[i],
			"title": title,
			"size": int(base["size"]),
			"map_type": int(base["map_type"]),
			"map_model": seed_val % 5,
			"num_players": int(base["num_players"]),
			"difficulty": int(base["difficulty"]),
			"mode": int(base["mode"]),
			"max_turns": int(base["max_turns"]),
			"player_tribe": p_tribe,
			"p1_tribe": (p_tribe + 1 + (i % 4)) % 5,
			"seed": seed_val,
			"strategy": str(base["strategy"]),
			"is_today": day_key == today_key,
			"is_future": i > today_idx,
		}
		out.append(spec)
	return out

static func get_today_challenge(unix_override: int = -1) -> Dictionary:
	var sched := get_week_schedule(unix_override)
	for spec: Dictionary in sched:
		if bool(spec.get("is_today", false)):
			return spec
	return sched[0] if not sched.is_empty() else {}

static func format_challenge_meta(spec: Dictionary) -> String:
	var sz: int = int(spec.get("size", 16))
	var m_name: String = MAP_TYPE_NAMES.get(int(spec.get("map_type", 0)), "Continents")
	var enemies: int = maxi(1, int(spec.get("num_players", 2)) - 1)
	var diff: String = DIFFICULTY_NAMES.get(int(spec.get("difficulty", 1)), "Normal")
	var mode_n: String = MODE_NAMES.get(int(spec.get("mode", 0)), "Might")
	var t_id: int = int(spec.get("player_tribe", 0))
	var t_name: String = str(GameTypes.TRIBE_INFO.get(t_id, {}).get("name", "Azure"))
	var extra := " (%dT)" % int(spec.get("max_turns", 30)) if int(spec.get("mode", 0)) == GameTypes.GameMode.PERFECTION else ""
	return "%dx%d %s · %d Enemies (%s) · %s%s · %s" % [sz, sz, m_name, enemies, diff, mode_n, extra, t_name]
