class_name MatchLogger
extends RefCounted

const LOG_DIR := "user://match_logs"

var _file_path: String = ""

func start_new_log(state: GameState) -> void:
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	var dt := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	_file_path = "%s/match_%s.jsonl" % [LOG_DIR, dt]
	_write_line({
		"event": "match_start",
		"timestamp": Time.get_datetime_string_from_system(),
		"width": state.width,
		"height": state.height,
		"mode": state.mode,
		"difficulty": state.difficulty,
		"map_type": state.map_type,
		"player_tribe": state.player_tribe,
	})

func log_turn(state: GameState, player_id: int, actions_log: Array[String] = []) -> void:
	if _file_path == "":
		start_new_log(state)
	var p := state.players[player_id]
	_write_line({
		"event": "turn_end",
		"turn": state.turn,
		"player_id": player_id,
		"player_name": p.name,
		"is_ai": p.is_ai,
		"stars": p.stars,
		"income": state.get_player_income(player_id),
		"cities": GameEngine.get_city_count(state, player_id),
		"units": GameEngine.get_unit_count(state, player_id),
		"unit_cap": GameEngine.get_unit_capacity(state, player_id),
		"techs": p.unlocked_techs.size(),
		"explored": p.explored_tiles.size(),
		"score": GameEngine.get_player_score(state, player_id),
		"actions": actions_log,
	})

func log_match_end(state: GameState) -> void:
	if _file_path == "":
		return
	var summary := []
	for p in state.players:
		summary.append({
			"id": p.id,
			"name": p.name,
			"cities": GameEngine.get_city_count(state, p.id),
			"units": GameEngine.get_unit_count(state, p.id),
			"techs": p.unlocked_techs.size(),
			"score": GameEngine.get_player_score(state, p.id),
		})
	_write_line({
		"event": "match_end",
		"turn": state.turn,
		"winner_id": state.winner_id,
		"players": summary,
	})

func get_global_log_path() -> String:
	return ProjectSettings.globalize_path(_file_path) if _file_path != "" else ProjectSettings.globalize_path(LOG_DIR)

func get_log_lines() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if _file_path == "" or not FileAccess.file_exists(_file_path):
		return lines
	var f := FileAccess.open(_file_path, FileAccess.READ)
	if f == null:
		return lines
	while not f.eof_reached():
		var raw := f.get_line().strip_edges()
		if raw == "":
			continue
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			lines.append(parsed as Dictionary)
	f.close()
	return lines

func _write_line(payload: Dictionary) -> void:
	if _file_path == "":
		return
	var f: FileAccess
	if FileAccess.file_exists(_file_path):
		f = FileAccess.open(_file_path, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(_file_path, FileAccess.WRITE)
	if f != null:
		f.store_line(JSON.stringify(payload))
		f.close()
