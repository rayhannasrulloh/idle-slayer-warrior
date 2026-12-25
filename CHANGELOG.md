# Changelog

All notable changes to **IDLE SLAYER WARRIOR** are documented in this file.

## [Unreleased]

## [0.4.2] - 2026-12-25

### Changed
- **Offline rewards count up to 18 hours** (was 12), and up to 22 with the Banked Coals Ember node. Cloud: **run migration `0013_offline_18h.sql` before deploying this version.**

## [0.4.1] - 2026-12-25

### Added
- **Hold to upgrade.** Hold the button of a Gold enhancement, growth point, weapon level or Ember node to keep upgrading, faster the longer it is held. A tap still buys one.

### Changed
- **Skills go to the first empty slot.** USE no longer needs a target slot and never replaces a skill; with a full bar, REMOVE one first.
- **Offline rewards count up to 12 hours** (was 8), and up to 16 with the Banked Coals Ember node. Cloud: **run migration `0012_offline_12h.sql` before deploying this version.**
- **An early tap on BOSS counts.** Tapping BOSS before the wave is cleared used to do nothing. Now the button turns green and the fight starts as soon as the wave is done. Tap again to cancel.

## [0.4.0] - 2026-12-23

### Added
- **Bahasa Indonesia.** The whole game can be played in Indonesian or English. The first start follows the device language; switch any time in RANK (Settings). Names of zones, monsters, weapons, skills and ranks stay the same in both.
- **Reduce motion.** A setting that turns off particles, cloud drift, lightning, knockback, camera shake and the hero's step into each swing. It does not change fights.
- **Ascension.** From Stage 100, trade the current run for Soul Embers in the new ASCENSION card of the HERO tab. Stage, Gold and Gold enhancements reset; level, rank, weapons, skills, Shards, Diamonds, quests and best stage stay. The confirmation page lists both and its button stays locked for a moment, so a mistap cannot ascend.
- **Weekly Rift.** From Stage 30, one layered boss a week with a rule that changes how you fight, for example "only Frost skills" or "basic attacks deal 80% less damage". Break as many layers as you can in 45 seconds; 1, 3 and 5 layers pay up to 60 Diamonds a week. New Rift every Monday 00:00 WIB. Open it from the QUEST tab.
- **Bestiary.** All 12 monsters and 8 bosses with picture, element, zone and kill count, and three small Diamond rewards each. Existing players get credit for the bosses they already beat.
- **Six milestone quests** for Ascension, the Bestiary and the Rift.
- Cloud: the server decides the Rift week and pays each reward once (migration `0011_rift.sql`). **Run the migration before deploying this version.**
- **Six new skills (14 in total).** Windshear Fan and Falling Talon are the first damaging Gale skills, so every zone now has a counter. Hoarfrost Ring delays enemy attacks, Storm Brand makes a target take more damage, Still Waters restores MP faster and Ember Mending heals when HP is low.
- **Every skill has its own icon.** Skills no longer borrow weapon and menu icons. Square frames are cast, round ones are passive, and the background shows the element.
- **Weapon traits.** Each rarity has one small effect while equipped, for example +15% boss damage on Legendary or a stronger cleave on Epic, so the weapon with the most ATK is not always the best one.
- Cloud: skill summons roll on the new pool (migration `0010_skills_v040.sql`); older app versions keep their eight skills. **Run the migration before deploying this version.**
- **Ember tree:** 7 permanent nodes in 3 branches, for damage and HP, boss damage, Gold, EXP, Shards, a later start stage and up to 12 h of offline time.
- The leaderboard shows how often a player ascended. Sorting still uses the lifetime best stage.
- Cloud: Embers belong to a server ledger (migration `0009_ascension.sql`). Editing them in a save has no effect, and one run is paid once even if an answer gets lost or a second device still plays the old run. **Run the migration before deploying this version.**
- Internal: `AscensionSystem`, `data/ascension.json` and an Ascension profile in the balance simulator with its own 16-seed CI gate. `scripts/test_migrations.mjs` runs every migration on an in-memory Postgres and checks the server rules, also in CI.

### Fixed
- Long messages on the toast line ran off the right edge of the screen. They now wrap.
- A balance of exactly 10 Diamonds could be refused as too low after many summons, because of a rounding error in the last digit.

### Changed
- Enemies in Frostfang Pass, Stormspire Heights and the Abyssal Throne have more HP (+12%, +17% and +63%), because the new skills and traits make a hero stronger. Promotion times stay on target.
- Boss Diamonds (+20) are now paid once per stage. Stages cleared again after an Ascension do not pay them a second time.
- Internal: `scripts/check_translations.py` (also in CI) fails on untranslated text, and the tests look for text that does not fit 360 px in either language. The CI smoke boot now runs until the main scene is open; before, it stopped while loading.
- Internal: `GameHUD.gd` (2,330 lines) is split into one script per tab, popup and banner, with shared widgets in `UiKit`. Nothing changes for players. The test suite now also builds the HUD.

## [0.3.2] - 2026-12-22

### Fixed
- **Characters that did not look like what they are.** All 12 farm mobs are redrawn on a larger `48×40` canvas with their own body shapes: the wolf and hound no longer look like pigs, the wisp like a fish, the imp like a rabbit or the lancer's lance like an orb. Slime, Frost Jelly and Void Ooze are now three different creatures instead of recolors. Weapons and claws are no longer cut off at the frame edge when attacking, and mobs topple over when they die.
- **Five bosses shared one golem body.** Dread Sentinel, Rimeclaw Behemoth, Coral Juggernaut, Storm Herald and Abyssal Sovereign each have a body that fits their name.
- **Backgrounds that did not match their zone.** All eight are redrawn around a landmark that fits the name: Sunlit Meadow is now actually sunlit, Obsidian Keep is one castle instead of a row of towers, Sunken Bastion is a drowned fortress on sand, and the Abyssal Throne has a throne. Shapes and spacing are organic instead of zigzags and grids.
- **Backgrounds froze during fights.** Clouds now drift, and each zone has its own particles: pollen, fireflies, embers, motes, snow, bubbles, or rain with lightning.
- **Hero:** the cape hangs in folds instead of looking like a sack, the helm has a clear visor, and both arms stay visible during swings.
- **Tabs could not be scrolled on a phone:** every card and button in the HERO, EQUIP, SKILL and QUEST lists swallowed the touch, so a drag never reached the scroll area. Cards and buttons now pass the drag through. A drag that starts on a button scrolls the list and does not press the button.

### Changed
- **Faster, livelier combat.** Packs of up to 7 mobs rush in, where the hero used to walk toward one mob at a time, and they keep coming after the wave is cleared. Basic attacks cleave mobs bunched behind the target. Mobs flinch on hits and pop on death, and the hero steps into each swing. A `N KILLS!` streak counter shows during combat, and boss transitions are shorter. Measured kill rate while farming: 15–22 → 77–166 per minute. Time spent walking: 76–93% → 9–46%.
- To keep progression on target, each farm mob gives 25% of the old gold and EXP and hits for 40% of the old ATK. The 16-seed balance gate passes: Copper ×0.81, Iron ×0.81, Bronze ×1.00, Silver ×0.85, Gold ×0.88, Mythril ×0.84; farming deaths 2.0/h. The early ranks come a little sooner than before.
- The hero no longer flinches on every hit: swings and casts are not interrupted, and the flinch plays at most once a second.

### Added
- **Summon reveal animation:** every weapon or skill pull opens a card reveal. Cards flip one at a time with the best last, and rare pulls flash. Tap to skip; AGAIN repeats the pull.

## [0.3.1] - 2026-12-21

### Fixed
- **Android APK was always offline:** the export preset never requested the `INTERNET` permission, so Android blocked every request. Cloud sync, the leaderboard, summons, combines, daily claims and offline rewards all failed on the phone. The APK now requests `INTERNET` and `ACCESS_NETWORK_STATE`, and CI fails if either is missing.
- The first-session TIP banner shrinks to its text instead of keeping empty space under its buttons.

## [0.3.0] - 2026-12-21

### Added
- **Balance simulator** (`godot/tests/balance_sim.gd`): plays a scripted regular player through the real combat loop and systems for 35 in-game days and reports time-to-stage, boss win rate, hero deaths and promotion times. `scripts/balance_check.py` runs it over several seeds and judges the median.
- **Balance CI** (`.github/workflows/balance.yml`): fails when promotion pacing drifts more than ±25% from the targets or the hero starts dying instead of timing out.
- **Four new zones to Stage 200:** Frostfang Pass (41–70), Sunken Bastion (71–110), Stormspire Heights (111–150) and Abyssal Throne (151–200); Obsidian Keep now ends at Stage 40. Past Stage 200 the Abyssal Throne repeats as `+1`, `+2`, … every 50 stages.
- **14 new enemies** (original CC0 pixel art): two farm mobs for Obsidian Keep and each new zone (Gloom Imp, Dusk Bat, Frost Jelly, Rime Wolf, Tide Crab, Drowned Raider, Volt Wisp, Spire Lancer, Void Ooze, Abyss Hound) and four zone bosses (Rimeclaw Behemoth, Coral Juggernaut, Storm Herald, Abyssal Sovereign), plus four new parallax backgrounds.
- **Per-zone music:** every zone has its own chiptune loop; the music crossfades when you enter a new zone.
- **Project docs:** `SPEC.md` (technical and functional spec), `DESIGN.md` (game, art, audio and UX design) and `AGENTS.md` (hard rules, commands and conventions for contributors and AI coding agents).
- **Elemental affinities:** every enemy and zone has an element (Ember, Frost, Storm, Gale). A skill hit on the element it counters deals ×1.5 (`WEAK`), on its own element ×0.75 (`RESIST`); basic attacks are neutral. The zone element shows next to the wave bar and the Skill tab marks which skills counter or are resisted in the current zone.
- **Daily missions and login streak:** five dailies (defeat 200 monsters, cast 40 skills, challenge 3 bosses, buy 10 enhancements, summon 5 times) and a 7-day login streak (10 → 40 Diamonds) in the Quest tab, resetting at 00:00 WIB. In cloud mode they are claimed through the new `rpc_claim_daily` on the server date, so moving the device clock cannot claim twice.
- **First-session tips:** five one-time tips (enhancing, the BOSS button, summoning, equipping, skill slots) appear when each becomes useful, with the related button pulsing. GOT IT, SKIP TIPS or doing the action dismisses them; seen tips are kept in the save.
- **Display settings** in the RANK popup, now *Settings, Cloud & Rank*: damage numbers on/off, screen shake on/off and number notation (`12.3K` or `1.23e4`). Saved per device in `user://settings.cfg`.
- **Account linking (cloud mode):** *Secure account* turns the anonymous player into a permanent account with an email and a 6-digit code; *Sign in (other device)* loads that account's cloud save on a new phone or browser. No links or app deep links needed.
- Migration `0008_dailies.sql`: `daily_claims` and `login_streaks` tables (read-only for players, RLS), `wib_today()` and `rpc_claim_daily`. CI checks that `dailies.json` rewards match the SQL.
- **18 new milestone quests** (28 in total) for stages up to 200, levels up to 150, kills, boss clears and every promotion rank up to Mythril.

### Changed
- **Rebalanced progression** so the game no longer hits a hard wall at Stage 55–60 (the boss killed the hero in every attempt and farming could not fix it). ATK and HP enhancements now compound (`×1.055` and `×1.01` per level on top of `+10` / `+80`), the first ATK level costs 25,000 Gold, base ATK is 500 with mob HP scaled to match (Stage 1 feels the same), mob HP grows `×1.307` and mob ATK `×1.035` per stage. Gold and EXP formulas are unchanged (the server mirrors them).
- **Promotion stages:** Silver 95→105, Gold 130→140, Mythril 175→170. Measured pacing with the Stage 200 content, elements and dailies (16-seed median): Copper 4 min, Iron 2.8 h, Bronze 1 day, Silver 3.4 days, Gold 8.6 days, Mythril 22 days.
- Enhance tab shows the compounding part (`+10, +5.5%/lv`).
- **Zone toughness:** zones from Stage 21 have extra monster HP (×1.1–×1.6) because each is built to be countered by an element.
- Save format version 5 (daily progress, claims and login streak); older saves load with empty dailies.
- **Weapon drops** step up one grade per zone: Epic I in the Sunken Bastion, Legendary from Stormspire Heights and Mythic IV in the Abyssal Throne.
- **Promotion trials** fight the boss of the rank's recommended zone instead of always the Stone Warden.
- Sunlit Meadow also spawns Moss Goblins, so every zone has at least two enemy types.

### Fixed
- **Equip tab** rows are built once and updated in place, so a shard drop or equip change no longer rebuilds 24 rows (and can no longer swallow a tap).
- **Web build stuck "OFFLINE (200)":** the browser already inflates gzip responses, and Godot tried to inflate them again, so every compressed Supabase reply failed even with HTTP 200. The leaderboard, summons, combines, daily claims and offline rewards all failed in cloud mode on Web. The client no longer asks for gzip.

## [0.2.2] - 2026-12-21

### Changed
- **Weapon collection rule:** once unlocked, a weapon stays collected forever: it is equippable and keeps its owned ATK bonus even with 0 copies (copies are only combine material). Combining auto-equips a newly forged weapon only when it outranks the equipped one (client and `rpc_batch_combine`).
- **Stage boss requires a cleared wave:** manual and auto boss fights unlock once the wave quota is full; retrying after a loss stays immediate. The BOSS button is dimmed until then.
- **Skill level cap Lv.50:** duplicates summoned past the cap give +5 Shards each (client and `rpc_summon`); loaded saves are clamped.
- **Unknown weapon IDs** in a save are dropped and an unknown equipped weapon falls back to Common IV, instead of silently showing as Common IV.
- **Single version source:** `application/config/version` in `godot/project.godot` now drives the Android version name, loading screen, Web loading shell and `version.json`; CI checks it has a CHANGELOG entry.

### Security
- Migration `0006_design_rules.sql`: direct client writes to `player_saves` may only grow `max_stage_reached` and diamonds at a bounded rate (since the last save, or since account creation for a first insert), and leaderboard entries can never exceed the player's own saved progress. This blocks blatant edits; it is a mitigation, not full server authority (combat still runs on the client).
- Migration `0007_upsert_limits_fix.sql`: the first-save limits from `0006` (based on account age) no longer fire on the client's upsert when the save row already exists, which wrongly rejected normal progress on young accounts.

## [0.2.1] - 2026-12-21

### Fixed
- **Cloud sync never chose the newer cloud save:** the local save was compared using a timestamp stamped "now", so it always won. It now uses the time of the last real local write, and the combat scene rebuilds (weapon, skills, biome) when a cloud save is loaded.
- **Cloud account lost on network errors:** a failed token refresh caused by being offline or a 5xx no longer deletes the session; only a refresh token the server rejects (400/401/403) is dropped.
- **Offline reward exploit (server):** `rpc_claim_offline_reward` counted time since the last claim, including time spent playing online. Migration `0005_offline_fix.sql` tracks `last_seen_at` on every save and only banks gaps of 300s or more as offline time.
- **Progress rolled back after summon / combine / offline claim (cloud):** RPC results are now applied as deltas on the live local state instead of replacing it with the server copy, and the local state is always pushed before an RPC.
- **Android Back quit the app immediately:** `application/config/quit_on_go_back` is now off, so popups consume Back first; exiting via Back saves before quitting.
- **BGM looped after ~3.2s instead of 8s:** the loop end is computed from the stream length (the WAV is QOA-compressed).
- **Batch combine could downgrade the equipped weapon** when it had 0 copies (client and server).
- **Offline popup closed via Back discarded the reward:** Back now claims it.
- **Summon / combine buttons could lock until restart** when a request failed before reaching the server.
- **Quest tab rebuilt on every kill:** rows now update in place, so taps are no longer lost.
- **Display name reverted after restart:** it is now saved in the session file.
- **Crit Rate sold levels past 100%:** the cap is Lv.950 (was 1000).
- Hero damage numbers no longer overflow at very high stages; the offline RPC writes save version 4.

### Changed
- Minimum offline time for rewards is **5 minutes** (was 60s), both locally and on the server, so normal 180s cloud sync gaps are never counted as offline.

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
