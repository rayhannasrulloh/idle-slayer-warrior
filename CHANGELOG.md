# Changelog

All notable changes to **IDLE SLAYER WARRIOR** are documented in this file.

## [0.2.0] - 2026-12-21

### Added
- **Retro Audio System (`AudioManager`):** Original CC0 1.0 procedural chiptune WAVs generated via `scripts/gen_audio.py` (10 pooled SFX + loopable 8s `bgm_meadow.wav`), persistent `user://audio.cfg` prefs, Web autoplay gesture unlock, and `SFX` / `BGM` toggles inside the **`CLOUD, RANK & AUDIO`** popup.
- **3 New Biomes & 3 Unique Zone Bosses (CC0 1.0 Aseprite):**
  - `Mossy Hollow` (`bg_hollow`, Stages 6–10) → **`Mire Colossus`**
  - `Ashen Ridge` (`bg_ridge`, Stages 11–20) → **`Ember Titan`**
  - `Obsidian Keep` (`bg_keep`, Stages 21+) → **`Dread Sentinel`**
  - Automatic 4-layer parallax biome switching when entering a new zone (`CombatLoop._apply_zone_biome`).
- **24 Sub-Grade Weapons (`IV -> III -> II -> I`) & Farming Drops:**
  - Expanded `godot/data/weapons.json` and `SummonSystem.gd` to 24 ordered tiers (`common_4`..`mythic_1`) with strictly monotonic ATK bonuses and `5->1` cascading `Batch Combine`.
  - Automatic v1–v3 → v4 save migration (`SAVE_VERSION = 4`, mapping legacy ungraded IDs to `_4`).
  - Stage farming drops on mob kills (`0.1%–0.5%` tier-appropriate weapon, `2.5%` Shards) plus `5%` bonus weapon drop on boss clears.
  - Supabase migration `supabase/migrations/0004_v020_weapons.sql` updating `rpc_summon` and `rpc_batch_combine` to all 24 weapon tiers with server-side legacy ID migration.
- **AoE Floating Damage Stagger:** `DamageTextPool` staggers simultaneous nearby damage/loot labels vertically and horizontally so AoE bursts never collide.
- **Release Tooling & Web Cache Busting:**
  - `scripts/build_web.ps1`: renames `index.{js,wasm,pck,audio.worklet.js,audio.position.worklet.js}` to content-hashed `index.<hash>.*`, rewrites `index.html`, and emits `version.json` (`no-cache` in `web/vercel.json`) so CDN `immutable` caching never serves stale bundles.
  - `scripts/create_release_keystore.ps1` & `scripts/build_android.ps1`: creates Android release keystores strictly outside the Git repo and builds signed release APKs via `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars (or debug APK when unset). Bumped Android preset to `0.2.0` (`version/code=2`).

## [0.1.0] - 2026-12-21

Initial public-ready milestone covering Phases 0–6 (`MIT` code, `CC0 1.0` original art assets).

### Added
- **Foundation & Art (Phases 0–1):** Godot 4.6.2 portrait project (`360x640`, `Compatibility` renderer, `Nearest` filtering), safe-area & Android Back handling, 32-color palette, and original `.aseprite` + PNG/JSON sprite sheets (hero with weapon anchor, 6 weapon tiers, slime, goblin, Stone Warden boss, parallax meadow, 4 grayscale tintable VFX, 9-slice UI kit).
- **Offline Combat & Progression (Phases 2–3):** `BigNumber` arbitrary-exponent math, multiplicative damage buckets, pooled enemies/VFX/damage numbers, `FARMING` <-> `BOSS_FIGHT` loop, 7 Gold Enhancements (Execute unlocks at Stage 20), Level-up Growth Points, 6 weapons with Shard enhance & cascading `5->1` `Batch Combine`, 8 starter skills across 4 trigger types with 3 presets, Weapon & Skill Summon gacha, 10 milestone quests, and atomic `user://save.json` persistence (`SAVE_VERSION = 3` with v1/v2 migration).
- **Typography & Dual Export (Phase 4):** Global `VCR OSD Mono` theme, single-threaded Web export (`build/web/`, no COOP/COEP headers required) with `web/vercel.json`, and signed portrait `arm64-v8a` Android debug APK (`build/android/idle-slayer-warrior.apk`).
- **Optional Supabase Cloud Sync (Phase 5):** `0001_init.sql` with RLS on `player_saves` and `leaderboard_entries`, anonymous auth with auto-refresh, throttled sync (`3 min` + immediate milestones), conflict resolution, `RANK` popup UI, keepalive workflow, and automatic `LOCAL_ONLY` fallback.
- **Hardening, Promotions & Offline Rewards (Phase 6):**
  - 7 **Promotion Ranks** (`Wood` -> `Mythril`, `1x` to `300x` ATK & HP + EXP/Gold bonuses) with timed `PROMO_TRIAL` boss encounters and diamond milestone rewards.
  - Deterministic **Offline Rewards** (`50%` efficiency, `8h` cap, `1m` minimum) with startup popup supporting both `LOCAL_ONLY` and server-clock cloud claims.
  - Anti-cheat PostgreSQL hardening (`supabase/migrations/0002_rpc_anticheat.sql`): `rpc_summon`, `rpc_batch_combine`, and `rpc_claim_offline_reward` (`SECURITY DEFINER`, `FOR UPDATE` row locks, server RNG/clock, `authenticated`-only grants) plus server-owned `last_offline_claim_at` integrity trigger.
  - GitHub Actions CI workflow (`.github/workflows/ci.yml`) validating JSON data, SQL RLS/RPC security, workflow YAML, repo hygiene, and headless Godot 4.6.2 unit tests.
  - Native `360x640` gameplay demo GIF (`docs/media/demo.gif`).
