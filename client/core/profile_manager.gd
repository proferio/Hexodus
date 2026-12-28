class_name ProfileManager
extends RefCounted

const SAVE_PATH := "user://profile.json"

var elo: int = 1000
var wins: int = 0
var losses: int = 0
var best_perfection: int = 0
var best_might: int = 0
var tribe_best: Dictionary = {} # str(tribe_id) -> {"stars": int, "rating": int, "score": int}
var recent_matches: Array[Dictionary] = []
var weekly_challenges: Dictionary = {} # week_key -> {"total_points": int, "days": {day_key -> {...}}}

func _init() -> void:
	load_profile()

func load_profile() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	elo = int(d.get("elo", 1000))
	wins = int(d.get("wins", 0))
	losses = int(d.get("losses", 0))
	best_perfection = int(d.get("best_perfection", 0))
	best_might = int(d.get("best_might", 0))
	var tb: Variant = d.get("tribe_best", {})
	if tb is Dictionary:
		tribe_best = tb
	recent_matches.clear()
	for rm: Variant in d.get("recent_matches", []):
		if rm is Dictionary:
			recent_matches.append(rm)
	var wc: Variant = d.get("weekly_challenges", {})
	if wc is Dictionary:
		weekly_challenges = wc

func save_profile() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"elo": elo,
		"wins": wins,
		"losses": losses,
		"best_perfection": best_perfection,
		"best_might": best_might,
		"tribe_best": tribe_best,
		"recent_matches": recent_matches,
		"weekly_challenges": weekly_challenges,
	}))
	f.close()

func get_rank_tier() -> String:
	if elo >= 1600:
		return "Grandmaster"
	if elo >= 1400:
		return "Platinum"
	if elo >= 1200:
		return "Gold"
	if elo >= 1050:
		return "Silver"
	return "Bronze"

func get_total_tribe_stars() -> int:
	var total := 0
	for k: Variant in tribe_best.keys():
		total += int(tribe_best[k].get("stars", 0))
	return total

func record_match(state: GameState, my_pid: int, rating: Dictionary, is_online: bool = false) -> void:
	if state == null or my_pid < 0 or my_pid >= state.players.size():
		return
	var p := state.players[my_pid]
	var won := bool(rating.get("won", false))
	var final_score := int(rating.get("final_score", 0))
	var stars := int(rating.get("stars", 0))
	var pct := int(rating.get("rating_pct", 0))

	if won:
		wins += 1
	else:
		losses += 1
	if state.mode == GameTypes.GameMode.PERFECTION and final_score > best_perfection:
		best_perfection = final_score
	elif final_score > best_might:
		best_might = final_score

	var tk := str(p.tribe_id)
	var prev_t: Dictionary = tribe_best.get(tk, {"stars": 0, "rating": 0, "score": 0})
	tribe_best[tk] = {
		"stars": maxi(int(prev_t.get("stars", 0)), stars),
		"rating": maxi(int(prev_t.get("rating", 0)), pct),
		"score": maxi(int(prev_t.get("score", 0)), final_score),
	}

	recent_matches.push_front({
		"tribe_id": p.tribe_id,
		"mode": state.mode,
		"turn": state.turn,
		"won": won,
		"stars": stars,
		"rating_pct": pct,
		"score": final_score,
		"online": is_online,
	})
	if recent_matches.size() > 20:
		recent_matches.resize(20)
	save_profile()

func record_challenge_result(week_key: String, day_key: String, title: String, rating: Dictionary) -> Dictionary:
	if week_key == "" or day_key == "":
		return {"day_best": 0, "is_new_day_best": false, "week_total": 0, "days_completed": 0}
	var final_score := int(rating.get("final_score", 0))
	var stars := int(rating.get("stars", 0))
	var won := bool(rating.get("won", false))
	var w_entry: Dictionary = weekly_challenges.get(week_key, {"total_points": 0, "days": {}})
	var days: Dictionary = w_entry.get("days", {})
	var prev_day: Dictionary = days.get(day_key, {})
	var prev_score := int(prev_day.get("score", -1))
	var is_new_best := final_score > prev_score
	var best_score := maxi(maxi(0, prev_score), final_score)
	var best_stars := maxi(int(prev_day.get("stars", 0)), stars)
	var ever_won := bool(prev_day.get("won", false)) or won
	days[day_key] = {
		"title": title,
		"score": best_score,
		"stars": best_stars,
		"won": ever_won,
		"attempts": int(prev_day.get("attempts", 0)) + 1,
	}
	var week_total := 0
	for dk: Variant in days.keys():
		week_total += int(days[dk].get("score", 0))
	w_entry["days"] = days
	w_entry["total_points"] = week_total
	weekly_challenges[week_key] = w_entry
	save_profile()
	return {
		"day_best": best_score,
		"is_new_day_best": is_new_best,
		"week_total": week_total,
		"days_completed": days.size(),
	}

func get_weekly_challenge_summary(week_key: String) -> Dictionary:
	var w_entry: Dictionary = weekly_challenges.get(week_key, {})
	var days: Dictionary = w_entry.get("days", {})
	return {
		"week_key": week_key,
		"total_points": int(w_entry.get("total_points", 0)),
		"days_completed": days.size(),
		"days": days,
	}

func get_all_weekly_totals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wk: Variant in weekly_challenges.keys():
		var entry: Dictionary = weekly_challenges[wk]
		var days: Dictionary = entry.get("days", {})
		out.append({
			"week_key": str(wk),
			"total_points": int(entry.get("total_points", 0)),
			"days_completed": days.size(),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["total_points"]) > int(b["total_points"])
	)
	return out
