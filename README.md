# Hexodus

Isometric turn-based 4X strategy game built with **Godot Engine 4.7.2 (`gl_compatibility`)** and a **FastAPI + SQLite** backend hosted on **Railway**.

## Repository Layout
- `/` (root) — FastAPI + SQLite backend (`main.py`, `Procfile`, `requirements.txt`) kept at root for zero-change Railway auto-deploy (`https://hexodus-production.up.railway.app`).
- `/client/` — Complete Godot 4.7.2 game client (`project.godot`, `export_presets.cfg`, `core/`, `scenes/`, `assets/`, `tests/`).
- `CONTEXT.md` — Full architecture, rules status, setup/export commands, and roadmap.

## Quick Start (Godot Client)
1. Copy `client/secrets.cfg.example` to `client/secrets.cfg` and set your Railway `api_key` (gitignored).
2. Open `client/project.godot` in **Godot 4.7.2-stable**, or run headless tests:
   ```powershell
   Godot_v4.7.2-stable_win64_console.exe --headless --path client --script tests/regression_checks.gd
   ```

## Backend Endpoints (Railway)
- `GET /health` — health check
- `POST /events` — ingests `match_end` and `feedback` JSON from Godot's `TelemetryClient`
- `GET /stats` — returns recent matches and feedback (requires `API_KEY`)
- `GET /admin` — HTML match & telemetry inspector (requires `API_KEY`)
- `/matches*` — 2–10 player async online multiplayer lobbies & 120s turn timer
- `POST /scores` & `GET /leaderboard` — `perfection`, `might`, `elo`, and `weekly` cumulative challenge leaderboards
- `GET /players/{player_id}` — player profile & ELO rank

## Railway Environment Variables
- `DB_PATH=/data/poly_strategy.db` (attach a Railway Volume mounted at `/data`)
- `API_KEY=<your-secret-token>`
