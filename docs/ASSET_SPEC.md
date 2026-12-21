# Asset Specification — Aseprite Batch 1 (CC0 1.0)

> All assets created here must be **100% original** and dedicated to **CC0 1.0** (`LICENSE-ASSETS`). Source files live in `art_source/` and exported PNG/JSON assets live in `godot/assets/sprites/`.

## 1. Viewport & Visual Rules

- **Base Resolution (Mobile-First Portrait):** **`360 × 640`**
  - Top Combat Viewport: **`360 × 290`** (ground line around `y = 240`, sky/parallax above, subtle foreground strip below).
  - Bottom HUD & Menu Panel: **`360 × 350`** (Skill Bar + Tab Header + Scrollable Upgrade/Equip/Skill content).
  - Add margin/safe-area inset at top & bottom dynamically on Android APK notches/gesture bars.
- **Pixel Filtering:** `Nearest` (disable mipmaps & linear filtering globally in Godot).
- **Palette:** `art_source/palette/main_32.gpl` — **32 colors max** (dark-fantasy twilight tones for background so bright hero silhouettes, glowing swords, and VFX pop clearly).
- **Outline Rule:** 1px dark colored outline (deep indigo/charcoal `#14101f`, never pure `#000000` flat except shadows if desired) on characters, enemies, bosses, and icons.

## 2. MVP Asset Batch 1 Manifest

| Asset | Source File | Canvas | Layers | Animation Tags (frames @ fps) | Export Target |
|---|---|---|---|---|---|
| **Palette** | `art_source/palette/main_32.gpl` | 32 colors | — | — | Shared by all files |
| **Hero** | `art_source/characters/hero.aseprite` | `48 × 48` | `cape`, `body`, `head`, `weapon_anchor` (single pixel marker or separate JSON) | `idle` (4f @ 6fps), `run` (4f @ 10fps), `attack_1` (4f @ 12fps), `attack_2` (4f @ 12fps), `cast` (3f @ 10fps), `hit` (2f @ 8fps) | `godot/assets/sprites/hero/` |
| **Weapons (6 tiers)** | `art_source/weapons/weapons.aseprite` | `32 × 16` (in-hand) & `24 × 24` (icons) | 1 layer per tier (`common`, `uncommon`, `rare`, `epic`, `legendary`, `mythic`) | static sprite sheet | `godot/assets/sprites/weapons/` |
| **Mob 1: Slime** | `art_source/characters/slime.aseprite` | `32 × 32` | `body`, `highlight` | `idle` (2f @ 5fps), `move` (4f @ 8fps), `attack` (3f @ 10fps), `dead` (3f @ 10fps) | `godot/assets/sprites/enemies/` |
| **Mob 2: Goblin** | `art_source/characters/goblin.aseprite` | `32 × 32` | `body`, `weapon` | `idle` (2f @ 5fps), `move` (4f @ 9fps), `attack` (3f @ 10fps), `dead` (3f @ 10fps) | `godot/assets/sprites/enemies/` |
| **Boss: Stone Warden** | `art_source/characters/stone_warden.aseprite` | `80 × 80` | `body`, `core_glow` | `idle` (4f @ 5fps), `walk` (4f @ 6fps), `slam` (5f @ 10fps), `dead` (5f @ 8fps) | `godot/assets/sprites/enemies/` |
| **Background 1** | `art_source/backgrounds/bg_meadow.aseprite` | `360 × 290` | `sky`, `far_mountains`, `mid_trees`, `ground` (all seamless horizontal!) | static separated layer PNGs | `godot/assets/sprites/backgrounds/` |
| **VFX: Slash Arc** | `art_source/vfx/vfx_slash.aseprite` | `64 × 48` | grayscale/white only | `play` (4f @ 16fps) | `godot/assets/sprites/vfx/` |
| **VFX: Burst / Fire** | `art_source/vfx/vfx_burst.aseprite` | `48 × 48` | grayscale/white only | `play` (5f @ 14fps) | `godot/assets/sprites/vfx/` |
| **VFX: Bolt / Storm** | `art_source/vfx/vfx_bolt.aseprite` | `32 × 96` | grayscale/white only | `play` (5f @ 16fps) | `godot/assets/sprites/vfx/` |
| **VFX: Aura Ring** | `art_source/vfx/vfx_aura.aseprite` | `48 × 48` | grayscale/white only | `play` (4f @ 10fps) | `godot/assets/sprites/vfx/` |
| **UI Kit** | `art_source/ui/ui_kit.aseprite` | `128 × 128` atlas | `panel_9slice` (24×24), `btn_normal`/`pressed`, `slot_frame`, `icons` (16×16: gold, diamond, emerald, shard, sword, skill, boss_skull, lock) | sliced PNGs | `godot/assets/sprites/ui/` |

### v0.3.0 Zone Batch (M2)

| Asset | Source / Generator | Canvas | Notes |
|---|---|---|---|
| **10 farm mobs** (`gloom_imp`, `dusk_bat`, `frost_jelly`, `rime_wolf`, `tide_crab`, `drowned_raider`, `volt_wisp`, `spire_lancer`, `void_ooze`, `abyss_hound`) | `art_source/scripts/gen_zones_v030.lua` | `32 × 32` | 12 frames: `idle` 0–1, `move` 2–5, `attack` 6–8, `dead` 9–11; layers `body`, `fx`; facing left |
| **4 zone bosses** (`rimeclaw_behemoth`, `coral_juggernaut`, `storm_herald`, `abyssal_sovereign`) | `art_source/scripts/boss_kit.lua` (shared with the v0.2.0 bosses) | `80 × 80` | 18 frames, same tags as `dread_sentinel` |
| **4 backgrounds** (`bg_frostfang`, `bg_sunken`, `bg_stormspire`, `bg_abyssal`) | `art_source/scripts/gen_zones_v030.lua` | `360 × 290` | Layers `sky`, `far_mountains`, `mid_trees`, `ground` + `_composite` |
| **7 BGM loops** (`bgm_hollow` … `bgm_abyssal`) | `scripts/gen_audio.py` (`BGM_ZONES`) | 16 kHz mono WAV | Seamless 32-step loop; key, tempo and melody pattern per zone |

> **Why grayscale VFX?** Painting VFX in white + cool grays lets Godot tint them dynamically via `modulate` or shaders — one crisp slash sheet powers Fire, Frost, Gale, Storm, and Execute hits without multiplying file size!

## 3. CLI Export Convention (`art_source/export_assets.ps1`)

Use Aseprite CLI headless mode (`C:\Program Files\Aseprite\Aseprite.exe -b`) to reproducibly export:
- Sprite sheets + JSON frame/tag metadata (`--sheet`, `--data`, `--sheet-type horizontal` or `packed`, `--list-tags`, `--list-layers`).
- Background layers exported individually (`--split-layers`) for `Parallax2D` scrolling.
- UI icons & 9-slice panels exported cleanly at `1×` native resolution.

Always commit **both** `.aseprite` source files and generated PNG/JSON files so contributors without Aseprite can immediately run Godot.
