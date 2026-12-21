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
```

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
| **ATK** | `+10` (scaled by tier multiplier) | `10` Gold | Piecewise multiplier every `5,000` levels (`1.0× → 1.2× → 1.5× → 2.0× → ...`) | High level quest milestones |
| **HP** | `+80` | `10` Gold | Same piecewise rhythm | Keep slightly cheaper than ATK |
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
| **Silver** | Stage 95 | `35×` | `+50% EXP, +40% Gold` |
| **Gold** | Stage 130 | `100×` | `+75% EXP, +60% Gold` |
| **Mythril** | Stage 175 | `300×` | `+100% EXP, +80% Gold` |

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

### F. Stage Pacing & Wave Structure
- **Zones:** Group every `5–10` stages into an area theme (`Sunlit Meadow`, `Mossy Hollow`, `Ashen Ridge`, `Obsidian Keep`, ...).
- **Wave Size:** starts at `5` mobs/wave in Stage 1, ramps gradually to `12–14` mobs/wave by Stage 120+.
- **Boss Fight:** triggered manually (or auto-retry toggle) after clearing the stage kill quota; time limit **`30s`**.
  - `BossHP ≈ MobHP × 25..40` (larger spike every 10th stage as a satisfying gear check).
  - `GoldReward` grows smoothly with area multiplier stepping up every 20 stages after Stage 50.
  - **Stage Drop Table:** each stage has a small chance (`0.05%–0.5%`) to drop a tier-appropriate Weapon or Shards while idling.
