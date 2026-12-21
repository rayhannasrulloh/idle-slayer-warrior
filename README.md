# IDLE SLAYER WARRIOR

Open-source, mobile-first 2D pixel-art **idle action RPG** built with **Godot 4.6** and **Aseprite**, designed to deploy to both **Web (Vercel + Cloudflare DNS)** and **Android (APK)** with optional **Supabase** cloud saves.

> Hobby / non-commercial open-source project. Runs completely **offline (`LOCAL_ONLY` mode)** out of the box if no Supabase credentials are configured.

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

To enable cloud saves and the public leaderboard:
1. Create a free Supabase project and run [0001_init.sql](supabase/migrations/0001_init.sql) in the **SQL Editor** (creates `player_saves` and `leaderboard_entries` with RLS enabled).
2. Enable **Anonymous Sign-Ins** under **Authentication → Providers → Anonymous Sign-Ins**.
3. Copy `godot/config.example.gd` to `godot/config.gd` and fill in your Supabase URL and `anon` (publishable) key. Never commit `service_role` keys.
4. Optional: add repository Secrets `SUPABASE_URL` and `SUPABASE_ANON_KEY` so `.github/workflows/supabase-keepalive.yml` pings the project every 3 days (prevents free-tier 7-day auto-pause; safe no-op if secrets are unset).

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

## Licenses

- **Code, scripts, shaders, configs:** [MIT License](LICENSE)
- **Original art & assets (`art_source/`, `godot/assets/`):** [CC0 1.0 Universal](LICENSE-ASSETS) (public domain — free to use, modify, and redistribute without attribution)
- **Third-party assets (if any):** listed in [CREDITS.md](CREDITS.md)
