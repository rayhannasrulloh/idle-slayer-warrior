# Changelog

All notable changes to **IDLE SLAYER WARRIOR** are documented in this file.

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
