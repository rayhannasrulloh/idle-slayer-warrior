# IDLE SLAYER WARRIOR

Open-source, mobile-first 2D pixel-art **idle action RPG** built with **Godot 4.6** and **Aseprite**, designed to deploy to both **Web (Vercel + Cloudflare DNS)** and **Android (APK)** with optional **Supabase** cloud saves.

> Hobby / non-commercial open-source project. Runs completely **offline (`LOCAL_ONLY` mode)** out of the box if no Supabase credentials are configured.
>
> **Live Web Build:** https://idle-slayer-warrior.vercel.app

![IDLE SLAYER WARRIOR Gameplay Demo](docs/media/demo.gif)

## Features (`v0.1.0`)

- **Mobile-first `360x640` Portrait Combat:** Pooled parallax meadow stages, `FARMING` <-> `BOSS_FIGHT` loop, 4 tintable grayscale VFX, and global `VCR OSD Mono` pixel font.
- **Deep Idle Progression:** `BigNumber` scaling past `1e308`, 7 Gold Enhancements, Level-up Growth Points, 6 Weapons (Shard enhance + cascading `5->1` `Batch Combine`), 8 Skills across 4 triggers with 3 presets, Weapon/Skill Summon gacha, 10 Milestone Quests, **Promotion Ranks (`Wood` -> `Mythril`, up to `300x` ATK/HP)**, and **Offline Rewards (`50%` efficiency, `8h` cap)**.
- **Optional Cloud & Anti-Cheat RPCs:** Dual-mode `LOCAL_ONLY` or Supabase Cloud with RLS, leaderboard, and server-authoritative `rpc_summon`, `rpc_batch_combine`, and `rpc_claim_offline_reward` (`SECURITY DEFINER` + row locking + server clock/RNG).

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
- `docs/` — [PLAN.md](docs/PLAN.md), [BALANCE_DESIGN.md](docs/BALANCE_DESIGN.md), [ASSET_SPEC.md](docs/ASSET_SPEC.md)

## Quick Start (Local / Offline Mode)

1. Open `godot/project.godot` in **Godot 4.6.2**.
2. Leave `godot/config.gd` absent (or blank `SUPABASE_URL`) to run automatically in `LOCAL_ONLY` mode (`user://save.json`).
3. Press **Play**.

To enable cloud saves, the public leaderboard, and server-authoritative economy RPCs:
1. Create a free Supabase project and run [0001_init.sql](supabase/migrations/0001_init.sql), [0002_rpc_anticheat.sql](supabase/migrations/0002_rpc_anticheat.sql), and [0003_grants.sql](supabase/migrations/0003_grants.sql) in order inside the **SQL Editor** (creates RLS-protected `player_saves` and `leaderboard_entries`, integrity trigger, `rpc_summon` / `rpc_batch_combine` / `rpc_claim_offline_reward`, and explicit `anon`/`authenticated` table grants).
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
$godot = "C:\Games\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe"

# Web (single-threaded, no COOP/COEP headers required)
New-Item -ItemType Directory -Force build/web | Out-Null
& $godot --headless --path godot --export-release "Web" "../build/web/index.html"
Copy-Item web/vercel.json build/web/vercel.json -Force

# Android Debug APK (portrait, arm64-v8a)
New-Item -ItemType Directory -Force build/android | Out-Null
& $godot --headless --path godot --export-debug "Android" "../build/android/idle-slayer-warrior.apk"

# Install on a USB-connected Android device
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r build/android/idle-slayer-warrior.apk
```

Deploy `build/web/` to Vercel Hobby (with Cloudflare set to **DNS-only / Grey Cloud**).

### Release `v0.1.0` Artifacts & Tests

- See [CHANGELOG.md](CHANGELOG.md) for the full `v0.1.0` summary.
- Headless tests: `Godot_v4.6.2-stable_win64_console.exe --headless --path godot --script res://tests/test_runner.gd` (also enforced in [.github/workflows/ci.yml](.github/workflows/ci.yml)).
- Web build (`build/web/`): single-threaded Release (`GODOT_THREADS_ENABLED = false`, no COOP/COEP headers).
- Android build (`build/android/idle-slayer-warrior.apk`): portrait `arm64-v8a`, `targetSdkVersion=35`, signed with Godot debug keystore (never commit production keystores).

## Licenses

- **Code, scripts, shaders, configs:** [MIT License](LICENSE)
- **Original art & assets (`art_source/`, `godot/assets/`):** [CC0 1.0 Universal](LICENSE-ASSETS) (public domain — free to use, modify, and redistribute without attribution)
- **Third-party assets (if any):** listed in [CREDITS.md](CREDITS.md)
