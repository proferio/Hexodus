import json
import os
import secrets
import sqlite3
import string
from datetime import datetime, timedelta, timezone
from typing import Any

from fastapi import Depends, FastAPI, Header, HTTPException, Query
from fastapi.responses import HTMLResponse
from pydantic import BaseModel

DB_PATH = os.environ.get("DB_PATH", "poly_strategy.db")
API_KEY = os.environ.get("API_KEY", "").strip()

app = FastAPI(title="Hexodus Backend", version="0.2.0")


def _get_conn() -> sqlite3.Connection:
    db_dir = os.path.dirname(DB_PATH)
    if db_dir:
        os.makedirs(db_dir, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def _init_db() -> None:
    with _get_conn() as conn:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS events (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                event_type TEXT NOT NULL,
                created_at TEXT NOT NULL,
                payload_json TEXT NOT NULL
            )
            """
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS matches (
                id TEXT PRIMARY KEY,
                code TEXT UNIQUE NOT NULL,
                is_public INTEGER NOT NULL DEFAULT 0,
                status TEXT NOT NULL DEFAULT 'WAITING',
                player0_id TEXT NOT NULL,
                player0_name TEXT NOT NULL,
                player1_id TEXT NOT NULL DEFAULT '',
                player1_name TEXT NOT NULL DEFAULT '',
                current_player_id INTEGER NOT NULL DEFAULT 0,
                turn INTEGER NOT NULL DEFAULT 1,
                winner_id INTEGER NOT NULL DEFAULT -1,
                state_json TEXT NOT NULL,
                last_events_json TEXT NOT NULL DEFAULT '[]',
                updated_at TEXT NOT NULL,
                max_players INTEGER NOT NULL DEFAULT 2,
                players_json TEXT NOT NULL DEFAULT '[]'
            )
            """
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS player_profiles (
                player_id TEXT PRIMARY KEY,
                display_name TEXT NOT NULL,
                elo INTEGER NOT NULL DEFAULT 1000,
                wins INTEGER NOT NULL DEFAULT 0,
                losses INTEGER NOT NULL DEFAULT 0,
                best_score INTEGER NOT NULL DEFAULT 0,
                best_rating INTEGER NOT NULL DEFAULT 0,
                updated_at TEXT NOT NULL
            )
            """
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS leaderboard_entries (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                player_id TEXT NOT NULL,
                display_name TEXT NOT NULL,
                mode INTEGER NOT NULL,
                tribe_id INTEGER NOT NULL,
                score INTEGER NOT NULL,
                rating_pct INTEGER NOT NULL,
                stars INTEGER NOT NULL,
                turn INTEGER NOT NULL,
                won INTEGER NOT NULL,
                is_online INTEGER NOT NULL DEFAULT 0,
                challenge_week TEXT NOT NULL DEFAULT '',
                challenge_day TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL
            )
            """
        )
        for col_sql in (
            "ALTER TABLE matches ADD COLUMN max_players INTEGER NOT NULL DEFAULT 2",
            "ALTER TABLE matches ADD COLUMN players_json TEXT NOT NULL DEFAULT '[]'",
            "ALTER TABLE matches ADD COLUMN turn_started_at TEXT NOT NULL DEFAULT ''",
            "ALTER TABLE leaderboard_entries ADD COLUMN challenge_week TEXT NOT NULL DEFAULT ''",
            "ALTER TABLE leaderboard_entries ADD COLUMN challenge_day TEXT NOT NULL DEFAULT ''",
        ):
            try:
                conn.execute(col_sql)
            except sqlite3.OperationalError:
                pass


_init_db()


def _verify_key(
    authorization: str | None = Header(default=None),
    apikey: str | None = Header(default=None),
    key: str | None = Query(default=None),
) -> None:
    if not API_KEY:
        return
    token = ""
    if authorization and authorization.lower().startswith("bearer "):
        token = authorization[7:].strip()
    elif apikey:
        token = apikey.strip()
    elif key:
        token = key.strip()
    if token != API_KEY:
        raise HTTPException(status_code=401, detail="Invalid or missing API key")


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/events", status_code=201, dependencies=[Depends(_verify_key)])
def ingest_event(payload: dict[str, Any]) -> dict[str, Any]:
    event_type = str(payload.get("type", "unknown"))
    created_at = datetime.now(timezone.utc).isoformat()
    with _get_conn() as conn:
        cur = conn.execute(
            "INSERT INTO events (event_type, created_at, payload_json) VALUES (?, ?, ?)",
            (event_type, created_at, json.dumps(payload)),
        )
        return {"ok": True, "id": cur.lastrowid}


@app.get("/stats", dependencies=[Depends(_verify_key)])
def get_stats(limit: int = 50) -> dict[str, Any]:
    with _get_conn() as conn:
        rows = conn.execute(
            "SELECT id, event_type, created_at, payload_json FROM events ORDER BY id DESC LIMIT ?",
            (max(1, min(limit, 200)),),
        ).fetchall()

    matches: list[dict[str, Any]] = []
    feedback: list[dict[str, Any]] = []
    for row in rows:
        data = json.loads(row["payload_json"])
        if row["event_type"] == "match_end":
            matches.append(data)
        elif row["event_type"] == "feedback":
            feedback.append(data)

    wins = sum(1 for m in matches if m.get("winner_id") == 0)
    return {
        "total_matches_recent": len(matches),
        "human_wins_recent": wins,
        "recent_matches": matches[:20],
        "recent_feedback": feedback[:20],
    }


_CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def _gen_room_code(conn: sqlite3.Connection) -> str:
    for _ in range(12):
        code = "".join(secrets.choice(_CODE_ALPHABET) for _ in range(6))
        if not conn.execute("SELECT 1 FROM matches WHERE code = ?", (code,)).fetchone():
            return code
    return secrets.token_hex(3).upper()


class CreateMatchReq(BaseModel):
    player_id: str
    player_name: str = "Player 1"
    is_public: bool = False
    max_players: int = 2
    state_json: str


class JoinMatchReq(BaseModel):
    player_id: str
    player_name: str = "Player 2"
    code: str = ""
    quick_match: bool = False
    max_players: int = 2
    fallback_state_json: str = ""


class SubmitTurnReq(BaseModel):
    player_id: str
    state_json: str
    turn: int
    current_player_id: int
    winner_id: int = -1
    events: list[dict[str, Any]] = []


class ResignMatchReq(BaseModel):
    player_id: str


class ScoreSubmitReq(BaseModel):
    player_id: str
    display_name: str = "Commander"
    mode: int = 0
    tribe_id: int = 0
    score: int = 0
    rating_pct: int = 0
    stars: int = 0
    turn: int = 1
    won: bool = False
    is_online: bool = False
    challenge_week: str = ""
    challenge_day: str = ""


def _ensure_profile(conn: sqlite3.Connection, player_id: str, display_name: str) -> sqlite3.Row:
    now = datetime.now(timezone.utc).isoformat()
    clean_name = (display_name or "Commander")[:24]
    row = conn.execute("SELECT * FROM player_profiles WHERE player_id = ?", (player_id,)).fetchone()
    if row is None:
        conn.execute(
            "INSERT INTO player_profiles (player_id, display_name, elo, wins, losses, best_score, best_rating, updated_at) VALUES (?, ?, 1000, 0, 0, 0, 0, ?)",
            (player_id, clean_name, now),
        )
        row = conn.execute("SELECT * FROM player_profiles WHERE player_id = ?", (player_id,)).fetchone()
    elif clean_name and row["display_name"] != clean_name:
        conn.execute("UPDATE player_profiles SET display_name = ?, updated_at = ? WHERE player_id = ?", (clean_name, now, player_id))
    return row


def _update_online_elo(conn: sqlite3.Connection, players: list[dict[str, Any]], winner_slot: int) -> None:
    if winner_slot < 0 or len(players) < 2:
        return
    winner_entry = next((p for p in players if int(p.get("slot", -1)) == winner_slot), None)
    if not winner_entry or not winner_entry.get("id"):
        return
    w_id = str(winner_entry["id"])
    w_row = _ensure_profile(conn, w_id, str(winner_entry.get("name", "Player")))
    w_elo = int(w_row["elo"])
    w_games = int(w_row["wins"]) + int(w_row["losses"])
    k_w = 32 if w_games < 15 else 20
    now = datetime.now(timezone.utc).isoformat()

    total_delta = 0.0
    losers = [p for p in players if int(p.get("slot", -1)) != winner_slot and p.get("id")]
    if not losers:
        return
    for lp in losers:
        l_id = str(lp["id"])
        if l_id == w_id:
            continue
        l_row = _ensure_profile(conn, l_id, str(lp.get("name", "Player")))
        l_elo = int(l_row["elo"])
        l_games = int(l_row["wins"]) + int(l_row["losses"])
        k_l = 32 if l_games < 15 else 20
        exp_w = 1.0 / (1.0 + 10.0 ** ((l_elo - w_elo) / 400.0))
        gain_w = k_w * (1.0 - exp_w)
        loss_l = k_l * (1.0 - exp_w)
        total_delta += gain_w
        new_l_elo = max(100, round(l_elo - loss_l))
        conn.execute(
            "UPDATE player_profiles SET elo = ?, losses = losses + 1, updated_at = ? WHERE player_id = ?",
            (new_l_elo, now, l_id),
        )
    avg_gain = total_delta / float(max(1, len(losers)))
    new_w_elo = max(100, round(w_elo + avg_gain))
    conn.execute(
        "UPDATE player_profiles SET elo = ?, wins = wins + 1, updated_at = ? WHERE player_id = ?",
        (new_w_elo, now, w_id),
    )


def _parse_players(row: sqlite3.Row) -> list[dict[str, Any]]:
    raw = row["players_json"] if "players_json" in row.keys() else "[]"
    players: list[dict[str, Any]] = json.loads(raw or "[]")
    if not players and row["player0_id"]:
        players.append({"slot": 0, "id": row["player0_id"], "name": row["player0_name"]})
        if row["player1_id"]:
            players.append({"slot": 1, "id": row["player1_id"], "name": row["player1_name"]})
    return players


def _find_slot(players: list[dict[str, Any]], player_id: str) -> int:
    for p in players:
        if p.get("id") == player_id:
            return int(p.get("slot", -1))
    return -1


def _cleanup_stale_matches(conn: sqlite3.Connection) -> None:
    now = datetime.now(timezone.utc)
    wait_cutoff = (now - timedelta(minutes=60)).isoformat()
    active_cutoff = (now - timedelta(days=7)).isoformat()
    conn.execute(
        "DELETE FROM matches WHERE status = 'WAITING' AND updated_at < ?",
        (wait_cutoff,),
    )
    conn.execute(
        "DELETE FROM matches WHERE status = 'ACTIVE' AND updated_at < ?",
        (active_cutoff,),
    )


def _match_summary(row: sqlite3.Row, include_state: bool = False) -> dict[str, Any]:
    players = _parse_players(row)
    max_p = int(row["max_players"]) if "max_players" in row.keys() else 2
    turn_limit_sec = 120
    turn_started = row["turn_started_at"] if "turn_started_at" in row.keys() else ""
    turn_remaining = turn_limit_sec
    if row["status"] == "ACTIVE" and turn_started:
        try:
            elapsed = (datetime.now(timezone.utc) - datetime.fromisoformat(turn_started)).total_seconds()
            turn_remaining = max(0, int(turn_limit_sec - elapsed))
        except ValueError:
            pass
    out: dict[str, Any] = {
        "match_id": row["id"],
        "code": row["code"],
        "is_public": bool(row["is_public"]),
        "status": row["status"],
        "max_players": max_p,
        "player_count": len(players),
        "players": players,
        "player0_id": row["player0_id"],
        "player0_name": row["player0_name"],
        "player1_id": row["player1_id"],
        "player1_name": row["player1_name"],
        "current_player_id": row["current_player_id"],
        "turn": row["turn"],
        "turn_limit_sec": turn_limit_sec,
        "turn_remaining_sec": turn_remaining,
        "winner_id": row["winner_id"],
        "updated_at": row["updated_at"],
    }
    if include_state:
        out["state_json"] = row["state_json"]
        out["last_events"] = json.loads(row["last_events_json"] or "[]")
    return out


@app.post("/matches", status_code=201, dependencies=[Depends(_verify_key)])
def create_match(req: CreateMatchReq) -> dict[str, Any]:
    match_id = secrets.token_hex(8)
    now = datetime.now(timezone.utc).isoformat()
    max_p = max(2, min(req.max_players, 10))
    players = [{"slot": 0, "id": req.player_id, "name": req.player_name[:24]}]
    with _get_conn() as conn:
        code = _gen_room_code(conn)
        conn.execute(
            """
            INSERT INTO matches (
                id, code, is_public, status, player0_id, player0_name,
                state_json, updated_at, max_players, players_json
            ) VALUES (?, ?, ?, 'WAITING', ?, ?, ?, ?, ?, ?)
            """,
            (match_id, code, 1 if req.is_public else 0, req.player_id, req.player_name[:24], req.state_json, now, max_p, json.dumps(players)),
        )
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
    res = _match_summary(row, include_state=True)
    res["slot"] = 0
    return res


@app.post("/matches/join", dependencies=[Depends(_verify_key)])
def join_match(req: JoinMatchReq) -> dict[str, Any]:
    now = datetime.now(timezone.utc).isoformat()
    with _get_conn() as conn:
        _cleanup_stale_matches(conn)
        row: sqlite3.Row | None = None
        if req.code.strip():
            clean_code = req.code.strip().upper()
            row = conn.execute("SELECT * FROM matches WHERE code = ?", (clean_code,)).fetchone()
            if row is None:
                raise HTTPException(status_code=404, detail=f"Room code '{clean_code}' not found")
        elif req.quick_match:
            row = conn.execute(
                """
                SELECT * FROM matches
                WHERE is_public = 1 AND status = 'WAITING' AND players_json NOT LIKE ?
                ORDER BY updated_at ASC LIMIT 1
                """,
                (f'%"{req.player_id}"%',),
            ).fetchone()
            if row is None:
                if not req.fallback_state_json:
                    raise HTTPException(status_code=404, detail="No open matches found")
                match_id = secrets.token_hex(8)
                code = _gen_room_code(conn)
                max_p = max(2, min(req.max_players, 10))
                players = [{"slot": 0, "id": req.player_id, "name": req.player_name[:24]}]
                conn.execute(
                    """
                    INSERT INTO matches (
                        id, code, is_public, status, player0_id, player0_name,
                        state_json, updated_at, max_players, players_json
                    ) VALUES (?, ?, 1, 'WAITING', ?, ?, ?, ?, ?, ?)
                    """,
                    (match_id, code, req.player_id, req.player_name[:24], req.fallback_state_json, now, max_p, json.dumps(players)),
                )
                row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
                res = _match_summary(row, include_state=True)
                res["slot"] = 0
                return res
        else:
            raise HTTPException(status_code=400, detail="Provide code or quick_match=true")

        players = _parse_players(row)
        existing_slot = _find_slot(players, req.player_id)
        if existing_slot != -1:
            res = _match_summary(row, include_state=True)
            res["slot"] = existing_slot
            return res

        max_p = int(row["max_players"]) if "max_players" in row.keys() else 2
        if row["status"] != "WAITING" or len(players) >= max_p:
            raise HTTPException(status_code=409, detail="Match already full")

        new_slot = len(players)
        players.append({"slot": new_slot, "id": req.player_id, "name": req.player_name[:24]})
        new_status = "ACTIVE" if len(players) >= max_p else "WAITING"
        p1_id = players[1]["id"] if len(players) > 1 else row["player1_id"]
        p1_name = players[1]["name"] if len(players) > 1 else row["player1_name"]

        turn_start_val = now if new_status == "ACTIVE" else (row["turn_started_at"] if "turn_started_at" in row.keys() else "")
        conn.execute(
            """
            UPDATE matches
            SET player1_id = ?, player1_name = ?, status = ?, players_json = ?, turn_started_at = ?, updated_at = ?
            WHERE id = ?
            """,
            (p1_id, p1_name, new_status, json.dumps(players), turn_start_val, now, row["id"]),
        )
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (row["id"],)).fetchone()

    res = _match_summary(row, include_state=True)
    res["slot"] = new_slot
    return res


@app.get("/matches", dependencies=[Depends(_verify_key)])
def list_matches(player_id: str = Query(...), limit: int = 15) -> dict[str, Any]:
    with _get_conn() as conn:
        _cleanup_stale_matches(conn)
        rows = conn.execute(
            """
            SELECT * FROM matches
            WHERE player0_id = ? OR player1_id = ? OR players_json LIKE ?
            ORDER BY updated_at DESC LIMIT ?
            """,
            (player_id, player_id, f'%"{player_id}"%', max(1, min(limit, 50))),
        ).fetchall()
    items = []
    for r in rows:
        item = _match_summary(r, include_state=False)
        item["slot"] = _find_slot(item["players"], player_id)
        items.append(item)
    return {"matches": items}


@app.get("/matches/{match_id}", dependencies=[Depends(_verify_key)])
def get_match(match_id: str, player_id: str = Query(default="")) -> dict[str, Any]:
    with _get_conn() as conn:
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
    if row is None:
        raise HTTPException(status_code=404, detail="Match not found")
    res = _match_summary(row, include_state=True)
    if player_id:
        res["slot"] = _find_slot(res["players"], player_id)
    return res


@app.post("/matches/{match_id}/turn", dependencies=[Depends(_verify_key)])
def submit_turn(match_id: str, req: SubmitTurnReq) -> dict[str, Any]:
    now = datetime.now(timezone.utc).isoformat()
    with _get_conn() as conn:
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Match not found")
        players = _parse_players(row)
        cur = int(row["current_player_id"])
        expected_pid = players[cur]["id"] if cur < len(players) else ""
        if expected_pid and req.player_id != expected_pid:
            raise HTTPException(status_code=403, detail="Not your turn")
        new_status = "FINISHED" if req.winner_id != -1 else row["status"]
        was_finished = row["status"] == "FINISHED"
        conn.execute(
            """
            UPDATE matches
            SET state_json = ?, turn = ?, current_player_id = ?, winner_id = ?,
                status = ?, last_events_json = ?, turn_started_at = ?, updated_at = ?
            WHERE id = ?
            """,
            (
                req.state_json,
                req.turn,
                req.current_player_id,
                req.winner_id,
                new_status,
                json.dumps(req.events),
                now,
                now,
                match_id,
            ),
        )
        if not was_finished and new_status == "FINISHED" and req.winner_id != -1:
            _update_online_elo(conn, players, int(req.winner_id))
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
    return _match_summary(row, include_state=True)


@app.post("/matches/{match_id}/resign", dependencies=[Depends(_verify_key)])
def resign_match(match_id: str, req: ResignMatchReq) -> dict[str, Any]:
    now = datetime.now(timezone.utc).isoformat()
    with _get_conn() as conn:
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Match not found")
        players = _parse_players(row)
        slot = _find_slot(players, req.player_id)
        if slot == -1:
            raise HTTPException(status_code=403, detail="Not a participant in this match")
        state_obj = json.loads(row["state_json"])
        st_players = state_obj.get("players", [])
        if 0 <= slot < len(st_players):
            st_players[slot]["is_alive"] = False
        # Pick winner: if WAITING or 2P, award to other player (or slot 0 if alone); if FFA, check remaining alive
        alive_slots = [p["slot"] for p in players if 0 <= p["slot"] < len(st_players) and st_players[p["slot"]].get("is_alive", True)]
        winner_id = int(row["winner_id"])
        new_status = row["status"]
        cur_pid = int(row["current_player_id"])
        if row["status"] == "WAITING" and len(players) <= 1:
            new_status = "FINISHED"
            winner_id = slot
        elif len(alive_slots) <= 1:
            winner_id = alive_slots[0] if alive_slots else (1 if slot == 0 else 0)
            new_status = "FINISHED"
        elif cur_pid == slot and alive_slots:
            cur_pid = alive_slots[0]
        state_obj["winner_id"] = winner_id
        state_obj["current_player_id"] = cur_pid
        was_finished = row["status"] == "FINISHED"
        conn.execute(
            """
            UPDATE matches
            SET state_json = ?, current_player_id = ?, winner_id = ?, status = ?, updated_at = ?
            WHERE id = ?
            """,
            (json.dumps(state_obj), cur_pid, winner_id, new_status, now, match_id),
        )
        if not was_finished and new_status == "FINISHED" and winner_id != -1:
            _update_online_elo(conn, players, int(winner_id))
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
    return _match_summary(row, include_state=True)


@app.delete("/matches/{match_id}", dependencies=[Depends(_verify_key)])
def delete_match(match_id: str, player_id: str = Query(...)) -> dict[str, Any]:
    with _get_conn() as conn:
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Match not found")
        players = _parse_players(row)
        if _find_slot(players, player_id) == -1:
            raise HTTPException(status_code=403, detail="Not a participant in this match")
        conn.execute("DELETE FROM matches WHERE id = ?", (match_id,))
    return {"ok": True, "deleted": match_id}


@app.post("/scores", status_code=201, dependencies=[Depends(_verify_key)])
def submit_score(req: ScoreSubmitReq) -> dict[str, Any]:
    now = datetime.now(timezone.utc).isoformat()
    clean_name = (req.display_name or "Commander")[:24]
    with _get_conn() as conn:
        prof = _ensure_profile(conn, req.player_id, clean_name)
        best_sc = max(int(prof["best_score"]), int(req.score))
        best_rt = max(int(prof["best_rating"]), int(req.rating_pct))
        conn.execute(
            "UPDATE player_profiles SET display_name = ?, best_score = ?, best_rating = ?, updated_at = ? WHERE player_id = ?",
            (clean_name, best_sc, best_rt, now, req.player_id),
        )
        conn.execute(
            """
            INSERT INTO leaderboard_entries
            (player_id, display_name, mode, tribe_id, score, rating_pct, stars, turn, won, is_online, challenge_week, challenge_day, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                req.player_id,
                clean_name,
                int(req.mode),
                int(req.tribe_id),
                int(req.score),
                int(req.rating_pct),
                int(req.stars),
                int(req.turn),
                1 if req.won else 0,
                1 if req.is_online else 0,
                (req.challenge_week or "")[:16],
                (req.challenge_day or "")[:16],
                now,
            ),
        )
        updated = conn.execute("SELECT * FROM player_profiles WHERE player_id = ?", (req.player_id,)).fetchone()
        rank_row = conn.execute("SELECT COUNT(*) + 1 AS r FROM player_profiles WHERE elo > ?", (int(updated["elo"]),)).fetchone()
        return {
            "ok": True,
            "elo": int(updated["elo"]),
            "wins": int(updated["wins"]),
            "losses": int(updated["losses"]),
            "best_score": int(updated["best_score"]),
            "rank": int(rank_row["r"]) if rank_row else 1,
        }


@app.get("/leaderboard", dependencies=[Depends(_verify_key)])
def get_leaderboard(
    board: str = Query(default="perfection"),
    tribe: int = Query(default=-1),
    period: str = Query(default="all"),
    week: str = Query(default=""),
    limit: int = Query(default=30),
) -> dict[str, Any]:
    lim = max(1, min(limit, 100))
    with _get_conn() as conn:
        if board == "weekly":
            iso = datetime.now(timezone.utc).isocalendar()
            target_week = (week or f"{iso.year}-W{iso.week:02d}")[:16]
            rows = conn.execute(
                """
                SELECT player_id,
                       MAX(display_name) AS display_name,
                       SUM(day_best) AS total_points,
                       COUNT(*) AS days_completed
                FROM (
                    SELECT player_id,
                           display_name,
                           challenge_day,
                           MAX(score) AS day_best
                    FROM leaderboard_entries
                    WHERE challenge_week = ? AND challenge_day != ''
                    GROUP BY player_id, challenge_day
                )
                GROUP BY player_id
                ORDER BY total_points DESC, days_completed DESC
                LIMIT ?
                """,
                (target_week, lim),
            ).fetchall()
            return {"board": board, "week": target_week, "rows": [dict(r) for r in rows]}

        if board == "elo":
            rows = conn.execute(
                """
                SELECT player_id, display_name, elo, wins, losses, best_score, best_rating
                FROM player_profiles
                ORDER BY elo DESC, wins DESC, best_score DESC
                LIMIT ?
                """,
                (lim,),
            ).fetchall()
            return {"board": board, "rows": [dict(r) for r in rows]}

        mode_filter = 2 if board == "perfection" else 0
        conds = ["mode = ?"]
        params: list[Any] = [mode_filter]
        if tribe >= 0:
            conds.append("tribe_id = ?")
            params.append(tribe)
        if period == "weekly":
            cutoff = (datetime.now(timezone.utc) - timedelta(days=7)).isoformat()
            conds.append("created_at >= ?")
            params.append(cutoff)
        where_sql = " AND ".join(conds)
        rows = conn.execute(
            f"""
            SELECT player_id, display_name, MAX(score) AS score, MAX(rating_pct) AS rating_pct,
                   MAX(stars) AS stars, tribe_id, turn, won, is_online, created_at
            FROM leaderboard_entries
            WHERE {where_sql}
            GROUP BY player_id, tribe_id
            ORDER BY score DESC, rating_pct DESC
            LIMIT ?
            """,
            (*params, lim),
        ).fetchall()
        return {"board": board, "rows": [dict(r) for r in rows]}


@app.get("/players/{player_id}", dependencies=[Depends(_verify_key)])
def get_player_profile(player_id: str) -> dict[str, Any]:
    with _get_conn() as conn:
        row = conn.execute("SELECT * FROM player_profiles WHERE player_id = ?", (player_id,)).fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Player not found")
        rank_row = conn.execute("SELECT COUNT(*) + 1 AS r FROM player_profiles WHERE elo > ?", (int(row["elo"]),)).fetchone()
        res = dict(row)
        res["rank"] = int(rank_row["r"]) if rank_row else 1
        return res


@app.get("/admin/data", dependencies=[Depends(_verify_key)])
def admin_data(limit: int = 100) -> dict[str, Any]:
    with _get_conn() as conn:
        _cleanup_stale_matches(conn)
        ev_rows = conn.execute(
            "SELECT id, event_type, created_at, payload_json FROM events ORDER BY id DESC LIMIT ?",
            (max(1, min(limit, 300)),),
        ).fetchall()
        mp_rows = conn.execute(
            "SELECT * FROM matches ORDER BY updated_at DESC LIMIT 50"
        ).fetchall()

    matches: list[dict[str, Any]] = []
    match_logs: list[dict[str, Any]] = []
    feedback: list[dict[str, Any]] = []
    for row in ev_rows:
        data = json.loads(row["payload_json"])
        data["_id"] = row["id"]
        data["_created_at"] = row["created_at"]
        if row["event_type"] == "match_end":
            matches.append(data)
        elif row["event_type"] == "match_log":
            match_logs.append(data)
        elif row["event_type"] == "feedback":
            feedback.append(data)

    online = [_match_summary(r, include_state=False) for r in mp_rows]
    return {
        "matches": matches,
        "match_logs": match_logs,
        "feedback": feedback,
        "online_matches": online,
    }


@app.delete("/admin/matches/{match_id}", dependencies=[Depends(_verify_key)])
def admin_delete_match(match_id: str) -> dict[str, Any]:
    with _get_conn() as conn:
        conn.execute("DELETE FROM matches WHERE id = ?", (match_id,))
    return {"ok": True, "deleted": match_id}


@app.get("/admin", response_class=HTMLResponse, dependencies=[Depends(_verify_key)])
def admin_dashboard() -> str:
    return """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>Hexodus Admin</title>
<style>
  body { margin:0; font-family: system-ui, -apple-system, sans-serif; background:#0b1018; color:#e5ecf6; padding:20px; }
  h1 { margin:0 0 6px; font-size:22px; color:#7db8ff; }
  h2 { margin:24px 0 10px; font-size:15px; text-transform:uppercase; letter-spacing:0.06em; color:#8fa8c8; }
  .top { display:flex; align-items:center; justify-content:space-between; gap:12px; flex-wrap:wrap; }
  .btn { background:#1c3152; color:#e5ecf6; border:1px solid #3c65a6; padding:7px 14px; border-radius:6px; cursor:pointer; font-size:13px; }
  .btn:hover { background:#274470; }
  .kpis { display:grid; grid-template-columns:repeat(auto-fit,minmax(150px,1fr)); gap:12px; margin-top:16px; }
  .card { background:#131b29; border:1px solid #26354d; border-radius:8px; padding:12px 14px; }
  .card .lbl { font-size:11px; color:#8fa8c8; text-transform:uppercase; }
  .card .val { font-size:22px; font-weight:700; margin-top:4px; color:#fff; }
  table { width:100%; border-collapse:collapse; background:#131b29; border:1px solid #26354d; border-radius:8px; overflow:hidden; font-size:13px; }
  th, td { padding:9px 11px; border-bottom:1px solid #1f2b3f; text-align:left; vertical-align:top; }
  th { background:#172133; color:#9bb4d4; font-weight:600; font-size:12px; }
  tr.clickable { cursor:pointer; }
  tr.clickable:hover { background:#1a263a; }
  .pill { display:inline-block; padding:2px 7px; border-radius:4px; font-size:11px; font-weight:600; }
  .win { background:#163d2b; color:#69f0ae; }
  .loss { background:#3d1b22; color:#ff7b89; }
  .wait { background:#2b3140; color:#b8c7dc; }
  .logbox { margin-top:12px; background:#0f1520; border:1px solid #2c4366; border-radius:8px; padding:14px; display:none; }
  .acts { color:#b6c7de; font-size:12px; line-height:1.45; }
</style>
</head>
<body>
  <div class="top">
    <div>
      <h1>Hexodus Admin Dashboard</h1>
      <div id="sub" style="font-size:12px;color:#8fa8c8;">Loading...</div>
    </div>
    <button class="btn" onclick="loadData()">Refresh</button>
  </div>

  <div class="kpis" id="kpis"></div>

  <h2>Turn-by-Turn Match Logs (Click a match to inspect)</h2>
  <table id="logsTbl"><thead><tr><th>Time</th><th>Difficulty</th><th>Map</th><th>Turns</th><th>Winner</th></tr></thead><tbody></tbody></table>
  <div class="logbox" id="logDrawer"></div>

  <h2>Recent Match Summaries</h2>
  <table id="matchesTbl"><thead><tr><th>Time</th><th>Difficulty</th><th>Map</th><th>Turns</th><th>Score (You vs Bot)</th><th>Cities</th><th>Winner</th></tr></thead><tbody></tbody></table>

  <h2>Player Feedback</h2>
  <table id="fbTbl"><thead><tr><th>Time</th><th>Category</th><th>Rating</th><th>Comment</th><th>Context</th></tr></thead><tbody></tbody></table>

  <h2>Online 1v1 Matches</h2>
  <table id="mpTbl"><thead><tr><th>Code</th><th>Status</th><th>Turn</th><th>Player 0</th><th>Player 1</th><th>Updated</th><th></th></tr></thead><tbody></tbody></table>

<script>
const DIFF = ["Easy", "Normal", "Hard", "Brutal"];
const MAPS = ["Continents", "Archipelago", "Drylands"];
const MODES = ["Might", "Domination", "Perfection"];
const keyParam = new URLSearchParams(location.search).get("key") || "";
let cachedLogs = [];

function esc(s) {
  return String(s ?? "").replace(/[&<>"]/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
}

async function loadData() {
  const res = await fetch("/admin/data?key=" + encodeURIComponent(keyParam));
  if (!res.ok) {
    document.getElementById("sub").textContent = "Auth error (" + res.status + ") — pass ?key=YOUR_API_KEY";
    return;
  }
  const d = await res.json();
  cachedLogs = d.match_logs || [];
  const matches = d.matches || [];
  const fb = d.feedback || [];
  const mp = d.online_matches || [];

  const wins = matches.filter(m => m.winner_id === 0).length;
  const avgTurn = matches.length ? (matches.reduce((a,m) => a + (m.turn||0), 0) / matches.length).toFixed(1) : "—";
  document.getElementById("sub").textContent = "Last updated " + new Date().toLocaleTimeString();
  document.getElementById("kpis").innerHTML = `
    <div class="card"><div class="lbl">Matches Logged</div><div class="val">${matches.length}</div></div>
    <div class="card"><div class="lbl">Human Win Rate</div><div class="val">${matches.length ? Math.round(100*wins/matches.length)+"%" : "—"}</div></div>
    <div class="card"><div class="lbl">Avg Match Turns</div><div class="val">${avgTurn}</div></div>
    <div class="card"><div class="lbl">Full Turn Logs</div><div class="val">${cachedLogs.length}</div></div>
    <div class="card"><div class="lbl">Feedback Items</div><div class="val">${fb.length}</div></div>
    <div class="card"><div class="lbl">Online 1v1 Rooms</div><div class="val">${mp.length}</div></div>
  `;

  document.querySelector("#logsTbl tbody").innerHTML = cachedLogs.length ? cachedLogs.map((lg, idx) => `
    <tr class="clickable" onclick="showLog(${idx})">
      <td>${esc((lg.timestamp||lg._created_at||"").replace("T"," ").slice(0,19))}</td>
      <td>${esc(DIFF[lg.difficulty] ?? lg.difficulty)}</td>
      <td>${esc(MAPS[lg.map_type] ?? lg.map_type)} · ${esc(MODES[lg.mode] ?? "")}</td>
      <td>${esc(lg.turn)}</td>
      <td><span class="pill ${lg.winner_id===0?'win':'loss'}">${lg.winner_id===0?'Human':'Bot'}</span></td>
    </tr>
  `).join("") : '<tr><td colspan="5" style="color:#7d91ad">No full turn logs uploaded yet (finish a match to see turn-by-turn data here).</td></tr>';

  document.querySelector("#matchesTbl tbody").innerHTML = matches.map(m => `
    <tr>
      <td>${esc((m.timestamp||"").replace("T"," ").slice(0,19))}</td>
      <td>${esc(DIFF[m.difficulty] ?? m.difficulty)}</td>
      <td>${esc(MAPS[m.map_type] ?? m.map_type)}</td>
      <td>${esc(m.turn)}</td>
      <td>${esc(m.player_score)} vs ${esc(m.bot_score)}</td>
      <td>${esc(m.player_cities)} vs ${esc(m.bot_cities)}</td>
      <td><span class="pill ${m.winner_id===0?'win':'loss'}">${m.winner_id===0?'Human':'Bot'}</span></td>
    </tr>
  `).join("");

  document.querySelector("#fbTbl tbody").innerHTML = fb.map(f => `
    <tr>
      <td>${esc((f.timestamp||"").replace("T"," ").slice(0,19))}</td>
      <td>${esc(f.category)}</td>
      <td>★ ${esc(f.rating)}/5</td>
      <td>${esc(f.comment)}</td>
      <td style="color:#8fa8c8;font-size:12px">T${esc(f.match_context?.turn)} · ${esc(DIFF[f.match_context?.difficulty] ?? "")} · ${esc(f.match_context?.player_score ?? "")} pts</td>
    </tr>
  `).join("");

  document.querySelector("#mpTbl tbody").innerHTML = mp.map(r => `
    <tr>
      <td><b>${esc(r.code)}</b></td>
      <td><span class="pill ${r.status==='ACTIVE'?'win':'wait'}">${esc(r.status)}</span></td>
      <td>T${esc(r.turn)} (P${esc(r.current_player_id)})</td>
      <td>${esc(r.player0_name)}</td>
      <td>${esc(r.player1_name || "—")}</td>
      <td>${esc((r.updated_at||"").replace("T"," ").slice(0,19))}</td>
      <td><button class="btn" style="background:#4a1d24;border-color:#9e3c48;padding:3px 9px;" onclick="delMatch('${esc(r.match_id)}')">Kill</button></td>
    </tr>
  `).join("");
}

async function delMatch(id) {
  await fetch("/admin/matches/" + encodeURIComponent(id) + "?key=" + encodeURIComponent(keyParam), { method: "DELETE" });
  loadData();
}

function showLog(idx) {
  const lg = cachedLogs[idx];
  const box = document.getElementById("logDrawer");
  const turns = (lg.turns || []).filter(t => t.event === "turn_end");
  box.style.display = "block";
  box.innerHTML = `
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
      <b>Match Turn-by-Turn (${esc(DIFF[lg.difficulty]??"")} · ${esc(MAPS[lg.map_type]??"")} · ${turns.length} turn entries)</b>
      <button class="btn" onclick="document.getElementById('logDrawer').style.display='none'">Close</button>
    </div>
    <table>
      <thead><tr><th>Turn</th><th>Player</th><th>Cities</th><th>Units</th><th>Income</th><th>Explored</th><th>Score</th><th>Actions</th></tr></thead>
      <tbody>
        ${turns.map(t => `
          <tr>
            <td>T${esc(t.turn)}</td>
            <td>${esc(t.player_name)}</td>
            <td>${esc(t.cities)}</td>
            <td>${esc(t.units)}/${esc(t.unit_cap)}</td>
            <td>+${esc(t.income)}★ (★${esc(t.stars)})</td>
            <td>${esc(t.explored)}</td>
            <td>${esc(t.score)}</td>
            <td class="acts">${(t.actions||[]).map(a => "• " + esc(a)).join("<br>") || "<span style='color:#61728a'>(human turn)</span>"}</td>
          </tr>
        `).join("")}
      </tbody>
    </table>
  `;
  box.scrollIntoView({ behavior: "smooth", block: "nearest" });
}

loadData();
</script>
</body>
</html>"""
