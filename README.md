# Poly Strategy Backend

Lightweight FastAPI + SQLite telemetry & feedback backend for `poly-strategy` (ready to expand for turn-based multiplayer).

## Endpoints
- `GET /health` — health check
- `POST /events` — ingests `match_end` and `feedback` JSON from Godot's `TelemetryClient`
- `GET /stats` — returns recent matches and feedback (pass `?key=YOUR_API_KEY` or `Authorization: Bearer YOUR_API_KEY`)

## Railway Environment Variables
- `DB_PATH=/data/poly_strategy.db` (attach a Railway Volume mounted at `/data`)
- `API_KEY=<your-secret-token>`
