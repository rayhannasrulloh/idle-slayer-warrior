# IDLE SLAYER WARRIOR

Open-source, mobile-first 2D pixel-art **idle action RPG** built with **Godot 4.6** and **Aseprite**, designed to deploy to both **Web (Vercel + Cloudflare DNS)** and **Android (APK)** with optional **Supabase** cloud saves.

> Hobby / non-commercial open-source project. Runs completely **offline (`LOCAL_ONLY` mode)** out of the box if no Supabase credentials are configured.
>
> **Live Web Build:** https://idle-slayer-warrior.vercel.app

![IDLE SLAYER WARRIOR Gameplay Demo](docs/media/demo.gif)

## Features

> Latest release: **`v0.4.2`**: 18 hours of offline rewards. `v0.4.1` added hold to upgrade, one-tap skill slots and an early tap on BOSS that counts. See [CHANGELOG.md](CHANGELOG.md).

- **Mobile-first `360x640` portrait combat:** an auto-battling hero cleaving through packs of pooled enemies with a kill-streak counter, a 30-second boss after every wave, 4 tintable grayscale VFX, AoE-staggered damage text and the `VCR OSD Mono` pixel font.
- **8 zones to Stage 200:**
  - `Sunlit Meadow` → `Mossy Hollow` → `Ashen Ridge` → `Obsidian Keep` → `Frostfang Pass` → `Sunken Bastion` → `Stormspire Heights` → `Abyssal Throne`.
  - Past Stage 200 the last zone loops as `+1`, `+2`, … every 50 stages.
  - Each zone has its own parallax background, its own chiptune BGM (crossfaded on zone change), 2 farm mob types and a boss: 12 mob types and 8 bosses in total.
- **Deep idle progression:**
  - `BigNumber` scaling past `1e308`.
  - 7 Gold enhancements (ATK and HP compound per level) and Growth Points.
  - **24 sub-grade weapons** (`common_4` … `mythic_1`) with equipped and owned bonuses, Shard enhance, one trait per rarity line, cascading `5→1` Batch Combine, and zone drop tables up to Legendary and Mythic.
  - 14 skills over 4 elements and 4 trigger types, each with its own icon, with 6 slots and 3 presets.
  - Weapon and skill summons with a card-flip reveal.
- **Promotion ranks `Wood` → `Mythril`** (up to `300x` ATK/HP). Each trial is fought against the boss of its recommended zone.
- **Elemental affinities:** Ember → Frost → Storm → Gale → Ember; counter hits ×1.5, same element ×0.75, zone element shown in the HUD and counter hints in the Skill tab.
- **34 milestone quests**, ending with Mythril, plus **5 daily missions and a 7-day login streak** (reset 00:00 WIB; server-dated in cloud mode).
- **Account linking:** secure a guest save with email + 6-digit code and sign in on another device.
- **Ascension:** from Stage 100, reset stage and Gold for Soul Embers and grow a permanent 7-node tree. Levels, rank, weapons and skills stay.
- **Weekly Rift:** one layered boss with a rule-changing twist per week (8 rules, for example "only Frost skills"), reset Monday 00:00 WIB.
- **Bestiary:** 20 monsters and bosses with art, element, kill count and small milestone rewards.
- **Offline rewards:** `50%` efficiency, `18h` cap (up to `22h` through the Ember tree).
- **Indonesian and English**, switchable in the settings; the first start follows the device language.
- **First-session tips** that show up once, when each system becomes useful (skippable), and **display settings**: damage numbers, screen shake, `12.3K` or `1.23e4` notation, reduce motion.
- **Pacing kept honest by a balance simulator:**
  - About 4 minutes to Copper, about 1 day to Bronze, about 3 weeks to Mythril.
  - The Balance CI workflow fails if the 16-seed median drifts more than ±25%.
- **Optional cloud and anti-cheat:**
  - `LOCAL_ONLY` by default; Supabase cloud saves with RLS, explicit grants and a leaderboard.
  - Server-authoritative `rpc_summon`, `rpc_batch_combine`, `rpc_claim_offline_reward`, `rpc_claim_daily`, `rpc_ascend`, `rpc_buy_ember_node` and `rpc_rift_result` (`SECURITY DEFINER`, row locking, server clock and RNG).
  - Plausibility limits on direct save writes.

Full details: [SPEC.md](SPEC.md) (rules and architecture) and [DESIGN.md](DESIGN.md) (game, art and UX design).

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
1. Create a free Supabase project and run [0001_init.sql](supabase/migrations/0001_init.sql), [0002_rpc_anticheat.sql](supabase/migrations/0002_rpc_anticheat.sql), [0003_grants.sql](supabase/migrations/0003_grants.sql), [0004_v020_weapons.sql](supabase/migrations/0004_v020_weapons.sql), [0005_offline_fix.sql](supabase/migrations/0005_offline_fix.sql), [0006_design_rules.sql](supabase/migrations/0006_design_rules.sql), [0007_upsert_limits_fix.sql](supabase/migrations/0007_upsert_limits_fix.sql), [0008_dailies.sql](supabase/migrations/0008_dailies.sql), [0009_ascension.sql](supabase/migrations/0009_ascension.sql), [0010_skills_v040.sql](supabase/migrations/0010_skills_v040.sql), [0011_rift.sql](supabase/migrations/0011_rift.sql), [0012_offline_12h.sql](supabase/migrations/0012_offline_12h.sql) and [0013_offline_18h.sql](supabase/migrations/0013_offline_18h.sql) in order inside the **SQL Editor** (creates RLS-protected `player_saves` and `leaderboard_entries`, integrity trigger, explicit `anon`/`authenticated` table grants, and 24-weapon `rpc_summon` / `rpc_batch_combine` / `rpc_claim_offline_reward`).
2. Enable **Anonymous Sign-Ins** under **Authentication → Providers → Anonymous Sign-Ins**.
   For account linking (email + 6-digit code): under **Authentication → Emails → Templates**, put `{{ .Token }}` in the *Change Email Address* and *Magic Link* templates, and set up a custom SMTP (Supabase's built-in mailer only sends to your team's addresses and is heavily rate-limited).
3. Copy `godot/config.example.gd` to `godot/config.gd` and fill in your Supabase URL and `anon` (publishable) key. Never commit `service_role` keys.
4. Optional: add repository Secrets `SUPABASE_URL` and `SUPABASE_ANON_KEY` so `.github/workflows/supabase-keepalive.yml` pings the project every 3 days (prevents free-tier 7-day auto-pause; safe no-op if secrets are unset).

> **Security scope:** `summon`, `batch_combine`, and `offline_reward` execute server-side via PostgreSQL RPCs (`FOR UPDATE` row locks, server RNG and server clock; offline time only counts gaps of 5+ minutes since `last_seen_at`). Combat, boss clears, drops and quests are simulated on the client and sync via `player_saves`, where triggers cap how fast `max_stage_reached` and diamonds may grow and keep leaderboard entries within the player's own save. This blocks blatant edits; it is a mitigation, not full server authority.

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

### Tests, Balance Gate & Release Artifacts

- **Headless tests:**
  - Command: `Godot_v4.6.2-stable_win64_console.exe --headless --path godot -s res://tests/test_runner.gd`
  - Covers formulas, saves, cloud deltas, combat, and zone/content integrity. Enforced in [.github/workflows/ci.yml](.github/workflows/ci.yml) together with data, SQL-security and version checks.
- **Balance gate:**
  - Command: `python scripts/balance_check.py --godot <godot_console_exe> --seeds 16 --jobs 8 --check`
  - Runs the pacing simulator (`godot/tests/balance_sim.gd`); also enforced by [.github/workflows/balance.yml](.github/workflows/balance.yml). See [docs/BALANCE_DESIGN.md](docs/BALANCE_DESIGN.md) §4.
- **Web build (`build/web/`):**
  - Single-threaded Release (no COOP/COEP headers needed), with content-hashed bundle filenames (`index.<hash>.*`).
  - Writes a `version.json` for the deployed commit.
- **Android build:**
  - Portrait `arm64-v8a`.
  - Version name comes from `application/config/version` in `godot/project.godot` (the single version source). The current `versionCode` is `4`.
  - Signed release APK: `build/android/idle-slayer-warrior-release.apk`. Debug APK: `idle-slayer-warrior.apk`.
  - Never commit keystores. Device checklist: [docs/QA_ANDROID.md](docs/QA_ANDROID.md).
- **Release notes:** [CHANGELOG.md](CHANGELOG.md). Contributor rules: [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md).

## Licenses

- **Code, scripts, shaders, configs:** [MIT License](LICENSE)
- **Original art & assets (`art_source/`, `godot/assets/`):** [CC0 1.0 Universal](LICENSE-ASSETS) (public domain — free to use, modify, and redistribute without attribution)
- **Third-party assets (if any):** listed in [CREDITS.md](CREDITS.md)
