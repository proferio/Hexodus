import json
import os
import sqlite3
from datetime import datetime, timezone
from typing import Any

from fastapi import Depends, FastAPI, Header, HTTPException, Query

DB_PATH = os.environ.get("DB_PATH", "poly_strategy.db")
API_KEY = os.environ.get("API_KEY", "").strip()

app = FastAPI(title="Poly Strategy Backend", version="0.1.0")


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
