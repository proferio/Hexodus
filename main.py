import json
import os
import secrets
import sqlite3
import string
from datetime import datetime, timezone
from typing import Any

from fastapi import Depends, FastAPI, Header, HTTPException, Query
from pydantic import BaseModel

DB_PATH = os.environ.get("DB_PATH", "poly_strategy.db")
API_KEY = os.environ.get("API_KEY", "").strip()

app = FastAPI(title="Hexodus Backend", version="0.1.0")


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
                updated_at TEXT NOT NULL
            )
            """
        )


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
    state_json: str


class JoinMatchReq(BaseModel):
    player_id: str
    player_name: str = "Player 2"
    code: str = ""
    quick_match: bool = False
    fallback_state_json: str = ""


class SubmitTurnReq(BaseModel):
    player_id: str
    state_json: str
    turn: int
    current_player_id: int
    winner_id: int = -1
    events: list[dict[str, Any]] = []


def _match_summary(row: sqlite3.Row, include_state: bool = False) -> dict[str, Any]:
    out: dict[str, Any] = {
        "match_id": row["id"],
        "code": row["code"],
        "is_public": bool(row["is_public"]),
        "status": row["status"],
        "player0_id": row["player0_id"],
        "player0_name": row["player0_name"],
        "player1_id": row["player1_id"],
        "player1_name": row["player1_name"],
        "current_player_id": row["current_player_id"],
        "turn": row["turn"],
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
    with _get_conn() as conn:
        code = _gen_room_code(conn)
        conn.execute(
            """
            INSERT INTO matches (
                id, code, is_public, status, player0_id, player0_name,
                state_json, updated_at
            ) VALUES (?, ?, ?, 'WAITING', ?, ?, ?, ?)
            """,
            (match_id, code, 1 if req.is_public else 0, req.player_id, req.player_name[:24], req.state_json, now),
        )
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
    res = _match_summary(row, include_state=True)
    res["slot"] = 0
    return res


@app.post("/matches/join", dependencies=[Depends(_verify_key)])
def join_match(req: JoinMatchReq) -> dict[str, Any]:
    now = datetime.now(timezone.utc).isoformat()
    with _get_conn() as conn:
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
                WHERE is_public = 1 AND status = 'WAITING' AND player0_id != ?
                ORDER BY updated_at ASC LIMIT 1
                """,
                (req.player_id,),
            ).fetchone()
            if row is None:
                if not req.fallback_state_json:
                    raise HTTPException(status_code=404, detail="No open matches found")
                match_id = secrets.token_hex(8)
                code = _gen_room_code(conn)
                conn.execute(
                    """
                    INSERT INTO matches (
                        id, code, is_public, status, player0_id, player0_name,
                        state_json, updated_at
                    ) VALUES (?, ?, 1, 'WAITING', ?, ?, ?, ?)
                    """,
                    (match_id, code, req.player_id, req.player_name[:24], req.fallback_state_json, now),
                )
                row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
                res = _match_summary(row, include_state=True)
                res["slot"] = 0
                return res
        else:
            raise HTTPException(status_code=400, detail="Provide code or quick_match=true")

        if row["player0_id"] == req.player_id:
            res = _match_summary(row, include_state=True)
            res["slot"] = 0
            return res
        if row["player1_id"] == req.player_id:
            res = _match_summary(row, include_state=True)
            res["slot"] = 1
            return res
        if row["status"] != "WAITING" or row["player1_id"]:
            raise HTTPException(status_code=409, detail="Match already full")

        conn.execute(
            """
            UPDATE matches
            SET player1_id = ?, player1_name = ?, status = 'ACTIVE', updated_at = ?
            WHERE id = ?
            """,
            (req.player_id, req.player_name[:24], now, row["id"]),
        )
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (row["id"],)).fetchone()

    res = _match_summary(row, include_state=True)
    res["slot"] = 1
    return res


@app.get("/matches", dependencies=[Depends(_verify_key)])
def list_matches(player_id: str = Query(...), limit: int = 15) -> dict[str, Any]:
    with _get_conn() as conn:
        rows = conn.execute(
            """
            SELECT * FROM matches
            WHERE player0_id = ? OR player1_id = ?
            ORDER BY updated_at DESC LIMIT ?
            """,
            (player_id, player_id, max(1, min(limit, 50))),
        ).fetchall()
    items = []
    for r in rows:
        item = _match_summary(r, include_state=False)
        item["slot"] = 0 if r["player0_id"] == player_id else 1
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
        res["slot"] = 0 if row["player0_id"] == player_id else (1 if row["player1_id"] == player_id else -1)
    return res


@app.post("/matches/{match_id}/turn", dependencies=[Depends(_verify_key)])
def submit_turn(match_id: str, req: SubmitTurnReq) -> dict[str, Any]:
    now = datetime.now(timezone.utc).isoformat()
    with _get_conn() as conn:
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Match not found")
        expected_pid = row["player0_id"] if row["current_player_id"] == 0 else row["player1_id"]
        if expected_pid and req.player_id != expected_pid:
            raise HTTPException(status_code=403, detail="Not your turn")
        new_status = "FINISHED" if req.winner_id != -1 else "ACTIVE"
        conn.execute(
            """
            UPDATE matches
            SET state_json = ?, turn = ?, current_player_id = ?, winner_id = ?,
                status = ?, last_events_json = ?, updated_at = ?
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
                match_id,
            ),
        )
        row = conn.execute("SELECT * FROM matches WHERE id = ?", (match_id,)).fetchone()
    return _match_summary(row, include_state=True)
