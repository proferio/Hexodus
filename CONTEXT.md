# Hexodus — Project Context & Recreation Guide

*Last updated: 2026-12-28 | Client Export Metadata: `0.2.0.0` (Windows) / `0.2` build `2` (iOS) | Live Backend: `v0.2.0`*

Hexodus is an isometric turn-based 4X strategy game (inspired by Polytopia with Civilization-style diplomacy, synergy economies, and asymmetric tribes) built with **Godot Engine 4.7.2 (`gl_compatibility`)** and a **FastAPI + SQLite** backend hosted on **Railway**.

---

## 1. Repository & Hosting Topology

> **Unified Git Repository:** Both the Railway FastAPI backend (at repo root) and the Godot 4.7.2 client (under `client/`) now live in the single public GitHub repo `https://github.com/proferio/Hexodus.git` (`main`). API credentials are externalized into gitignored `client/secrets.cfg`.

| Component | Local Path / Remote | Status |
|---|---|---|
| **Unified Git Repo (Client + Backend)** | `C:\Users\MACN\.gemini\antigravity\scratch\Hexodus` -> `https://github.com/proferio/Hexodus.git` (`main`) | Tracked & synced |
| **Godot Client Root** | `C:\Users\MACN\.gemini\antigravity\scratch\Hexodus\client` (`project.godot`) | Tracked in Git under `client/` |
| **Backend (Railway Auto-Deploy Root)** | `C:\Users\MACN\.gemini\antigravity\scratch\Hexodus` (`main.py`, `Procfile`, `requirements.txt`) | Live `v0.2.0` (auto-deploys on push to `main`) |
| **Local Secret Config (gitignored)** | `client/secrets.cfg` (template: `client/secrets.cfg.example`) | Local-only (also falls back to `user://secrets.cfg` or `HEXODUS_API_KEY`) |
| **Legacy Pre-Move Folder** | `C:\Users\MACN\.gemini\antigravity\scratch\poly-strategy` | Superseded by `Hexodus\client` (holds previous `build/` zips) |
| **Runtime User Data (Windows)** | `%APPDATA%\Godot\app_userdata\Hexodus\` (`autosave.json`, `profile.json`, `mp_profile.json`, `match_logs\*.jsonl`, `feedback.jsonl`, `settings.cfg`, `visual_style.cfg`) | Local client persistence (`user://`) |

### Railway Environment Variables
- `DB_PATH=/data/poly_strategy.db` (persistent Railway Volume mounted at `/data`)
- `API_KEY=<configured in Railway service variables & client MultiplayerClient/TelemetryClient>` (keep out of public source / never commit secrets to docs)

---

## 2. Environment Setup & Commands to Recreate Everything

### Prerequisites
- **Godot Engine:** `4.7.2-stable` (Windows console binary used during development: `Godot_v4.7.2-stable_win64_console.exe`)
- **Godot Export Templates:** `4.7.2.stable` installed under `%APPDATA%\Godot\export_templates\4.7.2.stable`
- **Git** (for backend repo & future client repo)
- **Python 3.11+** (only needed for running/testing the FastAPI backend locally; packages in `backend/requirements.txt`: `fastapi>=0.115.0`, `uvicorn[standard]>=0.32.0`)
- **macOS + Xcode** (required on Mac to compile/sign `build/ios/Hexodus.xcodeproj` for iPad TestFlight / App Store)

### Run Headless Regression Suite (Client + Engine + AI + UI)
```powershell
& "C:\Path\To\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Users\MACN\.gemini\antigravity\scratch\Hexodus\client" --script tests/regression_checks.gd
```
Expect exit code `0`, zero `SCRIPT ERROR` / `ERROR:` lines, and `ALL REGRESSION CHECKS PASSED`.

### Export Standalone Windows Build & Package Zip
```powershell
& "C:\Path\To\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Users\MACN\.gemini\antigravity\scratch\Hexodus\client" --export-release "Windows Desktop" "build/Hexodus.exe"
Compress-Archive -Path "client\build\Hexodus.exe", "client\build\RELEASE_NOTES_0.2.txt" -DestinationPath "client\build\Hexodus_0.2.zip" -Force
```
*(Preset `Windows Desktop` includes `secrets.cfg`, excludes `backend/*,tests/*`, and embeds the `.pck` into `Hexodus.exe`.)*

### Run Backend Locally
```bash
cd Hexodus   # repo root contains main.py, Procfile, requirements.txt
python -m venv .venv && source .venv/bin/activate   # or .venv\Scripts\activate on Windows
pip install -r requirements.txt
export DB_PATH=./poly_strategy.db
export API_KEY=dev-local-key
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```
Deployments to `https://hexodus-production.up.railway.app` trigger automatically whenever commits are pushed to `origin main` on `https://github.com/proferio/Hexodus.git`. `Procfile` runs:
```
web: uvicorn main:app --host 0.0.0.0 --port ${PORT:-8000}
```

### iOS / iPad Export Setup
- `export_presets.cfg` `[preset.1]` (`platform="iOS"`):
  - `application/bundle_identifier="com.proferio.hexodus"`
  - `application/targeted_device_family=2` (iPad)
  - `renderer/rendering_method.mobile="gl_compatibility"`, landscape/touch config in `project.godot`
  - Uses `res://assets/app_icon.png` (`1024x1024` RGB PNG with **no alpha channel** for App Store Connect compliance).
  - Before archiving in Xcode on macOS, populate `application/app_store_team_id` and provisioning profile UUIDs in `export_presets.cfg`.

---

## 3. Architecture & File Map

### Engine & Data (`core/`)
| File | Role |
|---|---|
| `core/game_types.gd` | Enums (`Terrain`, `GameMode`, `Difficulty`, `AIDoctrine`, `MapType`, `TribeId`, `TechId`, `UnitType`, `ShipType`, `CityPerk`, `BuildingType`, `MonumentId`, `ResourceType`), `UNIT_STATS`, `SHIP_INFO`, `TECH_INFO`, `RESOURCE_INFO`, `ABILITY_GLOSSARY`, `get_tech_detail_text()`, map sizing helpers (`12x12`..`36x36`, up to 8 bots / 9 players) |
| `core/game_engine.gd` | Authoritative rules engine: procedural map generation (Continents, Archipelago 4-way Main Ocean connectivity, Water World compact islands, Drylands), movement/pathing/embarkation/bridges, combat & retaliation + splash + Mind Bender conversion + Cloak infiltration, **capital-takeover immediate player elimination**, **cross-city/cross-tribe Sawmill/Windmill/Forge/Market synergy**, **Construction-gated Demolish**, auto-recovery on `end_turn()`, score/rating calculation |
| `core/game_state.gd` | Match state model, territory/income calculation (cities, trade routes, Market bonuses, peace treaties, embassies), turn score history snapshots |
| `core/tile_model.gd` | Per-tile terrain, resource, building, city/capital metadata, walls, parks, temples, monuments |
| `core/unit_model.gd` | Unit stats, HP/veteran/promotion, ship tier, hidden stealth flag, turn action flags |
| `core/player_state.gd` | Player treasury, stars, tribe, tech tree, explored tiles, diplomacy (`peace_treaties`, `embassies`), stats |
| `core/ai_controller.gd` | 4-doctrine AI (`RUSH`, `BOOM`, `SIEGE`, `NAVAL`): combined-arms training balance, Focus Fire & Knight Persist chains, balanced Scout/Sub/Bomber fleets, map-aware tech filtering (skips dead naval techs on dry maps), safe rear Roads, late-game Temple/Giant star sinks, coalition surrender (`_check_ai_resign`), cityless bot cleanup, early `get_surrender_offer_info()` |
| `core/weekly_challenge.gd` | Deterministic 7-day weekly challenge rotation (daily scenario seed, map style, rivals, strategy tip) |
| `core/save_manager.gd` | `user://autosave.json` serialization/deserialization; auto-clears on match end (`winner_id != -1`) |
| `core/profile_manager.gd` | Local `user://profile.json` progression: ELO, W/L, tribe stars & best ratings, weekly challenge day totals |
| `core/multiplayer_client.gd` | HTTP client (`8s` timeout) to Railway backend for 2–10p async online matches (`player_id` persisted in `user://mp_profile.json`) |
| `core/telemetry_client.gd` | HTTP client (`6s` timeout) for match telemetry, feedback, `/scores`, `/leaderboard` (Perfection/Might/ELO/Weekly) with offline queue & fallback signals |
| `core/match_logger.gd` | Writes per-match JSONL telemetry & AI action logs to `user://match_logs/` for bot auditing |
| `core/balance_simulator.gd` | Headless AI-vs-AI match simulator exporting `user://sim_results.csv` |

### UI, Rendering & Audio (`scenes/`)
| File | Role |
|---|---|
| `scenes/main.gd` & `scenes/main.tscn` | Root HUD controller, TopBar stat chips (`TURN`, `STARS`, `UNITS`, `Score/Rank`), scrollable bottom action strip, **Rivals Offer Surrender** banner, reusable `_confirm_overlay` (Disband & Replace Match), fair single-step **Undo Move**, single-tap End Turn with floating `+HP` auto-recovery text, debounce + pause autosave |
| `scenes/board_view.gd` | Isometric renderer with layered terrain, split `_units_layer` & `_overlay`, Whale `+10★` indicators, **Mind Bender & Cloak boat badges**, 1-to-1 Bridges, hover/pin combat previews, fast `state_changed=false` click path |
| `scenes/board_style_modern.gd` | Modern zoomable vector renderer with pre-baked 2× (`192×144`) terrain/fog textures, distinct Raft/Scout/Submarine/Bomber ship silhouettes, and Mind Bender / Cloak Raft crew styling |
| `scenes/iso_art*.gd` & `scenes/pixel_art.gd` | Classic isometric sprite atlas + PixelLab custom PNG loader (`assets/sprites/`) |
| `scenes/camera_controller.gd` | Pan/zoom controller with micro-jitter deadzone, pinch guard, and touch long-press combat preview |
| `scenes/title_overlay.gd` | Startup menu overlay embedding `res://assets/menu_hero.png`, Continue/New Game/Challenge/Online/Leaderboard/Tutorial/Guide |
| `scenes/tech_tree_modal.gd` | Scrollable 3-tier tech tree with dynamic 2-pass non-overlapping card layout & tap-to-inspect detail panel |
| `scenes/setup_modal.gd` | Solo New Game config (map size scaled by bot count up to 8 bots / 36×36, difficulty, tribe, mode, Online/Resign tab) |
| `scenes/challenge_modal.gd` | Weekly Challenge 7-day board & launch UI |
| `scenes/leaderboard_modal.gd` | 4-tab global leaderboard (`Perfection`, `Might`, `ELO`, `Weekly`) sized for 4:3 iPad (`620×450`) with offline fallback |
| `scenes/diplomacy_modal.gd` | Peace treaties, war declaration, embassies |
| `scenes/online_modal.gd` | Online match lobby browser, quick match, room codes, turn timer |
| `scenes/feedback_modal.gd` | In-game tester bug/feedback submission |
| `scenes/match_graph.gd` | End-of-game turn-by-turn score chart inside `VictoryModal` |
| `scenes/sfx_player.gd` | Procedural synthesizer SFX (13 sound keys) + looping ambient playmode music (defaults to muted) |

### Backend (`backend/` — GitHub Repo `proferio/Hexodus`)
- `backend/main.py` (`v0.2.0`): FastAPI app backed by SQLite with `/health`, `/events`, `/stats`, `/admin` (HTML match inspector), `/matches` (2–10p async lobbies, 120s turn timer, resign, stale cleanup), `/scores`, `/leaderboard` (`perfection`, `might`, `elo`, `weekly` cumulative per-day best), `/players/{player_id}`.
- `backend/requirements.txt`, `backend/Procfile`, `backend/README.md`, `backend/.gitignore`.

### Tests (`tests/`)
- `tests/regression_checks.gd`: Comprehensive automated headless SceneTree suite (~250+ assertions) covering combat, naval disembark/ports/whales, bridges, diplomacy/embassies, tech tree layout/details, UI modals/confirmations, map generation, capital elimination, cross-city synergy, Construction-gated Demolish, AI tactics/macro/surrender, SaveManager round-trips, and audio.

---

## 4. Current Status & Recent Milestones
All recent features are implemented and verified passing `tests/regression_checks.gd` (exit code `0`):
- **Core Rules & Polytopia Fidelity:**
  - 5 balanced tribes (`Azure`, `Nord`, `Dune`, `Krag`, `Tide`), 21 techs, 12 unit types including `Airship` and `Dagger`, 4 ship classes (`Raft`, `Scout`, `Submarine`, `Bomber`).
  - **Capital Takeover Elimination:** Capturing a player's last owned capital immediately eliminates them (`is_alive = false`), erases all their units, turns remaining cities neutral, clears treaties/embassies, and ends the match when all rivals or the human player falls.
  - **Cross-City Synergy:** Sawmills, Windmills, Forges, and Markets count adjacent Lumber Huts, Farms, and Mines across friendly and enemy borders, crediting/deducting pop directly on the synergy building's owning city.
  - **Tech-Gated Demolish:** `destroy_building` requires **Construction** (`TechId.CONSTRUCTION`).
  - **QoL:** Automatic End-Turn HP recovery with floating `+HP` feedback (no manual Recover button), confirmation modal on both **Disband Unit** and **Replace Match in Progress**, fair anti-fog-peek **Undo Move**, single-tap End Turn, `Seasons` currently disabled (`GameTypes.SEASONS_ENABLED = false`).
- **Visuals & UX:**
  - Dual **Modern** (default, pre-baked fast vector) and **Classic** (pixel-art) styles toggleable live.
  - Distinct silhouettes across all 4 ship tiers + unmistakable **Mind Bender** (purple/cyan `+`) and **Cloak** (hooded stealth) passenger badges on boats in both styles.
  - Two-pass dynamic **TechTreeModal** spacing prevents card overlap across all DPIs.
  - Apple-compliant `1024×1024` RGB app icon (`assets/app_icon.png`) and panoramic title hero (`assets/menu_hero.png`).
- **AI & Anti-Mop-Up Pacing:**
  - Combined-arms training balance, Bomber/Scout/Sub fleet mixing, dry-map naval-tech avoidance, safe rear Roads, late-game Temple/Giant star sinks, coalition surrender in Might & Domination, cityless bot cleanup, and optional **Rivals Offer Surrender** (`Accept Victory` / `Keep Playing`) banner.

---

## 5. Pending Tasks & Next Steps

> **Release Priority Shift (2026-12-30):** Primary release target is now **PC / Steam** (Windows desktop with borderless fullscreen by default + Windowed toggle via `F11` / `Alt+Enter`, `Menu ▾`, and Title screen, saved in `user://settings.cfg`). iPad / iOS support (`stretch/aspect="expand"`, `export_presets.cfg` `[preset.1]`, safe-area margins) is intentionally preserved as a secondary platform option.

1. **Steam / Windows Desktop Polish & Re-export (`v0.2.1`):**
   - Desktop display mode added (`Borderless Fullscreen` default on PC + `Windowed` toggle + `Quit to Desktop` in Title & `Menu ▾`, hidden on iOS/Android).
   - Re-run `--export-release "Windows Desktop"` and re-zip to include the latest fixes (`TechTreeModal` spacing, cross-city synergy, Construction-gated Demolish, and Fullscreen/Windowed mode).
   - Optional next step for Steam: integrate Steamworks (`GodotSteam`) for Steam Overlay, Cloud Saves, and Achievements.
2. ~~**Put the Full Godot Client Under Git**~~ *(Completed 2026-12-28: moved under `client/` in `proferio/Hexodus`, API key externalized to gitignored `client/secrets.cfg`, open `client/project.godot` in Godot going forward.)*
3. **Backend Security Hardening Before Public Launch (Steam / Public):**
   - Right now client `MultiplayerClient` / `TelemetryClient` share the same `API_KEY` used by `/admin` and `/stats`. Before public release, split `ADMIN_API_KEY` from the public client gameplay key and add basic rate limiting on `/matches`, `/scores`, and `/events`.
4. **Deferred — iPad TestFlight Build & Narrow-Screen Polish (Kept Ready):**
   - Slightly trim TopBar chip widths / padding around `1024px` width for 4:3 iPads.
   - Export `[preset.1]` (`build/ios/Hexodus.xcodeproj`) on macOS when ready to ship on iPad as well.
5. **Future Gameplay Polish (Optional):**
   - Review fresh `match_logs/` from `v0.2+` games after combined-arms/surrender updates.
   - Revisit and optionally re-enable balanced `SEASONS_ENABLED` rules later if desired.
