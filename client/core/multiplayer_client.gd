class_name MultiplayerClient
extends Node

const PROFILE_PATH := "user://mp_profile.json"

signal match_ready(info: Dictionary)
signal match_polled(info: Dictionary)
signal turn_uploaded(info: Dictionary)
signal matches_loaded(items: Array)
signal match_deleted(match_id: String)
signal request_error(msg: String)

@export var base_url: String = "https://hexodus-production.up.railway.app"
@export var api_key: String = ""

var player_id: String = ""
var player_name: String = "Commander"

var _http: HTTPRequest
var _pending_kind: String = ""

func _ready() -> void:
	_load_runtime_config()
	_load_profile()
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

func _load_runtime_config() -> void:
	if api_key != "":
		return
	for path: String in ["res://secrets.cfg", "user://secrets.cfg"]:
		if FileAccess.file_exists(path):
			var cfg := ConfigFile.new()
			if cfg.load(path) == OK:
				var cfg_url := str(cfg.get_value("backend", "base_url", "")).strip_edges()
				var cfg_key := str(cfg.get_value("backend", "api_key", "")).strip_edges()
				if cfg_url != "":
					base_url = cfg_url
				if cfg_key != "":
					api_key = cfg_key
					return
	var env_key := OS.get_environment("HEXODUS_API_KEY").strip_edges()
	if env_key != "":
		api_key = env_key

func _load_profile() -> void:
	if FileAccess.file_exists(PROFILE_PATH):
		var f := FileAccess.open(PROFILE_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				var d: Dictionary = parsed
				player_id = str(d.get("player_id", ""))
				player_name = str(d.get("player_name", "Commander"))
	if player_id == "":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		player_id = "%08x%08x" % [rng.randi(), rng.randi()]
		save_profile()

func save_profile() -> void:
	var f := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"player_id": player_id, "player_name": player_name}))
	f.close()

func set_player_name(new_name: String) -> void:
	var cleaned := new_name.strip_edges()
	if cleaned != "":
		player_name = cleaned.substr(0, 24)
		save_profile()

func is_busy() -> bool:
	return _pending_kind != ""

func is_submitting_turn() -> bool:
	return _pending_kind == "turn"

func host_match(is_public: bool, state: GameState, max_players: int = 2) -> void:
	var body := {
		"player_id": player_id,
		"player_name": player_name,
		"is_public": is_public,
		"max_players": clampi(max_players, 2, 10),
		"state_json": SaveManager.serialize_state(state),
	}
	_send("host", "/matches", HTTPClient.METHOD_POST, body)

func join_by_code(code: String) -> void:
	var body := {
		"player_id": player_id,
		"player_name": player_name,
		"code": code.strip_edges().to_upper(),
	}
	_send("join", "/matches/join", HTTPClient.METHOD_POST, body)

func quick_match(fallback_state: GameState, max_players: int = 2) -> void:
	var body := {
		"player_id": player_id,
		"player_name": player_name,
		"quick_match": true,
		"max_players": clampi(max_players, 2, 10),
		"fallback_state_json": SaveManager.serialize_state(fallback_state),
	}
	_send("join", "/matches/join", HTTPClient.METHOD_POST, body)

func list_matches() -> void:
	var url := "/matches?player_id=%s" % player_id.uri_encode()
	_send("list", url, HTTPClient.METHOD_GET)

func fetch_match(match_id: String, for_resume: bool = false) -> void:
	var kind := "join" if for_resume else "poll"
	var url := "/matches/%s?player_id=%s" % [match_id.uri_encode(), player_id.uri_encode()]
	_send(kind, url, HTTPClient.METHOD_GET)

func delete_match(match_id: String) -> void:
	var url := "/matches/%s?player_id=%s" % [match_id.uri_encode(), player_id.uri_encode()]
	_send("delete", url, HTTPClient.METHOD_DELETE)

func resign_match(match_id: String) -> void:
	if base_url == "" or is_submitting_turn():
		return
	if is_busy():
		_http.cancel_request()
		_pending_kind = ""
	var body := {"player_id": player_id}
	_send("turn", "/matches/%s/resign" % match_id.uri_encode(), HTTPClient.METHOD_POST, body)

func submit_turn(match_id: String, state: GameState, events: Array = []) -> void:
	if base_url == "" or is_submitting_turn():
		return
	if is_busy():
		_http.cancel_request()
		_pending_kind = ""
	var body := {
		"player_id": player_id,
		"state_json": SaveManager.serialize_state(state),
		"turn": state.turn,
		"current_player_id": state.current_player_id,
		"winner_id": state.winner_id,
		"events": events,
	}
	_send("turn", "/matches/%s/turn" % match_id.uri_encode(), HTTPClient.METHOD_POST, body)

func _send(kind: String, path: String, method: int, payload: Dictionary = {}) -> void:
	if base_url == "" or is_busy():
		return
	_pending_kind = kind
	var headers := PackedStringArray(["Content-Type: application/json"])
	if api_key != "":
		headers.append("Authorization: Bearer " + api_key)
	var body_str := "" if method == HTTPClient.METHOD_GET else JSON.stringify(payload)
	var err := _http.request(base_url.rstrip("/") + path, headers, method, body_str)
	if err != OK:
		_pending_kind = ""
		request_error.emit("Network request failed (%d)." % err)

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var kind := _pending_kind
	_pending_kind = ""
	if result != HTTPRequest.RESULT_SUCCESS:
		request_error.emit("Offline or server unreachable — Solo & Weekly Challenge still work offline.")
		return
	var raw := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(raw) if raw != "" else {}
	if response_code < 200 or response_code >= 300:
		var detail := "Server error (%d)" % response_code
		if parsed is Dictionary and (parsed as Dictionary).has("detail"):
			detail = str((parsed as Dictionary)["detail"])
		request_error.emit(detail)
		return
	if not (parsed is Dictionary):
		request_error.emit("Invalid server response.")
		return
	var data: Dictionary = parsed
	match kind:
		"host", "join":
			match_ready.emit(data)
		"poll":
			match_polled.emit(data)
		"turn":
			turn_uploaded.emit(data)
		"list":
			var items: Array = data.get("matches", [])
			matches_loaded.emit(items)
		"delete":
			match_deleted.emit(str(data.get("deleted", "")))
