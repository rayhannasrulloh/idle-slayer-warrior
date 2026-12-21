-- Generates CC0 1.0 v0.3.0 zone content (all original designs):
--   10 farm mobs (32x32, 12 frames: idle 2, move 4, attack 3, dead 3), facing left
--   4 zone bosses (80x80, 18 frames) via boss_kit.lua
--   4 parallax backgrounds (360x290, layers sky / far_mountains / mid_trees / ground)
-- Zones: Obsidian Keep (mobs only), Frostfang Pass, Sunken Bastion,
--        Stormspire Heights, Abyssal Throne.

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local BossKit = dofile(app.fs.joinPath(script_dir, "boss_kit.lua"))
local C, N = G.C, G.N

local BG_DIR = app.fs.joinPath(root_dir, "art_source/backgrounds")
local CHAR_DIR = app.fs.joinPath(root_dir, "art_source/characters")
G.ensure_dir(BG_DIR)
G.ensure_dir(CHAR_DIR)

local W, H = 32, 32
local GROUND = 28

local function hash(n)
  local x = math.sin(n * 127.1 + 311.7) * 43758.5453123
  return x - math.floor(x)
end

-- Shared 12-frame timeline. Each archetype reads the fields it needs.
local MOB_FRAMES = {
  { phase="idle", t=0 }, { phase="idle", t=1 },
  { phase="move", t=0 }, { phase="move", t=1 }, { phase="move", t=2 }, { phase="move", t=3 },
  { phase="attack", t=0 }, { phase="attack", t=1 }, { phase="attack", t=2 },
  { phase="dead", t=1 }, { phase="dead", t=2 }, { phase="dead", t=3 },
}

local function save_mob(filename, draw_fn, cfg)
  local spr = G.new_sprite(W, H, #MOB_FRAMES, { "body", "fx" })
  for i, f in ipairs(MOB_FRAMES) do
    local body, fx = G.new_img(W, H), G.new_img(W, H)
    draw_fn(body, fx, f, cfg)
    G.apply_combined_outline({ body, fx }, W, H, 1, C[N.ink])
    G.set_cel(spr, 1, i, body)
    G.set_cel(spr, 2, i, fx)
  end
  G.add_tag(spr, "idle", 1, 2, 5)
  G.add_tag(spr, "move", 3, 6, 8)
  G.add_tag(spr, "attack", 7, 9, 10)
  G.add_tag(spr, "dead", 10, 12, 10)
  spr:saveAs(app.fs.joinPath(CHAR_DIR, filename))
  spr:close()
  print("Generated " .. filename)
end

local function clear_below(img, y0)
  for y = y0, H - 1 do
    for x = 0, W - 1 do img:drawPixel(x, y, G.TRANSPARENT) end
  end
end

-- =========================================================================
-- ARCHETYPE 1: BLOB (gelatinous, hops) — Frost Jelly, Void Ooze
-- =========================================================================
local BLOB_SHAPE = {
  idle = { {rx=9.5, ry=7.5, hop=0, dx=0}, {rx=10.5, ry=6.5, hop=0, dx=0} },
  move = { {rx=10.5, ry=6.0, hop=0, dx=0}, {rx=8.0, ry=9.5, hop=-4, dx=-1}, {rx=8.5, ry=9.0, hop=-5, dx=-2}, {rx=11.0, ry=6.0, hop=0, dx=0} },
  attack = { {rx=11.0, ry=5.5, hop=0, dx=2}, {rx=9.5, ry=8.0, hop=-2, dx=-5}, {rx=9.0, ry=7.5, hop=0, dx=-2} },
}

local function draw_blob(body, fx, f, cfg)
  if f.phase == "dead" then
    local m = f.t
    G.ellipse(body, 16, GROUND - 2, 10 + m * 1.5, math.max(1.8, 4 - m), cfg.shade)
    G.ellipse(body, 16, GROUND - 2.5, 8 + m, math.max(1.2, 3 - m), cfg.main)
    G.ellipse(body, 14, GROUND - 3, 3, 1, cfg.lit)
    G.circle(body, 4 + m, GROUND - 2, 1.3, cfg.main)
    G.circle(body, 28 - m, GROUND - 1.5, 1.1, cfg.shade)
    if cfg.feature == "crystal" and m < 3 then
      G.poly(fx, {{12,GROUND-3},{13,GROUND-7+m},{15,GROUND-3}}, cfg.crest)
    elseif cfg.feature == "void" and m < 3 then
      G.px(fx, 20, GROUND - 8 - m * 2, cfg.eye)
    end
    return
  end
  local sh = BLOB_SHAPE[f.phase][f.t + 1]
  local cx, rx, ry, hop = 16 + sh.dx, sh.rx, sh.ry, sh.hop
  local cy = GROUND - ry + hop
  G.ellipse(body, cx, cy, rx, ry, cfg.shade)
  if hop >= 0 then clear_below(body, GROUND + 1) end
  G.ellipse(body, cx, GROUND - 1.5 + math.min(hop, 0), rx * 0.96, math.max(1.5, ry * 0.35), cfg.shade)
  G.ellipse(body, cx + 0.5, cy - ry * 0.2, rx * 0.80, ry * 0.68, cfg.main)
  G.ellipse(body, cx + 1, cy - ry * 0.35, rx * 0.55, ry * 0.40, cfg.lit)
  G.ellipse(body, cx + 1.5, cy + ry * 0.2, rx * 0.32, ry * 0.25, cfg.core)

  if cfg.feature == "crystal" then
    -- Three ice spikes frozen into the crown
    local tx, ty = math.floor(cx), math.floor(cy - ry + 1)
    G.poly(fx, {{tx-5,ty+2},{tx-4,ty-4},{tx-2,ty+2}}, cfg.crest)
    G.poly(fx, {{tx-1,ty+1},{tx+1,ty-7},{tx+3,ty+1}}, C[N.white])
    G.poly(fx, {{tx+3,ty+2},{tx+5,ty-3},{tx+6,ty+3}}, cfg.crest)
    G.px(fx, cx + 4, cy + 1, C[N.white])
    G.px(fx, cx - 5, cy + 3, C[N.white])
  else
    -- Void ooze: drifting motes above, extra eye in the body
    local bob = (f.t % 2 == 0) and 0 or 1
    G.circle(fx, cx + 5, cy - ry - 3 + bob, 1.2, cfg.crest)
    G.px(fx, cx - 2, cy - ry - 5 - bob, cfg.eye)
    G.px(fx, cx + 8, cy - ry - 1, cfg.eye)
    G.rect(body, cx + 3, cy - 2, 3, 2, C[N.ink])
    G.px(body, cx + 4, cy - 2, cfg.eye)
  end

  -- Eyes facing left
  local ex, ey = cx - 3, cy + 0.5
  G.rect(body, ex - 2, ey - 1, 2, 3, C[N.ink])
  G.px(body, ex - 2, ey - 1, cfg.eye)
  G.rect(body, ex + 1, ey - 1, 2, 3, C[N.ink])
  G.px(body, ex + 1, ey - 1, cfg.eye)
  G.px(body, ex, ey + 2, C[N.ink])
  -- Gloss
  G.line(fx, cx - rx * 0.55, cy - ry * 0.40, cx - rx * 0.25, cy - ry * 0.62, C[N.white], 1)
end

-- =========================================================================
-- ARCHETYPE 2: RAIDER (biped with weapon) — Gloom Imp, Drowned Raider, Spire Lancer
-- =========================================================================
local RAIDER_POSE = {
  idle = { {dx=0, dy=0, ll=0, lr=0, ax=11, ay=20, w=0}, {dx=0, dy=1, ll=0, lr=0, ax=11, ay=21, w=0} },
  move = { {dx=0, dy=-1, ll=-3, lr=3, ax=10, ay=19, w=0}, {dx=0, dy=0, ll=-1, lr=1, ax=11, ay=20, w=0},
           {dx=0, dy=-1, ll=3, lr=-3, ax=12, ay=19, w=0}, {dx=0, dy=0, ll=1, lr=-1, ax=11, ay=20, w=0} },
  attack = { {dx=2, dy=0, ll=-1, lr=2, ax=19, ay=14, w=1}, {dx=-4, dy=1, ll=-3, lr=4, ax=9, ay=20, w=2},
             {dx=-2, dy=0, ll=-2, lr=2, ax=11, ay=21, w=0} },
}

local function draw_raider_weapon(fx, cfg, wx, wy, w)
  if cfg.weapon == "spear" or cfg.weapon == "trident" then
    local tx, ty
    if w == 1 then tx, ty = wx + 6, wy - 9
    elseif w == 2 then tx, ty = wx - 13, wy
    else tx, ty = wx - 4, wy - 11 end
    local bx, by = wx + (wx - tx) * 0.45, wy + (wy - ty) * 0.45
    G.line(fx, bx, by, tx, ty, cfg.haft, 1.5)
    if cfg.weapon == "spear" then
      G.circle(fx, tx, ty, 1.5, cfg.blade)
      G.px(fx, tx, ty, C[N.white])
    else
      local px, py = (ty - wy), -(tx - wx)
      local len = math.sqrt(px * px + py * py)
      px, py = px / len * 2.5, py / len * 2.5
      G.px(fx, tx, ty, cfg.blade); G.px(fx, tx + px, ty + py, cfg.blade); G.px(fx, tx - px, ty - py, cfg.blade)
      G.px(fx, tx + (tx - wx) * 0.08, ty + (ty - wy) * 0.08, C[N.white])
    end
  else
    -- Hooked claw blade
    if w == 1 then
      G.line(fx, wx, wy, wx + 4, wy - 7, cfg.blade, 2)
    elseif w == 2 then
      G.line(fx, wx, wy, wx - 9, wy + 1, cfg.blade, 2.5)
      G.px(fx, wx - 10, wy, C[N.white])
    else
      G.line(fx, wx, wy, wx - 6, wy - 5, cfg.blade, 2)
      G.px(fx, wx - 7, wy - 6, C[N.white])
    end
  end
end

local function draw_raider(body, fx, f, cfg)
  if f.phase == "dead" then
    local d = f.t
    local dy = 24 + d * 1.5
    G.ellipse(body, 16, dy, 8 + d, 3.2 - d * 0.6, cfg.skin_dark)
    G.ellipse(body, 12, dy - 1, 3.5, 2.5 - d * 0.4, cfg.skin)
    G.rect(body, 14, dy - 2, 5, 3, cfg.cloth)
    G.line(fx, 5, dy + 1, 12, dy - 1, cfg.haft or cfg.blade, 1.5)
    return
  end
  local p = RAIDER_POSE[f.phase][f.t + 1]
  local cx, by = 17 + p.dx, p.dy
  -- Legs
  G.line(body, cx - 2, 23 + by, cx - 3 + p.ll, GROUND, cfg.skin_dark, 2.5)
  G.line(body, cx + 2, 23 + by, cx + 3 + p.lr, GROUND, cfg.skin, 2.5)
  G.rect(body, cx - 5 + p.ll, GROUND - 1, 4, 2, cfg.boot)
  G.rect(body, cx + 1 + p.lr, GROUND - 1, 4, 2, cfg.boot)
  -- Torso & tunic
  G.ellipse(body, cx, 20 + by, 4.5, 4.4, cfg.skin_dark)
  G.ellipse(body, cx - 0.5, 19 + by, 3.5, 3.1, cfg.skin)
  G.rect(body, cx - 4, 21 + by, 8, 4, cfg.cloth)
  G.rect(body, cx - 3, 21 + by, 3, 1, cfg.cloth_lit)
  if cfg.tatter then
    G.px(body, cx - 4, 25 + by, cfg.cloth); G.px(body, cx + 2, 25 + by, cfg.cloth)
  end
  -- Arm
  G.line(body, cx - 3, 18 + by, p.ax, p.ay, cfg.skin_dark, 2.5)
  G.circle(body, p.ax, p.ay, 1.5, cfg.skin)
  -- Head
  local hx, hy = cx - 1, 13 + by
  G.ellipse(body, hx, hy, 4.8, 4.2, cfg.skin_dark)
  G.ellipse(body, hx - 0.5, hy - 0.5, 3.8, 3.2, cfg.skin)
  G.ellipse(body, hx - 1.5, hy - 1.2, 2.2, 1.8, cfg.skin_lit)
  if cfg.head == "horns" then
    G.poly(body, {{hx-3,hy-3},{hx-6,hy-9},{hx-1,hy-4}}, cfg.horn)
    G.poly(body, {{hx+2,hy-4},{hx+5,hy-10},{hx+4,hy-3}}, cfg.horn)
    G.px(body, hx + 6, hy + 3, cfg.horn)
    G.line(body, hx + 4, hy + 2, hx + 9, hy + 5, cfg.skin_dark, 1) -- tail tip
  elseif cfg.head == "hood" then
    G.poly(body, {{hx-5,hy+1},{hx-4,hy-5},{hx+1,hy-7},{hx+5,hy-4},{hx+6,hy+3},{hx+3,hy-2},{hx-2,hy-3}}, cfg.cloth)
    G.line(body, hx + 5, hy - 1, hx + 6, hy + 4, cfg.cloth_lit, 1)
    G.circle(body, hx + 4, hy + 4, 1, cfg.horn) -- barnacle
  else
    -- Crested helm with cheek guard
    G.rect(body, hx - 4, hy - 4, 9, 3, cfg.horn)
    G.rect(body, hx - 3, hy - 4, 7, 1, C[N.white])
    G.poly(body, {{hx-1,hy-4},{hx+5,hy-9},{hx+7,hy-8},{hx+3,hy-4}}, cfg.cloth)
    G.rect(body, hx + 2, hy - 1, 2, 4, cfg.horn)
  end
  -- Glowing eye & mouth
  G.rect(body, hx - 4, hy - 1, 2, 2, C[N.ink])
  G.px(body, hx - 4, hy - 1, cfg.eye)
  G.px(body, hx - 3, hy, C[N.white])
  G.px(body, hx - 3, hy + 2, C[N.ink])
  draw_raider_weapon(fx, cfg, p.ax, p.ay, p.w)
end

-- =========================================================================
-- ARCHETYPE 3: FLYER (hovers above the ground) — Dusk Bat, Volt Wisp
-- =========================================================================
local FLYER_POSE = {
  idle = { {dx=0, y=14, flap=0}, {dx=0, y=15, flap=1} },
  move = { {dx=0, y=13, flap=0}, {dx=-1, y=14, flap=1}, {dx=-2, y=15, flap=2}, {dx=-1, y=14, flap=1} },
  attack = { {dx=3, y=11, flap=0}, {dx=-6, y=18, flap=2}, {dx=-3, y=16, flap=1} },
}

local function draw_flyer(body, fx, f, cfg)
  if f.phase == "dead" then
    local d = f.t
    local y = math.min(GROUND - 3, 16 + d * 4)
    if cfg.kind == "bat" then
      G.ellipse(body, 16, y, 5, 3, cfg.main)
      G.poly(body, {{12,y},{6,y+2-d},{11,y+2}}, cfg.wing)
      G.poly(body, {{20,y},{26,y+2-d},{21,y+2}}, cfg.wing)
      G.px(body, 13, y - 1, C[N.ink])
    else
      G.circle(body, 16, y, 4 - d * 0.7, cfg.main)
      for i = 0, 3 do
        G.px(fx, 16 + math.cos(i * 1.6 + d) * (5 + d * 2), y + math.sin(i * 1.6 + d) * (4 + d), cfg.spark)
      end
    end
    return
  end
  local p = FLYER_POSE[f.phase][f.t + 1]
  local cx, cy = 17 + p.dx, p.y
  -- Ground shadow keeps the flyer readable against busy backgrounds
  G.ellipse(fx, cx, GROUND, 4, 1, cfg.shadow)
  if cfg.kind == "bat" then
    local up = ({ -7, -2, 3 })[p.flap + 1]
    G.poly(body, {{cx+2,cy-1},{cx+12,cy+up-3},{cx+10,cy+up+1},{cx+7,cy+up},{cx+5,cy+3}}, cfg.wing)
    G.poly(body, {{cx-2,cy-1},{cx-11,cy+up-2},{cx-9,cy+up+2},{cx-6,cy+up+1},{cx-4,cy+3}}, cfg.wing_lit)
    G.ellipse(body, cx, cy, 4.5, 4.0, cfg.main)
    G.ellipse(body, cx - 1, cy - 1, 2.8, 2.4, cfg.lit)
    G.poly(body, {{cx-3,cy-3},{cx-3,cy-7},{cx-1,cy-4}}, cfg.main)
    G.poly(body, {{cx+1,cy-4},{cx+3,cy-7},{cx+3,cy-3}}, cfg.main)
    G.px(body, cx - 3, cy - 1, cfg.eye)
    G.px(body, cx - 1, cy - 1, cfg.eye)
    G.px(body, cx - 2, cy + 2, C[N.white])
  else
    -- Wisp: crackling orb with a trailing tail and orbiting sparks
    G.poly(body, {{cx+2,cy-3},{cx+10,cy+1+p.flap},{cx+2,cy+3}}, cfg.wing)
    G.circle(body, cx, cy, 5, cfg.main)
    G.circle(body, cx - 1, cy - 1, 3.5, cfg.lit)
    G.circle(fx, cx - 1, cy - 1, 1.6, C[N.white])
    for i = 0, 2 do
      local a = i * 2.1 + p.flap * 0.9 + f.t * 0.4
      G.px(fx, cx + math.cos(a) * 7, cy + math.sin(a) * 6, cfg.spark)
    end
    local z = (f.t % 2 == 0) and 1 or -1
    G.line(fx, cx + 5, cy + 1, cx + 8, cy - 2 + z, cfg.spark, 1)
    G.line(fx, cx + 8, cy - 2 + z, cx + 10, cy + 2, cfg.spark, 1)
    G.line(fx, cx + 10, cy + 2, cx + 13, cy - 1 - z, cfg.spark, 1)
    G.rect(body, cx - 3, cy - 1, 1, 2, C[N.ink])
    G.rect(body, cx - 1, cy - 1, 1, 2, C[N.ink])
  end
end

-- =========================================================================
-- ARCHETYPE 4: BEAST (quadruped) — Rime Wolf, Abyss Hound
-- =========================================================================
local BEAST_POSE = {
  idle = { {dx=0, dy=0, a=0, b=0, jaw=0}, {dx=0, dy=1, a=0, b=0, jaw=0} },
  move = { {dx=0, dy=-1, a=-3, b=3, jaw=0}, {dx=0, dy=0, a=-1, b=1, jaw=0}, {dx=0, dy=-1, a=3, b=-3, jaw=0}, {dx=0, dy=0, a=1, b=-1, jaw=0} },
  attack = { {dx=3, dy=1, a=2, b=2, jaw=0}, {dx=-5, dy=-2, a=-4, b=4, jaw=1}, {dx=-2, dy=0, a=-1, b=1, jaw=0} },
}

local function draw_beast(body, fx, f, cfg)
  if f.phase == "dead" then
    local d = f.t
    G.ellipse(body, 18, GROUND - 3, 9 + d * 0.5, 3.5, cfg.shade)
    G.ellipse(body, 18, GROUND - 4, 7, 2.2, cfg.main)
    G.ellipse(body, 8, GROUND - 3, 4, 2.6, cfg.main)
    G.line(body, 26, GROUND - 3, 30, GROUND - 2, cfg.shade, 1.5)
    G.px(body, 7, GROUND - 4, C[N.ink])
    return
  end
  local p = BEAST_POSE[f.phase][f.t + 1]
  local cx, by = 18 + p.dx, 19 + p.dy
  -- Far legs (darker)
  G.line(body, cx - 4, by + 2, cx - 5 + p.b, GROUND, cfg.shade, 2)
  G.line(body, cx + 5, by + 2, cx + 6 + p.a, GROUND, cfg.shade, 2)
  -- Tail
  G.line(body, cx + 8, by - 1, cx + 12, by - 5 + p.dy, cfg.main, 2)
  G.px(body, cx + 13, by - 6 + p.dy, cfg.lit)
  -- Body
  G.ellipse(body, cx, by, 8.5, 4.5, cfg.main)
  G.ellipse(body, cx - 1, by - 1.5, 6.5, 2.4, cfg.lit)
  -- Near legs
  G.line(body, cx - 3, by + 2, cx - 4 + p.a, GROUND, cfg.main, 2)
  G.line(body, cx + 6, by + 2, cx + 7 + p.b, GROUND, cfg.main, 2)
  G.rect(body, cx - 5 + p.a, GROUND, 2, 1, cfg.shade)
  G.rect(body, cx + 6 + p.b, GROUND, 2, 1, cfg.shade)
  -- Mane spikes
  for i = 0, 3 do
    local mx = cx - 6 + i * 3
    G.poly(fx, {{mx-1,by-3},{mx+1,by-8+(i%2)},{mx+2,by-3}}, (i % 2 == 0) and cfg.mane or cfg.mane_lit)
  end
  -- Head with snout & ears (facing left)
  local hx, hy = cx - 8, by - 4
  -- Neck ruff joins head to body
  G.ellipse(body, hx + 3, hy + 2, 4, 3.5, cfg.main)
  -- Ears (upright, pointed)
  G.poly(body, {{hx,hy-3},{hx+1,hy-9},{hx+3,hy-3}}, cfg.shade)
  G.poly(body, {{hx+2,hy-3},{hx+4,hy-8},{hx+5,hy-2}}, cfg.main)
  -- Skull
  G.ellipse(body, hx, hy, 4.8, 4.0, cfg.main)
  G.ellipse(body, hx - 0.5, hy - 1.2, 3.2, 2.2, cfg.lit)
  -- Short, wide muzzle
  G.rect(body, hx - 7, hy, 5, 3, cfg.main)
  G.rect(body, hx - 7, hy, 4, 1, cfg.lit)
  G.px(body, hx - 7, hy, C[N.ink])
  if p.jaw == 1 then
    G.poly(body, {{hx-7,hy+3},{hx-3,hy+3},{hx-3,hy+6},{hx-6,hy+5}}, cfg.shade)
    G.px(fx, hx - 6, hy + 3, C[N.white])
    G.px(fx, hx - 4, hy + 3, C[N.white])
  else
    G.line(body, hx - 6, hy + 3, hx - 3, hy + 3, cfg.shade, 1)
  end
  -- Fierce slanted eye
  G.rect(body, hx - 3, hy - 2, 3, 2, C[N.ink])
  G.px(fx, hx - 3, hy - 2, cfg.eye)
  G.px(fx, hx - 2, hy - 2, cfg.eye)
  if cfg.frost_breath and f.phase ~= "idle" then
    G.px(fx, hx - 9, hy + 1, C[N.white]); G.px(fx, hx - 10, hy, cfg.mane_lit); G.px(fx, hx - 11, hy + 1, cfg.mane_lit)
  end
end

-- =========================================================================
-- ARCHETYPE 5: CRAB (armored scuttler) — Tide Crab
-- =========================================================================
local CRAB_POSE = {
  idle = { {dx=0, dy=0, cl=0, leg=0}, {dx=0, dy=1, cl=0, leg=0} },
  move = { {dx=0, dy=0, cl=0, leg=1}, {dx=-1, dy=-1, cl=0, leg=-1}, {dx=-2, dy=0, cl=0, leg=1}, {dx=-1, dy=-1, cl=0, leg=-1} },
  attack = { {dx=2, dy=0, cl=1, leg=0}, {dx=-4, dy=1, cl=2, leg=1}, {dx=-2, dy=0, cl=0, leg=0} },
}

local function draw_crab(body, fx, f, cfg)
  if f.phase == "dead" then
    local d = f.t
    G.ellipse(body, 16, GROUND - 3 + d * 0.3, 10, 4 - d * 0.5, cfg.shade)
    G.ellipse(body, 16, GROUND - 4, 8, 2.5 - d * 0.4, cfg.belly)
    for i = 0, 2 do
      G.line(body, 10 + i * 6, GROUND - 6, 9 + i * 6 + d, GROUND - 10 + d, cfg.shade, 1)
    end
    return
  end
  local p = CRAB_POSE[f.phase][f.t + 1]
  local cx, cy = 17 + p.dx, 20 + p.dy
  -- Legs
  for i = 0, 2 do
    local off = ((i % 2 == 0) and p.leg or -p.leg)
    G.line(body, cx - 4 + i * 4, cy + 3, cx - 7 + i * 5 + off, GROUND, cfg.shade, 1.5)
  end
  -- Shell
  G.ellipse(body, cx, cy, 9.5, 6, cfg.shade)
  G.ellipse(body, cx, cy - 1, 8.5, 4.8, cfg.main)
  G.ellipse(body, cx - 1, cy - 2.5, 5.5, 2.4, cfg.lit)
  G.circle(body, cx + 4, cy - 3, 1.3, cfg.barnacle)
  G.circle(body, cx + 6, cy - 1, 1, cfg.barnacle)
  G.line(fx, cx + 2, cy - 5, cx + 3, cy - 9, cfg.kelp, 1)
  G.px(fx, cx + 4, cy - 10, cfg.kelp)
  -- Eye stalks
  G.line(body, cx - 4, cy - 4, cx - 5, cy - 8, cfg.shade, 1)
  G.line(body, cx - 1, cy - 5, cx - 1, cy - 9, cfg.shade, 1)
  G.px(body, cx - 5, cy - 9, cfg.eye)
  G.px(body, cx - 1, cy - 10, cfg.eye)
  -- Small back claw resting on the ground
  G.line(body, cx + 6, cy + 2, cx + 10, cy + 5, cfg.shade, 1.5)
  G.ellipse(body, cx + 11, cy + 5, 2, 1.5, cfg.main)
  -- Big claw raised high, pincer opening upward (snaps forward on attack)
  local kx, ky, up = cx - 10, cy - 7, true
  if p.cl == 1 then kx, ky = cx - 9, cy - 11 end
  if p.cl == 2 then kx, ky, up = cx - 14, cy - 2, false end
  G.line(body, cx - 6, cy - 1, kx + 1, ky + 3, cfg.shade, 2)
  G.ellipse(body, kx, ky, 3.2, 3.6, cfg.main)
  G.ellipse(body, kx - 0.5, ky - 0.5, 1.8, 2, cfg.lit)
  if up then
    local open = (p.cl == 1) and 2 or 1
    G.poly(body, {{kx-3,ky-2},{kx-5-open,ky-8},{kx-3-open,ky-9},{kx-1,ky-3}}, cfg.main)
    G.px(body, kx - 4 - open, ky - 8, cfg.lit)
    G.poly(body, {{kx+1,ky-3},{kx+2+open,ky-8},{kx+3+open,ky-7},{kx+3,ky-2}}, cfg.shade)
  else
    G.poly(body, {{kx-2,ky-2},{kx-8,ky-3},{kx-8,ky-1},{kx-2,ky}}, cfg.main)
    G.poly(body, {{kx-2,ky+1},{kx-7,ky+2},{kx-6,ky+3},{kx-1,ky+3}}, cfg.shade)
    G.px(fx, kx - 9, ky - 1, C[N.white]); G.px(fx, kx - 9, ky + 1, C[N.white])
  end
end

-- =========================================================================
-- MOB ROSTER
-- =========================================================================
-- Obsidian Keep (21-40)
save_mob("gloom_imp.aseprite", draw_raider, {
  skin_dark=C[N.violet0], skin=C[N.violet1], skin_lit=C[N.orchid], cloth=C[N.abyss], cloth_lit=C[N.dusk],
  boot=C[N.ink], head="horns", horn=C[N.steel1], weapon="claw", blade=C[N.silver], eye=C[N.sun], tatter=true,
})
save_mob("dusk_bat.aseprite", draw_flyer, {
  kind="bat", main=C[N.dusk], lit=C[N.slate], wing=C[N.abyss], wing_lit=C[N.violet0], eye=C[N.red1],
  shadow=C[N.abyss],
})
-- Frostfang Pass (41-70)
save_mob("frost_jelly.aseprite", draw_blob, {
  shade=C[N.sky1], main=C[N.azure], lit=C[N.cyan], core=C[N.sky0], crest=C[N.cyan], eye=C[N.white],
  feature="crystal",
})
save_mob("rime_wolf.aseprite", draw_beast, {
  shade=C[N.steel0], main=C[N.steel2], lit=C[N.silver], mane=C[N.cyan], mane_lit=C[N.white], eye=C[N.cyan],
  frost_breath=true,
})
-- Sunken Bastion (71-110)
save_mob("tide_crab.aseprite", draw_crab, {
  shade=C[N.wine], main=C[N.red0], lit=C[N.red1], belly=C[N.skin0], barnacle=C[N.silver], kelp=C[N.leaf],
  eye=C[N.sun],
})
save_mob("drowned_raider.aseprite", draw_raider, {
  skin_dark=C[N.pine], skin=C[N.azure], skin_lit=C[N.cyan], cloth=C[N.sky0], cloth_lit=C[N.sky1],
  boot=C[N.bark], head="hood", horn=C[N.silver], weapon="trident", blade=C[N.bronze], haft=C[N.wood],
  eye=C[N.sprout], tatter=true,
})
-- Stormspire Heights (111-150)
save_mob("volt_wisp.aseprite", draw_flyer, {
  kind="wisp", main=C[N.azure], lit=C[N.cyan], wing=C[N.sky1], spark=C[N.sun], shadow=C[N.sky0],
})
save_mob("spire_lancer.aseprite", draw_raider, {
  skin_dark=C[N.steel0], skin=C[N.steel1], skin_lit=C[N.steel2], cloth=C[N.sky1], cloth_lit=C[N.azure],
  boot=C[N.steel0], head="helm", horn=C[N.gold], weapon="spear", blade=C[N.cyan], haft=C[N.steel1],
  eye=C[N.sun],
})
-- Abyssal Throne (151-200)
save_mob("void_ooze.aseprite", draw_blob, {
  shade=C[N.abyss], main=C[N.violet0], lit=C[N.violet1], core=C[N.ink], crest=C[N.orchid], eye=C[N.red1],
  feature="void",
})
save_mob("abyss_hound.aseprite", draw_beast, {
  shade=C[N.abyss], main=C[N.wine], lit=C[N.red0], mane=C[N.orange], mane_lit=C[N.sun], eye=C[N.sun],
})

-- =========================================================================
-- ZONE BOSSES
-- =========================================================================
BossKit.build_themed_boss(CHAR_DIR, "rimeclaw_behemoth.aseprite", {
  style = "frost",
  shade = C[N.sky0], main = C[N.steel1], lit = C[N.silver], trim = C[N.cyan],
  glow_outer = C[N.azure], glow_mid = C[N.cyan],
})
BossKit.build_themed_boss(CHAR_DIR, "coral_juggernaut.aseprite", {
  style = "coral",
  shade = C[N.sky0], main = C[N.sky1], lit = C[N.azure], trim = C[N.red1],
  glow_outer = C[N.leaf], glow_mid = C[N.sprout],
})
BossKit.build_themed_boss(CHAR_DIR, "storm_herald.aseprite", {
  style = "storm",
  hover = true,
  shade = C[N.sky0], main = C[N.slate], lit = C[N.steel1], trim = C[N.gold],
  glow_outer = C[N.azure], glow_mid = C[N.sun],
})
BossKit.build_themed_boss(CHAR_DIR, "abyssal_sovereign.aseprite", {
  style = "abyss",
  cape = C[N.red0],
  shade = C[N.ink], main = C[N.abyss], lit = C[N.wine], trim = C[N.orchid],
  glow_outer = C[N.red0], glow_mid = C[N.red1],
})

-- =========================================================================
-- BACKGROUNDS (360x290, seamless horizontally; ground line y=240)
-- =========================================================================
local BW, BH = 360, 290

local function peak_height(x, peaks)
  local best = 0
  for _, pk in ipairs(peaks) do
    local dx = math.abs(((x - pk[1] + BW * 1.5) % BW) - BW * 0.5)
    if dx < pk[3] then
      local t = 1.0 - dx / pk[3]
      local h = pk[2] * (t ^ 1.15) + math.sin(t * math.pi * 3) * 2.5 * (1.0 - t)
      if h > best then best = h end
    end
  end
  return best
end

local function sky_gradient(sky, c0, c1, c2)
  for y = 0, BH - 1 do
    local fy = y / 224.0
    for x = 0, BW - 1 do
      local c
      if fy < 0.45 then
        c = G.bayer_pick(x, y, fy / 0.45, c0, c1)
      else
        c = G.bayer_pick(x, y, math.min(1, (fy - 0.45) / 0.55), c1, c2)
      end
      sky:drawPixel(x, y, c)
    end
  end
end

local function stars(sky, n, seed, ymax, c_a, c_b)
  for i = 1, n do
    local sx = math.floor(hash(i * 5.9 + seed) * BW)
    local sy = math.floor(6 + hash(i * 8.3 + seed) * ymax)
    G.px_wrap_x(sky, sx, sy, (i % 4 == 0) and c_a or c_b)
  end
end

local function mountains(img, peaks, base_y, col_dark, col_lit, cap_col, cap_depth)
  for x = 0, BW - 1 do
    local h = peak_height(x, peaks)
    if h > 0 then
      local top = math.floor(base_y - h)
      for y = top, base_y + 12 do
        local lit = (x % 7 < 3) and (y - top) < h * 0.5
        G.px(img, x, y, lit and col_lit or col_dark)
      end
      if cap_col and h > cap_depth * 1.6 then
        for y = top, top + math.floor(cap_depth * (0.6 + 0.4 * hash(x * 0.37))) do
          G.px(img, x, y, cap_col)
        end
      end
    end
  end
end

local function save_bg(filename, sky, far, mid, ground)
  local spr = G.new_sprite(BW, BH, 1, { "sky", "far_mountains", "mid_trees", "ground" })
  G.set_cel(spr, 1, 1, sky); G.set_cel(spr, 2, 1, far); G.set_cel(spr, 3, 1, mid); G.set_cel(spr, 4, 1, ground)
  spr:saveAs(app.fs.joinPath(BG_DIR, filename)); spr:close()
  print("Generated " .. filename)
end

local function ground_strip(ground, top_c, edge_c, tile_a, tile_b, seam_c, deep_c, tile_w)
  for x = 0, BW - 1 do
    for y = 237, 242 do ground:drawPixel(x, y, (y == 237) and edge_c or top_c) end
    for y = 243, 263 do
      local alt = ((math.floor(x / tile_w) + math.floor(y / 7)) % 2 == 0)
      local seam = (y % 7 == 0) or ((x + (math.floor(y / 7) % 2) * math.floor(tile_w / 2)) % tile_w == 0)
      ground:drawPixel(x, y, seam and seam_c or (alt and tile_a or tile_b))
    end
    for y = 264, BH - 1 do
      ground:drawPixel(x, y, G.bayer_pick(x, y, math.min(1, (y - 264) / 22), tile_b, deep_c))
    end
  end
end

-- Frostfang Pass: aurora night over snowy fangs, frozen pines, packed snow road
local function build_bg_frostfang()
  local sky, far, mid, ground = G.new_img(BW, BH), G.new_img(BW, BH), G.new_img(BW, BH), G.new_img(BW, BH)
  sky_gradient(sky, C[N.ink], C[N.sky0], C[N.sky1])
  stars(sky, 46, 3.1, 120, C[N.cyan], C[N.silver])
  -- Aurora ribbons (wrap-safe sine bands)
  for x = 0, BW - 1 do
    local a = 2 * math.pi * x / BW
    local y1 = 52 + math.sin(a * 2) * 12 + math.sin(a * 3 + 1) * 6
    local y2 = 74 + math.sin(a * 2 + 2) * 10
    for d = 0, 9 do
      if G.BAYER4[((x + d) % 4) + 1][(d % 4) + 1] < 10 - d then
        G.px(sky, x, y1 + d, (d < 3) and C[N.sprout] or C[N.leaf])
      end
      if d < 6 and G.BAYER4[(x % 4) + 1][(d % 4) + 1] < 7 - d then
        G.px(sky, x, y2 + d, C[N.cyan])
      end
    end
  end
  mountains(far, { {20,118,62}, {96,146,70}, {170,104,56}, {236,158,74}, {312,122,60} }, 236,
    C[N.sky0], C[N.sky1], C[N.white], 14)
  -- Mid: snowy pine silhouettes
  for i = 0, 13 do
    local tx = i * 26 + math.floor(hash(i * 3.3) * 10)
    local th = 34 + math.floor(hash(i * 7.7) * 22)
    for dy = 0, th do
      local span = math.floor(1 + (dy / th) * 9)
      for dx = -span, span do
        G.px_wrap_x(mid, tx + dx, 238 - th + dy, (dx < 0) and C[N.pine] or C[N.ink])
      end
      if dy % 7 == 0 then
        for dx = -span, span - 1 do G.px_wrap_x(mid, tx + dx, 238 - th + dy, C[N.silver]) end
      end
    end
    G.rect_wrap_x(mid, tx - 1, 236, 3, 4, C[N.bark])
  end
  ground_strip(ground, C[N.silver], C[N.white], C[N.steel2], C[N.steel1], C[N.steel0], C[N.sky0], 20)
  for i = 0, 17 do
    G.px_wrap_x(ground, i * 20 + 6, 240, C[N.cyan]); G.px_wrap_x(ground, i * 20 + 7, 239, C[N.white])
  end
  save_bg("bg_frostfang.aseprite", sky, far, mid, ground)
end

-- Sunken Bastion: underwater light shafts, drowned colonnade, kelp, sandy flagstones
local function build_bg_sunken()
  local sky, far, mid, ground = G.new_img(BW, BH), G.new_img(BW, BH), G.new_img(BW, BH), G.new_img(BW, BH)
  sky_gradient(sky, C[N.azure], C[N.sky1], C[N.sky0])
  -- Slanted light shafts
  for i = 0, 5 do
    local sx = i * 60 + 14
    for y = 0, 200 do
      for w = 0, 7 do
        local x = sx + w + math.floor(y * 0.25)
        if G.BAYER4[(x % 4) + 1][(y % 4) + 1] < 4 - math.floor(y / 60) then
          G.px_wrap_x(sky, x, y, C[N.cyan])
        end
      end
    end
  end
  -- Bubbles
  for i = 1, 30 do
    local bx = math.floor(hash(i * 2.7) * BW)
    local by = math.floor(20 + hash(i * 6.1) * 190)
    G.px_wrap_x(sky, bx, by, C[N.white]); G.px_wrap_x(sky, bx + 1, by - 2, C[N.cyan])
  end
  -- Far: ruined columns and a domed bastion
  for i = 0, 7 do
    local cx = i * 45 + 10
    local h = 70 + math.floor(hash(i * 4.4) * 60)
    local broken = (i % 3 == 1)
    G.rect_wrap_x(far, cx, 240 - h, 12, h, C[N.sky0])
    G.rect_wrap_x(far, cx + 2, 240 - h, 3, h, C[N.sky1])
    if not broken then
      G.rect_wrap_x(far, cx - 3, 240 - h - 5, 18, 5, C[N.sky1])
    else
      G.poly(far, {{cx,240-h},{cx+12,240-h},{cx+12,240-h-9},{cx+5,240-h-3}}, C[N.sky0])
    end
  end
  G.ellipse(far, 214, 150, 40, 30, C[N.sky0])
  G.rect_wrap_x(far, 174, 150, 81, 90, C[N.sky0])
  G.rect_wrap_x(far, 206, 180, 16, 30, C[N.ink])
  -- Mid: swaying kelp & coral clumps
  for i = 0, 17 do
    local kx = i * 20 + math.floor(hash(i * 9.1) * 8)
    local kh = 40 + math.floor(hash(i * 5.5) * 50)
    for y = 0, kh do
      local sway = math.floor(math.sin(y / 9 + i) * 2.5)
      G.px_wrap_x(mid, kx + sway, 240 - y, C[N.moss])
      G.px_wrap_x(mid, kx + sway + 1, 240 - y, (y % 6 < 3) and C[N.leaf] or C[N.moss])
    end
    if i % 3 == 0 then
      G.ellipse(mid, kx + 8, 236, 6, 5, C[N.red0])
      G.line(mid, kx + 6, 234, kx + 4, 224, C[N.red1], 2)
      G.line(mid, kx + 10, 234, kx + 13, 226, C[N.orchid], 1)
    end
  end
  ground_strip(ground, C[N.leather], C[N.bronze], C[N.wood], C[N.bark], C[N.ink], C[N.sky0], 16)
  for i = 0, 11 do
    G.circle(ground, i * 30 + 12, 240, 1.5, C[N.white])
  end
  save_bg("bg_sunken.aseprite", sky, far, mid, ground)
end

-- Stormspire Heights: thunderheads, needle spires with lightning, slate bridges
local function build_bg_stormspire()
  local sky, far, mid, ground = G.new_img(BW, BH), G.new_img(BW, BH), G.new_img(BW, BH), G.new_img(BW, BH)
  sky_gradient(sky, C[N.abyss], C[N.slate], C[N.steel0])
  -- Rolling cloud banks (wrap-safe)
  for x = 0, BW - 1 do
    local a = 2 * math.pi * x / BW
    local top = 96 + math.sin(a * 3) * 10 + math.sin(a * 5 + 0.7) * 5
    for y = math.floor(top), 140 do
      G.px(sky, x, y, G.bayer_pick(x, y, (y - top) / 44, C[N.steel1], C[N.slate]))
    end
  end
  -- Lightning bolts
  for _, b in ipairs({ {70, 0}, {250, 10} }) do
    local x, y = b[1], b[2]
    for s = 1, 6 do
      local nx = x + ((s % 2 == 0) and 7 or -6)
      local ny = y + 17
      G.line(sky, x, y, nx, ny, (s < 5) and C[N.sun] or C[N.white], (s < 3) and 2 or 1)
      x, y = nx, ny
    end
  end
  -- Far: needle spires
  for i = 0, 8 do
    local sx = i * 40 + math.floor(hash(i * 1.9) * 14)
    local h = 90 + math.floor(hash(i * 3.7) * 80)
    for dy = 0, h do
      local half = math.floor(1 + (dy / h) * 8)
      for dx = -half, half do
        G.px_wrap_x(far, sx + dx, 240 - h + dy, (dx <= -half + 1) and C[N.steel0] or C[N.abyss])
      end
    end
    G.px_wrap_x(far, sx, 240 - h - 1, C[N.sun])
    G.rect_wrap_x(far, sx - 1, 240 - h + 30, 2, 4, C[N.azure])
  end
  -- Mid: arched stone bridge with banners
  G.rect_wrap_x(mid, 0, 196, BW, 8, C[N.dusk])
  G.rect_wrap_x(mid, 0, 196, BW, 2, C[N.steel1])
  for x = 0, BW - 1, 60 do
    G.rect_wrap_x(mid, x + 4, 204, 10, 36, C[N.dusk])
    G.ellipse(mid, x + 39, 214, 22, 12, C[N.ink])
    G.rect_wrap_x(mid, x + 20, 204, 6, 14, C[N.sky1])
    G.rect_wrap_x(mid, x + 21, 205, 4, 9, C[N.gold])
  end
  ground_strip(ground, C[N.steel1], C[N.steel2], C[N.slate], C[N.dusk], C[N.ink], C[N.abyss], 24)
  for i = 0, 8 do
    G.line(ground, i * 40 + 5, 246, i * 40 + 12, 252, C[N.cyan], 1)
  end
  save_bg("bg_stormspire.aseprite", sky, far, mid, ground)
end

-- Abyssal Throne: crimson eclipse, obsidian throne spires, chains, ember-veined floor
local function build_bg_abyssal()
  local sky, far, mid, ground = G.new_img(BW, BH), G.new_img(BW, BH), G.new_img(BW, BH), G.new_img(BW, BH)
  sky_gradient(sky, C[N.ink], C[N.wine], C[N.red0])
  stars(sky, 24, 9.4, 90, C[N.orange], C[N.orchid])
  -- Eclipse: dark disc with a burning corona
  local ex, ey = 180, 66
  for dy = -30, 30 do
    for dx = -30, 30 do
      local d = math.sqrt(dx * dx + dy * dy)
      if d <= 30 and d > 17 then
        local fall = 1.0 - (d - 17) / 13
        if fall * 0.7 > (G.BAYER4[((ey + dy) % 4) + 1][((ex + dx) % 4) + 1] + 0.5) / 16 then
          G.px_wrap_x(sky, ex + dx, ey + dy, (d < 21) and C[N.sun] or C[N.orange])
        end
      end
    end
  end
  G.circle(sky, ex, ey, 17, C[N.ink])
  -- Far: jagged obsidian spires flanking a throne silhouette
  mountains(far, { {40,120,30}, {100,150,26}, {260,150,26}, {320,120,30} }, 236, C[N.ink], C[N.abyss], nil, 0)
  G.rect_wrap_x(far, 160, 120, 40, 120, C[N.ink])
  G.poly(far, {{156,124},{180,78},{204,124}}, C[N.ink])
  for i = -2, 2 do
    G.poly(far, {{180+i*9-3,124},{180+i*9,104-(2-math.abs(i))*6},{180+i*9+3,124}}, C[N.abyss])
  end
  G.rect_wrap_x(far, 176, 150, 8, 20, C[N.red1])
  -- Mid: hanging chains and brazier pillars
  for i = 0, 5 do
    local x = i * 60 + 22
    for y = 0, 150, 4 do
      G.rect_wrap_x(mid, x, y, 2, 3, C[N.steel0])
    end
    G.rect_wrap_x(mid, x - 6, 206, 14, 34, C[N.abyss])
    G.rect_wrap_x(mid, x - 8, 202, 18, 5, C[N.dusk])
    G.ellipse(mid, x + 1, 198, 5, 5, C[N.orange])
    G.ellipse(mid, x + 1, 197, 3, 3, C[N.sun])
  end
  ground_strip(ground, C[N.dusk], C[N.wine], C[N.abyss], C[N.ink], C[N.red0], C[N.ink], 18)
  for i = 0, 14 do
    local x = i * 24 + 3
    G.line(ground, x, 248, x + 6, 255, C[N.orange], 1)
    G.px_wrap_x(ground, x + 6, 255, C[N.sun])
  end
  save_bg("bg_abyssal.aseprite", sky, far, mid, ground)
end

build_bg_frostfang()
build_bg_sunken()
build_bg_stormspire()
build_bg_abyssal()
