# DESIGN.md: IDLE SLAYER WARRIOR Game, Art & UX Design

> What the game should feel like and why. The exact rules and numbers are in [SPEC.md](SPEC.md); the formula derivations and pacing data are in [docs/BALANCE_DESIGN.md](docs/BALANCE_DESIGN.md); asset formats are in [docs/ASSET_SPEC.md](docs/ASSET_SPEC.md). Everything here is original: names, art, music and numbers. Genre conventions are used, but no other game's content.

## 1. Vision

A lone warrior fights through a twilight world on a phone screen held in one hand. The hero always fights by itself; the player's job is to make *choices* about where gold, diamonds and shards go, and to come back a few times a day to see big numbers grow and a new zone appear.

**Design pillars**

1. **Always progressing.** Something gets stronger every session, offline time included (§3.6). There are no hard walls: a stalled player can always farm their way through.
2. **Meaningful multipliers.** Damage is a product of independent buckets (base ATK, weapons, skills, promotion, crit, execute). Every system moves a different bucket, so no single button is always "the" answer.
3. **Short sessions, long arc.** About 4 minutes to the first promotion, about a day to Bronze, about 3.5 weeks to Mythril.
4. **Readable at 360 px.** Chunky pixel art, a 32-color palette, bold outlines and one font.
5. **Fair and offline-first.** No ads and no real money. The whole game works with no account; the cloud only adds backup and a leaderboard.

## 2. Core loop

```text
          ┌──────────── auto battle (farm wave) ────────────┐
          │  kills → Gold + EXP (+ rare drops: weapons, shards)
          ▼                                                 │
   wave quota full ──► BOSS (30 s) ──win──► next stage ─────┘
          │                 │ lose (timeout/death): back to farming, retry anytime
          ▼                 ▼
   spend Gold on Enhancements · spend Growth Points · summon (Diamonds)
   combine / enhance weapons (Shards) · equip skills · promotion trial
```

- **Seconds:** watching the hero cut through packs of mobs, damage numbers, kill streaks and skills fire.
- **Minutes:** clearing the wave, beating the boss, buying enhancements.
- **Hours and days:** zones, promotions, the weapon collection, milestone quests.

## 3. Systems design

### 3.1 Currencies

| Currency | Source | Sink | Role |
|---|---|---|---|
| **Gold** | every kill, boss clears, offline | Gold enhancements (7 stats) | Main, steady growth |
| **Diamonds** | boss clear (+20), promotion trials, quests, starter 100 | Weapon and skill summons | Excitement and collection |
| **Shards** | boss clears, rare farm drops, offline, skill overflow, quests | Weapon enhance (Lv.200 cap) | Long-term weapon investment |

### 3.2 Hero growth

- **Gold enhancements:** ATK and HP *compound*: each level adds a flat amount and multiplies the stat. This is what keeps gold relevant against the exponential enemy curve. Regen, Crit Rate and DMG, and Execute Rate and DMG are secondary sinks. Execute unlocks at Stage 20 as a mid-game novelty.
- **Growth points:** 3 per level, put into Power, Vitality, Recovery, Precision or Fortune. This is a small but personal build choice.
- **Promotions** (Wood → Copper → Iron → Bronze → Silver → Gold → Mythril) are the big milestone moments. Each one is a 30-second trial against the boss of its recommended zone. It multiplies ATK and HP (up to ×300) and adds EXP and gold bonuses. The trial can be attempted at any time; the recommended stage is advice, not a lock.

### 3.3 Weapons (collection meta)

- There are 24 weapons: 6 rarities (Common, Uncommon, Rare, Epic, Legendary, Mythic) × 4 grades (IV → I). Each has an original name, from *Iron Shortblade* to *Astral Starbreaker*.
- **Two bonuses:**
  - The **equipped** bonus applies only to the weapon you wield.
  - The **owned** bonus (about 20% of the equipped value) applies for every weapon ever unlocked.

  So every pull and every combine helps, even duplicates.
- **5 → 1 combine** is the main duplicate sink. *Batch Combine* cascades the whole collection in one tap and only auto-equips an upgrade.
- A weapon, once unlocked, is collected forever.
- **Traits:** each rarity line has one small effect that works while the weapon is equipped: attack speed, cleave reach, skill damage, cleave damage, boss damage or stronger counters. ATK still decides most choices, but a Legendary I beats the slightly stronger Mythic IV against bosses, and an Epic can be the better farm weapon.

### 3.4 Skills (buildcraft)

- There are 14 skills over 4 elements (Ember, Frost, Gale, Storm) and 4 triggers:
  - **Every N hits:** Ember Arc, Static Chain, Windshear Fan.
  - **Cooldown:** Frost Lance, Cinder Burst, Battle Trance, Falling Talon (one heavy hit), Hoarfrost Ring (delays attacks), Storm Brand (the target takes more damage), Ember Mending (heals, waits until HP is low).
  - **Timed buff:** Last Stand, which grows stronger as HP drops.
  - **Passive, 0 MP:** Gale Tempo (attack speed), Iron Resolve (ATK), Still Waters (MP regen).
- Every element has at least two damaging skills, so every zone can be countered. With 14 skills for 6 slots, a loadout leaves more out than it takes.
- Every skill has its own icon: a square frame for skills that are cast, a round one for passives, and a backdrop in the color of the element.
- Up to 6 slots unlock early (Stage 2, 4 and 7). There are 3 presets, for example a boss burst build versus a fast farm build.
- MP (100, regenerating 6/s) is the tension that makes passive picks matter.
- Duplicates from summons level a skill up to Lv.50; past the cap, duplicates turn into shards.
- **Elemental affinities:** every enemy and zone has an element. Skills hit with their element; basic attacks are neutral.
  - The cycle is **Ember → Frost → Storm → Gale → Ember**: Ember melts Frost, Frost grounds Storm, Storm scatters Gale, Gale smothers Ember.
  - Countering an enemy deals ×1.5 (`WEAK`); hitting your own element deals ×0.75 (`RESIST`).
  - The zone element sits next to the wave bar, and the Skill tab marks *COUNTERS* and *RESISTED* for the current zone, so swapping a preset before a new zone is a real choice.
  - Zones from Stage 21 are **tougher** (extra HP) because they are built to be countered: a player who adapts keeps the target pace, one who ignores elements goes slower.

### 3.5 World and stages

- Each stage is a farm wave (5 → 14 kills) followed by a 30-second boss. Every 10th boss is a gear check with extra HP.
- Losing is gentle: there is no penalty, farming continues and you can retry right away.
- Eight zones lead to Stage 200. After that the last zone loops as `ABYSSAL THRONE +1`, `+2`, … every 50 stages, keeping its look while the numbers keep climbing.

| # | Zone | Stages | Element | Mood | Farm mobs | Boss | Music |
|---|---|---|---|---|---|---|---|
| 1 | **Sunlit Meadow** | 1–5 | Gale | Gentle dawn fields | Meadow Slime, Moss Goblin | Stone Warden | D minor, 120 BPM |
| 2 | **Mossy Hollow** | 6–10 | Frost | Damp forest | Meadow Slime, Moss Goblin | Mire Colossus | E minor, 108 BPM, forest lilt |
| 3 | **Ashen Ridge** | 11–20 | Ember | Volcanic ridge | Moss Goblin, Meadow Slime | Ember Titan | A minor, 128 BPM, march |
| 4 | **Obsidian Keep** | 21–40 | Storm | Dark castle | Gloom Imp, Dusk Bat | Dread Sentinel | C minor, 96 BPM, dread |
| 5 | **Frostfang Pass** | 41–70 | Frost | Aurora, ice peaks | Frost Jelly, Rime Wolf | Rimeclaw Behemoth | F♯ minor, 112 BPM, icy shimmer |
| 6 | **Sunken Bastion** | 71–110 | Gale | Drowned ruins, light shafts | Tide Crab, Drowned Raider | Coral Juggernaut | G minor, 90 BPM, underwater sway |
| 7 | **Stormspire Heights** | 111–150 | Storm | Lightning spires, bridges | Volt Wisp, Spire Lancer | Storm Herald | B minor, 140 BPM, storm drive |
| 8 | **Abyssal Throne** | 151–200 (+loop) | Frost (void chill) | Black sun, crimson void | Void Ooze, Abyss Hound | Abyssal Sovereign | E♭ minor, 100 BPM, heavy |

**Enemy roles inside a zone.** Each zone pairs a sturdier, slower mob (more HP, more gold) with a faster, hard-hitting one (more ATK). Each pair averages about ×1.35 HP and ×1.2 ATK of the base curve, so zones vary in feel without breaking pacing.

**Weapon drops** step up one grade per zone, so a new zone always brings slightly better loot. Legendary drops appear in Stormspire Heights, and Mythic IV only in the Abyssal Throne.

### 3.6 Offline, quests and retention

- **Offline:** after 5 minutes away, the player earns 50% of farming income, capped at 18 hours (up to 22 through the Ember tree). It is shown in a welcome-back popup with a single CLAIM button.
- **Weekly Rift:** one boss a week with one rule that breaks the usual build. The oaths ask for an element most players leave at home, so summoned skills and presets get a use beyond the current zone. Its strength follows the player's best stage, so it stays a fair test at every point, and only the best result counts, so trying costs nothing.
- **Bestiary:** a collection that fills by playing. The last tiers take weeks, and early bosses only return after an Ascension, which gives a second reason to start over.
- **Milestone quests (34):** they point the player at every system early (first summon, first combine, first enhance), then mark the long arc: stages 20–200, levels 25–150, kill and boss counts, and every promotion rank. The final quest requires Mythril. Rewards are deliberately modest so they celebrate progress without skipping it.
- **Daily missions (5) and a login streak**, reset at 00:00 WIB (UTC+7). The dailies ask for things a normal session already does (kills, skills, boss challenges, enhancements, summons), so they reward showing up rather than grinding. The boss daily counts *challenges*, not wins, so it never blocks a stuck player. The streak pays 10 → 40 Diamonds over a 7-day cycle and forgives nothing: a missed day restarts at day 1. In total about 80 Diamonds a day.
- **First-session tips:** six one-time tips explain enhancing, the BOSS button, summoning, equipping, skill slots and the first Ascension exactly when each becomes useful, one at a time, and can be skipped for good.
- **Account linking:** a guest can secure their save with an email and a 6-digit code, then sign in on another device with the same email. No passwords, no links to tap.

- **Ascension:** the reason to keep going after the wall. From Stage 100 a player can trade the run's stage and Gold for Soul Embers and spend them on a permanent tree with three branches: *Wrath* (damage), *Fortune* (rewards) and *Haste* (time). Everything collected stays, so a reset never feels like a loss of work. The old stage comes back in about a quarter of the time. Because the gain shows over days and not at once, the screen says so before the player confirms.

### 3.7 Pacing targets

These are measured with the balance simulator over 16 seeds, for a scripted regular player: a 4 h first session, then four 30-minute check-ins a day.

| Promotion | Stage | Target | Feel |
|---|---|---|---|
| Copper | 15 | ≈ 4 min | Instant hook in the first session |
| Iron | 35 | ≈ 3 h | End of day-one session |
| Bronze | 60 | ≈ 1 day | First "came back tomorrow" reward |
| Silver | 105 | ≈ 4 days | Mid-game, collection matters |
| Gold | 140 | ≈ 10 days | Long-term goal |
| Mythril | 170 | ≈ 3.5 weeks | Endgame title |

The rule for tuning: when the simulator drifts, change content levers (rewards, mob multipliers, drops) to meet the targets. The targets themselves change only by an explicit design decision.

## 4. Art direction

- **Style:** dark-fantasy twilight pixel art. Muted, cool backgrounds make the warm hero, glowing weapons and tinted VFX pop.
- **Palette:** exactly the 32 colors in `art_source/palette/main_32.gpl`:
  - ink and abyss outlines (`#14101F`, `#1F1A33`)
  - steel greys up to moonwhite
  - night-sky blues and glacial cyan
  - moss greens
  - bark and leather browns
  - crimson and blaze orange
  - bronze, crown gold and pale sun
  - amethyst and mythic orchid
  - two skin tones

  No off-palette colors.
- **Sizes:**
  - hero `48×48`
  - farm mobs `48×40`
  - bosses `80×80`
  - backgrounds `360×290`
  - weapons `32×16` in hand and `24×24` as icons
  - UI icons `16×16`
- **Readability:**
  - A 1-px dark combined outline on characters.
  - Silhouettes must read at 1× scale: a crab must look like a crab, not a fish. A creature must read as its name: a lancer carries a lance, a wolf has a ruff and a brush tail.
  - Each limb and weapon gets its own outline, so arms, legs and blades never merge into the body. Weapons stay inside the frame and clear of the face.
  - Enemies face left, toward the hero, who stands on the left.
- **Backgrounds:** five horizontally seamless layers (sky, clouds, far, mid, ground). Each zone is built around one landmark that explains its name:
  - Sunlit Meadow: morning farmland with a windmill
  - Mossy Hollow: sunbeams between mossy giant trees
  - Ashen Ridge: an erupting volcano over burnt trees
  - Obsidian Keep: one castle on its rock, seen from the outer wall
  - Frostfang: snow peaks, aurora and ice fangs
  - Sunken: a drowned gatehouse, kelp, coral and a sandy sea bed
  - Stormspire: rock pillars above the clouds and a lightning tower
  - Abyssal: a colossal throne under a black sun
- **Not stiff:** props are spaced unevenly and shaped by noise, never on a grid. Clouds and per-zone particles (pollen, fireflies, embers, snow, bubbles, rain) keep moving while the hero stands and fights. Lightning is a thin bolt, never a full-screen flash.
- **Bosses:** Stone Warden, Mire Colossus and Ember Titan are golems and share a heavy template (`boss_kit.lua`). The others have their own bodies: Dread Sentinel is a knight with a halberd and tower shield, Rimeclaw Behemoth a four-legged ice beast, Coral Juggernaut a giant crab carrying a reef, Storm Herald a winged hooded prophet, and Abyssal Sovereign a crowned skeleton king with a scythe.
- **VFX:** four grayscale sheets (slash, burst, bolt, aura), tinted at runtime with the skill's element color. One sheet serves every element.
- **Damage text:**
  - moonwhite for normal hits; blaze orange with `CRIT` for crits;
  - pale gold for skill hits; larger orchid with `EXEC` for executes;
  - amber `+N G` for gold, orchid `+N SHD` for shards;
  - stacked vertically for AoE hits so numbers never overlap.
- **Pipeline:** art is generated by Aseprite Lua scripts or drawn by hand in Aseprite or LibreSprite. Commit both the source `.aseprite` file and the exported PNG/JSON. Review a contact sheet before merging.

## 5. Audio direction

- **Style:** retro chiptune, synthesized by `scripts/gen_audio.py`. Pulse and triangle voices, plus noise hats and a sine kick in the faster tracks.
- **One loop per zone.** Each loop has its own key, tempo and melody pattern so that crossing into a new zone is *heard* as well as seen. Tracks crossfade over 0.8 s, so there is no gap or hard cut.
- **SFX:** short and dry (under 0.7 s): hit, crit, skill, die, click, boss horn, boss clear, level up, summon, combine. Rapid repeats are rate-limited, and hits get slight pitch variation to avoid machine-gun fatigue.
- **Mix:** music at −12 dB under SFX at −8 dB. Music and SFX can be toggled separately, and the setting is remembered.

## 6. UI / UX

### 6.1 Layout (360 × 640 portrait, one-handed)

```text
┌──────────────────────────────┐
│ [G 1.2M] [◆ 340] [✦ 52] AUTO BOSS │  ← TopHUD: currency chips + AUTO / BOSS buttons
│   FROSTFANG PASS | STAGE 52   │  ← StageBanner (gold text, dark outline)
│ ▓▓▓▓▓▓▓░░░ wave 7/8    FROST  │  ← WaveBar (or boss HP + timer) + zone element tag
│                              │
│   hero ⟶   ← enemies          │  ← CombatViewport, parallax background
│                              │
├──────────────────────────────┤
│ HP ▓▓▓▓▓▓▓▓  MP ▓▓▓▓  EXP ▓▓  │  ← Vitals
│ [sk1][sk2][sk3][sk4][sk5][sk6]│  ← SkillBar with cooldown / strike overlays
│ HERO | EQUIP | SKILL | SUMMON | QUEST │  ← Tabs (badge "*" when action available)
│  tab content (scroll)         │
│ footer status        [RANK]   │  ← Footer: status + Cloud/Rank/Audio popup
└──────────────────────────────┘
```

- **Tabs:**
  - **HERO:** enhancements, growth points, the promotion card (with the TRIAL button) and the ASCENSION card, which opens the Ember tree.
  - **EQUIP:** the weapon list with equip, enhance and combine actions, Batch Combine, and the total equip bonus.
  - **SKILL:** presets and the skill list. USE puts a skill in the first empty slot; a full bar asks to remove one first, so nothing is replaced by accident.
  - **SUMMON:** weapon and skill pulls (1× and 10×). Each pull opens a reveal: cards flip one by one, lowest rarity first so the best lands last. Epic and better cards flash brighter, hold longer and play a bigger sound. Tap skips to the end; AGAIN repeats the pull.
  - **QUEST:** milestone list with CLAIM buttons.
- **Footer:** the build and cloud status line, plus a RANK button that opens the *Settings, Cloud & Rank* popup (SFX/BGM, damage numbers, screen shake, number notation, reduce motion, language, leaderboard, display name, manual sync).
- **Badges:** `HERO*` when growth points are unspent or an Ember node is affordable, `EQUIP*` when a combine is possible, `QUEST*` when a milestone, daily or login reward is claimable.
- **QUEST tab:** a DAILY section (login streak + 5 dailies) above the MILESTONES list.
- **Cloud popup:** an ACCOUNT section (email, *Secure account*, *Sign in (other device)*, code + *Verify*). Signing in warns that it replaces this device's progress.
- **Feedback:**
  - A toast line for important events (boss, drop, level up, promotion, errors such as "Not enough Diamonds!").
  - Floating numbers for combat (can be turned off).
  - A short camera shake on big hits (can be turned off).
  - A TIP banner under the toast line for first-session tips, with the related button pulsing.

### 6.2 UX rules

- **Two languages:** Indonesian text is written for players, not word by word. Terms Indonesian players already use stay (Stage, Skill, Boss, HP, ATK, Gold, Ascension); names are the same in both languages. Every text must fit 360 px in both.
- **Comfort:** no full-screen flashes, and *Reduce motion* removes everything that moves only for show.
- **Mobile-first:**
  - Repeatable upgrades (Gold enhancements, growth points, weapon levels, Ember nodes) keep going while the button is held, and speed up.
  - Tap targets are comfortable (about 44 px equivalent on device).
  - All content sits inside the display safe area.
  - The layout stays portrait-only.
- **Android Back** closes the open popup or panel first; only then does it exit, saving before quitting. Closing the offline popup with Back still grants the reward.
- **Never lose progress:**
  - Autosave every 10 s and on every important event.
  - In cloud mode, the newer save wins and the player sees a "Cloud save synced!" toast.
- **Honest UI:**
  - Show real numbers (BigNumber suffixes K, M, B, T, Qa, Qi, Sx, then aa, ab, …, or scientific `1.23e4` if the player prefers) and real growth rates (for example "Base ATK … (+10, +5.5%/lv)").
  - Disable buttons that cannot act: the BOSS button stays dim until the wave is full (an early tap is kept and turns it green), and the TRIAL button is disabled during fights.
- **Typography:** one pixel font, *VCR OSD Mono*, in small sizes (7–12 px). Key text gets a dark outline. Gold `#FCE47E` is for headings and the stage banner, moonwhite is for body text, and steel grey is for secondary text.
- **Colors with meaning:**
  - HP is crimson, MP is azure, EXP is amber gold; the wave bar is moss green.
  - Each rarity has its own color (`weapons.json` `color`).
  - Each promotion rank has its own color (`promotions.json` `color`).
  - Each element has its own color (the skill `tint`).
- **Web:** music waits for the first tap; the game never asks for permissions or logins to start.

## 7. Content and naming rules

- All names are original and descriptive. Zones are `ADJECTIVE NOUN` in caps on screen. Enemies are two-word names that hint at their role (*Rime Wolf*, *Coral Juggernaut*). Weapons are material or theme plus a blade type, followed by a grade numeral.
- New content must fit the twilight palette and the zone's mood, and keep each zone's two mobs distinct in silhouette (sturdy versus fast).
- New zones need a background, a BGM loop, at least two mobs, a boss and a drop table that does not regress. The tests enforce this.
- Balance changes must keep the simulator gate green (±25% of the pacing targets, with deaths rare in lost boss fights).

## 8. Roadmap pointer

v0.3.0 milestones are in [docs/ROADMAP_v0.3.0.md](docs/ROADMAP_v0.3.0.md). Status:
- **Done:** M0 (release operations), M1 (balance simulator and rework), M2 (content to Stage 200), M3 (elements, dailies and login streak, account linking), M4 (first-session tips, display settings, equip tab refresh in place).
- **Released:** `v0.3.0` and `v0.3.1` (2026-12-21), `v0.3.2` (2026-12-22), `v0.4.0` (2026-12-23), `v0.4.1` (2026-12-25), `v0.4.2` (2026-12-25). A smaller custom Web template (4.4) is deferred.
- **Next:** not planned yet. Last plan: [docs/ROADMAP_v0.4.0.md](docs/ROADMAP_v0.4.0.md).
