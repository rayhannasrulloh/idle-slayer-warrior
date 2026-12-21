# IDLE SLAYER WARRIOR — Roadmap v0.3.0 "Beyond the Keep"

> **Status:** approved (2026-12-21), decisions in §5. M0, M1, M2, M3 (3.1–3.3) and M4 (4.1–4.3) done; 4.4 deferred. **Released as `v0.3.0` on 2026-12-21.** Migration `0008` applied and live-tested (14/14, 2026-12-21). Baseline: `v0.2.2` (Supabase migrations `0001`–`0007`, 242 headless tests).
> **Theme:** turn Stage 21+ into a real journey up to the Mythril promotion (Stage 170), keep player progress safe across devices, and give players a reason to come back every day.

## 1. Where v0.2.2 Stands

| Area | Today | Gap |
|---|---|---|
| Content | 4 zones; **Obsidian Keep covers Stage 21–9999** | Promotions are designed up to Stage 175 (Mythril), but nothing new appears after Stage 21 |
| Enemies | Farm mobs are only `slime` and `goblin` | Little visual variety; enemies have no element although every skill has one |
| Quests | 10 one-time milestones, the last one at Stage 10 | No goals after the first session; no daily loop |
| Audio | 1 BGM (`bgm_meadow`) for every zone | Zones feel the same |
| Accounts | Anonymous Supabase users only | Lost device or cleared browser storage = lost cloud account |
| Balance | Mob HP ×1.24/stage, mob ATK ×1.06/stage; hero HP grows linearly | No tool to check whether Stage 35–175 is reachable in a sane time |
| Release ops | Vercel deploy step is skipped (secrets not set); APK is debug-signed; no Android device QA yet | Manual deploys, sideload-only APK |
| Anti-cheat | Plausibility limits on save writes (`0006`/`0007`) | Mitigation only; combat runs on the client (accepted, see §6) |

## 2. Milestones (recommended order)

Sizes: **S** ≈ ≤1 day, **M** ≈ 2–4 days, **L** ≈ 1–2 weeks of focused work.

### M0 — Release Ops & Device QA (do first)
| # | Item | Size | Done when |
|---|---|---|---|
| 0.1 | Set `VERCEL_TOKEN`, `VERCEL_ORG_ID`, `VERCEL_PROJECT_ID`; make `deploy-web.yml` emit a visible **warning annotation** when it skips | S | A push to `main` deploys without a manual `vercel` run; a skipped deploy is obvious in the Actions UI |
| 0.2 | Release keystore outside the repo (`scripts/create_release_keystore.ps1`) and a signed release APK in GitHub Releases | S | `apksigner verify` shows the release certificate; the debug APK is no longer published |
| 0.3 | Physical Android QA checklist: notch / safe area, Back closes popups then exits with a save, pause/resume save, BGM loop, offline popup | S | Checklist in `docs/QA_ANDROID.md` filled for at least one device |

### M1 — Balance Simulator (gate before adding content)
| # | Item | Size | Done when |
|---|---|---|---|
| 1.1 | Headless simulator `godot/tests/balance_sim.gd`: runs `StatCalc` with a simple "buy the cheapest efficient upgrade" policy and reports time-to-stage and boss win rate per stage | M | ✅ Drives the real `CombatLoop` and systems; table for Stage 1–200 in about 60 s per seed |
| 1.2 | Agree on a pacing target (see §5) and tune `mob_atk`, hero HP sources and promotion `rec_stage` to it | M | ✅ All six promotions within ±25% (16-seed median); 0% of lost boss fights end in death. Details in `docs/BALANCE_DESIGN.md` §4 |
| 1.3 | CI job runs the simulator and fails if pacing drifts beyond the tolerance | S | ✅ `.github/workflows/balance.yml` (16 fixed seeds, runs when balance inputs change) |

### M2 — Content to Stage 200
| # | Item | Size | Done when | Status |
|---|---|---|---|---|
| 2.1 | **5 new zones** replacing the open-ended Obsidian Keep range, all original names and CC0 art: *Obsidian Keep* (21–40), *Frostfang Pass* (41–70), *Sunken Bastion* (71–110), *Stormspire Heights* (111–150), *Abyssal Throne* (151–200) | L | `stages.json` covers 1–200 with no zone reused past its range; Stage 200+ loops the last zone with a "+N" suffix | ✅ 8 zones cover 1–200; Stage 201–250 shows `ABYSSAL THRONE +1`, 251–300 `+2`, … |
| 2.2 | 2 new farm mobs per new zone (32×32) + 1 boss per zone (80×80), via the existing Aseprite Lua pipeline | L | Preview contact sheet reviewed; every zone has ≥ 2 mob types | ✅ 10 mobs + 4 bosses from `art_source/scripts/gen_zones_v030.lua` (bosses share `boss_kit.lua`); Sunlit Meadow now also spawns goblins |
| 2.3 | Per-zone BGM (`scripts/gen_audio.py`) with a short crossfade in `AudioManager` on zone change | M | Each zone has its own loop; no audible gap on zone change | ✅ 7 new loops (6.9–10.7 s, own key and tempo each); 0.8 s crossfade on two players |
| 2.4 | Drop tables up to Legendary/Mythic in late zones; promotion trials use the boss of the trial's recommended zone | S | Data + tests updated | ✅ Legendary from Stormspire, Mythic IV in the Abyssal Throne (balance gate still passes); trials use `GameData.get_trial_boss_id()` |
| 2.5 | Milestone quests extended to Stage 200, Level 150, every promotion rank | S | ≥ 25 milestone quests; the last one needs Mythril | ✅ 28 quests, new `promotion_rank` metric, last = Mythril |

### M3 — Systems
| # | Item | Size | Done when | Status |
|---|---|---|---|---|
| 3.1 | **Elemental affinities:** each enemy gets an element (Ember / Frost / Gale / Storm); counter element ×1.5, same element ×0.75. New `ElementMultiplier` bucket in `BALANCE_DESIGN.md`; zone banner shows the zone element | M | Unit tests for the multiplier; skill tab hints which skills counter the current zone | ✅ Cycle Ember→Frost→Storm→Gale→Ember; zone tag beside the wave bar; skill tab shows COUNTERS / RESISTED; `WEAK` / `RESIST` damage text. Zone toughness `hp_mult` keeps pacing in the gate |
| 3.2 | **Daily missions + login streak:** 5 dailies (kills, skills cast, boss clears, enhance, summon) reset at **00:00 WIB (UTC+7)**; claimed via `rpc_claim_daily` (server date, once per day) so Diamonds stay inside the `0006` growth limits | M | Migration `0008_dailies.sql`; changing the device clock cannot claim twice; works in `LOCAL_ONLY` with the device clock | ✅ `DailySystem` + `dailies.json` (5 dailies, 7-day streak); `0008_dailies.sql` with `rpc_claim_daily`, `daily_claims`, `login_streaks`; CI checks rewards match the SQL. Boss daily counts *challenges* so late-game players can always finish it. Live-tested 14/14 on 2026-12-21 |
| 3.3 | **Account linking:** "Secure account" in the Cloud popup converts the anonymous user to a permanent one with **email + 6-digit OTP** (Supabase Auth), and "Sign in on another device" restores it with the same OTP | M | Device B signs in with OTP and pulls Device A's save; works on Web and Android without deep links | ✅ Client done (`PUT /auth/v1/user` + `verify type=email_change`; `POST /auth/v1/otp` + `verify type=email`). Needs the Supabase email templates to include `{{ .Token }}` and a working SMTP; two-device test pending |
| 3.4 | *(Moved to v0.4.0, §5)* **Ascension (prestige):** unlocks at Stage 100; resets stage and Gold enhancements, keeps weapons/skills/promotion; grants *Soul Embers* from best stage, spent on a permanent bonus tree. Server-side `rpc_ascend` computes Embers; `0006` limits extended to Embers | L | Simulator shows ascending beats pushing at the target point; tests for reset/keep rules | v0.4.0 |

### M4 — Polish & Performance
| # | Item | Size | Done when | Status |
|---|---|---|---|---|
| 4.1 | First-session onboarding: 5 contextual hints (enhance ATK, boss button, equip, summon, skills) shown once | S | Hints stored in save; skippable | ✅ `HintSystem` + TIP banner; `hints_seen` in the save; GOT IT, SKIP TIPS, or doing the action dismisses it |
| 4.2 | Settings: damage numbers on/off, screen shake on/off, number notation (suffix / scientific) | S | Saved in `user://settings.cfg` | ✅ `GameSettings`; three buttons in the *Settings, Cloud & Rank* popup; seeded combat unchanged by them |
| 4.3 | Equip tab refreshes rows in place (like the quest tab) instead of rebuilding 24 rows on shard/equipment changes | S | No node churn per drop; taps never lost | ✅ rows built once, `_refresh_equip_rows()` updates text and buttons |
| 4.4 | *(Optional)* Custom Godot Web export template with 3D disabled to shrink the 36 MB `.wasm` | M | Measured size reduction; CI still builds the official template as fallback | ⏸ Deferred: needs a from-source Emscripten build of Godot and a CI job to maintain it |

## 3. Data & Backend Changes

- **Save:** `SAVE_VERSION = 5` with migration for new fields (`dailies`, `login_streak`, `hints_seen`, `ascension` if 3.4 ships).
- **Supabase:** `0008_dailies.sql` (daily claim RPC, day boundary at 00:00 WIB). Ascension (`rpc_ascend` + Embers limit) moves to v0.4.0. Every new RPC follows the existing pattern: `SECURITY DEFINER`, `set search_path = public, pg_temp`, `revoke ... from public, anon`, `grant execute ... to authenticated`, and a live test script like the one used for `0005`–`0007`.
- **Version:** bump `config/version` to `0.3.0` and Android `version/code` to `5`; CI already checks the CHANGELOG entry.

## 4. Release Checklist for v0.3.0
1. 242+ headless tests and the balance simulator pass in CI.
2. Supabase migrations applied and live-tested (pass/fail table recorded in the PR).
3. Web auto-deployed by `deploy-web.yml` (not manually); `version.json` shows `0.3.0`.
4. Signed release APK attached to the GitHub Release; Android QA checklist filled.
5. README feature list, demo GIF and `CHANGELOG.md` updated.

## 5. Decisions (approved 2026-12-21)
1. **Ascension:** moved to **v0.4.0**. v0.3.0 = content + dailies + account linking.
2. **Pacing target** (calendar time for a regular player, see the profile in `godot/tests/balance_sim.gd`): Copper ≈ 30 min, Iron ≈ 3 h, Bronze ≈ 1 day, Silver ≈ 4 days, Gold ≈ 10 days, Mythril ≈ 3–4 weeks.
   - *M1 revision:* Copper ≈ **4 min** (onboarding gifts always carry a new player to Stage 15 that fast; a 30-minute Copper would need a grindy first session). Recommended stages retuned: Silver 105, Gold 140, Mythril 170.
3. **Account linking:** **email + 6-digit OTP only** (no Google sign-in).
4. **Daily reset:** **00:00 WIB (UTC+7)**.

## 6. Out of Scope for v0.3.0
- Fully server-authoritative combat (would need server simulation of every fight; the `0006` limits stay as the anti-cheat model).
- PvP, guilds, chat.
- Any real-money purchase or ads (the project is non-commercial).
- iOS builds.
