# IDLE SLAYER WARRIOR — Roadmap v0.4.0 "Embers of Ascension"

> **Status:** approved (2026-12-22), decisions in §6. M0: v0.3.2 released, phone QA and two-device account test open. 5.1 and M1 done. M2 live. M3 live. M4 live. M5 live. v0.4.0 prepared; phone QA passed except the items marked in QA_ANDROID.md.
> **Baseline:** `main` after PR #9 (843 headless tests, Supabase migrations `0001`–`0008`). The latest published release is `v0.3.1`; the changes since then are not in any APK yet.
> **Theme:** give players a reason to keep going after the wall. Add a prestige loop, more real build choices, and a goal beyond Stage 200.

## 1. Where the Game Stands

| Area | Today | Gap |
|---|---|---|
| Long-term loop | Median player reaches Mythril (the last rank) on day 21 and Stage 193 by day 35 (16-seed simulator) | Nothing resets or renews. After Mythril only `ABYSSAL THRONE +N` repeats |
| Skills | 8 skills for 6 slots | Almost no choice: a full loadout leaves out only two |
| Elements | Counter cycle across 4 elements | Gale has only passives, so Ember enemies (Ashen Ridge) have no damaging counter |
| Skill icons | 8 skills borrow generic UI and weapon icons (Iron Resolve shows a sword, Gale Tempo an emerald) | Same ambiguity problem that v0.3.2 fixed for characters and backgrounds |
| Weapons | 24 grades, 6 icons, one per rarity; only ATK% differs | A better weapon is only a bigger number |
| Language | English only, text hardcoded in scripts and JSON | No localization support |
| Code | `GameHUD.gd` is 2,330 lines, about a third of all game code | Every new screen makes it harder to change safely |
| Device QA | `docs/QA_ANDROID.md` has never been filled in | Scrolling, summon reveal, particles and account linking are unverified on a phone |

## 2. Milestones (recommended order)

Sizes describe scope, not calendar time: **S** = one system or file, **M** = several systems plus tests, **L** = client, server, simulator and UI together.

### M0 — Ship v0.3.2 and close open QA (do first)
| # | Item | Size | Done when |
|---|---|---|---|
| 0.1 | Release `v0.3.2`: bump the version and `version/code` to 7, signed APK, GitHub Release | S | The phone runs v0.3.2 and `version.json` shows it |
| 0.2 | Device QA on the POCO M6: scroll every tab, tap buttons, live 10x summon, 5 minutes of full packs with particles | S | `docs/QA_ANDROID.md` filled in, with a measured frame rate |
| 0.3 | Account linking tested on two devices (needs `{{ .Token }}` in the Supabase email templates and working SMTP) | S | Device B restores Device A's save by OTP |

### M1 — Ascension design lock in the simulator (gate for M2)
| # | Item | Size | Done when |
|---|---|---|---|
| 1.1 | Teach `balance_sim.gd` to ascend: policy, Ember spending, longer horizon (60 days instead of 35) | M | It reports time to each Ascension and time to regain the old best stage |
| 1.2 | Tune the Ember formula and tree against the targets in §6 | M | 16-seed medians within ±25%; ascending beats pushing at the target point, and is not optimal the moment it unlocks |
| 1.3 | Keep the gate affordable: a longer horizon must not make CI much slower | S | Seeds split across parallel CI jobs, or a second gate that runs only when Ascension inputs change |

### M2 — Ascension
| # | Item | Size | Done when |
|---|---|---|---|
| 2.1 | Rules in a static `AscensionSystem` + `data/ascension.json` (§3) | M | Tests cover what resets, what is kept, Ember gain and tree limits |
| 2.2 | Migration `0009_ascension.sql`: `rpc_ascend` and `rpc_buy_ember_node`; `rpc_claim_offline_reward` applies Ember gold and EXP bonuses; save trigger limits Embers | L | Live-tested like `0005`–`0008`; editing Embers in a save has no effect; claiming twice for one run is impossible |
| 2.3 | ASCEND panel: preview of Embers gained, clear "you lose / you keep" lists, confirmation, short sequence, Ember tree | M | No Ascension is possible by a single mistap; works offline in `LOCAL_ONLY` |
| 2.4 | Ascension count on the leaderboard and beside the rank | S | Sorting still uses lifetime best stage |

### M3 — Real build choices
| # | Item | Size | Done when |
|---|---|---|---|
| 3.1 | 6 new original skills (14 in total), including 2 damaging Gale skills | M | Every element has at least 2 damaging skills; every zone has a damaging counter |
| 3.2 | One original icon per skill (14) | M | Contact sheet reviewed; no skill borrows a UI or weapon icon |
| 3.3 | New summon pool: server-side skill weights change in the same migration series (`0010_skills_v040.sql`) | M | Client and SQL weights match, checked in CI; old saves keep their skill levels |
| 3.4 | Weapon traits: one small effect per rarity line, for example cleave reach or boss damage | M | A player can name a reason to equip a lower-ATK weapon; balance gate passes |

### M4 — Goals past Stage 200
| # | Item | Size | Done when |
|---|---|---|---|
| 4.1 | **Bestiary:** one entry per mob and boss (20) with art, element, kill count and small milestone rewards | M | Entries fill from normal play; rewards stay inside the save trigger's Diamond limit |
| 4.2 | **Weekly Rift:** one rule-changing boss challenge per week (for example "only Frost skills"), reset Monday 00:00 WIB, best result kept | L | Server decides the week and pays once; works offline with the device clock |
| 4.3 | Milestone quests for Ascension, Bestiary and Rift | S | Balance gate passes with the added rewards |

### M5 — Foundations and polish
| # | Item | Size | Done when |
|---|---|---|---|
| 5.1 | Split `GameHUD.gd` into one script per tab and popup. Do this **before** the M2 UI | M | No behavior change; all tests pass; no UI file above about 600 lines |
| 5.2 | Indonesian and English, switchable in Settings, using Godot translations | M | No hardcoded player-facing text; nothing overflows at 360 px in either language |
| 5.3 | "Reduce motion" setting: particles, cloud drift, knockback | S | Saved in `user://settings.cfg`; seeded combat unchanged |

**Build order:** M0 → 5.1 → M1 → M2 → M3 → M4 → 5.2 → 5.3.
**If scope must shrink:** cut 4.2 first, then 3.4. M0, M1, M2 and 3.1–3.3 are the core of the release.

## 3. Ascension Rules

Tuned in M1 with the simulator; the numbers live in `godot/data/ascension.json` and the results in [BALANCE_DESIGN.md](BALANCE_DESIGN.md) §5.

- **Unlock:** Stage 100 reached in the current run (median player: a little before Silver, about day 3).
- **Resets:** stage, wave, Gold and Gold enhancements.
- **Keeps:** character level and growth points, promotion rank, weapons, skills, Shards, Diamonds, quests, dailies, Bestiary, lifetime best stage.
- **Soul Embers gained:** `floor(10 × 1.02^(S − 100))`, where `S` is the best stage **of this run**. Stage 100 gives 10, Stage 150 gives 26, Stage 200 gives 72.
- **Ember tree** (permanent, 7 nodes in 3 branches):
  - *Wrath:* power (ATK and Max HP), boss damage
  - *Fortune:* Gold, EXP, Shards
  - *Haste:* start at a later stage, longer offline cap
- **Boss Diamonds** (+20) are paid once per stage. Otherwise every Ascension would repeat about 2,000 Diamonds.
- **New damage bucket:** `AscensionMultiplier`, kept separate from the others so its effect can be tuned alone.

Risks found in the current code that the design must handle:

1. **Embers need their own stage counter.** `max_stage_reached` is a lifetime value: it unlocks skill slots, drives quests and the leaderboard, and the save trigger limits its growth. It must not reset. Use the current stage: it never goes down inside a run, so it is already the run's best and needs no extra counter.
2. **Offline reward uses the current stage.** Ascending just before logging off would pay Stage 1 rewards. Either warn the player or use the start stage from *Haste*.
3. **Gold and EXP bonuses are mirrored on the server.** Any Ember bonus to them must ship with the SQL change, or client and server totals will drift apart.
4. **Mythril will come earlier.** Promotion multipliers survive the reset, so the 24.5-day target is replaced (§6.2).

## 4. Data & Backend Changes

- **Save:** `SAVE_VERSION = 6` with `ascensions`, `embers`, `ember_nodes`, `bestiary` and `rift`. A v5 save starts with no Embers.
- **Supabase:** `0009_ascension.sql`, `0010_skills_v040.sql`, and `0011_rift.sql` if 4.2 ships. All append-only, following the existing `SECURITY DEFINER` + revoke pattern.
- **Deploy order:** migrations must be live before the client merges, because a push to `main` deploys the web build at once. They must also keep working for older clients (v0.3.x APKs).

## 5. Release Checklist for v0.4.0
1. All headless tests and the balance gate pass in CI, including the new Ascension targets.
2. Migrations applied and live-tested, with a pass/fail table in the PR.
3. A real v0.3.x save migrates to v6 without losing anything, tested locally and through the cloud.
4. `docs/QA_ANDROID.md` filled in for the release APK.
5. README, SPEC, DESIGN, BALANCE_DESIGN and CHANGELOG updated; new icons contact-sheet reviewed.

## 6. Decisions (approved 2026-12-22)

1. **Ascension resets** stage and Gold progress only (§3). Levels, rank, weapons and skills stay.
2. **Pacing targets:** first Ascension around day 4, regain the old best stage in about a quarter of the original time, and Mythril around 18 days instead of 24.5.
3. **Release scope:** everything here. The Weekly Rift (4.2) is the first to move to v0.5.0 if M2 and M3 run long.
4. **Languages:** Indonesian and English in v0.4.0, done after the new screens exist because it touches all text.
5. **Existing players:** no free Embers. Players past Stage 100 can ascend on day one and get credit for their current stage.

## 7. Out of Scope for v0.4.0
- Real-money purchases and ads.
- PvP, guilds and chat.
- Fully server-authoritative combat.
- iOS builds and a custom Godot web template (still deferred; the `.wasm` is 37.7 MB uncompressed).
- New zones past Stage 200. Ascension reuses the eight existing zones.
