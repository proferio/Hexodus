class_name TelemetryClient
extends Node

const QUEUE_PATH := "user://telemetry_queue.jsonl"
const FEEDBACK_PATH := "user://feedback.jsonl"

signal leaderboard_loaded(board: String, rows: Array)
signal leaderboard_offline(board: String)
signal score_synced(info: Dictionary)

# Leave empty while offline/local; set to your Supabase REST or webhook URL later
@export var endpoint_url: String = ""
@export var api_key: String = ""

var _http: HTTPRequest
var _lb_http: HTTPRequest
var _score_http: HTTPRequest
var _lb_pending_board: String = ""
var _sending := false

func _ready() -> void:
	_load_runtime_config()
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

	_lb_http = HTTPRequest.new()
	_lb_http.timeout = 6.0
	add_child(_lb_http)
	_lb_http.request_completed.connect(_on_lb_completed)

	_score_http = HTTPRequest.new()
	_score_http.timeout = 6.0
	add_child(_score_http)
	_score_http.request_completed.connect(_on_score_completed)

func _load_runtime_config() -> void:
	if api_key != "":
		return
	for path: String in ["res://secrets.cfg", "user://secrets.cfg"]:
		if FileAccess.file_exists(path):
			var cfg := ConfigFile.new()
			if cfg.load(path) == OK:
				var cfg_key := str(cfg.get_value("backend", "api_key", "")).strip_edges()
				if cfg_key != "":
					api_key = cfg_key
					return
	var env_key := OS.get_environment("HEXODUS_API_KEY").strip_edges()
	if env_key != "":
		api_key = env_key

func submit_match_stats(state: GameState) -> void:
	if state == null:
		return
	var payload := {
		"type": "match_end",
		"timestamp": Time.get_datetime_string_from_system(),
		"mode": state.mode,
		"map_type": state.map_type,
		"map_model": state.map_model,
		"size": state.width,
		"difficulty": state.difficulty,
		"player_tribe": state.player_tribe,
		"turn": state.turn,
		"winner_id": state.winner_id,
		"player_score": GameEngine.get_player_score(state, 0),
		"bot_score": GameEngine.get_player_score(state, 1) if state.players.size() > 1 else 0,
		"player_cities": GameEngine.get_city_count(state, 0),
		"bot_cities": GameEngine.get_city_count(state, 1) if state.players.size() > 1 else 0,
	}
	_append_jsonl(QUEUE_PATH, payload)
	flush_queue()

func submit_match_log(state: GameState, log_lines: Array[Dictionary], player_id: String = "") -> void:
	if state == null or log_lines.is_empty():
		return
	var payload := {
		"type": "match_log",
		"timestamp": Time.get_datetime_string_from_system(),
		"player_id": player_id,
		"difficulty": state.difficulty,
		"map_type": state.map_type,
		"mode": state.mode,
		"turn": state.turn,
		"winner_id": state.winner_id,
		"turns": log_lines,
	}
	_append_jsonl(QUEUE_PATH, payload)
	flush_queue()

func submit_feedback(category: String, rating: int, comment: String, state: GameState) -> String:
	var ctx := {}
	if state != null:
		ctx = {
			"turn": state.turn,
			"mode": state.mode,
			"map_type": state.map_type,
			"map_model": state.map_model,
			"difficulty": state.difficulty,
			"player_tribe": state.player_tribe,
			"player_score": GameEngine.get_player_score(state, 0),
		}
	var payload := {
		"type": "feedback",
		"timestamp": Time.get_datetime_string_from_system(),
		"category": category,
		"rating": rating,
		"comment": comment.strip_edges(),
		"match_context": ctx,
	}
	_append_jsonl(FEEDBACK_PATH, payload)
	_append_jsonl(QUEUE_PATH, payload)
	flush_queue()
	return ProjectSettings.globalize_path(FEEDBACK_PATH)

func flush_queue() -> void:
	if endpoint_url == "" or _sending or not FileAccess.file_exists(QUEUE_PATH):
		return
	var lines := _read_lines(QUEUE_PATH)
	if lines.is_empty():
		return
	_sending = true
	var headers := PackedStringArray(["Content-Type: application/json"])
	if api_key != "":
		headers.append("apikey: " + api_key)
		headers.append("Authorization: Bearer " + api_key)
	var err := _http.request(endpoint_url, headers, HTTPClient.METHOD_POST, lines[0])
	if err != OK:
		_sending = false

func _on_request_completed(_result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_sending = false
	if response_code >= 200 and response_code < 300:
		var lines := _read_lines(QUEUE_PATH)
		if lines.size() > 0:
			lines.remove_at(0)
			_write_lines(QUEUE_PATH, lines)
		if lines.size() > 0:
			flush_queue()

func _append_jsonl(path: String, payload: Dictionary) -> void:
	var f: FileAccess
	if FileAccess.file_exists(path):
		f = FileAccess.open(path, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_line(JSON.stringify(payload))
		f.close()

func _read_lines(path: String) -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line != "":
			out.append(line)
	f.close()
	return out

func _write_lines(path: String, lines: Array[String]) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	for line: String in lines:
		f.store_line(line)
	f.close()

func submit_leaderboard_score(base_url: String, p_api_key: String, player_id: String, display_name: String, state: GameState, rating_info: Dictionary, is_online: bool = false) -> void:
	if base_url == "" or state == null or player_id == "" or _score_http == null:
		return
	var url := base_url.trim_suffix("/") + "/scores"
	var headers := _auth_headers(p_api_key)
	var body := JSON.stringify({
		"player_id": player_id,
		"display_name": display_name,
		"mode": state.mode,
		"tribe_id": state.player_tribe,
		"score": int(rating_info.get("final_score", 0)),
		"rating_pct": int(rating_info.get("rating_pct", 0)),
		"stars": int(rating_info.get("stars", 0)),
		"turn": state.turn,
		"won": bool(rating_info.get("won", false)),
		"is_online": is_online,
		"challenge_week": state.challenge_week,
		"challenge_day": state.challenge_day,
	})
	_score_http.request(url, headers, HTTPClient.METHOD_POST, body)

func fetch_leaderboard(base_url: String, p_api_key: String, board: String = "perfection", tribe: int = -1, period: String = "all", week_key: String = "") -> void:
	if base_url == "" or _lb_http == null:
		leaderboard_offline.emit(board)
		leaderboard_loaded.emit(board, [])
		return
	_lb_http.cancel_request()
	_lb_pending_board = board
	var url := "%s/leaderboard?board=%s&tribe=%d&period=%s&limit=30" % [base_url.trim_suffix("/"), board, tribe, period]
	if week_key != "":
		url += "&week=" + week_key.uri_encode()
	var err := _lb_http.request(url, _auth_headers(p_api_key), HTTPClient.METHOD_GET)
	if err != OK:
		leaderboard_offline.emit(board)
		leaderboard_loaded.emit(board, [])

func _auth_headers(p_api_key: String) -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json"])
	if p_api_key != "":
		h.append("apikey: " + p_api_key)
		h.append("Authorization: Bearer " + p_api_key)
	return h

func _on_lb_completed(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code >= 200 and code < 300:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary:
			leaderboard_loaded.emit(str(parsed.get("board", _lb_pending_board)), parsed.get("rows", []))
			return
	leaderboard_offline.emit(_lb_pending_board)
	leaderboard_loaded.emit(_lb_pending_board, [])

func _on_score_completed(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code >= 200 and code < 300:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary:
			score_synced.emit(parsed)
