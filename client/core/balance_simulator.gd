class_name BalanceSimulator
extends RefCounted

const CSV_PATH := "user://sim_results.csv"

static func create_tournament_job(
	matches_per_pair: int = 2,
	map_type: int = GameTypes.MapType.CONTINENTS,
	map_size: int = 20,
	max_turns: int = 50
) -> Dictionary:
	var tribe_ids := GameTypes.TRIBE_INFO.keys()
	var stats := {}
	for tid: int in tribe_ids:
		stats[tid] = {
			"name": GameTypes.TRIBE_INFO[tid]["name"],
			"games": 0, "wins": 0, "losses": 0, "draws": 0,
			"win_turns": 0, "t10_spt": 0, "t10_cities": 0, "t10_samples": 0, "total_score": 0,
		}
	var pairs: Array[Array] = []
	for t0: int in tribe_ids:
		for t1: int in tribe_ids:
			if t0 != t1:
				for _m in range(matches_per_pair):
					pairs.append([t0, t1])
	return {
		"t_start": Time.get_ticks_msec(),
		"tribe_ids": tribe_ids,
		"stats": stats,
		"pairs": pairs,
		"index": 0,
		"map_type": map_type,
		"map_size": map_size,
		"max_turns": max_turns,
		"total_village_delta": 0.0,
		"invariant_errors": 0,
	}

static func step_match(job: Dictionary) -> bool:
	var idx: int = job["index"]
	var pairs: Array = job["pairs"]
	if idx >= pairs.size():
		return false

	var pair: Array = pairs[idx]
	var t0: int = pair[0]
	var t1: int = pair[1]
	var map_size: int = job["map_size"]
	var map_type: int = job["map_type"]
	var max_turns: int = job["max_turns"]
	var stats: Dictionary = job["stats"]

	var state := GameEngine.create_new_game(
		map_size, map_size,
		GameTypes.GameMode.MIGHT,
		GameTypes.Difficulty.NORMAL,
		t0, map_type, t1
	)
	state.players[0].is_ai = true
	state.players[1].is_ai = true

	job["total_village_delta"] += _measure_village_delta(state, Vector2i(2, 2), Vector2i(map_size - 3, map_size - 3))

	while state.winner_id == -1 and state.turn <= max_turns:
		AIController.take_turn(state)
		if state.turn == 10 and state.current_player_id == 0:
			stats[t0]["t10_spt"] += state.get_player_income(0)
			stats[t0]["t10_cities"] += GameEngine.get_city_count(state, 0)
			stats[t0]["t10_samples"] += 1
		elif state.turn == 10 and state.current_player_id == 1:
			stats[t1]["t10_spt"] += state.get_player_income(1)
			stats[t1]["t10_cities"] += GameEngine.get_city_count(state, 1)
			stats[t1]["t10_samples"] += 1
		job["invariant_errors"] += _check_invariants(state)
		if state.winner_id == -1:
			GameEngine.end_turn(state)

	stats[t0]["games"] += 1
	stats[t1]["games"] += 1
	stats[t0]["total_score"] += GameEngine.get_player_score(state, 0)
	stats[t1]["total_score"] += GameEngine.get_player_score(state, 1)

	if state.winner_id == 0:
		stats[t0]["wins"] += 1
		stats[t0]["win_turns"] += state.turn
		stats[t1]["losses"] += 1
	elif state.winner_id == 1:
		stats[t1]["wins"] += 1
		stats[t1]["win_turns"] += state.turn
		stats[t0]["losses"] += 1
	else:
		stats[t0]["draws"] += 1
		stats[t1]["draws"] += 1

	job["index"] = idx + 1
	return job["index"] < pairs.size()

static func finalize_job(job: Dictionary) -> Dictionary:
	var elapsed_ms: int = Time.get_ticks_msec() - int(job["t_start"])
	var total_matches: int = job["pairs"].size()
	var avg_v_delta: float = float(job["total_village_delta"]) / maxf(1.0, float(total_matches))
	var stats: Dictionary = job["stats"]
	var map_type: int = job["map_type"]
	var map_size: int = job["map_size"]
	var invariant_errors: int = job["invariant_errors"]
	var tribe_ids: Array = job["tribe_ids"]

	_write_csv(stats, map_type, map_size, total_matches, avg_v_delta, invariant_errors)

	var lines: Array[String] = []
	var map_names := {
		GameTypes.MapType.CONTINENTS: "Continents",
		GameTypes.MapType.ARCHIPELAGO: "Archipelago",
		GameTypes.MapType.WATER_WORLD: "Water World",
		GameTypes.MapType.DRYLANDS: "Drylands",
	}
	lines.append("BALANCE SIMULATION REPORT (%d matches in %.1fs)" % [total_matches, float(elapsed_ms) / 1000.0])
	lines.append("Map: %s (%dx%d)  |  Avg Village Dist Delta: %.2f tiles  |  Invariant Errors: %d" % [
		map_names.get(map_type, "Map"), map_size, map_size, avg_v_delta, invariant_errors
	])
	lines.append("")
	lines.append("%-10s %4s %4s %4s %6s %7s %7s %7s %7s" % ["Tribe", "Win", "Loss", "Draw", "Win%", "AvgTrn", "T10★/T", "AvgC@10", "AvgPts"])
	lines.append("-".repeat(66))

	for tid: int in tribe_ids:
		var s: Dictionary = stats[tid]
		var g := maxi(1, int(s["games"]))
		var win_pct := 100.0 * float(s["wins"]) / float(g)
		var avg_turn := float(s["win_turns"]) / float(maxi(1, int(s["wins"])))
		var t10_spt := float(s["t10_spt"]) / float(maxi(1, int(s["t10_samples"])))
		var t10_c := float(s["t10_cities"]) / float(maxi(1, int(s["t10_samples"])))
		var avg_pts := float(s["total_score"]) / float(g)
		lines.append("%-10s %4d %4d %4d %5.1f%% %7.1f %7.1f %7.2f %7.0f" % [
			s["name"], s["wins"], s["losses"], s["draws"], win_pct, avg_turn, t10_spt, t10_c, avg_pts
		])

	# Asymmetric Rush-Bot Benchmark (6 matches: Std AI vs Rush Bot)
	var rush_res := _run_rush_benchmark(map_type, map_size, 45)
	lines.append("")
	lines.append("Rush-Bot Benchmark (6 matches): Std AI %dW - %dL (%dD) | AvgC@10: Std %.2f vs Rush %.2f" % [
		rush_res["std_wins"], rush_res["rush_wins"], rush_res["draws"], rush_res["std_c10"], rush_res["rush_c10"]
	])

	lines.append("")
	lines.append("Saved CSV to: %s" % ProjectSettings.globalize_path(CSV_PATH))
	return {"report": "\n".join(lines), "stats": stats, "errors": invariant_errors}

static func _run_rush_benchmark(map_type: int, map_size: int, max_turns: int) -> Dictionary:
	var std_wins := 0
	var rush_wins := 0
	var draws := 0
	var std_c10 := 0
	var rush_c10 := 0
	var samples := 0
	for m in range(6):
		var st := GameEngine.create_new_game(map_size, map_size, GameTypes.GameMode.MIGHT, GameTypes.Difficulty.NORMAL, GameTypes.TribeId.AZURE, map_type, GameTypes.TribeId.DUNE)
		st.players[0].is_ai = true
		st.players[1].is_ai = true
		while st.winner_id == -1 and st.turn <= max_turns:
			if st.current_player_id == 0:
				AIController.take_turn(st)
				if st.turn == 10:
					std_c10 += GameEngine.get_city_count(st, 0)
			else:
				AIController.take_rush_turn(st)
				if st.turn == 10:
					rush_c10 += GameEngine.get_city_count(st, 1)
					samples += 1
			if st.winner_id == -1:
				GameEngine.end_turn(st)
		if st.winner_id == 0:
			std_wins += 1
		elif st.winner_id == 1:
			rush_wins += 1
		else:
			draws += 1
	return {
		"std_wins": std_wins, "rush_wins": rush_wins, "draws": draws,
		"std_c10": float(std_c10) / float(maxi(1, samples)),
		"rush_c10": float(rush_c10) / float(maxi(1, samples)),
	}

static func run_tournament(
	matches_per_pair: int = 2,
	map_type: int = GameTypes.MapType.CONTINENTS,
	map_size: int = 20,
	max_turns: int = 35
) -> Dictionary:
	var job := create_tournament_job(matches_per_pair, map_type, map_size, max_turns)
	while step_match(job):
		pass
	return finalize_job(job)

static func _measure_village_delta(state: GameState, cap0: Vector2i, cap1: Vector2i) -> float:
	var d0 := 999
	var d1 := 999
	for tile: TileModel in state.tiles.values():
		if tile.is_city and tile.owner_id == -1:
			d0 = mini(d0, maxi(absi(tile.pos.x - cap0.x), absi(tile.pos.y - cap0.y)))
			d1 = mini(d1, maxi(absi(tile.pos.x - cap1.x), absi(tile.pos.y - cap1.y)))
	return absf(float(d0 - d1))

static func _check_invariants(state: GameState) -> int:
	var errs := 0
	for p in state.players:
		if p.stars < 0:
			errs += 1
	for pos: Vector2i in state.units.keys():
		var u: UnitModel = state.units[pos]
		if not state.in_bounds(pos) or u.hp <= 0 or u.hp > u.max_hp:
			errs += 1
	return errs

static func _write_csv(stats: Dictionary, map_type: int, map_size: int, total_matches: int, avg_v_delta: float, errors: int) -> void:
	var f := FileAccess.open(CSV_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_line("tribe,games,wins,losses,draws,win_pct,avg_win_turn,avg_t10_spt,avg_score,map_type,map_size,matches,village_delta,errors")
	for tid: int in stats.keys():
		var s: Dictionary = stats[tid]
		var g := maxi(1, int(s["games"]))
		var win_pct := 100.0 * float(s["wins"]) / float(g)
		var avg_turn := float(s["win_turns"]) / float(maxi(1, int(s["wins"])))
		var t10_spt := float(s["t10_spt"]) / float(maxi(1, int(s["t10_samples"])))
		var avg_pts := float(s["total_score"]) / float(g)
		f.store_line("%s,%d,%d,%d,%d,%.1f,%.1f,%.1f,%.0f,%d,%d,%d,%.2f,%d" % [
			s["name"], s["games"], s["wins"], s["losses"], s["draws"],
			win_pct, avg_turn, t10_spt, avg_pts, map_type, map_size, total_matches, avg_v_delta, errors
		])
	f.close()
