# AGENTS.md

Instructions for AI coding agents (and humans) working on **IDLE SLAYER WARRIOR**. Read this file before changing anything. For *what* the game must do, see [SPEC.md](SPEC.md). For *why* it plays and looks the way it does, see [DESIGN.md](DESIGN.md).

## 1. Project in one paragraph

An original, open-source 2D pixel-art idle action RPG built with **Godot 4.6.2** (GDScript, GL Compatibility renderer), portrait `360×640`. It ships to **Web** (Vercel, auto-deployed from `main`) and **Android APK**. An optional **Supabase** backend adds cloud saves, a leaderboard and server-side economy RPCs. Without Supabase credentials the game runs fully offline in `LOCAL_ONLY` mode. Code is MIT; original art and audio are CC0.

## 2. Hard rules (never break these)

1. **Originality.** All names, art, audio, text, formulas and numbers must be original. Never copy or closely imitate an existing game (in particular *Slayer Legend*): no ripped or traced sprites, no copied names, tables or UI layouts. Genre mechanics (idle combat, gacha, promotions) are fine.
2. **Licensing.** New code is MIT. New art and audio under `art_source/` or `godot/assets/` must be CC0 and made from scratch, by the Aseprite Lua pipeline or `scripts/gen_audio.py`. Any third-party asset must be listed in `CREDITS.md` with its license and source URL before it is committed.
3. **Secrets.** Never commit `godot/config.gd`, `*.jks`, `*.keystore`, `.env*` or keystore credentials. Never put a Supabase `service_role` key anywhere: client code, SQL migrations or CI. CI (`ci.yml`) fails if it finds one.
4. **`LOCAL_ONLY` must always work.** Every feature must run with no `config.gd` and no network. Cloud code is optional.
5. **Server-mirrored formulas are frozen.** `rpc_claim_offline_reward` and the save-integrity triggers mirror the client's gold, EXP and level-EXP formulas (`StatCalc.mob_gold`, `mob_exp`, `boss_gold`, `boss_exp`, `level_exp_req`, offline constants), plus summon weights and costs, the combine rules, and daily/streak rewards (`dailies.json` ↔ `0008_dailies.sql`; CI compares them), the Ember formula and nodes (`ascension.json` ↔ `0009_ascension.sql`; CI compares them), and the skill pool (`skills.json` rarities ↔ `0010_skills_v040.sql`; CI compares them; new skills need a new `p_pool` number so older clients never receive them), the offline cap (`OfflineProgress.MAX_OFFLINE_SEC` ↔ `0012_offline_12h.sql`; the SQL tests compare them), and the Rift tiers and limits (`rift.json` ↔ `0011_rift.sql`; CI compares them). Changing any of them requires a new numbered SQL migration that changes the server to match, in the same PR. Client-only levers, which are free to tune, are mob HP/ATK, enemy multipliers, zone toughness (`hp_mult`), element multipliers, `rec_stage`, drop tables, quests and enhance ATK/HP growth.
6. **Do not push to `main` without the owner's approval.** A push to `main` touching `godot/**` auto-deploys the live web build. Work on a branch and open a PR. Never merge a PR the owner asked you to hold.
7. **Numbers that can exceed ~1e15** (gold, EXP, damage, HP of mobs and bosses, diamonds, shards) must use `BigNumber`, never `int` or `float`.
8. **No per-hit allocation in combat.** Enemies, VFX and damage text are pooled (`EnemyPool`, `VfxPool`, `DamageTextPool`). Do not call `instantiate()` or `queue_free()` per hit or per kill.

## 3. Repository map

```text
AGENTS.md / SPEC.md / DESIGN.md   this guidance, the spec, the design
README.md, CHANGELOG.md            user-facing docs; every change gets a CHANGELOG line
docs/                              PLAN, BALANCE_DESIGN (formulas + pacing), ASSET_SPEC,
                                   ROADMAP_v0.3.0 (milestones), QA_ANDROID (device checklist)
art_source/                        .aseprite sources, palette/main_32.gpl,
                                   scripts/*.lua (generators), export_assets.ps1
godot/
  project.godot                    version source of truth: application/config/version
  config.example.gd                copy to config.gd (gitignored) for cloud mode
  assets/                          exported PNG/JSON sprites, WAV audio, font, theme
  data/*.json                      game content (enemies, stages, weapons, skills, quests, promotions)
  locale/id.po                     Indonesian text, keyed by the English source strings
  src/core/                        autoloads + core types (EventBus, SaveManager, AudioManager,
                                   GameState, GameData, GameSettings, Loc (translation), BigNumber, AppConfig)
  src/combat/                      CombatLoop, HeroController, EnemyActor/Pool, BossController, pools
  src/systems/                     pure static rules: StatCalc, AscensionSystem, EquipSystem, SummonSystem,
                                   BestiarySystem, RiftSystem,
                                   QuestSystem, DailySystem, HintSystem, OfflineProgress
  src/net/SupabaseClient.gd        REST/Auth/RPC client (autoload)
  src/ui/                          LoadingScreen, SafeAreaRoot.tscn (main UI), GameHUD (top bar, vitals,
                                   skill bar, tab switching, signals), HudPart/HudPopup (base classes),
                                   UiKit (styles, cards, buttons), HoldButton, HintBanner, KillStreak,
                                   tabs/ (one script per tab), popups/ (one script per popup)
  tests/test_runner.gd             headless unit/integration tests
  tests/balance_sim.gd             headless pacing simulator
supabase/migrations/0001..0012     schema, RLS, triggers, RPCs; append only, never edit old ones
scripts/                           build_web.ps1, build_android.ps1, create_release_keystore.ps1,
                                   gen_audio.py, balance_check.py, check_translations.py, test_migrations.mjs
web/                               Vercel config
.github/workflows/                 ci.yml, balance.yml, deploy-web.yml, supabase-keepalive.yml
```

## 4. Commands

The paths are for the owner's Windows machine; adjust for yours. `GODOT` is the **console** binary, which prints output to the terminal.

```bash
GODOT="C:/Games/Godot_v4.6.2-stable_win64.exe/Godot_v4.6.2-stable_win64_console.exe"

# Import assets after adding PNG/WAV files (creates .import files; commit them)
"$GODOT" --headless --path godot --import

# Unit + integration tests (must end with "0 failed")
"$GODOT" --headless --path godot -s res://tests/test_runner.gd

# One part of the tests: any piece of a name in TESTS
"$GODOT" --headless --path godot -s res://tests/test_runner.gd -- --only=languages

# Every player-facing text has an Indonesian translation (CI runs it too)
python scripts/check_translations.py

# Smoke boot of the real main scene (should print no errors)
"$GODOT" --headless --path godot --quit-after 600

# Balance: one seed (~60 s), full table
"$GODOT" --headless --path godot -s res://tests/balance_sim.gd -- --seed=1 [--days=35] [--trace]
# Balance gate exactly as CI runs it (16 seeds, median within ±25%; ~3-5 min with 8 jobs)
python scripts/balance_check.py --godot "$GODOT" --seeds 16 --jobs 8 --check

# Ascension gate as CI runs it (32 seeds, ~40 min with 8 jobs; CI splits the seeds)
python scripts/balance_check.py --godot "$GODOT" --ascend 110 --days 30 --seeds 32 --jobs 8 --check

# SQL: run every migration on an in-memory Postgres and check the server rules (~10 s)
npm install --ignore-scripts --no-save --prefix <any-dir> @electric-sql/pglite
node scripts/test_migrations.mjs <any-dir>

# Regenerate audio (deterministic; existing files stay byte-identical)
python scripts/gen_audio.py

# Regenerate .aseprite sources from Lua and export PNG/JSON
powershell -ExecutionPolicy Bypass -File art_source/export_assets.ps1 -Regenerate

# Builds (outputs in build/, gitignored)
powershell -ExecutionPolicy Bypass -File scripts/build_web.ps1
powershell -ExecutionPolicy Bypass -File scripts/build_android.ps1
```

## 5. Before you finish a change

- [ ] Tests pass: `test_runner.gd` reports `0 failed`. Add or extend tests for any rule, formula, data or save change.
- [ ] Smoke boot shows no `SCRIPT ERROR`.
- [ ] If you touched `godot/src/**`, `godot/data/**` or the simulator, run the 16-seed balance gate. CI runs it too (`balance.yml`). If pacing drifts, fix the content (rewards, multipliers, drops) rather than the targets. Changing the targets is a design decision for the owner.
- [ ] New PNG/WAV files are imported and their `.import` files committed. New `.gd` files get their `.uid` files committed (this repo tracks them).
- [ ] `CHANGELOG.md` has a line under `## [Unreleased]`. Update `README.md` and `docs/` when behavior they describe changes.
- [ ] No unrelated diffs. The Godot editor sometimes reorders `project.godot`; revert that noise.
- [ ] Release only: bump `application/config/version` in `godot/project.godot` (the single version source) and add a matching `## [x.y.z]` CHANGELOG heading. CI checks this.

## 6. Code conventions

- **GDScript 2, statically typed.** Type every variable, parameter and return value (`var x: int`, `-> BigNumber`). Use `:=` only where the type is obvious.
- **Rules live in static, stateless systems** (`class_name X extends RefCounted` with `static func`). They take a `GameState` and return values or a result `Dictionary`, and never touch nodes. This is what keeps them testable headless.
- **`GameState`** (`RefCounted`) is the only mutable player state. Persist new fields in `to_dict()` and `apply_dict()` with a safe default for old saves; bump `SAVE_VERSION` only when a migration is needed.
- **`GameData`** (static) loads `godot/data/*.json` once. Add content as data, not code. Keep JSON valid (CI parses it) and keep IDs `snake_case` and stable, because saves store them.
- **`EventBus`** signals decouple combat, state and UI. UI listens; systems never reference UI nodes.
- **`CombatLoop.step(delta)`** must stay deterministic for a given `rng.seed`; the tests and the balance sim rely on it.
- Get autoloads with `get_node_or_null("/root/AudioManager")` from code that may run without them (tests, sim). In a `SceneTree` script use `root.get_node("EventBus")`.
- **New HUD screens** go in their own script under `src/ui/tabs/` or `src/ui/popups/`, extending `HudPart` or `HudPopup`, and are created in `GameHUD`. A popup must also be listed in `GameHUD._popups()`, so that Back closes it and tips wait for it. Build widgets with `UiKit`: its cards and buttons let touch drags scroll the tab.
- **Player-facing text** is written in English in the code and translated in `godot/locale/id.po`. Put a fixed text on a label or button as it is (Godot translates it). Wrap a text with values: `Loc.t("Reach Stage %d") % n`, with whole sentences instead of glued plural endings. Write composed texts in `refresh()`, so a language switch can write them again. Never compare a translated text in code.
- `GameSettings` (display prefs) is loaded only by `LoadingScreen` and `GameHUD`; tests and the sim must run on its defaults. Never let a display setting change combat outcomes or RNG draws.
- `AudioManager` does nothing in headless mode (`DisplayServer.get_name() == "headless"`). Keep it that way.
- Comments explain *why*, not *what*. Match the surrounding style. Write files with LF line endings, except `art_source/export_assets.ps1`, which uses CRLF.

## 7. Content pipelines

**Enemies and backgrounds (Aseprite Lua).** Generators live in `art_source/scripts/`: `common.lua` (drawing helpers and palette aliases), `gen_biomes_v020.lua` and `boss_kit.lua` (golem bosses), `gen_backgrounds_v032.lua` (all backgrounds) and `gen_creatures_v032.lua` (all mobs and the creature bosses). Mobs are `48×40` horizontal sheets with 12 frames (`idle` 0–1, `move` 2–5, `attack` 6–8, `dead` 9–11), face left, and use `ground_offset_y: 35`. Bosses are `80×80` with 18 frames. Backgrounds are `360×290` with layers `sky`, `clouds`, `far_mountains`, `mid_trees` and `ground`, each seamless horizontally. Anything that must stay attached (smoke over a crater) goes on the same layer. Cloud drift and per-zone particles are in `BackdropAmbience.gd` (display only, own RNG). Use only the 32-color palette (`art_source/palette/main_32.gpl`). After generating, look at a contact sheet of the result before committing; silhouettes must read clearly at 1×. Register new files in `export_assets.ps1`.

**Skill icons.** `gen_skill_icons_v040.lua` draws one 32×32 icon per skill into `assets/sprites/skills/<id>.png`: square frame = cast, round = passive, backdrop = element color. The HUD shows them 1:1. Never reuse a UI or weapon icon for a skill.

**Audio.** `scripts/gen_audio.py` synthesizes every SFX and BGM loop (16 kHz mono WAV). Add a BGM by adding a spec to `BGM_ZONES` and pointing a zone's `bgm` field at it. Never edit existing specs unless you mean to change that track.

**Zones.** `godot/data/stages.json` defines zones (`from_stage`, `to_stage`, `bg`, `bgm`, `enemies` (≥ 2), `boss`, `drop_weapons`), plus `loop_after_stage` and `loop_length` for the `+N` loop. Tests check that stages 1–200 are covered and that every referenced sprite, background and BGM exists.

## 8. Cloud and SQL

- Migrations are append-only: add `supabase/migrations/00NN_name.sql` and never edit an applied one. Every table needs RLS. RPCs are `SECURITY DEFINER` with `set search_path = public, pg_temp`, and `revoke all ... from public, anon`. CI checks this.
- Extend `scripts/test_migrations.mjs` with every new migration. An upsert fires `BEFORE INSERT` before `BEFORE UPDATE`, and the second pass sees what the first one wrote; the test caught exactly that in `0009`.
- The owner applies migrations by hand in the Supabase SQL editor. Say clearly in the PR which migration must be run, and in what order relative to the deploy.
- The economy RPCs (`rpc_summon`, `rpc_batch_combine`, `rpc_claim_offline_reward`, `rpc_claim_daily`, `rpc_ascend`, `rpc_buy_ember_node`, `rpc_rift_result`) are authoritative in cloud mode. The client applies their results as deltas (`SupabaseClient.apply_rpc_result`). Keep the client and SQL rules identical.

## 9. Known gotchas

- GDScript `String %` has no `%g`; format big values with `BigNumber.format()`.
- `test_runner.gd` and `balance_sim.gd` are `SceneTree` scripts compiled before autoloads exist: never use `CombatLoop`, `GameHUD` or other autoload-dependent classes as static types there; load the script and use `call()` / `get()`.
- Daily days are WIB dates (`DailySystem.day_key`), never the device's local time zone. Pass the clock in (`now` arguments) so tests and the sim can control it.
- `JSON.parse_string` prints an engine error on empty or non-JSON text; check that the text starts with `{` or `[` first.
- A class's static vars cannot be changed with `set()`; assign them directly.
- WAV imports are QOA-compressed, so compute `loop_end` from `get_length() * mix_rate`, not from the data size.
- Web export is **single-threaded** (no `SharedArrayBuffer`), and audio starts only after the first user gesture.
- Android: Back must close popups before quitting (`quit_on_go_back=false`), and HUD content must respect the display safe area (`SafeAreaRoot`).
- The balance sim takes about 60 s per seed. Prefer `--jobs` parallelism, and judge pacing by the multi-seed median, never one seed.
- GitHub: the repo has no `gh` CLI configured. Use the REST API with the git credential helper's token, and never print the token.

## 10. Communication

The owner writes in Indonesian; reply in Indonesian. Report results honestly with numbers (tests passed, balance multipliers). Ask before outward-facing actions (merging, releasing, deploying, running SQL on the live project).
