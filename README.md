# IDLE SLAYER WARRIOR

Open-source, mobile-first 2D pixel-art **idle action RPG** built with **Godot 4.6** and **Aseprite**, designed to deploy to both **Web (Vercel + Cloudflare DNS)** and **Android (APK)** with optional **Supabase** cloud saves.

> Hobby / non-commercial open-source project. Runs completely **offline (`LOCAL_ONLY` mode)** out of the box if no Supabase credentials are configured.
>
> **Live Web Build:** https://idle-slayer-warrior.vercel.app

![IDLE SLAYER WARRIOR Gameplay Demo](docs/media/demo.gif)

## Features (`v0.2.0`)

- **Mobile-first `360x640` Portrait Combat:** 8 seamless parallax zones to Stage 200 (`Sunlit Meadow` → `Abyssal Throne`, looping as `+N` beyond), 12 farm mob types and 8 zone bosses, per-zone BGM with crossfade, 4 tintable grayscale VFX, AoE-staggered damage text, retro SFX/BGM (`AudioManager`), and global `VCR OSD Mono` pixel font.
- **Deep Idle Progression:** `BigNumber` scaling past `1e308`, 7 Gold Enhancements, Level-up Growth Points, **24 Sub-Grade Weapons (`IV->III->II->I`, `common_4`..`mythic_1`)** with Shard enhance, cascading `5->1` `Batch Combine`, & farming drops, 8 Skills across 4 triggers with 3 presets, Weapon/Skill Summon gacha, 10 Milestone Quests, **Promotion Ranks (`Wood` -> `Mythril`, up to `300x` ATK/HP)**, and **Offline Rewards (`50%` efficiency, `8h` cap)**.
- **Optional Cloud & Anti-Cheat RPCs:** Dual-mode `LOCAL_ONLY` or Supabase Cloud with RLS, explicit table grants, leaderboard, and server-authoritative `rpc_summon`, `rpc_batch_combine`, and `rpc_claim_offline_reward` (`SECURITY DEFINER` + row locking + server clock/RNG).

## Stack

- **Art:** Aseprite / LibreSprite (`.aseprite` source + exported `.png` / `.json`)
- **Engine:** Godot 4.6.2 (`Compatibility` renderer / WebGL 2, Single-Threaded Web export, Android APK export)
- **Web Hosting:** Vercel Hobby (`web/vercel.json` long-term asset caching) + Cloudflare DNS (DNS-only)
- **Backend (optional):** Supabase Free Tier (PostgreSQL + Auth + RLS + RPC functions + keepalive cron)

## Project Structure

- `art_source/` — Original `.aseprite` source files, palette (`main_32.gpl`), and batch export script
- `godot/` — Godot 4.6 project (`assets/`, `data/`, `src/`, `tests/`)
- `supabase/` — Database migrations, RLS policies, and RPC functions
- `web/` — Vercel static deployment config
- [SPEC.md](SPEC.md) — technical & functional specification; [DESIGN.md](DESIGN.md) — game, art & UX design; [AGENTS.md](AGENTS.md) — rules and commands for contributors and AI coding agents
- `docs/` — [PLAN.md](docs/PLAN.md), [BALANCE_DESIGN.md](docs/BALANCE_DESIGN.md), [ASSET_SPEC.md](docs/ASSET_SPEC.md), [ROADMAP_v0.3.0.md](docs/ROADMAP_v0.3.0.md), [QA_ANDROID.md](docs/QA_ANDROID.md)

## Quick Start (Local / Offline Mode)

1. Open `godot/project.godot` in **Godot 4.6.2**.
2. Leave `godot/config.gd` absent (or blank `SUPABASE_URL`) to run automatically in `LOCAL_ONLY` mode (`user://save.json`).
3. Press **Play**.

To enable cloud saves, the public leaderboard, and server-authoritative economy RPCs:
1. Create a free Supabase project and run [0001_init.sql](supabase/migrations/0001_init.sql), [0002_rpc_anticheat.sql](supabase/migrations/0002_rpc_anticheat.sql), [0003_grants.sql](supabase/migrations/0003_grants.sql), [0004_v020_weapons.sql](supabase/migrations/0004_v020_weapons.sql), [0005_offline_fix.sql](supabase/migrations/0005_offline_fix.sql), [0006_design_rules.sql](supabase/migrations/0006_design_rules.sql), and [0007_upsert_limits_fix.sql](supabase/migrations/0007_upsert_limits_fix.sql) in order inside the **SQL Editor** (creates RLS-protected `player_saves` and `leaderboard_entries`, integrity trigger, explicit `anon`/`authenticated` table grants, and 24-weapon `rpc_summon` / `rpc_batch_combine` / `rpc_claim_offline_reward`).
2. Enable **Anonymous Sign-Ins** under **Authentication → Providers → Anonymous Sign-Ins**.
3. Copy `godot/config.example.gd` to `godot/config.gd` and fill in your Supabase URL and `anon` (publishable) key. Never commit `service_role` keys.
4. Optional: add repository Secrets `SUPABASE_URL` and `SUPABASE_ANON_KEY` so `.github/workflows/supabase-keepalive.yml` pings the project every 3 days (prevents free-tier 7-day auto-pause; safe no-op if secrets are unset).

> **Security scope (`v0.1.0`):** `summon`, `batch_combine`, and `offline_reward` execute server-side via PostgreSQL RPCs using `FOR UPDATE` row locks, server RNG, and a protected `last_offline_claim_at` server column. Client-simulated idle combat drops, boss clears, and quests continue to sync via `player_saves`.

### Regenerating / Exporting Pixel Art (Optional)

All exported PNG/JSON assets are already committed under `godot/assets/sprites/`, so Aseprite is not required to run Godot. To re-export after editing `.aseprite` files:

```powershell
powershell -ExecutionPolicy Bypass -File art_source/export_assets.ps1
```

Pass `-Regenerate` to rebuild the `.aseprite` source files from `art_source/scripts/` before exporting.

### Exporting Web (Single-Threaded) & Android APK

Requires Godot 4.6.2 export templates (`4.6.2.stable`) and, for Android, JDK 17 + Android SDK configured in Godot Editor Settings (`Export -> Android`). Build outputs land in `build/` (gitignored).

```powershell
# Web (single-threaded + SHA-256 content-hashed cache busting + version.json)
powershell -ExecutionPolicy Bypass -File scripts/build_web.ps1

# Android APK (debug by default; signed release when GODOT_ANDROID_KEYSTORE_RELEASE_* env vars are set)
powershell -ExecutionPolicy Bypass -File scripts/build_android.ps1

# Optional: generate an Android release keystore strictly outside the repo
powershell -ExecutionPolicy Bypass -File scripts/create_release_keystore.ps1

# Install on a USB-connected Android device
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r build/android/idle-slayer-warrior.apk
```

Deploy `build/web/` to Vercel Hobby (with Cloudflare set to **DNS-only / Grey Cloud**).

### Auto-Deploy Web via GitHub Actions

Every push to `main` touching `godot/`, `web/`, `scripts/build_web.ps1`, or [.github/workflows/deploy-web.yml](.github/workflows/deploy-web.yml) automatically exports the single-threaded Godot 4.6.2 Web build (with SHA-256 cache-busted filenames) and deploys it to Vercel Production.

Required **GitHub Actions Secrets** (`Settings → Secrets and variables → Actions`):
- `VERCEL_TOKEN` — Vercel Account Token (`https://vercel.com/account/tokens`)
- `VERCEL_ORG_ID` — from `build/web/.vercel/project.json` (`orgId`)
- `VERCEL_PROJECT_ID` — from `build/web/.vercel/project.json` (`projectId`)
- *(Optional)* `SUPABASE_URL` & `SUPABASE_ANON_KEY` — injected ephemerally into `godot/config.gd` during export so production Web builds run in `CLOUD` mode (never committed).

*(If those secrets are unset, e.g. on forks, the workflow skips cleanly with exit `0`.)*

### Release `v0.2.0` Artifacts & Tests

- See [CHANGELOG.md](CHANGELOG.md) for the full `v0.2.0` & `v0.1.0` summary.
- Headless tests: `Godot_v4.6.2-stable_win64_console.exe --headless --path godot --script res://tests/test_runner.gd` (also enforced in [.github/workflows/ci.yml](.github/workflows/ci.yml)).
- Web build (`build/web/`): single-threaded Release (`GODOT_THREADS_ENABLED = false`, no COOP/COEP headers) with hashed bundle filenames (`index.<hash>.*`).
- Android build (`build/android/idle-slayer-warrior.apk`): portrait `arm64-v8a`, `versionCode=2`, `versionName=0.2.0`, `targetSdkVersion=35` (never commit production keystores).

## Licenses

- **Code, scripts, shaders, configs:** [MIT License](LICENSE)
- **Original art & assets (`art_source/`, `godot/assets/`):** [CC0 1.0 Universal](LICENSE-ASSETS) (public domain — free to use, modify, and redistribute without attribution)
- **Third-party assets (if any):** listed in [CREDITS.md](CREDITS.md)
