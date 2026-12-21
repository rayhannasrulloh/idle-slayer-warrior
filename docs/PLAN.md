# IDLE SLAYER WARRIOR — Master Development Plan

> **Scope:** Open-source, non-commercial hobby 2D pixel-art idle action RPG.
> **Targets:** Mobile-first **portrait (`360 × 640`)** deploying to **Web (Vercel Hobby + Cloudflare DNS)** and **Android (APK)**.
> **Licenses:** Code **`MIT`** (`LICENSE`), original assets **`CC0 1.0`** (`LICENSE-ASSETS`).

## 1. Local Toolchain Verified

- **Aseprite:** `C:\Program Files\Aseprite\Aseprite.exe`
- **Godot:** `C:\Games\Godot_v4.6.2-stable_win64.exe` (export templates `4.6.2.stable` installed)
- **Android Build:** JDK `Temurin17` + Android SDK (`%LOCALAPPDATA%\Android\Sdk`)
- **Git / Python:** `git`, `python` (`3.12`)

## 2. Target Platforms & Technical Constraints

### Web (Vercel Hobby + Cloudflare DNS)
- Renderer: **`Compatibility` (WebGL 2)**.
- Export mode: **Single-Threaded (`Thread Support: OFF`)** — avoids `SharedArrayBuffer` / mandatory `COOP/COEP` headers that block external APIs and break Safari/iOS.
- Vercel Hobby limits: 100 GB Fast Data Transfer/mo, 100 MB max per static file (safe for Godot `.wasm`), non-commercial only (fits hobby open-source).
- `web/vercel.json`: long `Cache-Control` for `.wasm`/`.pck`/`.js` versioned files, `no-cache` for `index.html`.
- Cloudflare: **DNS-only (Grey Cloud)** pointing to Vercel to avoid double-CDN SSL errors. (Future option: host `.wasm`/`.pck` on Cloudflare R2 if traffic grows.)

### Android (APK)
- Orientation: **Portrait** (`sensor_portrait` or `portrait`).
- Handle **display cutouts / safe area** (`DisplayServer.get_display_safe_area()`) so HUD buttons never sit under camera notches or gesture bars.
- Handle **Android Back button** (`NOTIFICATION_WM_GO_BACK_REQUEST`) to close popups/tabs cleanly before exiting.
- Touch targets: minimum comfortable tap area (scaled equivalent of `>= 44px` on device).
- Keep keystore files (`*.keystore`, `*.jks`) strictly out of Git (`.gitignore`).

### Backend (Supabase Free Tier — Optional)
- Dual-mode design: if `SUPABASE_URL` is blank, game automatically runs in **`LOCAL_ONLY`** mode (`user://save.json`, which maps to IndexedDB on Web and app storage on Android).
- Free tier constraints: 500 MB DB, 50k MAU, 5 GB DB egress/mo, **auto-pause after 7 days inactivity**.
- Mitigations:
  - Batch cloud sync (on boss clear, summon, combine, tab hide / `NOTIFICATION_APPLICATION_PAUSED`, or every 3 minutes) to protect the 5 GB egress budget.
  - `.github/workflows/supabase-keepalive.yml` pings a lightweight public endpoint every 3 days.
  - RLS enabled on every table (`auth.uid() = user_id`). Never embed `service_role` in client builds.
  - Move sensitive economy operations (`summon`, `batch_combine`, `offline_reward`) to PostgreSQL RPC (`SECURITY DEFINER`) in Phase 6.

## 3. Repository Structure

```text
idle-slayer-warrior/
├── LICENSE                      # MIT (code)
├── LICENSE-ASSETS               # CC0 1.0 (original assets)
├── README.md
├── CONTRIBUTING.md
├── CREDITS.md
├── .gitignore
├── docs/
│   ├── PLAN.md
│   ├── BALANCE_DESIGN.md
│   └── ASSET_SPEC.md
├── art_source/
│   ├── palette/main_32.gpl
│   ├── characters/
│   ├── weapons/
│   ├── vfx/
│   ├── backgrounds/
│   ├── ui/
│   └── export_assets.ps1
├── godot/
│   ├── project.godot
│   ├── export_presets.cfg       # Web (single-thread) + Android APK
│   ├── config.example.gd
│   ├── assets/                  # sprites, audio, fonts, shaders
│   ├── data/                    # weapons, skills, enemies, stages (.tres / .json)
│   ├── src/
│   │   ├── core/                # BigNumber, GameState, SaveManager, EventBus, AudioManager, Config
│   │   ├── combat/              # CombatLoop, Hero, EnemyPool, BossController, DamageTextPool
│   │   ├── systems/             # StatCalc, EnhanceSystem, EquipCombine, SkillSystem, SummonSystem, OfflineProgress
│   │   ├── net/                 # SupabaseClient (HTTPRequest REST/Auth/RPC)
│   │   └── ui/                  # SafeAreaRoot, HUD, SkillBar, CharacterTab, EquipTab, SkillTab, SummonTab, Popups
│   └── tests/                   # Headless GDScript tests
├── supabase/
│   └── migrations/0001_init.sql
├── web/
│   └── vercel.json
└── .github/
    └── workflows/
        ├── ci.yml
        └── supabase-keepalive.yml
```

## 4. Phased Roadmap & Verification Criteria

| Phase | Deliverables | Verification |
|---|---|---|
| **0. Foundation** | Git repo, MIT + CC0 licenses, docs, Godot 4.6.2 project (`360×640`, `Compatibility`, `Nearest`, Web + Android presets), `config.example.gd`, safe-area root scene | Godot opens/imports headless cleanly with 0 errors |
| **1. Assets Batch 1** | Palette `main_32.gpl` + `hero` (separated `weapon_pivot`), `weapons` (6 tiers), `slime`, `goblin`, `golem_boss`, `bg_meadow` (3 parallax layers), 4 grayscale VFX, `ui_kit` 9-slice, `export_assets.ps1` | All `.aseprite` files exported to `godot/assets/` PNG+JSON; preview sheet verified crisp at nearest filtering |
| **2. Vertical Slice (Offline)** | `BigNumber` + unit tests, `CombatLoop` (`FARMING` ↔ `BOSS_FIGHT`), object pools, 3 starter skills, local save `user://` | Headless tests pass; playable loop advances stages and persists across restart |
| **3. Core Progression** | Gold Enhance, Level-up Growth points, Equipment equip + `Batch Combine`, Owned passive bonuses, Skill slots & 3 presets, Summon gacha, Quests | Combine/equip visually swaps hero weapon; DPS matches `StatCalc` tests |
| **4. Dual Export (Web + APK)** | Build & test Web on Vercel Hobby + debug APK installable on Android phone (`adb`) | Web works on desktop & mobile Chrome; APK respects notch safe-area & Back button |
| **5. Supabase Integration** | `0001_init.sql` + RLS, Guest/Anonymous auth (+ optional email/Google), throttled cloud sync, leaderboard, keepalive workflow | Sync verified across two sessions; unauthorized row reads blocked; `LOCAL_ONLY` fallback works |
| **6. Hardening & `v0.1.0`** | RPC anti-cheat (`summon`, `batch_combine`, `offline_reward`), Promotion tier trials, CI green, demo GIF in README, GitHub Release | Tagged `v0.1.0` with clean Web link and APK artifact notes |
