# SPEC.md: IDLE SLAYER WARRIOR Technical & Functional Specification

> **Status:** describes the code as of `v0.4.1`. Where this spec and the code disagree, the code and its tests win; fix whichever is wrong.
> Related: [AGENTS.md](AGENTS.md) (how to work in the repo), [DESIGN.md](DESIGN.md) (game and visual design), [docs/BALANCE_DESIGN.md](docs/BALANCE_DESIGN.md) (formulas and pacing), [docs/ROADMAP_v0.3.0.md](docs/ROADMAP_v0.3.0.md) (milestones).

## 1. Product scope

| Item | Value |
|---|---|
| Genre | Single-player 2D pixel-art idle action RPG (auto-battling hero, manual upgrades) |
| Engine | Godot **4.6.2**, GDScript, **GL Compatibility** renderer (WebGL 2) |
| Resolution | `360 × 640` portrait viewport, `canvas_items` stretch, `expand` aspect, nearest-neighbor filtering |
| Targets | Web (Vercel, single-threaded export) and Android APK (`arm64-v8a`, portrait, target SDK 35) |
| Backend | Optional Supabase (Postgres + Auth anonymous sign-in + RLS + RPC). Without it: `LOCAL_ONLY` |
| Licenses | Code MIT (`LICENSE`), original assets CC0 1.0 (`LICENSE-ASSETS`), font VCR OSD Mono (free, see `CREDITS.md`) |
| Non-goals | Real-money purchases, ads, multiplayer combat, full server-authoritative combat |

## 2. Architecture

### 2.1 Autoloads (`godot/project.godot`, in load order)

| Autoload | Script | Responsibility |
|---|---|---|
| `EventBus` | `src/core/EventBus.gd` | Global signals (§2.3). No state. |
| `SaveManager` | `src/core/SaveManager.gd` | Owns the live `GameState`; local save/load, autosave, cloud conflict resolution, offline time detection |
| `SupabaseClient` | `src/net/SupabaseClient.gd` | Anonymous auth, session refresh, save push/pull, leaderboard, economy RPCs; request queue |
| `AudioManager` | `src/core/AudioManager.gd` | Pooled SFX (8 players), per-zone BGM with crossfade, audio prefs. No-op when headless |

### 2.2 Scenes and runtime modules

- `src/ui/LoadingScreen.tscn` (main scene) shows the version and loads `SafeAreaRoot.tscn` in the background.
- `src/ui/SafeAreaRoot.tscn` holds the whole game UI. `SafeAreaRoot.gd` applies the display safe area (notches, gesture bars). It contains:
  - `CombatViewport`: parallax layers (`Sky`, `ParallaxClouds`, `ParallaxMountains`, `ParallaxTrees`, `ParallaxGround`), `Ambience` (cloud drift and zone particles), `CombatLoop` (Node2D), `TopHUD` (currency chips, AUTO, BOSS), `StageBanner`, `WaveBar` and `ToastLabel`.
  - `BottomPanel`: HP, MP and EXP bars, a 6-slot `SkillBar` and the tab area.
  - `GameHUD` (Node), which wires the UI to `EventBus` and creates one `HudPart` child per tab, popup and banner; each part builds its own widgets in code.
- `src/combat/`:
  - `CombatLoop`: the state machine, spawning, damage, rewards and drops.
  - `HeroController`: the hero sprite and weapon in hand.
  - `EnemyActor` and `EnemyPool`: pooled enemies.
  - `BossController`: the boss timer and outcome.
  - `VfxPool`: 4 grayscale VFX, tinted at runtime.
  - `DamageTextPool`: pooled floating numbers; AoE hits stagger vertically.
- `src/systems/`: static, node-free rules (`StatCalc`, `AscensionSystem`, `EquipSystem`, `SummonSystem`, `QuestSystem`, `DailySystem`, `HintSystem`, `OfflineProgress`).
- `src/core/`:
  - `GameState`: the player state.
  - `GameData`: a static JSON content loader.
  - `BigNumber`: a mantissa/exponent number type.
  - `AppConfig`: reads the optional `res://config.gd`.

### 2.3 Events (`EventBus`)

`currency_changed`, `vitals_changed(hp, max_hp, mp, max_mp)`, `exp_changed(level, exp_cur, exp_req)`, `stage_changed(stage, zone_name)`, `wave_progress_changed(kills, quota)`, `mode_changed(mode)`, `boss_timer_changed(remaining, total)`, `boss_hp_changed(hp, max_hp, boss_name)`, `skill_state_changed(slot_idx, progress, max_val, is_strike, ready)`, `stats_changed`, `equipment_changed`, `skills_changed`, `quests_changed`, `toast_message(text)`, `save_completed`, `state_reloaded` (the whole state was replaced, for example when a newer cloud save wins), `cloud_status_changed(text)`, `leaderboard_updated(entries)`.

Systems and combat emit; UI listens. Systems never reference UI nodes.

## 3. Data model

### 3.1 `GameState` (save format `SAVE_VERSION = 6`)

| Group | Fields |
|---|---|
| Currencies (`BigNumber`) | `gold` (start 0), `diamonds` (start 100), `shards` (start 0) |
| Progress | `level`, `exp` (BigNumber), `stage`, `max_stage_reached`, `wave_kills`, `auto_boss`, `promotion_rank` (0 = Wood … 6 = Mythril) |
| Enhance | `enhance_levels{atk,hp,regen,crit_rate,crit_dmg,execute_rate,execute_dmg}`, `growth_points`, `growth_alloc{str,hp,vit,cri,luk}` (3 points per level) |
| Weapons | `equipped_weapon_id` (default `common_4`), `owned_weapons{id:count}`, `unlocked_weapons[]`, `weapon_levels{id:lv}` |
| Skills | `skill_levels{id:lv}` (starters `ember_arc`, `frost_lance`, `cinder_burst`), `skill_presets` (3 presets × 6 slots), `active_skill_preset`, `active_skill_ids` |
| Counters | `weapon_summons`, `skill_summons`, `combines_done`, `total_kills`, `bosses_defeated`, `claimed_quests[]` |
| Vitals / time | `hero_hp`, `hero_mp`, `last_save_unix`, `last_offline_claim_unix` |
| Dailies (v5) | `daily_day` (WIB date `YYYY-MM-DD`), `daily_progress{kills,skills,boss_fights,enhance,summons}`, `daily_claimed[]`, `login_streak`, `login_last_day` |
| Tips (v5) | `hints_seen[]` (HintSystem ids; read by presence, older saves start empty) |
| Ascension (v6) | `ascensions`, `embers`, `ember_nodes{id:lv}`. Owned by the server ledger in cloud mode; unknown nodes are dropped and levels clamped on load |

Saves serialize via `to_dict()` / `apply_dict()`; BigNumbers are serialized as `{m, e}`. `apply_dict` must accept every older version:
- Legacy weapon IDs from v1–v3 are migrated (for example `legendary` becomes `legendary_4`).
- Unknown weapon IDs are dropped.
- An unknown equipped weapon falls back to `common_4`.
- Skill levels are clamped to Lv.50.
- v5 and v6 fields are read by presence, not by `version` (server RPCs still stamp `version: 4`); a v4 save loads with empty dailies.

### 3.2 Content files (`godot/data/*.json`, loaded by `GameData`)

| File | Root | Entry fields |
|---|---|---|
| `enemies.json` | `enemies{id:…}` | `id, name, element, sprite, frame_w, frame_h, hframes, ground_offset_y, hp_mult, atk_mult, gold_mult, exp_mult, speed, attack_range, attack_interval, [is_boss], tags{idle,move,attack,dead:[from,to]}` |
| `stages.json` | `zones[]`, `boss_time_limit` (30.0), `loop_after_stage` (200), `loop_length` (50) | zone: `name, element, [hp_mult], bg, bgm, from_stage, to_stage, enemies[] (≥2), boss, drop_weapons[]` |
| `weapons.json` | `weapons[]` (24, ordered weakest → strongest) | `id (rarity_grade, e.g. epic_3), name, rarity, grade (IV..I), inhand, icon, equipped_atk_bonus, owned_atk_bonus, color`; `traits{}` maps a rarity to `name, effect, value, desc` |
| `skills.json` | `skills[]` (14) | `id, name, icon, element, trigger_type, req_strikes, cooldown, duration, mp_cost, coeff, max_targets, tint, rarity` + trigger-specific (`atk_spd_bonus`, `total_atk_bonus`, `cd_reduce_ratio`, `buff_atk_base`, `buff_atk_missing_hp`, `mp_regen_bonus`, `heal_ratio`, `use_below_hp`, `chill_sec`, `brand_bonus`). Rarity weights **mirrored in `0010_skills_v040.sql`; CI checks they match** |
| `promotions.json` | `promotions[]` (7) | `rank, id, name, rec_stage, stat_mult, exp_bonus, gold_bonus, trial_reward_dia, color` |
| `quests.json` | `quests[]` (34) | `id, title, desc, metric, target, reward_type (gold/diamonds/shards), reward_amount` |
| `dailies.json` | `reset_utc_offset_hours` (7), `missions[]` (5), `streak_rewards[]` (7) | mission: `id, title, desc, metric, target, reward_dia`. **Mirrored in `0008_dailies.sql`; CI checks they match** |
| `ascension.json` | `unlock_stage` (100), `ember_base` (10), `ember_growth` (1.02), `nodes[]` (7) | node: `id, branch, name, effect, per_level, max_level, cost_base, cost_step`. **Mirrored in `0009_ascension.sql`; CI checks they match** |
| `bestiary.json` | `mob_tiers[]`, `boss_tiers[]` | `kills, reward_dia` |
| `rift.json` | `unlock_stage` (30), `time_limit` (45), `max_layers` (10), `hp_base`, `hp_growth`, `atk_growth`, `tiers[]`, `rules[]` (8) | rule: `id, name, desc, boss` + one of `only_element, basic_mult, skill_mult, foe_haste, mp_regen_mult`. Tiers, unlock stage and layer limit are **mirrored in `0011_rift.sql`; CI checks they match** |

Quest metrics (`QuestSystem.get_metric_value`): `total_kills`, `enhance_total`, `bosses_defeated`, `weapon_summons`, `skill_summons`, `combines_done`, `max_stage_reached`, `level`, `promotion_rank`.

`GameData` helpers:
- `get_zone_for_stage(stage)`: past the last zone's range, the last zone is used.
- `get_zone_name(stage)`: adds ` +N` past stage 200, with `N = floor((stage-201)/50)+1`.
- `get_zone_loop(stage)`
- `get_trial_boss_id(rank)`: the boss of the zone containing that rank's `rec_stage`.
- `get_weapon_index(id)`
- `get_boss_time_limit()`
- `get_zone_element(stage)`, `get_enemy_element(id)`, `get_element_color(el)`, `get_zone_hp_mult(stage)`
- `get_daily_missions()`, `get_daily_mission(id)`, `get_streak_rewards()`, `get_daily_utc_offset_hours()`

### 3.3 `BigNumber`

`{m: float, e: int}`, normalized to `1 ≤ m < 10` or zero. Operations: `add`, `sub`, `sub_clamped`, `mul`, `mul_float`, `div`, `div_float`, `pow_base`, `pow_int`, `floor_val`, `cmp`/`eq`/`gt`/`gte`/`lt`/`lte`, `max_val`/`min_val`. `format(decimals)` uses the suffixes `"" K M B T Qa Qi Sx`, then `aa`, `ab`, …. The type is mirrored in SQL by `bn_*` helper functions.

## 4. Gameplay rules

### 4.1 Combat loop (`CombatLoop`, modes `FARMING`, `BOSS_FIGHT`, `PROMO_TRIAL`, `RIFT`)

- **Farming.** Enemies from the zone's `enemies` list spawn in packs: up to `MAX_ALIVE = 7` alive, one every `0.28 s`, at `x ∈ [300, 352]`. They rush toward the hero (`x = 82`, ground `y = 240`) at `1.8 ×` their data speed. Packs keep spawning after the wave quota is full. The hero auto-attacks at `attack_speed` hits per second (base 1.4, cap 4.0) within range 90. Each basic attack **cleaves**: every other living mob within `30 px` behind the target takes `0.6 ×` that hit (same roll, no extra RNG draw). Farm mobs use `atk_mult × 0.40` and `gold_mult` / `exp_mult × 0.25` (`PACK_ATK_SCALE`, `PACK_REWARD_SCALE`) as inputs to the unchanged formulas. Bosses, trials and offline rewards are not scaled. Each kill:
  - gives gold and EXP (with bonus multipliers);
  - extends the kill streak (`EventBus.mob_killed`; resets after 2.5 s without a kill), shown as `N KILLS!` from 3 kills;
  - adds `+1 wave_kills`, capped at the quota;
  - rolls drops (§4.6).
- **Wave quota:** `clamp(5 + floor((stage-1)/15), 5, 14)` kills.
- **Stage boss.** Available only once the wave quota is full; this applies to both the BOSS button and AUTO. An earlier tap on BOSS is remembered (`request_boss`, `boss_queued`, not saved) and starts the fight when the quota fills; a second tap, a defeat, a trial or a Rift clears it. The fight:
  - uses the zone boss, `boss_hp(stage)` and `boss_atk(stage)`, and a 30 s time limit;
  - heals the hero fully at the start.
  - **Win:**
    - Rewards: gold, EXP, `1 + floor(stage/5)` shards (× luck) and, on the first clear of a stage only, **+20 diamonds**.
    - Progress: `stage + 1`, `max_stage_reached` updated, `wave_kills` reset to 0, biome and BGM updated.
    - Drops and saves: rolls a 5% bonus weapon drop and saves (`boss_clear`).
  - **Timeout or hero death:** back to farming with full HP. `wave_kills` stays full, so a retry is immediate.
- **Auto boss** (`auto_boss`) starts the boss automatically whenever the quota is full.
- **Promotion trial.** Can be started at any time while not in a boss fight; `rec_stage` is only a recommendation shown in the UI. The fight:
  - uses the boss from `get_trial_boss_id(next_rank)`, with HP and ATK equal to the stage boss at `rec_stage`, and a 30 s limit;
  - gives no gold or EXP.
  - **Win:** `promotion_rank = next`, plus `trial_reward_dia` diamonds; saves (`promotion`).
  - **Failure:** toast only, no penalty.
- **Hero death while farming:** the hero is revived at full HP immediately; there is no penalty.
- **Skills:**
  - Up to 6 slots: 3 at the start, plus one more at max stage 2, 4 and 7. There are 3 presets.
  - Equipping (`GameState.equip_skill`) fills the first empty unlocked slot and never replaces a skill; with a full bar the player removes one first.
  - `ACTIVE_CD` fires when its cooldown is ready and MP is enough; `ACTIVE_STRIKE` fires every `req_strikes` basic hits.
  - `BUFF_DURATION` grants a temporary ATK bonus. `PASSIVE` costs 0 MP and is always on.
  - MP is 100 and regenerates at 6/s.
  - Each skill level above 1 adds +15% coefficient (passives: +2% ATK SPD or +5% ATK per level). The cap is Lv.50.
- `step(delta)` is the single update entry point. It is deterministic for a given `rng.seed` and used directly by the tests and the balance sim.

### 4.2 Damage

```text
damage = BaseATK × EquipMult × SkillATKMult × PromotionMult × CritMult × ExecuteMult × SkillCoeff × ElementMult × TraitMult × BrandMult
BaseATK       = (500 + 5·(Lv-1) + 5·STR + 10·ATKLv) × 1.055^ATKLv          (BigNumber)
EquipMult     = 1 + equipped_atk_bonus·(1+0.05·wLv) + Σ_unlocked owned_atk_bonus·(1+0.02·wLv)
SkillATKMult  = 1 + Σ passive total_atk_bonus + active buff bonus
Crit          = rate 5% + 0.1%/lv (max 100%); mult 1.5 + 0.02/lv + 0.002·CRI
Execute       = unlocked at max stage 20; rate 0.1%/lv (max 50%); mult 2.0 + 0.05/lv
SkillCoeff    = 1.0 for basic attacks; skill coeff × (1 + 0.15·(skillLv-1))
ElementMult   = skill hits only: 1.5 if the skill's element counters the target's, 0.75 if equal, else 1.0
                counter cycle: Ember → Frost → Storm → Gale → Ember (A → B means A counters B)
TraitMult     = effect of the equipped weapon's trait where it applies (table below)
BrandMult     = 1.2 while the target is branded (Storm Brand), else 1.0
```

Weapon traits (one per rarity line, same for all four grades, equipped weapon only):

| Rarity | Trait | Effect |
|---|---|---|
| Common | Light Grip | +8% attack speed |
| Uncommon | Long Fang | cleave reaches 24 px further |
| Rare | Rime Focus | +12% skill damage |
| Epic | Heavy Swing | cleave deals +25% of the hit |
| Legendary | Giant's Bane | +15% damage to bosses |
| Mythic | Star Sight | counter multiplier ×1.75 instead of ×1.5 |

Skill effects beyond damage: Hoarfrost Ring pushes the next attack back by 1.2 s (never beyond one attack interval plus the chill), Storm Brand marks one foe for 6 s, Still Waters gives +40% MP regen (+2% per level), and Ember Mending heals 30% of Max HP (+1% per level, max 60%) but is only cast below 70% HP.

Zone elements: Sunlit Meadow Gale, Mossy Hollow Frost, Ashen Ridge Ember, Obsidian Keep Storm, Frostfang Pass Frost, Sunken Bastion Gale, Stormspire Heights Storm, Abyssal Throne Frost. Each zone boss shares its zone's element. Every element has at least two damaging skills, so every zone has a damaging counter. Skill hits that counter show `WEAK`, resisted hits `RESIST`.

Hero survivability:
- `MaxHP = (250 + 30·(Lv-1) + 30·HPpts + 80·HPLv) × 1.01^HPLv × PromotionMult`
- `HPRegen = 5 + 5·VIT + 6·RegenLv` per second

### 4.3 Enemies and economy curves (`StatCalc`)

| Quantity | Formula | Server-mirrored? |
|---|---|---|
| Mob HP | `1400 × 1.307^(s-1) × hp_mult × zone hp_mult` (zone toughness: Keep 1.15, Frostfang 1.45, Sunken 1.1, Stormspire 1.35, Abyssal 2.6) | no |
| Mob ATK | `(9 + 4.5·(s-1)) × 1.035^(s-1) × atk_mult` | no |
| Mob gold | `8 × 1.19^(s-1) × gold_mult × area` (area = `1.25^floor((s-50)/20)` past 50) | **yes** |
| Mob EXP | `14 × 1.16^(s-1) × exp_mult` | **yes** |
| Boss HP | mob HP × 20 (× 32 on every 10th stage) | no |
| Boss ATK | mob ATK × 1.85 | no |
| Boss gold / EXP | mob gold × 12 / mob EXP × 10 | **yes** |
| Level EXP | `45 × 1.22^(Lv-1)` | **yes** |

### 4.4 Upgrades

- **Gold enhancements:** ATK, HP, Regen, Crit Rate (max Lv.950), Crit DMG, Execute Rate (max Lv.500) and Execute DMG.
  - Costs:
    - ATK: `25,000 × 1.065^lv`
    - HP: `10 × 1.058^lv`
    - Both ATK and HP get a +25% cost step every 5,000 levels.
    - Regen: `15 × 1.07^lv`
    - Crit Rate: `50 × 1.035^lv`
    - Crit DMG: `40 × 1.055^lv`
    - Execute Rate: `250 × 1.12^lv`
    - Execute DMG: `200 × 1.09^lv`
  - The Execute enhancements unlock at Stage 20.
- **Growth points:** 3 per level, spent on:
  - STR: +5 ATK
  - HP: +30 HP
  - VIT: +5 regen
  - CRI: +0.2% crit multiplier
  - LUK: +0.5% gold and shards
- **Weapons:**
  - **Enhance:** up to Lv.200 with shards; cost `2 × 1.06^lv`.
  - **Combine:** 5 copies of a weapon become 1 copy of the next weapon in order. **Batch combine** cascades through the whole list in one pass, then auto-equips the best newly forged weapon only if it outranks the equipped one.
  - **Unlocking:** an unlocked weapon stays collected forever, even at 0 copies. It stays equippable and keeps its owned bonus.
- **Promotions:**

  | Rank | Wood | Copper | Iron | Bronze | Silver | Gold | Mythril |
  |---|---|---|---|---|---|---|---|
  | rec_stage | 1 | 15 | 35 | 60 | 105 | 140 | 170 |
  | stat_mult (ATK & HP) | 1 | 2 | 5 | 15 | 35 | 100 | 300 |
  | exp_bonus | 0 | +10% | +20% | +35% | +50% | +75% | +100% |
  | gold_bonus | 0 | 0 | +15% | +25% | +40% | +60% | +80% |
  | trial reward (diamonds) | 0 | 50 | 80 | 120 | 180 | 250 | 400 |

### 4.5 Summons (diamonds)

- **Weapons:** 10 per pull, or 90 for 10 pulls. Weights are in `SummonSystem.WEAPON_WEIGHTS` and sum to 100. Common IV has weight 30; Mythic I has 0.02.
- **Skills:** 15 per pull, or 135 for 10 pulls. Rarity weights: Common 30, Uncommon 20, Rare 12, Epic 5, Legendary 2 (14 skills, total weight 230).
  - A duplicate levels the skill up.
  - A duplicate past Lv.50 gives +5 shards instead.
- **Cloud mode:** summons run server-side via `rpc_summon`. The weights and costs must match the SQL. The client sends `p_pool = SummonSystem.SKILL_POOL` (2); clients before v0.4.0 send none and keep rolling on their eight skills.

### 4.6 Drops

- **Farm kill weapon drop:** chance `clamp(0.001 + 0.0001·stage, 0.001, 0.005)`. The weapon is picked uniformly from the zone's `drop_weapons`.
- **Farm kill shard drop:** 2.5% chance, `1 + floor(stage/15)` shards (× luck).
- **Boss clear:** 5% weapon drop from the zone table.
- **Drop table progression:** one grade per zone, from Commons in Sunlit Meadow up to `legendary_4..legendary_2 + mythic_4` in the Abyssal Throne (see `stages.json`).

### 4.7 Quests

- There are 34 one-time milestone quests, including two each for Ascension, Bestiary and Rift.
- A quest is claimable when `metric ≥ target`. Claiming grants its reward and records the ID in `claimed_quests`.
- The list ends with `q_promo_mythril` (`promotion_rank ≥ 6`).
- The QUEST tab shows a `*` badge when a quest is claimable.

### 4.8 Daily missions and login streak (`DailySystem`)

- **Day:** the WIB date (UTC+7). `ensure_day` starts a new cycle (progress and claims reset) when the date changes; it runs at boot, on every autosave tick (10 s) and when the Quest tab refreshes.
- **Missions** (`dailies.json`), one claim each per day:

  | ID | Goal | Reward |
  |---|---|---|
  | `d_kills` | Defeat 200 monsters | 15 Diamonds |
  | `d_skills` | Cast 40 skills | 10 |
  | `d_boss_fights` | Challenge 3 stage bosses (started fights, so it is always possible) | 15 |
  | `d_enhance` | Buy 10 enhancements | 10 |
  | `d_summon` | Summon 5 times (a 10× pull counts 10) | 10 |

- **Login streak:** claim once per day. The streak continues if the last claim was yesterday, otherwise restarts at 1. Rewards by streak day cycle every 7 days: 10, 10, 15, 15, 20, 20, 40.
- **LOCAL_ONLY:** claimed locally with the device clock.
- **Cloud:** claimed through `rpc_claim_daily(p_id)` on the server's WIB date (`daily_claims` primary key `(user_id, day, mission)`, `login_streaks`). The server pays the Diamonds inside the RPC. `ALREADY_CLAIMED` marks the mission claimed locally, so a changed device clock cannot claim twice. Progress is counted on the client; the server bounds the payout (at most one day's rewards per day).
- The Quest tab lists the dailies above the milestones; the `QUEST*` badge includes claimable dailies.

### 4.9 Offline progress

- **Trigger:** at boot, `elapsed = now − max(last_save_unix, last_offline_claim_unix)`.
- **Eligibility:** at least 300 s away. Time counted is capped at 18 h, plus 1 h per level of the *Banked Coals* node (up to 22 h); mirrored in `0013_offline_18h.sql`.
- **Reward (50% efficiency):**
  - one estimated kill every 4 s, giving mob gold and EXP at the current stage, multiplied by the bonus multipliers;
  - plus `floor(sec/1800)` shards (× luck).
- **UI:** shown in a popup and claimed with a button. Android Back also claims it.
- **Cloud mode:** the claim goes through `rpc_claim_offline_reward`, which uses the server clock and `last_seen_at`. Only gaps of 300 s or more count; time spent playing online does not.

### 4.10 Ascension (`AscensionSystem`)

- **Unlock:** current stage ≥ 100. The stage never drops inside a run, so it is also the run's best stage.
- **Gain:** `floor(10 × 1.02^(S − 100))` Soul Embers; `S` counts up to 1000.
- **Resets:** `stage` (to the start stage), `wave_kills`, `gold`, `enhance_levels`. Everything else is kept, including `max_stage_reached`, which still drives skill slots, quests and the leaderboard.
- **Nodes:** the next level costs `cost_base + cost_step × level`. Each effect is its own multiplier `1 + per_level × level`: `power` (ATK and Max HP), `boss_dmg`, `gold`, `exp`, `shards`; `start_stage` adds stages and `offline_hours` adds hours.
- **UI:** `AscendPopup`, opened from the HERO tab. ASCEND leads to a confirmation page whose button unlocks after 1.5 s; BACK sits where ASCEND was. After it, `EventBus.state_reloaded` makes combat start over from the new stage.
- **Cloud mode:** needs the server. `rpc_ascend` and `rpc_buy_ember_node` return the full ledger, which the client adopts as is (§5.2).

### 4.11 Bestiary (`BestiarySystem`)

- 20 entries: every mob and boss that appears in a zone. Farm kills and stage-boss wins count; trials and the Rift do not. Counts are lifetime values and survive an Ascension.
- Tiers: mobs at 100 / 3,000 / 30,000 kills (5 / 10 / 20 Diamonds), bosses at 1 / 5 / 20 wins (5 / 10 / 15). All 60 tiers together pay 660 Diamonds, well inside the 2,000 the save trigger accepts at once.
- A save without `bestiary` (before v0.4.0) gets one boss win per cleared stage. Mob kills start at 0, because `total_kills` cannot be split by enemy.
- `BestiaryPopup` (QUEST tab) shows art, element, zone and progress; unmet enemies are dark shapes. One button claims every open tier.

### 4.12 Weekly Rift (`RiftSystem`)

- **Week:** starts Monday 00:00 WIB. `week = floor((unix + 25200 − 345600) / 604800)`; the rule is `rules[week mod 8]`. Unlocks at best stage 30.
- **Attempt:** 45 s for the whole attempt, full HP and MP at the start. Layer `n` has `mob_hp(best stage) × 20 × hp_base × hp_growth^(n−1)` HP and `boss_atk(best stage) × atk_growth^(n−1)` ATK. A broken layer is replaced at the same spot by the next one, up to 10. Time up or defeat ends the attempt; the layers broken count. Attempts are unlimited and change neither stage, kills nor dailies.
- **Rules:** four oaths (only skills of one element can be cast; the boss has the element it counters), basic attacks −80%, skills −70%, boss attacks ×2, no MP regeneration. Passives always work. Skills an oath forbids show `SEAL`.
- **Rewards** per week: 1 / 3 / 5 layers pay 10 / 20 / 30 Diamonds, each once. The best result of the week and a lifetime record (`rift_record`) are kept.
- **LOCAL_ONLY:** the device clock decides the week. A clock moved back does not reopen a week.
- **Cloud:** `rpc_rift_result(p_week, p_layers)` uses the server date, pays each tier once and refuses other weeks with `WEEK_CHANGED`; the client then takes over the server's week, best result and paid tiers. The layer count is reported by the client; the server bounds the payout. A result that could not be sent is sent when the Rift screen is opened again.

## 5. Persistence and cloud

### 5.1 Local save (`SaveManager`)

- File: `user://save.json`. This maps to IndexedDB on Web and app storage on Android.
- Autosave every 10 s, plus on close (`NOTIFICATION_WM_CLOSE_REQUEST`) and pause (`NOTIFICATION_APPLICATION_PAUSED`).
- Event saves with these reasons trigger an immediate cloud sync: `boss_clear`, `promotion`, `summon`, `combine`, `offline_claim`, `daily_claim`, `ascend`, `ember`, `rift`, `bestiary`, `pause`, `close`, `manual`.

### 5.2 Cloud mode (`SupabaseClient`)

- **Enabled** when `config.gd` defines a non-empty `SUPABASE_URL` and `SUPABASE_ANON_KEY` (`AppConfig.is_cloud_enabled()`). CI injects them for production web builds; they are never committed.
- **Auth:**
  - Uses anonymous sign-in. The session is stored in `user://supabase_session.json`.
  - A refresh failing for network or 5xx reasons keeps the session; only a 400, 401 or 403 drops it.
- **Sync:**
  - A save with fewer Ascensions than the server ledger is refused with `STALE_RUN` (another device ascended, or the answer to our own request got lost). The client then loads the cloud save.
  - The client pushes a dirty state every 180 s, or immediately for the reasons in §5.1 (minimum 2 s apart).
  - At boot the client pulls the cloud save. `choose_newer_save` first prefers a remote save with more Ascensions, then the newer `last_save_unix`, breaking ties with `max_stage_reached`. If there is no local file, the remote save wins.
- **Account linking** (email + 6-digit code, no deep links):
  - *Secure account:* `PUT /auth/v1/user {email}` on the current anonymous session, then `POST /auth/v1/verify {type: "email_change", email, token}`. The user ID and cloud save stay the same; the account becomes permanent.
  - *Sign in (other device):* `POST /auth/v1/otp {email, create_user: false}`, then `POST /auth/v1/verify {type: "email", email, token}`. The session switches to that account and `SaveManager.load_account_save()` makes the account's cloud save replace local progress (an account without a save adopts the local progress instead).
  - The session file stores `account_email` and `is_anonymous`. Errors from Supabase Auth (`msg`, `error_description`) are shown in a toast.
  - **Project setup:** the Supabase email templates *Change Email Address* and *Magic Link* must contain `{{ .Token }}`, and a custom SMTP is needed beyond Supabase's built-in test mailer.
- **Leaderboard:** `leaderboard_entries`, top 10 by lifetime best stage, then level, with the Ascension count from the server ledger. Display names are sanitized to 2–20 characters.
- **Economy RPCs:** `rpc_summon(kind, count, pool = 1)`, `rpc_batch_combine()`, `rpc_claim_offline_reward()`, `rpc_claim_daily(id)`, `rpc_ascend(ascensions)`, `rpc_buy_ember_node(node, level)` and `rpc_rift_result(week, layers)`. The two Ascension calls take the count or level the client sees, so a repeated request is never applied twice. The client pushes local state first, then applies the RPC result as a delta to the live state.

### 5.3 Database (`supabase/migrations`, applied in order, append-only)

| Migration | Content |
|---|---|
| `0001_init` | `player_saves(user_id PK, save_version, state_json, updated_at)`, `leaderboard_entries(user_id PK, display_name, max_stage_reached, level, bosses_defeated, updated_at)`, RLS own-row policies, public leaderboard read |
| `0002_rpc_anticheat` | Integrity trigger, `bn_*` BigNumber SQL helpers, the three RPCs (`SECURITY DEFINER`, `FOR UPDATE`, server RNG and clock) |
| `0003_grants` | Explicit `anon` / `authenticated` grants |
| `0004_v020_weapons` | 24-weapon migration, RPC updates |
| `0005_offline_fix` | `last_seen_at`; offline counts only gaps of 300 s or more |
| `0006_design_rules` | Bounded growth of `max_stage_reached` and diamonds on direct writes; leaderboard cannot exceed the player's own save; skill cap; combine auto-equip rule |
| `0007_upsert_limits_fix` | First-insert limits apply only when no save row exists |
| `0008_dailies` | `daily_claims`, `login_streaks` (select-own RLS, no client writes), `wib_today()`, `rpc_claim_daily(p_id)` |
| `0009_ascension` | `ascension_ledger` (select-own RLS, no client writes), `rpc_ascend`, `rpc_buy_ember_node`; the save trigger copies the ledger into every save and refuses finished runs; Ember bonuses in the offline reward; `leaderboard_entries.ascensions` |
| `0010_skills_v040` | `rpc_summon` takes `p_pool`: 1 = the eight skills of v0.3.x (default), 2 = all 14 |
| `0011_rift` | `rift_results` (select-own RLS, no client writes), `rift_week()`, `rpc_rift_result`; `bn_cmp` treats 9.99999999999999 and 10 as equal |
| `0012_offline_12h` | `max_offline_sec`: offline cap 12 h plus Banked Coals (was 8 h) |
| `0013_offline_18h` | `max_offline_sec`: offline cap 18 h plus Banked Coals |

Security properties:
- RLS on every table.
- No `service_role` key anywhere.
- RPCs are `SECURITY DEFINER` with `search_path = public, pg_temp` and revoked from `public, anon`.

Combat itself is client-side; the server limits are a mitigation, not full authority.

## 6. Audio

- SFX: `hit`, `crit`, `skill`, `die`, `click`, `boss_horn`, `boss_clear`, `level_up`, `summon`, `combine`.
  - 8 pooled players, with a minimum interval of 45 ms per sound.
  - `hit` and `die` get ±5% pitch variation.
- BGM:
  - One loop per zone (`bgm_<zone>.wav`, 16 kHz mono, 6.9–10.7 s).
  - `AudioManager.play_stage_bgm(stage)` is called from the HUD's stage-change handler. It switches tracks with a 0.8 s crossfade between two players, from −12 dB down to −40 dB.
  - The loop end is computed from the stream length (the files are QOA-compressed).
- On Web, music starts after the first input event (browser autoplay rules).
- The SFX and BGM toggles persist in `user://audio.cfg`.
- Display settings (`GameSettings`) persist in `user://settings.cfg`, section `display`: `damage_numbers` (floating hit numbers on the hero and enemies), `screen_shake` and `notation` (`suffix` = `12.3K`, `scientific` = `1.23e4` from 1,000 up), `reduce_motion` and `language` (`en`, `id`). They are device-local, never synced, and only the loading screen and the HUD load them, so tests and the sim always use the defaults. Turning shake off still draws the shake offsets from the RNG, so seeded runs do not change.
- **Reduce motion** stops the particles, cloud drift and lightning of `BackdropAmbience`, the camera shake, the enemies' knockback and death hop, the hero's lunge and the kill-counter pop. All of them are display only.
- **Languages:** English source strings are the keys; `godot/locale/id.po` holds the Indonesian text. Fixed texts on labels and buttons are translated by Godot itself; texts with values go through `Loc.t("pattern %d") % value`. Without a saved choice the device language decides (Indonesian if it is `id`, English otherwise). Proper names (zones, monsters, weapons, skills, ranks, elements, Rift rules, Ember nodes) and error texts sent by the server are not translated. `scripts/check_translations.py` checks completeness and placeholders.
- **First-session tips** (`HintSystem`): five one-time tips (`enhance`, `boss`, `summon`, `equip`, `skills`), each shown the first time its situation applies (affordable enhancement, cleared wave without AUTO, Diamonds for a pull, a stronger unlocked weapon, an empty slot with an unused skill). One tip at a time in a banner under the toast line, never during boss fights or popups; its target button pulses. GOT IT or doing the action marks it seen; SKIP TIPS marks all five. Seen tips live in the save.

## 7. Platform requirements

- **Web:**
  - Single-threaded export: no `SharedArrayBuffer`, no COOP/COEP headers.
  - Content-hashed filenames (`index.<hash>.*`), with long cache times for hashed files and `no-cache` for `index.html`. A `version.json` reports the build.
- **Android:**
  - Portrait only. Back closes popups first (`quit_on_go_back=false`) and saves before quitting.
  - The HUD respects the display safe area.
  - Release builds are signed with a keystore kept outside the repo. The device checklist is `docs/QA_ANDROID.md`.
- **Performance:**
  - Pooled enemies, VFX and damage text.
  - Static content is cached by `GameData`, and background textures are cached per path.
- **Versioning:** `application/config/version` in `project.godot` is the single source. The Android version name, the loading screen, the web shell and `version.json` all derive from it, and the CHANGELOG must have a matching heading (CI checks this).

## 8. Build, CI and deploy

| Workflow | Trigger | Does |
|---|---|---|
| `ci.yml` | push to `main` and `v*` tags, PRs to `main` | `validate`: JSON parses, daily rewards match `0008` and Ember data matches `0009`, skill weights match `0010`, Rift tiers match `0011`, SQL security rules (RLS, no `service_role`, RPC hardening), single version source plus CHANGELOG entry, workflow YAML, no tracked keystore or `config.gd`. `sql-tests`: every migration on an in-memory Postgres (`scripts/test_migrations.mjs`). `godot-tests`: headless import, `test_runner.gd`, smoke boot |
| `balance.yml` | push or PR to `main` touching `godot/src/**`, `godot/data/**`, the sim, the checker or the workflow | 16-seed balance sim; fails on pacing drift beyond ±25% or a survivability breach |
| `deploy-web.yml` | push to `main` touching `godot/**`, `web/**`, the build script or the workflow | Exports the web build, injects the optional Supabase config, deploys to Vercel production. Skips visibly when secrets are missing |
| `supabase-keepalive.yml` | cron every 3 days | Pings Supabase so the free tier does not pause |

Local builds: `scripts/build_web.ps1` and `scripts/build_android.ps1`. Release signing reads `GODOT_ANDROID_KEYSTORE_RELEASE_*` or `~/.android/idle-slayer-warrior-release.jks.credentials`.

## 9. Testing and acceptance

- **`godot/tests/test_runner.gd`** (headless; 1,072 assertions) covers:
  - BigNumber math and formatting; StatCalc formulas; progression; promotions; offline rewards.
  - Weapons (24, ordered, weights sum to 100) and legacy save migration.
  - Zones: stages 1–200 covered, ≥ 2 mob types per zone, every sprite, background and BGM exists, drop tables never regress, `+N` loop names, trial bosses.
  - Quests: at least 25, unique IDs, the last one requires Mythril.
  - Elements: multiplier table, counter cycle, every enemy and zone has an element, bosses share the zone element, every zone has a damaging counter skill, zone toughness applies to mob and boss HP.
  - Skills and traits: at least two damaging skills per element, one unique icon per skill, heal gate and cap, chill, brand, MP regen, one trait per rarity, a Legendary I beating a higher-ATK Mythic IV against bosses.
  - Bestiary: 20 entries, tiers paid once, credit for older saves, kept by an Ascension.
  - Weekly Rift: Monday 00:00 WIB boundary, one effect per rule, payouts, clock moved back, server corrections, and the rules in a real fight.
  - Dailies: WIB day boundary, rollover reset, claim once, event hooks (enhance, summon), login streak continue/restart/7-day wrap, save v5 round-trip and v4 defaults, server daily deltas.
  - Account: email/code validation, Auth error parsing, verified sign-in switches the session, rejected codes keep it; the HTTP client never inflates gzip itself (Web).
  - Settings and tips: scientific notation, settings.cfg round-trip, seeded combat identical with shake, damage numbers and motion off and in Indonesian, every screen fits 360 px in both languages, tip triggers and order, skip all, `hints_seen` save round-trip.
  - Save round-trip; the cloud offline/RPC delta application; the combat loop and pools.
  - Ascension: what resets and what stays, node costs and limits, save v6 round-trip and v5 defaults, offline reward equal to the server's numbers, server answers adopted, the confirmation lock.
- **`scripts/test_migrations.mjs`** (Node, PGlite): applies all migrations in order, then checks older clients, edited saves, double claims, stale runs, node costs, offline bonuses, the skill pools, the Rift and the leaderboard as the `authenticated` role.
- **`godot/tests/balance_sim.gd`** plus **`scripts/balance_check.py`**:
  - A scripted player with a 4 h first session, then four 30-minute check-ins a day, claiming offline rewards, finished dailies and the login streak, over 35 days.
  - Gate: the median over 16 seeds of every promotion time is within ±25% of target (Copper 4 min, Iron 3 h, Bronze 24 h, Silver 4 d, Gold 10 d, Mythril 24.5 d).
  - Lost boss fights ending in death must be ≤ 50%, and farming deaths ≤ 3 per hour.
- **Before a release:**
  - CI must be green, the CHANGELOG entry present and the version bumped.
  - The Android QA checklist must be filled in on a real device.
  - Any new migration must be applied to the live project before the client that needs it is deployed.
