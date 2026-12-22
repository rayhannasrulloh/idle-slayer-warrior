-- Generates CC0 1.0 character .aseprite sources:
--   hero.aseprite (48x48), stone_warden.aseprite (80x80).
-- Mobs and the other creature bosses: gen_creatures_v032.lua

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N
local OUT_DIR = app.fs.joinPath(root_dir, "art_source/characters")
G.ensure_dir(OUT_DIR)

-- =========================================================================
-- 1. HERO (48x48) — Original armored knight-slayer facing right
-- Layers: cape, body, head, weapon_anchor
-- Tags: idle(4@6), run(4@10), attack_1(4@12), attack_2(4@12), cast(3@10), hit(2@8)
-- Foot ground line: y = 43
-- =========================================================================
local function draw_hero_frame(opts)
  local W, H = 48, 48
  local cape = G.new_img(W, H)
  local body = G.new_img(W, H)
  local head = G.new_img(W, H)
  local anchor = G.new_img(W, H)

  local bx = 22 + (opts.dx or 0)
  local by = (opts.dy or 0)
  local lean = opts.lean or 0
  local cape_lift = opts.cape_lift or 0
  local cape_wave = opts.cape_wave or 0
  local leg_l = opts.leg_l or {0, 0}
  local leg_r = opts.leg_r or {0, 0}
  local hand = opts.hand or {bx + 8, 30 + by}
  local offhand = opts.offhand or {bx - 6, 30 + by}
  local hit_flash = opts.hit or false

  -- CAPE: hangs from the shoulders in vertical folds with a torn hem
  local neck_x, neck_y = bx - 3 + lean, 22 + by
  local out = 8 + cape_lift * 1.1        -- how far the hem streams back
  local hem = 41 - cape_lift * 0.9 + cape_wave * 0.5
  G.poly(cape, {
    {neck_x + 5, neck_y}, {neck_x - 3, neck_y},
    {neck_x - out * 0.7 - 1, neck_y + 9}, {neck_x - out - 3, hem - 2}, {neck_x - out, hem - 3},
    {neck_x - out + 2, hem}, {neck_x - out * 0.5 + 1, hem - 2}, {neck_x - 1, hem},
    {neck_x + 3, hem - 5},
  }, C[N.red0])
  -- Lit outer fold, then one shadowed fold line
  G.poly(cape, {
    {neck_x, neck_y}, {neck_x - 3, neck_y},
    {neck_x - out * 0.7 - 1, neck_y + 9}, {neck_x - out - 3, hem - 2}, {neck_x - out, hem - 4},
    {neck_x - out * 0.4, neck_y + 9},
  }, C[N.red1])
  G.line(cape, neck_x + 1, neck_y + 4, neck_x - out * 0.4, hem - 3, C[N.wine], 1)

  -- BACK ARM: under the torso, outlined so it never blends into the cape
  do
    local arm = G.new_img(W, H)
    G.line(arm, bx + lean - 3, 25 + by, offhand[1] + 1, offhand[2], C[N.steel0], 3)
    G.circle(arm, offhand[1] + 1, offhand[2], 1.8, C[N.steel1])
    G.blit(body, G.outline(arm), 0, 0)
  end

  -- LEGS (back leg first, front leg second)
  local hip_y = 33 + by
  -- Back leg (left)
  local blx, bly = bx - 4 + leg_l[1], 42 + leg_l[2]
  G.line(body, bx - 2, hip_y, blx, bly - 2, C[N.dusk], 4)
  G.line(body, bx - 2, hip_y, blx, bly - 4, C[N.steel0], 2)
  G.rect(body, blx - 1, bly - 2, 5, 3, C[N.bark])
  G.rect(body, blx, bly - 2, 4, 1, C[N.steel1])
  G.px(body, blx + 3, bly - 1, C[N.steel0])

  -- Front leg (right)
  local flx, fly = bx + 4 + leg_r[1], 42 + leg_r[2]
  G.line(body, bx + 2, hip_y, flx, fly - 2, C[N.steel0], 4)
  G.line(body, bx + 2, hip_y, flx + 1, fly - 5, C[N.steel1], 2)
  -- Knee guard
  G.rect(body, flx - 1, math.floor((hip_y + fly) * 0.5) - 2, 3, 2, C[N.steel2])
  G.px(body, flx + 1, math.floor((hip_y + fly) * 0.5) - 2, C[N.silver])
  -- Armored boot
  G.rect(body, flx - 2, fly - 2, 6, 3, C[N.steel0])
  G.rect(body, flx - 1, fly - 2, 5, 1, C[N.steel2])
  G.px(body, flx + 3, fly - 1, C[N.silver])

  -- Armored waist tassets / skirt
  G.rect(body, bx - 5 + lean, 31 + by, 10, 4, C[N.dusk])
  G.rect(body, bx - 4 + lean, 32 + by, 3, 3, C[N.steel0])
  G.rect(body, bx + 1 + lean, 32 + by, 4, 3, C[N.steel1])
  G.px(body, bx + 4 + lean, 32 + by, C[N.steel2])
  -- Leather belt + crown gold buckle
  G.rect(body, bx - 5 + lean, 30 + by, 10, 2, C[N.bark])
  G.rect(body, bx - 4 + lean, 30 + by, 8, 1, C[N.wood])
  G.rect(body, bx + lean, 30 + by, 3, 2, C[N.gold])
  G.px(body, bx + 1 + lean, 30 + by, C[N.sun])

  -- TORSO / BREASTPLATE
  local tx = bx + lean
  G.rect(body, tx - 5, 22 + by, 10, 8, C[N.steel0])
  G.rect(body, tx - 4, 23 + by, 9, 6, C[N.steel1])
  G.rect(body, tx - 1, 22 + by, 6, 5, C[N.steel2])
  G.rect(body, tx + 1, 23 + by, 3, 3, C[N.silver])
  -- Surcoat stripe / crimson tabard chevron
  G.rect(body, tx, 27 + by, 3, 3, C[N.red1])
  G.px(body, tx + 1, 28 + by, C[N.red0])
  -- Gold collar trim & clasp
  G.rect(body, tx - 4, 22 + by, 9, 1, C[N.gold])
  G.px(body, tx + 1, 22 + by, C[N.sun])
  G.px(body, tx - 2, 23 + by, C[N.cyan]) -- small chest rune jewel

  -- PAULDRON (heroic sculpted shoulder armor)
  G.ellipse(body, tx - 4, 23 + by, 4, 3, C[N.steel0])
  G.ellipse(body, tx - 3, 22 + by, 3.2, 2.2, C[N.steel2])
  G.line(body, tx - 5, 21 + by, tx - 2, 21 + by, C[N.silver], 1)
  G.px(body, tx - 6, 23 + by, C[N.gold])
  G.px(body, tx - 1, 23 + by, C[N.gold])

  -- FRONT ARM (weapon arm), outlined on its own so it stays visible over the armor.
  -- Goes on the top layer: in high swings the hand passes in front of the helm.
  local front = G.new_img(W, H)
  G.line(front, tx + 3, 25 + by, hand[1], hand[2], C[N.steel1], 3)
  G.line(front, tx + 3, 24 + by, hand[1], hand[2] - 1, C[N.steel2], 1)
  G.circle(front, hand[1], hand[2], 2.0, C[N.steel2])
  G.px(front, hand[1] + 1, hand[2] - 1, C[N.silver])
  G.px(front, hand[1], hand[2] + 1, C[N.gold])

  -- Crimson scarf collar wrapping neck (connects cape to head cleanly)
  G.rect(body, tx - 5, 20 + by, 10, 3, C[N.red0])
  G.rect(body, tx - 4, 20 + by, 8, 2, C[N.red1])
  G.px(body, tx - 5, 21 + by, C[N.red1])
  G.px(body, tx + 3, 20 + by, C[N.orange])

  -- HEAD: closed knight's helm in profile, plume on the crest, one clear visor
  local hx, hy = tx, 15 + by
  local pw = cape_wave * 0.5
  G.poly(head, {
    {hx + 2, hy - 6}, {hx - 1, hy - 10}, {hx - 7 - cape_lift * 0.3, hy - 10 + pw},
    {hx - 12 - cape_lift * 0.4, hy - 5 + pw}, {hx - 12 - cape_lift * 0.3, hy + pw},
    {hx - 8, hy - 4 + pw}, {hx - 4, hy - 4},
  }, C[N.red0])
  G.line(head, hx, hy - 8, hx - 7 - cape_lift * 0.3, hy - 8 + pw, C[N.red1], 2)
  G.line(head, hx - 7 - cape_lift * 0.3, hy - 8 + pw, hx - 11 - cape_lift * 0.3, hy - 4 + pw, C[N.red1], 1)

  local helm = G.new_img(W, H)
  G.ellipse(helm, hx, hy - 0.5, 6.4, 6.4, C[N.steel0])
  G.rect(helm, hx - 5, hy, 9, 5, C[N.steel0])
  G.ellipse(helm, hx + 0.5, hy - 1.5, 5.4, 5.0, C[N.steel1])
  G.ellipse(helm, hx + 1.5, hy - 3.2, 3.4, 2.4, C[N.steel2])
  -- Pointed face plate
  G.poly(helm, {{hx, hy + 1}, {hx + 6, hy + 1}, {hx + 8, hy + 3}, {hx + 5, hy + 6}, {hx, hy + 6}}, C[N.steel2])
  G.line(helm, hx + 5, hy + 2, hx + 7, hy + 3, C[N.silver], 1)
  G.px(helm, hx + 2, hy + 4, C[N.steel0]); G.px(helm, hx + 4, hy + 4, C[N.steel0])
  -- Gold brow band and pivot
  G.rect(helm, hx - 5, hy - 3, 12, 1, C[N.gold])
  G.px(helm, hx + 5, hy - 3, C[N.sun])
  G.px(helm, hx - 2, hy + 1, C[N.gold])
  -- Visor slit with the glowing eye
  G.rect(helm, hx, hy - 2, 7, 3, C[N.ink])
  G.rect(helm, hx + 2, hy - 1, 4, 1, C[N.cyan]); G.rect(helm, hx + 4, hy - 1, 2, 1, C[N.white])
  G.blit(head, G.outline(helm), 0, 0)
  G.blit(head, G.outline(front), 0, 0)

  -- Hit reaction white flash tint on bright areas
  if hit_flash then
    for _, im in ipairs({cape, body, head}) do
      for y = 0, H - 1 do
        for x = 0, W - 1 do
          if app.pixelColor.rgbaA(im:getPixel(x, y)) > 0 then
            im:drawPixel(x, y, C[N.white])
          end
        end
      end
    end
  end

  -- Apply crisp combined 1px #14101f outline (into cape layer for behind-parts, etc.)
  G.apply_combined_outline({cape, body, head}, W, H, 1, C[N.ink])

  -- Weapon anchor guide marker (single magenta pixel, excluded from hero.png export)
  G.px(anchor, hand[1], hand[2], G.ANCHOR_MARKER)

  return cape, body, head, anchor
end

local function build_hero()
  local frames = {
    -- idle (4f @ 6fps)
    { dy=0,  cape_wave=0,  hand={30,29}, offhand={15,29}, tag="idle" },
    { dy=-1, cape_wave=1,  hand={30,28}, offhand={15,28} },
    { dy=-1, cape_wave=2,  hand={31,28}, offhand={14,29} },
    { dy=0,  cape_wave=1,  hand={30,29}, offhand={15,29} },
    -- run (4f @ 10fps)
    { dx=1, dy=-1, lean=2, cape_lift=3, cape_wave=-1, leg_l={-4,-2}, leg_r={4,0},  hand={29,28}, offhand={17,27}, tag="run" },
    { dx=1, dy=0,  lean=2, cape_lift=4, cape_wave=1,  leg_l={-1,0},  leg_r={1,-1}, hand={31,27}, offhand={15,29} },
    { dx=1, dy=-1, lean=2, cape_lift=3, cape_wave=0,  leg_l={4,0},   leg_r={-4,-2},hand={30,28}, offhand={18,26} },
    { dx=1, dy=0,  lean=2, cape_lift=4, cape_wave=-1, leg_l={1,-1},  leg_r={-1,0}, hand={28,29}, offhand={16,28} },
    -- attack_1 (4f @ 12fps: windup -> high -> cleave -> follow)
    { dx=-1, dy=0,  lean=-1, cape_lift=1, leg_l={-2,0}, leg_r={2,0}, hand={20,18}, offhand={26,28}, tag="attack_1" },
    { dx=2,  dy=-1, lean=2,  cape_lift=4, leg_l={-3,0}, leg_r={4,0}, hand={31,20}, offhand={15,28} },
    { dx=4,  dy=1,  lean=3,  cape_lift=6, leg_l={-5,0}, leg_r={5,0}, hand={35,31}, offhand={14,27} },
    { dx=2,  dy=0,  lean=2,  cape_lift=3, leg_l={-3,0}, leg_r={3,0}, hand={33,34}, offhand={16,29} },
    -- attack_2 (4f @ 12fps: low crouch -> upward slash -> peak -> recover)
    { dx=-1, dy=1,  lean=-1, cape_lift=1, leg_l={-3,0}, leg_r={2,0}, hand={24,35}, offhand={20,25}, tag="attack_2" },
    { dx=3,  dy=0,  lean=3,  cape_lift=5, leg_l={-4,0}, leg_r={5,0}, hand={35,29}, offhand={14,29} },
    { dx=3,  dy=-2, lean=2,  cape_lift=5, leg_l={-3,0}, leg_r={4,0}, hand={33,17}, offhand={15,27} },
    { dx=1,  dy=0,  lean=1,  cape_lift=2, leg_l={-2,0}, leg_r={2,0}, hand={30,24}, offhand={16,28} },
    -- cast (3f @ 10fps: charge -> raise skyward -> release)
    { dx=0, dy=1,  lean=0,  cape_lift=3, cape_wave=-1, hand={27,21}, offhand={18,22}, tag="cast" },
    { dx=0, dy=-2, lean=-1, cape_lift=6, cape_wave=-2, hand={27,12}, offhand={17,15} },
    { dx=1, dy=-1, lean=1,  cape_lift=5, cape_wave=0,  hand={33,18}, offhand={14,21} },
    -- hit (2f @ 8fps: flash knockback -> stagger)
    { dx=-3, dy=0, lean=-2, cape_lift=4, leg_l={-2,0}, leg_r={3,0}, hand={24,31}, offhand={13,27}, hit=true, tag="hit" },
    { dx=-2, dy=1, lean=-1, cape_lift=2, leg_l={-1,0}, leg_r={2,0}, hand={26,32}, offhand={15,28} },
  }
  local spr = G.new_sprite(48, 48, #frames, { "cape", "body", "head", "weapon_anchor" })
  for i, f in ipairs(frames) do
    local c, b, h, a = draw_hero_frame(f)
    G.set_cel(spr, 1, i, c)
    G.set_cel(spr, 2, i, b)
    G.set_cel(spr, 3, i, h)
    G.set_cel(spr, 4, i, a)
  end
  G.add_tag(spr, "idle",     1,  4,  6)
  G.add_tag(spr, "run",      5,  8, 10)
  G.add_tag(spr, "attack_1", 9, 12, 12)
  G.add_tag(spr, "attack_2", 13, 16, 12)
  G.add_tag(spr, "cast",     17, 19, 10)
  G.add_tag(spr, "hit",      20, 21,  8)
  -- Hide weapon_anchor by default so editor preview looks clean too
  spr.layers[4].isVisible = false
  spr:saveAs(app.fs.joinPath(OUT_DIR, "hero.aseprite"))
  spr:close()
  print("Generated hero.aseprite")
end

-- =========================================================================
-- 2. BOSS: STONE WARDEN (80x80) — Towering moss-draped ancient runic golem
-- Layers: body, core_glow
-- Tags: idle(4@5), walk(4@6), slam(5@10), dead(5@8)
-- Ground line: y = 74
-- =========================================================================
local function draw_warden_frame(opts)
  local W, H = 80, 80
  local body = G.new_img(W, H)
  local glow = G.new_img(W, H)

  local cx = 42 + (opts.dx or 0)
  local by = opts.dy or 0
  local pulse = opts.pulse or 0
  local fist_l_y = opts.fl_y or (52 + by)
  local fist_l_x = opts.fl_x or (cx - 21)
  local fist_r_y = opts.fr_y or (50 + by)
  local fist_r_x = opts.fr_x or (cx + 19)
  local leg_l = opts.leg_l or 0
  local leg_r = opts.leg_r or 0
  local dead = opts.dead or 0

  if dead > 0 then
    -- Crumbling stone monolith collapse into distinct mossy boulders
    local drop = dead * 5
    if dead <= 2 then
      G.poly(body, {{cx-19,44+drop},{cx-6,40+drop},{cx+10,41+drop},{cx+19,46+drop},{cx+15,72},{cx-16,72}}, C[N.steel0])
      G.poly(body, {{cx-14,45+drop},{cx+4,43+drop},{cx+6,58+drop*0.3},{cx-11,59+drop*0.3}}, C[N.steel1])
      G.line(body, cx-6, 42+drop, cx-3, 56+drop*0.4, C[N.ink], 1)
      G.line(body, cx+6, 44+drop, cx+2, 58+drop*0.4, C[N.ink], 1)
      -- Tilted head falling forward
      G.poly(body, {{cx-14,32+drop},{cx+4,30+drop},{cx+6,42+drop},{cx-12,44+drop}}, C[N.steel1])
      G.rect(body, cx-10, 29+drop, 9, 3, C[N.moss])
      G.ellipse(body, cx-18, 52+drop*0.8, 9, 7, C[N.steel1])
      G.ellipse(body, cx+17, 54+drop*0.8, 8, 6, C[N.steel0])
      G.rect(body, cx-21, 46+drop*0.8, 8, 3, C[N.leaf])
      G.rect(glow, cx-4, 53+drop*0.7, 5, 4, C[N.cyan])
    else
      -- Craggy rubble mound of interlocking boulders + moss
      G.ellipse(body, cx, 69, 24, 7.5, C[N.dusk])
      G.poly(body, {{cx-18,72},{cx-14,61},{cx-2,59},{cx+2,72}}, C[N.steel0])
      G.poly(body, {{cx-12,62},{cx-2,60},{cx-1,66},{cx-10,67}}, C[N.steel1])
      G.poly(body, {{cx-2,72},{cx+2,57},{cx+15,60},{cx+19,72}}, C[N.steel0])
      G.poly(body, {{cx+3,58},{cx+13,61},{cx+10,66},{cx+2,64}}, C[N.steel1])
      G.poly(body, {{cx-8,61},{cx-1,54},{cx+8,57},{cx+5,63}}, C[N.steel1])
      G.rect(body, cx-7, 55, 7, 3, C[N.moss])
      G.rect(body, cx-6, 54, 4, 2, C[N.leaf])
      G.circle(body, cx-22, 70, 3.5, C[N.steel1])
      G.circle(body, cx+22, 71, 3.2, C[N.steel0])
      G.circle(body, cx+26, 73, 1.8, C[N.steel1])
      G.rect(body, cx-16, 68, 5, 3, C[N.moss])
      if dead < 5 then
        G.px(glow, cx, 58, C[N.azure])
        G.px(glow, cx + 1, 59, C[N.cyan])
        G.px(glow, cx - 1, 58, C[N.white])
      end
    end
    G.apply_combined_outline({body, glow}, W, H, 1, C[N.ink])
    return body, glow
  end

  -- MASSIVE LEGS / CRAGGY STONE PILLARS
  -- Left (front) leg
  G.poly(body, {
    {cx-14+leg_l, 53+by*0.3}, {cx-3+leg_l, 53+by*0.3},
    {cx-2+leg_l, 70}, {cx-16+leg_l, 70}
  }, C[N.dusk])
  G.poly(body, {
    {cx-13+leg_l, 54+by*0.3}, {cx-5+leg_l, 54+by*0.3},
    {cx-5+leg_l, 69}, {cx-14+leg_l, 69}
  }, C[N.steel0])
  G.rect(body, cx - 12 + leg_l, 56 + by * 0.3, 4, 12, C[N.steel1])
  G.line(body, cx - 13 + leg_l, 62, cx - 7 + leg_l, 63, C[N.ink], 1) -- knee seam
  G.poly(body, {{cx-18+leg_l,74},{cx-16+leg_l,68},{cx-3+leg_l,68},{cx-2+leg_l,74}}, C[N.steel0])
  G.rect(body, cx - 15 + leg_l, 68, 11, 2, C[N.steel2])
  -- Right (back) leg
  G.poly(body, {
    {cx+3+leg_r, 53+by*0.3}, {cx+14+leg_r, 53+by*0.3},
    {cx+16+leg_r, 70}, {cx+2+leg_r, 70}
  }, C[N.dusk])
  G.rect(body, cx + 4 + leg_r, 55 + by * 0.3, 8, 14, C[N.steel0])
  G.line(body, cx + 4 + leg_r, 62, cx + 12 + leg_r, 61, C[N.ink], 1)
  G.poly(body, {{cx+1+leg_r,74},{cx+2+leg_r,68},{cx+15+leg_r,68},{cx+17+leg_r,74}}, C[N.steel0])
  G.rect(body, cx + 3 + leg_r, 68, 11, 2, C[N.steel1])

  -- BACK ARM (right side)
  G.line(body, cx + 15, 34 + by, fist_r_x, fist_r_y, C[N.dusk], 8)
  G.ellipse(body, fist_r_x, fist_r_y, 7.5, 8.0, C[N.steel0])
  G.ellipse(body, fist_r_x - 1, fist_r_y - 2, 5.5, 5.0, C[N.steel1])
  G.rect(body, fist_r_x - 5, fist_r_y + 4, 10, 3, C[N.dusk])

  -- TORSO MONOLITH (trapezoid ancient carved rock)
  G.poly(body, {
    {cx - 18, 26 + by},
    {cx + 18, 26 + by},
    {cx + 14, 54 + by},
    {cx - 14, 54 + by},
  }, C[N.steel0])
  -- Lit left/top plane
  G.poly(body, {
    {cx - 16, 27 + by},
    {cx + 8,  27 + by},
    {cx + 5,  50 + by},
    {cx - 12, 51 + by},
  }, C[N.steel1])
  -- Cracks & chisel seams
  G.line(body, cx - 12, 34 + by, cx - 8, 43 + by, C[N.ink], 1)
  G.line(body, cx + 10, 32 + by, cx + 6, 46 + by, C[N.dusk], 1)
  G.rect(body, cx - 12, 50 + by, 24, 5, C[N.dusk]) -- stone belt
  G.rect(body, cx - 5, 49 + by, 10, 6, C[N.gold])  -- ancient bronze buckle
  G.rect(body, cx - 3, 51 + by, 6, 2, C[N.bronze])

  -- Cavernous chest core recess
  G.ellipse(body, cx - 1, 38 + by, 8.0, 8.0, C[N.ink])
  G.ellipse(body, cx - 1, 38 + by, 6.5, 6.5, C[N.abyss])

  -- BOULDER PAULDRONS with draped moss & vines!
  for _, s in ipairs({-1, 1}) do
    local px = cx + s * 17
    local py = 27 + by
    G.ellipse(body, px, py, 9.5, 8.0, C[N.steel0])
    G.ellipse(body, px - 1, py - 2, 7.5, 5.5, C[N.steel1])
    G.ellipse(body, px - 2, py - 4, 4.5, 3.0, C[N.steel2])
    -- Draped moss patches
    G.ellipse(body, px, py - 6, 7.5, 2.8, C[N.pine])
    G.ellipse(body, px - 1, py - 7, 6.0, 2.2, C[N.moss])
    G.line(body, px - 4, py - 7, px + 3, py - 7, C[N.leaf], 1)
    G.px(body, px - 2, py - 8, C[N.sprout])
    -- Hanging vine tendrils
    G.line(body, px + s * 4, py - 4, px + s * 5, py + 4, C[N.leaf], 1)
    G.px(body, px + s * 5, py + 5, C[N.sprout])
  end

  -- HORNED MONOLITH HEAD
  local hx, hy = cx - 1, 19 + by
  -- Crown horns / monolith shards
  G.poly(body, {{hx - 8, hy - 3}, {hx - 13, hy - 12}, {hx - 4, hy - 6}}, C[N.steel1])
  G.line(body, hx - 12, hy - 11, hx - 7, hy - 5, C[N.silver], 1)
  G.poly(body, {{hx + 6, hy - 3}, {hx + 12, hy - 11}, {hx + 3, hy - 6}}, C[N.steel0])
  -- Head block
  G.poly(body, {
    {hx - 9, hy - 6},
    {hx + 9, hy - 6},
    {hx + 7, hy + 8},
    {hx - 8, hy + 8},
  }, C[N.steel0])
  G.rect(body, hx - 7, hy - 5, 13, 11, C[N.steel1])
  G.rect(body, hx - 6, hy - 5, 10, 3, C[N.steel2])
  -- Moss crest on head
  G.rect(body, hx - 5, hy - 7, 9, 2, C[N.moss])
  G.rect(body, hx - 4, hy - 8, 5, 1, C[N.leaf])
  G.px(body, hx - 2, hy - 8, C[N.sprout])
  -- Glowing visor slit on face with fierce angled brow
  G.rect(body, hx - 7, hy - 1, 12, 3, C[N.ink])
  G.line(body, hx - 8, hy - 2, hx - 1, hy - 1, C[N.steel2], 1)
  G.line(body, hx + 6, hy - 2, hx + 1, hy - 1, C[N.steel1], 1)
  -- Chisel crack on cheek
  G.line(body, hx + 5, hy + 3, hx + 3, hy + 7, C[N.ink], 1)

  -- FRONT ARM (massive stone gauntlet left/closer to viewer)
  G.line(body, cx - 16, 33 + by, fist_l_x, fist_l_y, C[N.steel0], 9)
  G.line(body, cx - 16, 31 + by, fist_l_x - 2, fist_l_y - 2, C[N.steel1], 4)
  G.ellipse(body, fist_l_x, fist_l_y, 8.8, 9.0, C[N.steel0])
  G.ellipse(body, fist_l_x - 1, fist_l_y - 2, 6.8, 6.2, C[N.steel1])
  G.ellipse(body, fist_l_x - 2, fist_l_y - 4, 4.2, 3.0, C[N.steel2])
  -- Carved rune band on forearm
  G.line(body, fist_l_x - 6, fist_l_y + 1, fist_l_x + 5, fist_l_y + 1, C[N.ink], 1)
  -- Knuckle ridges
  G.rect(body, fist_l_x - 7, fist_l_y + 4, 3, 4, C[N.steel2])
  G.rect(body, fist_l_x - 2, fist_l_y + 5, 3, 3, C[N.steel1])
  G.rect(body, fist_l_x + 3, fist_l_y + 4, 3, 4, C[N.steel0])

  -- CORE GLOW LAYER (pulsing arcane diamond core + eye slit + runic veins!)
  local cr = 4.5 + pulse * 0.9
  G.poly(glow, {
    {cx - 1, 38 + by - cr},
    {cx - 1 + cr, 38 + by},
    {cx - 1, 38 + by + cr},
    {cx - 1 - cr, 38 + by},
  }, C[N.azure])
  G.poly(glow, {
    {cx - 1, 38 + by - (cr - 1.5)},
    {cx - 1 + (cr - 1.5), 38 + by},
    {cx - 1, 38 + by + (cr - 1.5)},
    {cx - 1 - (cr - 1.5), 38 + by},
  }, C[N.cyan])
  G.rect(glow, cx - 2, 37 + by, 2, 2, C[N.white])
  -- Eyes glowing cyan (or pale sun on slam peak!)
  local eye_col = (opts.slam_peak) and C[N.sun] or C[N.cyan]
  G.rect(glow, hx - 6, hy, 4, 1, eye_col)
  G.rect(glow, hx, hy, 3, 1, eye_col)
  G.px(glow, hx - 5, hy, C[N.white])
  -- Forearm & chest rune sparks
  G.px(glow, fist_l_x - 2, fist_l_y, eye_col)
  G.px(glow, fist_l_x + 2, fist_l_y, eye_col)
  G.px(glow, cx - 9, 32 + by, C[N.cyan])
  G.px(glow, cx + 8, 32 + by, C[N.cyan])
  if opts.slam_peak then
    -- Impact shockwave ring under slammed fist
    G.ellipse(glow, fist_l_x, 73, 16, 3, C[N.cyan])
    G.ellipse(glow, fist_l_x, 73, 10, 2, C[N.white])
  end

  G.apply_combined_outline({body, glow}, W, H, 1, C[N.ink])
  return body, glow
end

local function build_warden()
  local frames = {
    -- idle (4f @ 5fps)
    { dy=0,  pulse=0 },
    { dy=-1, pulse=0.8 },
    { dy=-2, pulse=1.4 },
    { dy=-1, pulse=0.6 },
    -- walk (4f @ 6fps)
    { dx=0, dy=-1, leg_l=-4, leg_r=4,  fl_y=49, fr_y=52, pulse=0.5 },
    { dx=0, dy=0,  leg_l=-1, leg_r=1,  fl_y=51, fr_y=50, pulse=0.9 },
    { dx=0, dy=-1, leg_l=4,  leg_r=-4, fl_y=53, fr_y=48, pulse=0.5 },
    { dx=0, dy=0,  leg_l=1,  leg_r=-1, fl_y=51, fr_y=50, pulse=0.2 },
    -- slam (5f @ 10fps: raise high -> peak -> CRASH -> hold -> recover)
    { dx=1,  dy=-1, fl_x=22, fl_y=36, fr_x=60, fr_y=38, pulse=1.0 },
    { dx=2,  dy=-3, fl_x=24, fl_y=20, fr_x=62, fr_y=24, pulse=1.8 },
    { dx=-4, dy=4,  fl_x=18, fl_y=64, fr_x=56, fr_y=56, pulse=2.2, slam_peak=true },
    { dx=-3, dy=3,  fl_x=19, fl_y=63, fr_x=57, fr_y=55, pulse=1.2 },
    { dx=-1, dy=1,  fl_x=21, fl_y=56, fr_x=60, fr_y=52, pulse=0.5 },
    -- dead (5f @ 8fps)
    { dead=1 },
    { dead=2 },
    { dead=3 },
    { dead=4 },
    { dead=5 },
  }
  local spr = G.new_sprite(80, 80, #frames, { "body", "core_glow" })
  for i, f in ipairs(frames) do
    local b, g = draw_warden_frame(f)
    G.set_cel(spr, 1, i, b)
    G.set_cel(spr, 2, i, g)
  end
  G.add_tag(spr, "idle",  1,  4,  5)
  G.add_tag(spr, "walk",  5,  8,  6)
  G.add_tag(spr, "slam",  9, 13, 10)
  G.add_tag(spr, "dead", 14, 18,  8)
  spr:saveAs(app.fs.joinPath(OUT_DIR, "stone_warden.aseprite"))
  spr:close()
  print("Generated stone_warden.aseprite")
end

build_hero()
build_warden()
