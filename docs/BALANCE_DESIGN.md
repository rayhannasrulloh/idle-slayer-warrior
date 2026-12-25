# Original Balance & Progression Design

> **IP Notice:** These formulas, tiers, names, and numbers are **original designs** for **IDLE SLAYER WARRIOR**, inspired by general mathematical patterns of the idle action RPG genre (piecewise cost ramps, multiplicative damage buckets, equipped + owned equipment passives, and multi-exponent BigNumber scaling). No copyrighted names, text, or raw tables are copied.

## 1. Damage Bucket Model (Why Multipliers Feel Great)

Every hit uses independent multiplicative buckets so players make meaningful optimization choices instead of blindly clicking one stat:

```text
FinalDamage = BaseATK
            × EquipATKMultiplier          # equipped weapon + passive owned bonuses
            × SkillTotalATKMultiplier     # buffs / passives (additive inside bucket)
            × PromotionMultiplier         # tier trials (1x, 2x, 5x, 18x, ...)
            × CritMultiplier              # 1.0 or (1.5 + CritDmg%) when rolled
            × ExecuteMultiplier           # 1.0 or (1.0 + ExecuteDmg%) rare burst proc (Death-Strike-style)
            × SkillCoefficient            # e.g. 1.0 basic attack, 4.5x..35x skill
            × ElementMultiplier           # skill hits only (v0.3.0): 1.5 counter, 0.75 same element, else 1.0
```

- **Elements (v0.3.0):** every enemy and zone has an element. Skill hits carry the skill's element; basic attacks are neutral. The counter cycle is **Ember → Frost → Storm → Gale → Ember** (Ember melts Frost, Frost grounds Storm, Storm scatters Gale, Gale smothers Ember). Since v0.4.0 every element has at least two damaging skills, so every zone has a damaging counter.

- **Basic Attack Speed** caps cleanly (e.g., `1.0` → `4.0` hits/sec) while **Strike-Triggered Skills** fire every `N` basic hits, making Attack Speed compound both DPS and skill uptime.
- **MP Regeneration** stays relevant: combining 2–3 passive `0 MP` skills with active `MP` skills creates real buildcraft (Burst Boss vs Fast Farm vs Sustain).

## 2. Number Scaling (`BigNumber`)

Because stage HP and rewards grow exponentially past `1e18` (`int64` overflow happens well before Stage 200 in this genre), represent Gold, EXP, Damage, and HP with:

```text
BigNumber { m: float, e: int }   # normalized: 1.0 <= m < 10.0, or (0.0, 0)
```

Display suffixes: `""`, `K` (`1e3`), `M` (`1e6`), `B` (`1e9`), `T` (`1e12`), `Qa` (`1e15`), `Qi` (`1e18`), `Sx` (`1e21`), then `aa`, `ab`, `ac`, ...

## 3. Core Systems (MVP v0.1.0)

### A. Gold Enhancements (Repeatable Sinks)
| Stat | Base Effect / Lv | Base Cost | Growth Formula | Soft Milestone |
|---|---|---|---|---|
| **ATK** | `+10` flat, then base ATK `×1.055` per level (compounding, v0.3.0) | `25,000` Gold | `1.065^lv`, `+25%` step every `5,000` levels | First bought around Stage 20–25, when the onboarding gifts run out |
| **HP** | `+80` flat, then Max HP `×1.01` per level (compounding, v0.3.0) | `10` Gold | `1.058^lv`, same step rhythm | Keeps boss survivability tied to gold |
| **HP Regen** | `+6 / s` | `15` Gold | Moderate exponential | Sustains tanking boss hits |
| **CRIT Rate** | `+0.1%` (cap `100%` at Lv.1000) | `50` Gold | Smooth geometric (`1.035^lv`) | Early spike |
| **CRIT DMG** | `+2.0%` | `40` Gold | Piecewise geometric | Mid-game sink |
| **Execute Rate** | `+0.1%` (cap `50%` at Lv.500) | `250` Gold | Steep geometric (`1.12^lv`) | Unlocks after Stage 20 |
| **Execute DMG** | `+5.0%` | `200` Gold | Steep geometric (`1.09^lv`) | Unlocks after Stage 20 |

### B. Character Level Growth Points
- Each level grants **`3` Growth Points** allocatable into:
  - **Power (STR):** `+5` base ATK per point
  - **Vitality (HP):** `+30` base HP per point
  - **Recovery (VIT):** `+5` HP regen per point
  - **Precision (CRI):** `+0.2%` Crit DMG (or `+3` Crit power rating)
  - **Fortune (LUK):** `+0.5%` Gold & Shard bonus

### C. Promotion Ranks (Major Milestones)
| Rank | Recommended Stage | ATK & HP Mult | Extra Bonus |
|---|---|---|---|
| **Wood** | Start | `1×` | — |
| **Copper** | Stage 15 | `2×` | `+10% EXP` |
| **Iron** | Stage 35 | `5×` | `+20% EXP, +15% Gold` |
| **Bronze** | Stage 60 | `15×` | `+35% EXP, +25% Gold` |
| **Silver** | Stage 105 | `35×` | `+50% EXP, +40% Gold` |
| **Gold** | Stage 140 | `100×` | `+75% EXP, +60% Gold` |
| **Mythril** | Stage 170 | `300×` | `+100% EXP, +80% Gold` |

Recommended stages were retuned in v0.3.0 (Silver 95→105, Gold 130→140, Mythril 175→170); see §4.

### D. Weapons (Rarity × Sub-Grade Matrix)
- **6 Rarities:** `Common`, `Uncommon`, `Rare`, `Epic`, `Legendary`, `Mythic`
- **4 Grades per Rarity:** `IV → III → II → I` (24 total weapon slots later; **6 starter weapons** in MVP Batch 1: 1 per rarity).
- **Combine Rule:** **`5` copies of a weapon → `1` copy of the next grade/rarity** (plus `Batch Combine` button to cascade automatically).
- **Dual Effect:**
  - **Equipped Bonus:** active ATK% multiplier when wielded.
  - **Owned Passive Bonus:** smaller permanent ATK% stack (`~20%` of equipped value) even when unequipped — makes every gacha pull and combine feel rewarding!
- **Enhance Cap:** `Lv.200` using **Shards** (dropped by stages & bosses).

### E. Original Skill Taxonomy (Elements & Triggers)
- **4 Elements:** `Ember`, `Frost`, `Gale`, `Storm`
- **4 Trigger Types:**
  - `ACTIVE_CD`: fires every `cooldown` seconds if MP sufficient.
  - `ACTIVE_STRIKE`: fires every `req_strikes` basic attacks if MP sufficient.
  - `BUFF_DURATION`: temporary boost (`+ATK%`, `+ATK SPD%`, or `+Execute%`).
  - `PASSIVE`: always active, `0 MP` cost (builds mana sustainability).
- **Starter Batch (8 original skills for v0.1.0):**
  1. `Ember Arc` (`ACTIVE_STRIKE`, 6 hits, AoE slash)
  2. `Cinder Burst` (`ACTIVE_CD`, 10s, heavy boss nuke)
  3. `Frost Lance` (`ACTIVE_CD`, 5s, fast farm projectile)
  4. `Static Chain` (`ACTIVE_STRIKE`, 8 hits, hits multiple enemies)
  5. `Gale Tempo` (`PASSIVE`, `+20%` base ATK SPD)
  6. `Iron Resolve` (`PASSIVE`, `+25%` Total ATK)
  7. `Battle Trance` (`ACTIVE_CD`, 15s, reduces remaining cooldown/strikes of other skills by `25%`)
  8. `Last Stand` (`BUFF_DURATION`, scales ATK bonus as HP decreases)
- **Added in v0.4.0:**
  9. `Windshear Fan` (Gale, `ACTIVE_STRIKE`, 5 hits, 4.0x on up to 5 foes)
  10. `Falling Talon` (Gale, `ACTIVE_CD`, 8s, 12.0x on one foe)
  11. `Hoarfrost Ring` (Frost, `ACTIVE_CD`, 9s, 5.0x on up to 7 foes, delays their next attack by 1.2 s)
  12. `Storm Brand` (Storm, `ACTIVE_CD`, 12s, 9.0x on one foe, which takes +20% damage for 6 s)
  13. `Still Waters` (Frost, `PASSIVE`, +40% MP regen)
  14. `Ember Mending` (Ember, `ACTIVE_CD`, 20s, heals 30% of Max HP, only below 70% HP)

### F. Stage Pacing & Wave Structure
- **Zones:** Group every `5–10` stages into an area theme (`Sunlit Meadow`, `Mossy Hollow`, `Ashen Ridge`, `Obsidian Keep`, ...).
- **Wave Size:** starts at `5` mobs/wave in Stage 1, ramps gradually to `12–14` mobs/wave by Stage 120+.
- **Boss Fight:** triggered manually (or auto-retry toggle) after clearing the stage kill quota; time limit **`30s`**.
  - `BossHP ≈ MobHP × 25..40` (larger spike every 10th stage as a satisfying gear check).
  - `GoldReward` grows smoothly with area multiplier stepping up every 20 stages after Stage 50.
  - **Stage Drop Table:** each stage has a small chance (`0.05%–0.5%`) to drop a tier-appropriate Weapon or Shards while idling.

## 4. Pacing & Balance Simulator (v0.3.0)

### Why v0.2 had to change
The M1 simulator showed two structural walls in v0.2.2: ATK and HP enhancements were purely linear (`+10` / `+80` per level, costs `×1.065` / `×1.058`), while mob HP grows `×1.24` and boss ATK `×1.06` per stage. Gold only bought about 3 levels per stage, so power grew polynomially against an exponential curve: a fresh player reached Stage 50 in 13 minutes, then the boss killed the hero in every attempt around Stage 55–60 and no amount of farming helped.

### Current formulas (`godot/src/systems/StatCalc.gd`)
```text
BaseATK  = (500 + 5·(Level-1) + 5·STR + 10·ATKLv) × 1.055^ATKLv
MaxHP    = (250 + 30·(Level-1) + 30·HPpts + 80·HPLv) × 1.01^HPLv × PromotionMult
ATK cost = 25,000 × 1.065^ATKLv
MobHP(s) = 1,400 × 1.307^(s-1)                     (Stage 1 ratio to BaseATK unchanged: 42 : 15)
MobATK(s)= (9 + 4.5·(s-1)) × 1.035^(s-1)
```
Gold, EXP and level-EXP formulas are unchanged because `rpc_claim_offline_reward` mirrors them on the server. Compounding enhancement multipliers make hero power grow like `(gold × time)^0.85`, so a wall gives way to farming at a predictable rate instead of never.

### Pacing targets and measured medians (16 seeds, v0.4.0 M4: 14 skills, traits, Bestiary, Weekly Rift, no Ascension)
Calendar time from install for the scripted player (4 h onboarding session on day 1, then four 30-minute check-ins a day, offline reward claimed each time). Gate: median within ±25%.

| Promotion | Stage | Target | Median | Range |
|---|---|---|---|---|
| Copper | 15 | ≈ 4 min | 3 min | 2–4 min |
| Iron | 35 | ≈ 3 h | 2.6 h | 1.1–9 h |
| Bronze | 60 | ≈ 1 day | 24.0 h | 9 h–33 h |
| Silver | 105 | ≈ 4 days | 3.3 d | 2.0–4.6 d |
| Gold | 140 | ≈ 10 days | 8.5 d | 6.0–11.5 d |
| Mythril | 170 | ≈ 3.5 weeks | 20.7 d | 17.2–25.2 d |

The Copper target was revised from 30 min: the starter diamonds and quests carry every run to Stage 15 in about 4 minutes, and slowing that down would mean a grindy first session. The spread between seeds comes mostly from gacha luck (an early Legendary weapon roughly halves the time to the next promotion).

Offline cap 8 h → 12 h (after v0.4.0; the simulated night is 10.5 h away): Silver 3.2 d, Gold 8.0 d, Mythril 19.5 d (×0.80), Copper to Bronze unchanged. With Ascension: Mythril 16.5 d, first Ascension 3.4 d, regain ratio 0.25 over 48 seeds with either cap. One run's ratio is anywhere in 0.11–0.41, because it depends on where the reset falls between sessions, so 16 seeds can miss the ±25% band by chance (they gave 0.33); the Ascension gate now uses 32 seeds.

Offline cap 12 h → 18 h (after v0.4.1): the pacing above does not change, because the simulated player is never away longer than 10.5 h. A player who opens the game once a day gets up to 50% more offline income; the gate does not cover that player.

Content levers checked by the gate (v0.4.0 M4): the extra Diamonds (Bestiary up to 660 once, Rift 60 a week, new quests 260 once) bring Silver to Mythril about 10% forward (Mythril 23.5 → 20.7 days, still ×0.84). The simulated player enters the Rift once a week and again whenever its power grew ×1.5. Layers broken at the first try / best of the week, median: Dulled Edge at Stage 30 2 / 5, Frost Oath 3 / 4, Frenzied Foe 2 / 3, Storm Oath 1 / 3. Rift strength follows the best stage, so a reward tier needs a fitting build and some growth, not a high stage. Rules after week 4 (Dry Wells, Gale Oath, Faded Sigils, Ember Oath) are barely covered by the 28-day runs.

Content levers checked by the gate (v0.4.0 M3): 14 skills and weapon traits brought Mythril to 17.3 days (×0.71) and Bronze to 18.5 h (×0.77). The new skills keep their numbers; the zone toughness went up instead: Frostfang Pass ×1.3 → ×1.45, Stormspire Heights ×1.15 → ×1.35, Abyssal Throne ×1.6 → ×2.6. The simulated player equips the best affordable damaging skills for each zone element next to Iron Resolve, Gale Tempo and Last Stand.

Content levers checked by the gate (v0.3.0 M3): elements made every Frost zone much easier, because Ember (the strongest skills) counters Frost: without compensation Bronze came 44% early. Each zone from Stage 21 therefore has a **toughness** `hp_mult` in `stages.json` (mob, boss and trial HP of that zone): Obsidian Keep ×1.15, Frostfang Pass ×1.3, Sunken Bastion ×1.1, Stormspire Heights ×1.15, Abyssal Throne ×1.6 (v0.3.0 values). A zone is built to be countered; a player who ignores elements progresses more slowly than the targets. Daily missions and the login streak (about 80 Diamonds a day) cost roughly 10% on Gold and Mythril on their own and are part of the measured profile.

Content levers checked by the gate (v0.3.0 M2): zone mob pairs average the goblin's `×1.35` HP / `×1.2` ATK that the curve was tuned against; weapon drops step up one grade per zone (Legendary IV from Stormspire, Mythic IV only in the Abyssal Throne); milestone quest rewards are kept small (about 1,400 Diamonds over all 18 v0.3.0 quests) because the first draft (3,700 Diamonds) made Silver and Mythril about 30% too fast.

Survivability gate: lost boss fights must mostly end on the timer, not by the hero dying (currently 0% deaths), and farming deaths stay under 3 per active hour (currently about 2).

### Running it
```bash
# Ascension profile (see §5), one seed
godot --headless --path godot -s res://tests/balance_sim.gd -- --seed=1 --days=30 --ascend=110 --stop-at-mythril
# one seed, full table (about 60 s)
godot --headless --path godot -s res://tests/balance_sim.gd -- --seed=1 [--days=35] [--trace]
# 16 seeds, median gate (what the Balance workflow runs)
python scripts/balance_check.py --godot <godot-binary> --seeds 16 --check
```

## 5. Ascension (v0.4.0, tuned in M1)

Rules are in `AscensionSystem`, numbers in `godot/data/ascension.json`. The server mirrors them in `0009_ascension.sql`.

```text
Embers(S)        = floor(10 × 1.02^(S − 100)),  S = stage when ascending, from Stage 100
Node cost        = cost_base + cost_step × level
AscensionMult(x) = 1 + per_level × level        # own bucket per effect
Power            = ATK and Max HP, like a promotion
```

### Measured medians (16 seeds, first Ascension at Stage 110, then every 10 stages)
| Metric | Target (±25%) | Median | Range |
|---|---|---|---|
| First Ascension | 4 d | 3.5 d | — |
| Time to regain the old best / first run | 0.25 | 0.25 | — |
| Silver | 4 d | 3.4 d | 2.0–5.2 d |
| Gold | 10 d | 9.2 d | 6.4–13.2 d |
| Mythril | 18 d | 17.2 d | 12.4–21.6 d |

Copper, Iron and Bronze come before the first Ascension. The profile without Ascension is unchanged (Mythril 20.7 d).

### When to ascend (4 seeds, median day)
| First Ascension | Silver | Gold | Mythril |
|---|---|---|---|
| never | 3.1 | 8.0 | 19.8 |
| Stage 100 (as soon as it unlocks) | 3.8 | 9.2 | 16.1 |
| **Stage 110** | 3.1 | 8.2 | 16.1 |
| Stage 120 | 3.1 | 9.4 | 16.8 |

- Ascending pays off, and doing it the moment it unlocks costs about a day on Silver and Gold for no gain on Mythril.
- **It pays off late.** The player who never ascends has the higher best stage until about day 10. The Ascension screen has to explain the long-term gain.
- Mythril hardly reacts to the size of the Ember bonuses: raising the cost of the two main nodes moved it by about a day. Much of the gain comes from what climbing again adds for good (levels, Shards, weapon drops).
- After a reset the hero has no HP enhancements, so the simulated player buys HP while a level costs under 1% of their Gold. Without that they died to mobs about 6 times an hour.
