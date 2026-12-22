-- Generates CC0 1.0 original mobs (48x40) and creature bosses (80x80), v0.3.2.
-- Every creature has its own body plan so it reads as its name at 1x, and each
-- limb is outlined separately so arms, legs and weapons never merge.
-- Mobs: feet on row 35. Bosses: feet on row 73. Everything faces left.

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N
local OUT_DIR = app.fs.joinPath(root_dir, "art_source/characters")
G.ensure_dir(OUT_DIR)

-- =========================================================================
-- Helpers
-- =========================================================================

-- Draw a shape with its own 1px ink outline, so it separates from what is behind it.
local function part(dst, fn)
  local t = G.new_img(dst.width, dst.height)
  fn(t)
  G.blit(dst, G.outline(t), 0, 0)
end

local function limb(dst, pts, w, dark, lit)
  part(dst, function(t)
    for i = 1, #pts - 1 do
      G.line(t, pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], C[dark], w)
    end
    if lit then
      for i = 1, #pts - 1 do
        G.line(t, pts[i][1] - 1, pts[i][2], pts[i + 1][1] - 1, pts[i + 1][2], C[lit], math.max(1, w - 2))
      end
    end
  end)
end

-- Local weapon space: u runs along the shaft, v across it. Angle in degrees, 180 = left.
local function xf(hx, hy, deg)
  local a = math.rad(deg)
  local c, s = math.cos(a), math.sin(a)
  return function(u, v) return { hx + u * c - v * s, hy + u * s + v * c } end
end

local function seg(img, a, b, col, w) G.line(img, a[1], a[2], b[1], b[2], col, w or 1) end

-- Rotate `src`, then rest its lowest pixel on the ground and centre it, so a
-- fallen body is never cut off by the frame edge.
local function topple(src, deg, ground)
  local w, h = src.width, src.height
  local big, cw, ch = {}, w * 2, h * 2
  local a = math.rad(deg)
  local c, s = math.cos(a), math.sin(a)
  local x0, x1, y1 = cw, 0, 0
  for y = 0, ch - 1 do
    for x = 0, cw - 1 do
      local dx, dy = x - w, y - h
      local sx = math.floor(w / 2 + dx * c + dy * s + 0.5)
      local sy = math.floor(h / 2 - dx * s + dy * c + 0.5)
      if G.get_a(src, sx, sy) > 0 then
        big[#big + 1] = { x, y, src:getPixel(sx, sy) }
        x0, x1, y1 = math.min(x0, x), math.max(x1, x), math.max(y1, y)
      end
    end
  end
  local out = G.new_img(w, h)
  local ox, oy = math.floor(w / 2 - (x0 + x1) / 2 + 0.5), ground - y1
  for _, q in ipairs(big) do G.px(out, q[1] + ox, q[2] + oy, q[3]) end
  return out
end

local MOB_POSES = {
  { bob = 0, st = 0 }, { bob = 1, st = 0 },
  { bob = 0, st = 4 }, { bob = -1, st = 1 }, { bob = 0, st = -4 }, { bob = -1, st = -1 },
  { bob = 0, st = 1, atk = 1, dx = 3 }, { bob = 1, st = 4, atk = 2, dx = -2 }, { bob = 0, st = 2, atk = 3, dx = 0 },
  { fall = 1 }, { fall = 2 }, { fall = 3 },
}
local FALL_DEG = { 35, 82, 90 }
local FLIP_DEG = { 25, 160, 180 } -- four- and many-legged bodies end up belly-up

local function save_mob(name, draw, opts)
  opts = opts or {}
  local W, H = 48, 40
  local spr = G.new_sprite(W, H, #MOB_POSES, { "body" })
  for i, p in ipairs(MOB_POSES) do
    local img = G.new_img(W, H)
    local pose = { i = i, bob = p.bob or 0, st = p.st or 0, atk = p.atk or 0, dx = math.floor((p.dx or 0) * (opts.dx or 1)),
                   fall = p.fall or 0 }
    draw(img, pose)
    if pose.fall > 0 and not opts.own_death then
      img = topple(img, (opts.flip and FLIP_DEG or FALL_DEG)[pose.fall], 35)
    end
    G.set_cel(spr, 1, i, G.outline(img))
  end
  G.add_tag(spr, "idle", 1, 2, 5)
  G.add_tag(spr, "move", 3, 6, 8)
  G.add_tag(spr, "attack", 7, 9, 10)
  G.add_tag(spr, "dead", 10, 12, 10)
  spr:saveAs(app.fs.joinPath(OUT_DIR, name .. ".aseprite")); spr:close()
  print("Generated " .. name)
end

-- Two-pixel eye with a pupil looking left at the hero; a flat line when dead.
local function eye(img, x, y, white, p, w, h)
  w, h = w or 3, h or 4
  if p.fall > 0 then
    G.rect(img, x, y + math.floor(h / 2), w, 1, C[N.ink])
  else
    G.rect(img, x, y, w, h, C[white])
    G.rect(img, x, y + 1, math.max(1, w - 1), h - 2, C[N.ink])
  end
end

-- =========================================================================
-- Meadow Slime: one clean drop with big eyes and a leaf sprout
-- =========================================================================
local BLOB = {
  { 12, 9.5, 0 }, { 13, 8.5, 0 }, { 13, 8, 0 }, { 10, 12, -3 }, { 10.5, 11, -5 }, { 13.5, 7.5, 0 },
  { 14, 7, 0 }, { 11, 11, -4 }, { 13, 8.5, 0 }, { 14, 6, 0 }, { 16, 3.5, 0 }, { 17, 2, 0 },
}

local function dome(img, cx, base, rx, ry, col)
  for y = math.floor(base - 2 * ry), base do
    local ny = (y - (base - ry * 0.8)) / (ry * 1.2)
    if ny > 0 then ny = ny * 0.45 end
    if math.abs(ny) <= 1 then
      local hw = rx * math.sqrt(1 - ny * ny)
      G.rect(img, math.floor(cx - hw + 0.5), y, math.floor(2 * hw + 0.5), 1, C[col])
    end
  end
end

save_mob("slime", function(img, p)
  local b = BLOB[p.i]
  local rx, ry, base = b[1], b[2], 35 + b[3]
  local cx = 24 + p.dx * 1.5
  dome(img, cx, base, rx, ry, N.moss)
  dome(img, cx, base - 2, rx - 1, ry - 1, N.leaf)
  dome(img, cx - 1, base - ry * 0.55, rx * 0.72, ry * 0.62, N.sprout)
  local top = math.floor(base - 2 * ry + 0.5)
  if p.fall < 2 then
    -- Leaf sprout
    part(img, function(t)
      G.line(t, cx, top, cx, top - 2, C[N.leaf], 1)
      G.poly(t, { { cx, top - 2 }, { cx + 5, top - 6 }, { cx + 7, top - 3 }, { cx + 3, top - 1 } }, C[N.sprout])
      G.poly(t, { { cx, top - 2 }, { cx - 5, top - 5 }, { cx - 5, top - 2 }, { cx - 1, top - 1 } }, C[N.leaf])
    end)
    local ey = math.floor(base - ry * 0.95)
    eye(img, math.floor(cx - 8), ey, N.white, p, 3, 5)
    eye(img, math.floor(cx), ey, N.white, p, 3, 5)
    if p.atk == 2 then
      G.rect(img, cx - 5, ey + 5, 4, 3, C[N.ink])
      G.rect(img, cx - 4, ey + 7, 2, 1, C[N.red1])
    else
      G.rect(img, cx - 5, ey + 5, 4, 1, C[N.ink])
    end
    G.rect(img, cx + rx * 0.45, base - ry * 1.4, 2, 2, C[N.white])
  end
end, { own_death = true })

-- =========================================================================
-- Moss Goblin: huge ears, long nose, dagger
-- =========================================================================
save_mob("goblin", function(img, p)
  local cx, b = 25 + p.dx, p.bob
  -- Back arm, legs
  limb(img, { { cx + 4, 25 + b }, { cx + 7, 29 + b } }, 3, N.moss)
  limb(img, { { cx + 2, 29 + b }, { cx + 3 - p.st, 33 } }, 3, N.moss)
  limb(img, { { cx - 2, 29 + b }, { cx - 3 + p.st, 33 } }, 3, N.leaf)
  part(img, function(t) G.rect(t, cx + 0 - p.st, 33, 6, 3, C[N.bark]) end)
  part(img, function(t) G.rect(t, cx - 6 + p.st, 33, 6, 3, C[N.wood]) end)
  -- Leather tunic and belt
  part(img, function(t)
    G.poly(t, { { cx - 4, 21 + b }, { cx + 5, 21 + b }, { cx + 6, 31 + b }, { cx - 5, 31 + b } }, C[N.wood])
    G.poly(t, { { cx - 4, 21 + b }, { cx + 1, 21 + b }, { cx, 31 + b }, { cx - 5, 31 + b } }, C[N.leather])
    G.rect(t, cx - 5, 27 + b, 11, 1, C[N.bark])
    G.rect(t, cx - 3, 27 + b, 2, 1, C[N.gold])
  end)
  -- Ears, then head
  part(img, function(t)
    G.poly(t, { { cx + 3, 13 + b }, { cx + 16, 7 + b }, { cx + 5, 19 + b } }, C[N.leaf])
    G.poly(t, { { cx + 5, 14 + b }, { cx + 13, 9 + b }, { cx + 6, 17 + b } }, C[N.skin0])
  end)
  part(img, function(t)
    G.poly(t, { { cx - 5, 12 + b }, { cx - 13, 6 + b }, { cx - 7, 17 + b } }, C[N.moss])
  end)
  part(img, function(t)
    G.ellipse(t, cx - 1, 15 + b, 7.5, 6.5, C[N.leaf])
    G.ellipse(t, cx - 2, 14 + b, 5.8, 4.5, C[N.sprout])
    G.poly(t, { { cx - 7, 15 + b }, { cx - 13, 18 + b }, { cx - 12, 20 + b }, { cx - 5, 19 + b } }, C[N.sprout])
    G.rect(t, cx - 7, 9 + b, 13, 3, C[N.red0])
    G.rect(t, cx - 6, 9 + b, 10, 1, C[N.red1])
  end)
  eye(img, cx - 6, 13 + b, N.sun, p, 3, 3)
  eye(img, cx - 1, 13 + b, N.sun, p, 3, 3)
  G.line(img, cx - 5, 20 + b, cx + 2, 19 + b, C[N.ink], 1)
  G.px(img, cx - 2, 20 + b, C[N.white])
  -- Dagger arm
  local hx, hy, deg = cx - 9, 27 + b, 235
  if p.atk == 1 then hx, hy, deg = cx - 12, 23 + b, 262 end
  if p.atk == 2 then hx, hy, deg = cx - 12, 25 + b, 180 end
  local q = xf(hx, hy, deg)
  part(img, function(t)
    G.poly(t, { q(2, -2), q(9, -1.5), q(12, 0), q(9, 1.5), q(2, 2) }, C[N.steel2])
    seg(t, q(2, 0), q(10, 0), C[N.white])
    seg(t, q(1, -3), q(1, 3), C[N.bronze], 2)
  end)
  limb(img, { { cx - 4, 23 + b }, { hx, hy } }, 3, N.leaf, N.sprout)
end)

-- =========================================================================
-- Gloom Imp: bat wings, curved horns, spade tail, claws
-- =========================================================================
save_mob("gloom_imp", function(img, p)
  local cx, b = 23 + p.dx, p.bob
  local flap = (p.i % 2 == 0) and 3 or 0
  -- Wings
  for _, s in ipairs({ 1, -1 }) do
    if s == 1 or p.atk == 0 then
      local wx = cx + 2 * s
      part(img, function(t)
        G.poly(t, { { wx, 21 + b }, { wx + s * 9, 9 + b + flap }, { wx + s * 18, 12 + b + flap },
          { wx + s * 17, 23 + b }, { wx + s * 13, 20 + b }, { wx + s * 10, 26 + b }, { wx + s * 6, 22 + b },
          { wx + s * 3, 27 + b } }, C[s == 1 and N.violet0 or N.dusk])
        G.line(t, wx, 21 + b, wx + s * 9, 10 + b + flap, C[N.violet1], 1)
        G.line(t, wx + s * 9, 10 + b + flap, wx + s * 13, 19 + b, C[N.dusk], 1)
        G.line(t, wx + s * 9, 10 + b + flap, wx + s * 17, 13 + b + flap, C[N.violet1], 1)
      end)
    end
  end
  -- Tail with a spade tip
  part(img, function(t)
    G.line(t, cx + 3, 29 + b, cx + 11, 31 + b, C[N.violet1], 1.6)
    G.line(t, cx + 11, 31 + b, cx + 14, 28 + b, C[N.violet1], 1.6)
    G.poly(t, { { cx + 12, 28 + b }, { cx + 16, 22 + b }, { cx + 18, 29 + b } }, C[N.orchid])
  end)
  limb(img, { { cx + 2, 28 + b }, { cx + 4 - p.st, 34 } }, 3, N.violet0)
  limb(img, { { cx - 2, 28 + b }, { cx - 3 + p.st, 34 } }, 3, N.violet1)
  part(img, function(t)
    G.ellipse(t, cx, 25 + b, 5, 5.5, C[N.violet0])
    G.ellipse(t, cx - 1, 24 + b, 4, 4.5, C[N.violet1])
    G.ellipse(t, cx - 2, 26 + b, 2.2, 2.6, C[N.orchid])
  end)
  -- Horns curve up and in like a ram's, not like rabbit ears
  for _, s in ipairs({ -1, 1 }) do
    part(img, function(t)
      G.line(t, cx - 1 + s * 5, 12 + b, cx - 1 + s * 9, 9 + b, C[N.steel2], 3)
      G.line(t, cx - 1 + s * 9, 9 + b, cx - 1 + s * 9, 5 + b, C[N.silver], 2)
      G.px(t, cx - 1 + s * 8, 4 + b, C[N.white])
    end)
  end
  part(img, function(t)
    G.ellipse(t, cx - 1, 15 + b, 7, 6, C[N.violet1])
    G.ellipse(t, cx - 2, 14 + b, 5.5, 4.5, C[N.orchid])
    G.poly(t, { { cx - 4, 19 + b }, { cx + 2, 19 + b }, { cx - 2, 23 + b } }, C[N.violet1])
  end)
  if p.fall == 0 then
    G.line(img, cx - 7, 13 + b, cx - 4, 15 + b, C[N.ink], 1)
    G.line(img, cx + 3, 13 + b, cx, 15 + b, C[N.ink], 1)
    G.rect(img, cx - 6, 15 + b, 3, 2, C[N.sun])
    G.rect(img, cx, 15 + b, 3, 2, C[N.sun])
  else
    eye(img, cx - 6, 14 + b, N.sun, p); eye(img, cx, 14 + b, N.sun, p)
  end
  G.rect(img, cx - 5, 18 + b, 6, 1, C[N.ink])
  G.px(img, cx - 4, 19 + b, C[N.white]); G.px(img, cx - 1, 19 + b, C[N.white])
  -- Clawed arm
  local hx, hy = cx - 9, 27 + b
  if p.atk == 1 then hx, hy = cx - 9, 15 + b end
  if p.atk == 2 then hx, hy = cx - 14, 24 + b end
  limb(img, { { cx - 4, 22 + b }, { hx, hy } }, 3, N.violet1, N.orchid)
  for k = -1, 1 do G.line(img, hx - 1, hy + k * 2, hx - 5, hy + k * 2 + 1, C[N.white], 1) end
end)

-- =========================================================================
-- Dusk Bat: broad scalloped wings joined to a furry body
-- =========================================================================
save_mob("dusk_bat", function(img, p)
  local FLAP = { -9, 5, -10, -2, 8, -2, -12, 7, 0, -8, -2, 4 }
  local cx, cy = 24 + p.dx, 19 + p.bob * 2
  if p.atk == 2 then cy = cy + 4 end
  if p.fall > 0 then cy = ({ 24, 29, 32 })[p.fall] end
  local tip = cy + FLAP[p.i]
  for _, s in ipairs({ 1, -1 }) do
    part(img, function(t)
      local col, rib = s == 1 and N.dusk or N.slate, s == 1 and N.slate or N.steel0
      G.poly(t, { { cx + s * 3, cy - 3 }, { cx + s * 11, tip - 3 }, { cx + s * 22, tip + 1 },
        { cx + s * 20, tip + 9 }, { cx + s * 16, tip + 5 }, { cx + s * 13, tip + 10 },
        { cx + s * 9, (tip + cy) / 2 + 6 }, { cx + s * 6, cy + 7 }, { cx + s * 2, cy + 4 } }, C[col])
      G.line(t, cx + s * 3, cy - 2, cx + s * 11, tip - 2, C[N.violet1], 1.6)
      G.line(t, cx + s * 11, tip - 2, cx + s * 22, tip + 1, C[N.violet1], 1)
      G.line(t, cx + s * 11, tip - 1, cx + s * 13, tip + 8, C[rib], 1)
      G.line(t, cx + s * 11, tip - 1, cx + s * 19, tip + 6, C[rib], 1)
    end)
  end
  part(img, function(t)
    G.line(t, cx - 2, cy + 6, cx - 3, cy + 9, C[N.steel0], 1)
    G.line(t, cx + 2, cy + 6, cx + 3, cy + 9, C[N.steel0], 1)
    G.poly(t, { { cx - 6, cy - 3 }, { cx - 7, cy - 12 }, { cx - 1, cy - 5 } }, C[N.violet1])
    G.poly(t, { { cx + 5, cy - 3 }, { cx + 6, cy - 12 }, { cx, cy - 5 } }, C[N.violet0])
    G.poly(t, { { cx - 5, cy - 4 }, { cx - 6, cy - 9 }, { cx - 3, cy - 5 } }, C[N.orchid])
    G.ellipse(t, cx, cy, 6.5, 7, C[N.violet0])
    G.ellipse(t, cx - 1, cy - 1, 5.2, 5.2, C[N.violet1])
  end)
  eye(img, cx - 5, cy - 3, N.sun, p, 3, 3)
  eye(img, cx, cy - 3, N.sun, p, 3, 3)
  G.rect(img, cx - 4, cy + 1, 6, p.atk == 2 and 3 or 1, C[N.ink])
  G.rect(img, cx - 4, cy + 2, 1, 2, C[N.white]); G.rect(img, cx + 1, cy + 2, 1, 2, C[N.white])
end, { own_death = true, dx = 0.4 })

-- =========================================================================
-- Frost Jelly: a floating jellyfish of ice with a crystal cap and tentacles
-- =========================================================================
save_mob("frost_jelly", function(img, p)
  local LIFT = { 0, 1, 0, -2, -3, -1, 1, 3, 1, 5, 11, 14 }
  local RX = { 11, 12, 12, 10, 10, 11, 12.5, 11, 12, 12, 13, 14 }
  local cx, cy, rx = 24 + p.dx * 1.5, 16 + LIFT[p.i], RX[p.i]
  local ry = p.fall > 1 and 5 or 9
  for k = -2, 2 do
    local x0 = cx + k * 4
    local sway = math.sin(p.i * 1.6 + k) * 2 + (p.atk == 2 and -5 or 0)
    local len = p.fall > 1 and 3 or 13 - math.abs(k) * 2
    part(img, function(t)
      G.line(t, x0, cy + 3, x0 + sway, cy + 3 + len * 0.5, C[k % 2 == 0 and N.cyan or N.azure], 2)
      G.line(t, x0 + sway, cy + 3 + len * 0.5, x0 - sway * 0.4, cy + 3 + len, C[k % 2 == 0 and N.silver or N.cyan], 1)
    end)
  end
  -- Ice crystal cap
  part(img, function(t)
    G.poly(t, { { cx - 7, cy - ry + 3 }, { cx - 8, cy - ry - 3 }, { cx - 3, cy - ry + 1 } }, C[N.cyan])
    G.poly(t, { { cx - 3, cy - ry + 1 }, { cx, cy - ry - 6 }, { cx + 3, cy - ry + 1 } }, C[N.white])
    G.poly(t, { { cx + 3, cy - ry + 1 }, { cx + 8, cy - ry - 3 }, { cx + 7, cy - ry + 3 } }, C[N.cyan])
  end)
  part(img, function(t)
    for y = -ry, 4 do
      local hw = y <= 0 and rx * math.sqrt(1 - (y / ry) ^ 2) or rx
      G.rect(t, math.floor(cx - hw + 0.5), math.floor(cy + y), math.floor(2 * hw), 1, C[N.azure])
    end
    G.ellipse(t, cx - 1, cy - 1, rx * 0.8, ry * 0.72, C[N.cyan])
    G.ellipse(t, cx - 3, cy - ry * 0.45, rx * 0.4, ry * 0.25, C[N.silver])
    -- Scalloped rim
    G.rect(t, cx - rx, cy + 3, rx * 2, 1, C[N.silver])
    for k = -2, 2 do G.rect(t, cx + k * 5 - 1, cy + 4, 3, 1, C[N.sky1]) end
  end)
  eye(img, cx - 7, cy - 2, N.white, p, 3, 4)
  eye(img, cx, cy - 2, N.white, p, 3, 4)
end, { own_death = true })

-- =========================================================================
-- Beasts: a shared four-legged gait; the wolf and the hound differ in build
-- =========================================================================
local function draw_beast(img, p, c)
  local dx, b = p.dx, p.bob
  local st = p.st
  local reach = p.atk == 2 and -4 or 0
  local hb = b + (p.atk == 1 and -2 or (p.atk == 2 and 3 or 0)) -- head height
  local function X(x) return x + dx end
  -- Tail
  c.tail(img, X, b)
  -- Far legs
  limb(img, { { X(21), 25 + b }, { X(22 - st + reach), 34 } }, 3, c.dark)
  limb(img, { { X(32), 25 + b }, { X(36 + st * 0.5), 29 }, { X(34 + st), 34 } }, 3, c.dark)
  -- Body: deep chest, tucked waist
  part(img, function(t)
    G.poly(t, { { X(12), 15 + b }, { X(20), 15 + b }, { X(35), 17 + b }, { X(38), 21 + b }, { X(36), 27 + b },
      { X(30), 25 + b }, { X(24), 28 + b }, { X(16), 28 + b }, { X(12), 23 + b } }, C[c.main])
    G.poly(t, { { X(13), 16 + b }, { X(20), 16 + b }, { X(34), 18 + b }, { X(35), 20 + b }, { X(24), 21 + b },
      { X(14), 22 + b } }, C[c.lit])
  end)
  -- Near legs with paws
  limb(img, { { X(17), 25 + b }, { X(16 + st + reach), 34 } }, 3.4, c.main, c.lit)
  limb(img, { { X(34), 23 + b }, { X(38 - st * 0.5), 29 }, { X(35 - st), 34 } }, 3.4, c.main, c.lit)
  c.mane(img, X, hb)
  -- Head: wedge muzzle, upright ears
  part(img, function(t)
    G.poly(t, { { X(13), 11 + hb }, { X(16), 3 + hb }, { X(19), 11 + hb } }, C[c.dark])
  end)
  part(img, function(t)
    if p.atk == 2 then -- open jaw
      G.poly(t, { { X(12), 18 + hb }, { X(3), 21 + hb }, { X(4), 23 + hb }, { X(14), 21 + hb } }, C[c.main])
    end
    G.poly(t, { { X(8), 10 + hb }, { X(16), 9 + hb }, { X(19), 14 + hb }, { X(17), 20 + hb }, { X(10), 20 + hb },
      { X(1), 18 + hb }, { X(1), 15 + hb } }, C[c.main])
    G.poly(t, { { X(8), 11 + hb }, { X(15), 10 + hb }, { X(17), 13 + hb }, { X(8), 15 + hb }, { X(2), 16 + hb } }, C[c.lit])
    G.poly(t, { { X(9), 11 + hb }, { X(10), 2 + hb }, { X(14), 10 + hb } }, C[c.main])
    G.line(t, X(11), 5 + hb, X(11), 9 + hb, C[c.inner], 1)
  end)
  G.rect(img, X(1), 15 + hb, 2, 2, C[N.ink])
  G.line(img, X(3), 19 + hb, X(9), 18 + hb, C[N.ink], 1)
  G.px(img, X(4), 20 + hb, C[N.white]); G.px(img, X(7), 19 + hb, C[N.white])
  if p.fall > 0 then
    G.rect(img, X(8), 14 + hb, 3, 1, C[N.ink])
  else
    G.rect(img, X(8), 12 + hb, 4, 1, C[N.ink])
    G.rect(img, X(8), 13 + hb, 3, 2, C[c.eye]); G.px(img, X(8), 14 + hb, C[N.ink])
  end
end

save_mob("rime_wolf", function(img, p)
  draw_beast(img, p, {
    dark = N.steel0, main = N.steel2, lit = N.silver, inner = N.steel0, eye = N.cyan,
    tail = function(im, X, b) -- thick brush tail
      part(im, function(t)
        G.poly(t, { { X(35), 18 + b }, { X(40), 11 + b }, { X(46), 9 + b }, { X(47), 14 + b }, { X(43), 21 + b },
          { X(36), 23 + b } }, C[N.steel1])
        G.poly(t, { { X(36), 19 + b }, { X(41), 12 + b }, { X(45), 11 + b }, { X(41), 18 + b } }, C[N.steel2])
        G.poly(t, { { X(43), 10 + b }, { X(47), 8 + b }, { X(47), 13 + b } }, C[N.white])
      end)
    end,
    mane = function(im, X, b) -- shaggy frosted ruff
      part(im, function(t)
        G.poly(t, { { X(12), 9 + b }, { X(19), 8 + b }, { X(24), 12 + b }, { X(22), 15 + b }, { X(25), 18 + b },
          { X(21), 20 + b }, { X(22), 25 + b }, { X(17), 23 + b }, { X(14), 27 + b }, { X(11), 21 + b } }, C[N.silver])
        G.line(t, X(20), 11 + b, X(21), 17 + b, C[N.cyan], 1)
        G.line(t, X(18), 18 + b, X(18), 22 + b, C[N.steel2], 1)
      end)
    end,
  })
end, { flip = true, dx = 0.4 })

save_mob("abyss_hound", function(img, p)
  local f = (p.i % 2 == 0) and 1 or 0
  local cold = p.fall > 1
  draw_beast(img, p, {
    dark = N.abyss, main = N.wine, lit = N.red0, inner = N.orange, eye = N.sun,
    tail = function(im, X, b) -- whip tail tipped with fire
      part(im, function(t)
        G.line(t, X(36), 20 + b, X(42), 17 + b, C[N.wine], 2)
        G.line(t, X(42), 17 + b, X(44), 11 + b, C[N.wine], 2)
      end)
      if not cold then
        part(im, function(t)
          G.poly(t, { { X(41), 12 + b }, { X(42), 6 + b - f }, { X(44), 8 + b }, { X(46), 4 + b + f }, { X(47), 12 + b } }, C[N.orange])
          G.rect(t, X(43), 9 + b, 2, 3, C[N.sun])
        end)
      end
    end,
    mane = function(im, X, b) -- fire running from the neck down the spine
      if cold then return end
      part(im, function(t)
        G.poly(t, { { X(15), 14 + b }, { X(18), 5 + b - f }, { X(20), 9 + b }, { X(23), 4 + b + f }, { X(24), 10 + b },
          { X(28), 7 + b - f }, { X(28), 13 + b }, { X(33), 11 + b + f }, { X(33), 18 }, { X(16), 19 + b } }, C[N.red1])
        G.poly(t, { { X(17), 15 + b }, { X(19), 9 + b - f }, { X(21), 13 + b }, { X(23), 8 + b + f }, { X(24), 13 + b },
          { X(27), 11 + b }, { X(28), 16 + b }, { X(17), 18 + b } }, C[N.orange])
        G.poly(t, { { X(18), 16 + b }, { X(20), 13 + b }, { X(23), 12 + b }, { X(25), 16 + b } }, C[N.sun])
      end)
    end,
  })
  if not cold then -- ember cracks along the ribs
    local x, y = p.dx, p.bob
    G.line(img, 25 + x, 20 + y, 24 + x, 24 + y, C[N.orange], 1)
    G.line(img, 29 + x, 20 + y, 28 + x, 23 + y, C[N.orange], 1)
  end
end, { flip = true, dx = 0.4 })

-- =========================================================================
-- Tide Crab: wide shell seen from the front, both pincers up, eyes on stalks
-- =========================================================================
save_mob("tide_crab", function(img, p)
  local cx, cy = 24 + p.dx, 25 + p.bob
  for _, s in ipairs({ -1, 1 }) do
    for k = 0, 2 do
      local kx = cx + s * (8 + k * 3)
      local step = ((p.i + k) % 2 == 0) and 1 or 0
      limb(img, { { cx + s * (6 + k * 2), cy + 3 }, { kx + s * 2, cy + 4 + k - 1 }, { kx + s * (3 - k), 35 - step } }, 2, N.red0)
    end
  end
  -- Pincers: arm, then a round claw with an open notch
  local function claw(s, hx, hy, r)
    limb(img, { { cx + s * 9, cy }, { cx + s * 14, cy - 3 }, { hx, hy + 3 } }, 3, N.red0, N.red1)
    part(img, function(t)
      G.ellipse(t, hx, hy, r, r + 0.8, C[N.red1])
      G.ellipse(t, hx - 1, hy - 1, r - 1.8, r - 1.5, C[N.orange])
      -- Notch pointing up
      for d = 0, r do
        local half = math.floor(d * 0.45)
        G.rect(t, math.floor(hx - half), math.floor(hy - 1 - d), half * 2 + 1, 1, G.TRANSPARENT)
      end
    end)
  end
  if p.atk == 1 then claw(1, cx + 17, cy - 13, 4.5); claw(-1, cx - 15, cy - 16, 5.5)
  elseif p.atk == 2 then claw(1, cx + 17, cy - 9, 4.5); claw(-1, cx - 16, cy - 4, 5.5)
  else claw(1, cx + 17, cy - 10 - p.bob, 4.5); claw(-1, cx - 17, cy - 11 + p.bob, 5.5) end
  for _, s in ipairs({ -1, 1 }) do
    part(img, function(t)
      G.line(t, cx + s * 3, cy - 5, cx + s * 4, cy - 10, C[N.red0], 2)
      G.rect(t, cx + s * 4 - 1, cy - 13, 4, 4, C[N.white])
    end)
    if p.fall == 0 then G.rect(img, cx + s * 4 - 1, cy - 12, 2, 2, C[N.ink])
    else G.rect(img, cx + s * 4 - 1, cy - 11, 4, 1, C[N.ink]) end
  end
  part(img, function(t)
    G.ellipse(t, cx, cy, 13, 7.5, C[N.red0])
    G.ellipse(t, cx - 1, cy - 1.5, 11.5, 5.5, C[N.red1])
    G.ellipse(t, cx - 3, cy - 3.5, 6, 2, C[N.orange])
    G.rect(t, cx - 8, cy + 4, 16, 3, C[N.skin1])
    G.circle(t, cx + 7, cy - 2, 1.5, C[N.silver])
    G.px(t, cx + 3, cy, C[N.wine]); G.px(t, cx - 8, cy, C[N.wine])
  end)
  G.rect(img, cx - 4, cy + 3, 7, 1, C[N.ink])
end, { flip = true, dx = 0.4 })

-- =========================================================================
-- Drowned Raider: waterlogged corsair with a hat, seaweed and a cutlass
-- =========================================================================
save_mob("drowned_raider", function(img, p)
  local cx, b = 25 + p.dx, p.bob
  limb(img, { { cx + 5, 21 + b }, { cx + 8, 28 + b } }, 3, N.sky0)
  limb(img, { { cx + 2, 28 + b }, { cx + 3 - p.st, 33 } }, 3.4, N.sky0)
  limb(img, { { cx - 2, 28 + b }, { cx - 3 + p.st, 33 } }, 3.4, N.sky1)
  part(img, function(t) G.rect(t, cx - p.st, 33, 6, 3, C[N.bark]) end)
  part(img, function(t) G.rect(t, cx - 7 + p.st, 33, 6, 3, C[N.wood]) end)
  -- Long coat with a ragged hem
  part(img, function(t)
    G.poly(t, { { cx - 5, 18 + b }, { cx + 6, 18 + b }, { cx + 9, 32 + b }, { cx + 6, 29 + b }, { cx + 3, 32 + b },
      { cx, 29 + b }, { cx - 4, 31 + b }, { cx - 6, 28 + b } }, C[N.sky1])
    G.poly(t, { { cx - 5, 18 + b }, { cx, 18 + b }, { cx - 1, 28 + b }, { cx - 6, 28 + b } }, C[N.azure])
    G.rect(t, cx - 6, 25 + b, 13, 2, C[N.bark]); G.rect(t, cx - 4, 25 + b, 3, 2, C[N.gold])
    G.px(t, cx - 2, 20 + b, C[N.gold]); G.px(t, cx - 2, 23 + b, C[N.gold])
    -- Seaweed over the shoulder
    G.line(t, cx + 5, 18 + b, cx + 3, 23 + b, C[N.leaf], 2)
    G.line(t, cx + 3, 23 + b, cx + 5, 29 + b, C[N.moss], 1)
  end)
  -- Gaunt pale face
  part(img, function(t)
    G.ellipse(t, cx - 1, 13 + b, 6, 5.5, C[N.cyan])
    G.ellipse(t, cx - 2, 12 + b, 4.5, 4, C[N.silver])
    G.rect(t, cx - 5, 17 + b, 7, 2, C[N.cyan])
  end)
  if p.fall == 0 then
    G.rect(img, cx - 6, 12 + b, 3, 3, C[N.ink]); G.px(img, cx - 6, 13 + b, C[N.sprout])
    G.rect(img, cx - 1, 12 + b, 3, 3, C[N.ink]); G.px(img, cx - 1, 13 + b, C[N.sprout])
  else
    G.rect(img, cx - 6, 13 + b, 3, 1, C[N.ink]); G.rect(img, cx - 1, 13 + b, 3, 1, C[N.ink])
  end
  for k = 0, 2 do G.rect(img, cx - 5 + k * 2, 17 + b, 1, 2, C[N.ink]) end
  -- Broad captain's hat with a coin badge
  part(img, function(t)
    G.poly(t, { { cx - 12, 8 + b }, { cx - 6, 3 + b }, { cx, 1 + b }, { cx + 6, 3 + b }, { cx + 11, 7 + b },
      { cx + 7, 10 + b }, { cx - 8, 10 + b } }, C[N.dusk])
    G.line(t, cx - 11, 8 + b, cx - 6, 4 + b, C[N.gold], 1)
    G.line(t, cx + 6, 4 + b, cx + 10, 7 + b, C[N.gold], 1)
    G.rect(t, cx - 2, 5 + b, 3, 3, C[N.sun])
  end)
  -- Cutlass: broad blade that curves up at the tip
  local hx, hy, deg = cx - 9, 26 + b, 240
  if p.atk == 1 then hx, hy, deg = cx - 11, 20 + b, 262 end
  if p.atk == 2 then hx, hy, deg = cx - 10, 24 + b, 178 end
  local q = xf(hx, hy, deg)
  part(img, function(t)
    G.poly(t, { q(2, -1), q(8, -2), q(14, 2), q(12, 3), q(8, 2.5), q(2, 2) }, C[N.steel2])
    seg(t, q(3, 0), q(9, 0), C[N.white])
    seg(t, q(1, -3), q(1, 3), C[N.gold], 2)
  end)
  limb(img, { { cx - 4, 20 + b }, { hx, hy } }, 3.4, N.sky1, N.azure)
  G.rect(img, hx - 1, hy - 1, 2, 2, C[N.cyan])
end)

-- =========================================================================
-- Volt Wisp: a living flame of lightning with a face and orbiting sparks
-- =========================================================================
save_mob("volt_wisp", function(img, p)
  local BOB = { 0, 2, 0, -1, -2, -1, -2, 2, 0, 0, 0, 0 }
  local cx, cy = 24 + p.dx * 1.5, 21 + BOB[p.i]
  local s = ({ [0] = 1, 0.8, 0.5, 0.25 })[p.fall]
  local w = (p.i % 2 == 0) and 2 or -2
  part(img, function(t)
    local function flame(k, col, up)
      G.poly(t, { { cx - 10 * k, cy + 2 * k }, { cx - 9 * k, cy - 5 * k }, { cx - 6 * k + w * k, cy - 11 * k * up },
        { cx - 3 * k, cy - 7 * k }, { cx + 1 * k + w * k, cy - 18 * k * up }, { cx + 4 * k, cy - 8 * k },
        { cx + 9 * k + w * k, cy - 12 * k * up }, { cx + 10 * k, cy + 1 * k }, { cx + 6 * k, cy + 8 * k },
        { cx - 5 * k, cy + 8 * k } }, C[col])
    end
    flame(s, N.azure, 1)
    flame(s * 0.8, N.cyan, 0.95)
    G.ellipse(t, cx - 1, cy + 1, 6 * s, 5 * s, C[N.white])
  end)
  if p.fall < 2 then
    G.rect(img, cx - 5, cy - 1, 2, p.fall > 0 and 1 or 4, C[N.ink])
    G.rect(img, cx + 1, cy - 1, 2, p.fall > 0 and 1 or 4, C[N.ink])
    if p.atk == 2 then G.rect(img, cx - 3, cy + 3, 3, 3, C[N.ink]) else G.rect(img, cx - 2, cy + 4, 2, 1, C[N.ink]) end
  end
  -- Lightning arcs either side
  local function bolt(x, y, d)
    part(img, function(t)
      G.line(t, x, y, x + d * 4, y - 3, C[N.sun], 1.6)
      G.line(t, x + d * 4, y - 3, x + d * 3, y + 2, C[N.sun], 1.6)
      G.line(t, x + d * 3, y + 2, x + d * 8, y - 1, C[N.gold], 1.6)
    end)
  end
  if p.fall < 3 then
    local o = (p.i % 2 == 0) and 3 or 0
    bolt(cx + 12 * s, cy - 2 + o, 1)
    bolt(cx - 12 * s, cy + 2 - o, -1)
  end
  if p.atk == 2 then bolt(cx - 14, cy + 6, -1) end
end, { own_death = true })

-- =========================================================================
-- Spire Lancer: plumed knight behind a round shield with a long lance
-- =========================================================================
save_mob("spire_lancer", function(img, p)
  local cx, b = 28 + p.dx, p.bob
  -- Lance first, so the shield and hand sit over it
  local hx, hy, deg = cx - 3, 24 + b, 196
  if p.atk == 1 then hx, hy, deg = cx + 3, 23 + b, 184 end
  if p.atk == 2 then hx, hy, deg = cx - 8, 25 + b, 180 end
  limb(img, { { cx + 2, 28 + b }, { cx + 3 - p.st, 33 } }, 3.4, N.steel0)
  limb(img, { { cx - 2, 28 + b }, { cx - 3 + p.st, 33 } }, 3.4, N.steel1, N.steel2)
  part(img, function(t) G.rect(t, cx - p.st, 33, 6, 3, C[N.steel0]) end)
  part(img, function(t) G.rect(t, cx - 7 + p.st, 33, 6, 3, C[N.steel1]) end)
  part(img, function(t)
    G.poly(t, { { cx - 6, 18 + b }, { cx + 6, 18 + b }, { cx + 5, 30 + b }, { cx - 5, 30 + b } }, C[N.steel1])
    G.poly(t, { { cx - 6, 18 + b }, { cx, 18 + b }, { cx - 1, 25 + b }, { cx - 5, 25 + b } }, C[N.steel2])
    G.rect(t, cx - 5, 25 + b, 11, 6, C[N.sky1])
    G.rect(t, cx - 5, 25 + b, 11, 1, C[N.gold])
  end)
  -- Plume
  part(img, function(t)
    G.poly(t, { { cx - 1, 6 + b }, { cx + 3, 1 + b }, { cx + 11, 3 + b }, { cx + 14, 10 + b }, { cx + 8, 8 + b },
      { cx + 3, 9 + b } }, C[N.azure])
    G.line(t, cx + 2, 5 + b, cx + 10, 5 + b, C[N.cyan], 2)
  end)
  -- Closed helm: pointed visor, gold brow
  part(img, function(t)
    G.ellipse(t, cx, 12 + b, 6.5, 6.5, C[N.steel1])
    G.ellipse(t, cx - 1, 10 + b, 5, 4, C[N.steel2])
    G.poly(t, { { cx - 6, 11 + b }, { cx - 9, 15 + b }, { cx - 4, 19 + b }, { cx + 1, 18 + b }, { cx + 1, 11 + b } }, C[N.silver])
    G.rect(t, cx - 6, 9 + b, 12, 1, C[N.gold])
  end)
  G.rect(img, cx - 7, 12 + b, 7, 2, C[N.ink])
  if p.fall == 0 then G.rect(img, cx - 6, 12 + b, 2, 1, C[N.sun]); G.rect(img, cx - 3, 12 + b, 2, 1, C[N.sun]) end
  local q = xf(hx, hy, deg)
  part(img, function(t)
    seg(t, q(-9, 0), q(14, 0), C[N.wood], 2)
    G.poly(t, { q(3, -3), q(6, -2), q(6, 2), q(3, 3) }, C[N.gold])
    G.poly(t, { q(13, -2.5), q(23, 0), q(13, 2.5) }, C[N.silver])
    seg(t, q(14, 0), q(20, 0), C[N.white])
  end)
  -- Round shield on the near side
  local sx = cx + (p.atk == 2 and 3 or 1)
  part(img, function(t)
    G.circle(t, sx, 24 + b, 5.5, C[N.sky1])
    G.circle(t, sx - 0.5, 23.5 + b, 4.2, C[N.azure])
    G.circle(t, sx, 24 + b, 1.6, C[N.gold])
  end)
end)

-- =========================================================================
-- Void Ooze: a heap of tar with a fanged maw, many eyes and grabbing tendrils
-- =========================================================================
save_mob("void_ooze", function(img, p)
  local cx, b = 25 + p.dx, p.bob
  local flat = ({ [0] = 1, 0.65, 0.32, 0.16 })[p.fall]
  local function Y(h) return 35 - (h - b) * flat end
  local sway = (p.i % 2 == 0) and 2 or -1
  if p.fall < 2 then
    -- Tendrils rising from both flanks
    local lx = p.atk == 2 and -22 or -15
    part(img, function(t)
      G.line(t, cx - 9, Y(5), cx + lx + 2, Y(p.atk == 2 and 11 or 12), C[N.violet0], 4)
      G.line(t, cx + lx + 2, Y(p.atk == 2 and 11 or 12), cx + lx + sway, Y(p.atk == 1 and 27 or (p.atk == 2 and 5 or 20)), C[N.violet1], 3)
    end)
    part(img, function(t)
      G.line(t, cx + 9, Y(5), cx + 15, Y(11), C[N.violet0], 4)
      G.line(t, cx + 15, Y(11), cx + 13 - sway, Y(20), C[N.violet1], 3)
    end)
  end
  -- Lumpy mass, wide at the base
  part(img, function(t)
    G.poly(t, { { cx - 17, 36 }, { cx - 14, Y(6) }, { cx - 10, Y(10) }, { cx - 9, Y(19) }, { cx - 4, Y(23) },
      { cx + 1, Y(21) }, { cx + 5, Y(25) }, { cx + 9, Y(20) }, { cx + 10, Y(11) }, { cx + 15, Y(6) }, { cx + 18, 36 } }, C[N.violet0])
    G.poly(t, { { cx - 11, Y(8) }, { cx - 7, Y(18) }, { cx - 3, Y(21) }, { cx + 1, Y(19) }, { cx + 4, Y(22) },
      { cx + 6, Y(17) }, { cx + 5, Y(9) } }, C[N.violet1])
    G.line(t, cx - 7, Y(16), cx - 4, Y(20), C[N.orchid], 1.6)
  end)
  if p.fall < 2 then
    -- Eyes of different sizes
    for _, e in ipairs({ { -7, 17, 4 }, { 0, 18, 3 }, { 5, 20, 2 } }) do
      if p.fall == 0 then
        G.rect(img, cx + e[1], Y(e[2]), e[3], e[3], C[N.sun])
        G.rect(img, cx + e[1], Y(e[2]) + 1, math.max(1, e[3] - 2), math.max(1, e[3] - 2), C[N.red0])
      else
        G.rect(img, cx + e[1], Y(e[2]) + 1, e[3], 1, C[N.ink])
      end
    end
    -- Maw
    local open = p.atk == 2 and 7 or 5
    if p.fall == 0 then
      G.rect(img, cx - 9, Y(11), 15, open, C[N.ink])
      G.rect(img, cx - 8, Y(11) + open - 2, 13, 1, C[N.wine])
      for k = 0, 3 do
        G.rect(img, cx - 8 + k * 4, Y(11), 2, 2, C[N.white])
        G.px(img, cx - 6 + k * 4, Y(11) + open - 1, C[N.white])
      end
    end
  end
end, { own_death = true })

-- =========================================================================
-- Bosses (80x80, 18 frames)
-- =========================================================================
local BOSS_POSES = {
  { bob = 0 }, { bob = -1 }, { bob = -2 }, { bob = -1 },
  { bob = -1, st = 5 }, { bob = 0, st = 1 }, { bob = -1, st = -5 }, { bob = 0, st = -1 },
  { bob = 0, st = 1, atk = 1, dx = 2 }, { bob = -2, st = 1, atk = 2, dx = 4 }, { bob = 3, st = 5, atk = 3, dx = -3 },
  { bob = 2, st = 5, atk = 4, dx = -3 }, { bob = 1, st = 2, atk = 5, dx = 0 },
  { fall = 1 }, { fall = 2 }, { fall = 3 }, { fall = 4 }, { fall = 5 },
}
local BOSS_FALL = { 14, 38, 66, 86, 90 }
local BOSS_FLIP = { 12, 40, 110, 165, 180 }

local function shock(img, x, col)
  part(img, function(t)
    G.ellipse(t, x, 73, 15, 3, C[col]); G.ellipse(t, x, 73, 10, 1.6, C[N.white])
    for _, d in ipairs({ -13, -6, 7, 13 }) do G.line(t, x + d, 71, x + d * 1.25, 64 + math.abs(d) * 0.3, C[col], 1.6) end
  end)
end

local function save_boss(name, draw, flip)
  local W, H = 80, 80
  local spr = G.new_sprite(W, H, #BOSS_POSES, { "body" })
  for i, q in ipairs(BOSS_POSES) do
    local img = G.new_img(W, H)
    local p = { i = i, bob = q.bob or 0, st = q.st or 0, atk = q.atk or 0, dx = q.dx or 0, fall = q.fall or 0 }
    draw(img, p)
    if p.fall > 0 then img = topple(img, (flip and BOSS_FLIP or BOSS_FALL)[p.fall], 73) end
    G.set_cel(spr, 1, i, G.outline(img))
  end
  G.add_tag(spr, "idle", 1, 4, 5)
  G.add_tag(spr, "walk", 5, 8, 6)
  G.add_tag(spr, "slam", 9, 13, 10)
  G.add_tag(spr, "dead", 14, 18, 8)
  spr:saveAs(app.fs.joinPath(OUT_DIR, name .. ".aseprite")); spr:close()
  print("Generated " .. name)
end

-- -------------------------------------------------------------------------
-- Dread Sentinel: black-plate knight with a tower shield and a halberd
-- -------------------------------------------------------------------------
save_boss("dread_sentinel", function(img, p)
  local cx, b, st = 44 + p.dx, p.bob, p.st
  -- Cape
  part(img, function(t)
    G.poly(t, { { cx - 10, 28 + b }, { cx + 13, 28 + b }, { cx + 25, 68 }, { cx + 19, 65 }, { cx + 14, 70 }, { cx + 7, 66 },
      { cx - 8, 68 } }, C[N.wine])
    G.poly(t, { { cx + 8, 30 + b }, { cx + 13, 30 + b }, { cx + 21, 64 }, { cx + 14, 64 } }, C[N.red0])
  end)
  -- Legs
  for _, l in ipairs({ { 6, -st, N.dusk, N.slate }, { -6, st, N.slate, N.steel0 } }) do
    local x = cx + l[1]
    limb(img, { { x, 50 + b }, { x + l[2] * 0.6, 60 }, { x + l[2], 69 } }, 8, l[3], l[4])
    part(img, function(t)
      G.rect(t, x + l[2] - 8, 69, 13, 5, C[l[3]]); G.rect(t, x + l[2] - 8, 69, 11, 2, C[l[4]])
    end)
    part(img, function(t) G.circle(t, x + l[2] * 0.6 - 1, 59, 3.5, C[N.violet1]) end)
  end
  -- Cuirass
  part(img, function(t)
    G.poly(t, { { cx - 13, 27 + b }, { cx + 13, 27 + b }, { cx + 10, 45 + b }, { cx + 12, 55 + b }, { cx - 12, 55 + b }, { cx - 10, 45 + b } }, C[N.dusk])
    G.poly(t, { { cx - 12, 28 + b }, { cx + 2, 28 + b }, { cx - 1, 44 + b }, { cx - 9, 44 + b } }, C[N.slate])
    G.line(t, cx - 1, 29 + b, cx - 1, 43 + b, C[N.steel0], 1)
    G.rect(t, cx - 10, 45 + b, 20, 3, C[N.violet0]); G.rect(t, cx - 4, 44 + b, 6, 5, C[N.violet1])
    G.poly(t, { { cx - 5, 32 + b }, { cx - 1, 29 + b }, { cx + 3, 32 + b }, { cx - 1, 39 + b } }, C[N.violet1])
    G.rect(t, cx - 2, 32 + b, 2, 3, C[N.orchid])
  end)
  -- Tower shield on the far arm
  part(img, function(t)
    G.poly(t, { { cx + 9, 32 + b }, { cx + 26, 32 + b }, { cx + 26, 52 + b }, { cx + 18, 62 + b }, { cx + 9, 52 + b } }, C[N.dusk])
    G.poly(t, { { cx + 11, 34 + b }, { cx + 24, 34 + b }, { cx + 24, 51 + b }, { cx + 18, 59 + b }, { cx + 11, 51 + b } }, C[N.violet0])
    G.rect(t, cx + 17, 35 + b, 2, 22, C[N.violet1]); G.rect(t, cx + 12, 43 + b, 12, 2, C[N.violet1])
    G.circle(t, cx + 18, 44 + b, 2.5, C[N.orchid])
  end)
  -- Helm: tall, horned, one T-shaped slit
  for _, s in ipairs({ -1, 1 }) do
    part(img, function(t)
      G.poly(t, { { cx - 1 + s * 6, 13 + b }, { cx - 1 + s * 15, 8 + b }, { cx - 1 + s * 14, 1 + b }, { cx - 1 + s * 10, 7 + b }, { cx - 1 + s * 5, 8 + b } }, C[N.violet1])
    end)
  end
  part(img, function(t)
    G.poly(t, { { cx - 9, 11 + b }, { cx - 5, 6 + b }, { cx + 3, 6 + b }, { cx + 7, 11 + b }, { cx + 6, 24 + b }, { cx - 2, 28 + b }, { cx - 8, 24 + b } }, C[N.slate])
    G.poly(t, { { cx - 8, 11 + b }, { cx - 4, 7 + b }, { cx, 7 + b }, { cx - 1, 25 + b }, { cx - 7, 23 + b } }, C[N.steel0])
  end)
  G.rect(img, cx - 8, 14 + b, 12, 3, C[N.ink]); G.rect(img, cx - 3, 14 + b, 2, 10, C[N.ink])
  local glow = p.atk == 3 and N.sun or N.orchid
  if p.fall < 4 then G.rect(img, cx - 7, 15 + b, 3, 1, C[glow]); G.rect(img, cx, 15 + b, 3, 1, C[glow]) end
  -- Halberd in the near hand
  local hx, hy, deg = cx - 18, 45 + b, 268
  if p.atk == 1 then hx, hy, deg = cx - 19, 40 + b, 264 end
  if p.atk == 2 then hx, hy, deg = cx - 21, 36 + b, 258 end
  if p.atk == 3 or p.atk == 4 then hx, hy, deg = cx - 17, 46 + b, 148 end
  if p.atk == 5 then hx, hy, deg = cx - 18, 42 + b, 215 end
  local q = xf(hx, hy, deg)
  local up = (p.atk == 0 or p.atk == 5) and 32 or 24
  part(img, function(t)
    seg(t, q(-26, 0), q(up, 0), C[N.bark], 2)
    G.poly(t, { q(up - 2, 0), q(up + 1, -11), q(up - 12, -10), q(up - 9, 0) }, C[N.steel1])
    G.poly(t, { q(up + 1, -11), q(up - 12, -10), q(up - 10, -8), q(up - 1, -8) }, C[N.silver])
    G.poly(t, { q(up - 4, 0), q(up - 6, 7), q(up - 8, 0) }, C[N.steel1])
    G.poly(t, { q(up - 1, -2), q(up + 8, 0), q(up - 1, 2) }, C[N.silver])
  end)
  limb(img, { { cx - 13, 32 + b }, { cx - 18, 40 + b }, { hx, hy } }, 6, N.dusk, N.slate)
  part(img, function(t) G.circle(t, hx, hy, 3.6, C[N.steel0]) end)
  for _, s in ipairs({ 1, -1 }) do
    part(img, function(t)
      G.ellipse(t, cx + s * 14, 29 + b, 7.5, 5.5, C[N.violet0]); G.ellipse(t, cx + s * 14 - 1, 27 + b, 5.5, 3, C[N.violet1])
      G.poly(t, { { cx + s * 12, 25 + b }, { cx + s * 19, 17 + b }, { cx + s * 18, 27 + b } }, C[N.steel1])
    end)
  end
  if p.atk == 3 or p.atk == 4 then shock(img, 18, N.orchid) end
end)

-- -------------------------------------------------------------------------
-- Rimeclaw Behemoth: hulking ice beast on four legs with tusks and huge claws
-- -------------------------------------------------------------------------
save_boss("rimeclaw_behemoth", function(img, p)
  local dx, b, st = p.dx, p.bob, p.st
  local function X(x) return x + dx end
  local hb = b + (({ [1] = -2, [2] = -7, [3] = 4, [4] = 3 })[p.atk] or 0)
  local function paw(x, y, dark, lit)
    part(img, function(t) G.ellipse(t, x, y, 8, 4.5, C[dark]); G.ellipse(t, x - 1, y - 1, 6, 2.6, C[lit]) end)
    for k = -1, 1 do
      part(img, function(t) G.poly(t, { { x - 5 + k * 4 - 1, y + 1 }, { x - 5 + k * 4 + 2, y + 1 }, { x - 8 + k * 4, y + 5 } }, C[N.cyan]) end)
    end
  end
  -- Ice shards along the back
  for _, s in ipairs({ { 28, 23, 24, 3 }, { 37, 21, 38, 1 }, { 46, 24, 51, 7 }, { 55, 30, 62, 16 }, { 62, 36, 71, 26 } }) do
    part(img, function(t)
      G.poly(t, { { X(s[1] - 5), s[2] + 6 + b }, { X(s[3]), s[4] + 1 + b }, { X(s[1] + 6), s[2] + 6 + b } }, C[N.azure])
      G.poly(t, { { X(s[1] - 4), s[2] + 6 + b }, { X(s[3]), s[4] + 1 + b }, { X(s[1] + 1), s[2] + 6 + b } }, C[N.cyan])
      G.line(t, X(s[3]), s[4] + 3 + b, X(s[1] - 1), s[2] + 4 + b, C[N.white], 1)
    end)
  end
  -- Far legs
  limb(img, { { X(40), 48 + b }, { X(42 - st), 67 } }, 9, N.steel0); paw(X(41 - st), 69, N.steel0, N.steel1)
  limb(img, { { X(62), 48 + b }, { X(68 + st * 0.6), 58 }, { X(66 + st), 67 } }, 8, N.steel0); paw(X(65 + st), 69, N.steel0, N.steel1)
  -- Body: towering shoulders sloping to the haunches
  part(img, function(t)
    G.poly(t, { { X(18), 34 + b }, { X(26), 25 + b }, { X(40), 23 + b }, { X(56), 29 + b }, { X(68), 37 + b }, { X(72), 47 + b },
      { X(66), 57 + b }, { X(50), 55 + b }, { X(38), 60 + b }, { X(24), 56 + b } }, C[N.steel1])
    G.poly(t, { { X(20), 34 + b }, { X(27), 27 + b }, { X(40), 25 + b }, { X(55), 31 + b }, { X(66), 38 + b }, { X(54), 42 + b }, { X(34), 42 + b } }, C[N.steel2])
    G.poly(t, { { X(27), 28 + b }, { X(39), 26 + b }, { X(50), 30 + b }, { X(36), 34 + b } }, C[N.silver])
    -- Shaggy belly fringe
    for k = 0, 5 do G.poly(t, { { X(30 + k * 6), 53 + b }, { X(36 + k * 6), 53 + b }, { X(32 + k * 6), 62 + b } }, C[N.steel0]) end
    G.line(t, X(48), 38 + b, X(46), 46 + b, C[N.steel0], 1); G.line(t, X(56), 41 + b, X(55), 48 + b, C[N.steel0], 1)
  end)
  -- Near hind leg
  limb(img, { { X(62), 46 + b }, { X(66 - st * 0.6), 57 }, { X(62 - st), 67 } }, 10, N.steel1, N.steel2); paw(X(60 - st), 69, N.steel1, N.silver)
  -- Head with horns, tusks and a heavy brow
  part(img, function(t)
    G.poly(t, { { X(24), 34 + hb }, { X(30), 28 + hb }, { X(26), 20 + hb }, { X(18), 17 + hb }, { X(22), 23 + hb }, { X(18), 31 + hb } }, C[N.azure])
    G.line(t, X(19), 18 + hb, X(25), 24 + hb, C[N.cyan], 2)
  end)
  part(img, function(t)
    G.poly(t, { { X(8), 38 + hb }, { X(14), 30 + hb }, { X(26), 29 + hb }, { X(33), 36 + hb }, { X(31), 50 + hb }, { X(20), 55 + hb }, { X(6), 51 + hb }, { X(3), 45 + hb } }, C[N.steel1])
    G.poly(t, { { X(9), 38 + hb }, { X(15), 31 + hb }, { X(25), 31 + hb }, { X(26), 38 + hb }, { X(12), 44 + hb }, { X(4), 45 + hb } }, C[N.silver])
    if p.atk == 3 or p.atk == 2 then G.poly(t, { { X(8), 49 + hb }, { X(24), 49 + hb }, { X(20), 60 + hb }, { X(9), 58 + hb } }, C[N.steel0]) end
  end)
  G.rect(img, X(3), 43 + hb, 4, 3, C[N.ink])
  if p.atk == 3 or p.atk == 2 then G.poly(img, { { X(8), 49 + hb }, { X(22), 48 + hb }, { X(18), 56 + hb }, { X(10), 56 + hb } }, C[N.wine])
  else G.line(img, X(6), 50 + hb, X(22), 49 + hb, C[N.ink], 1) end
  G.poly(img, { { X(11), 36 + hb }, { X(20), 38 + hb }, { X(20), 42 + hb }, { X(12), 41 + hb } }, C[N.ink])
  if p.fall < 4 then G.rect(img, X(13), 38 + hb, 4, 2, C[p.atk == 3 and N.sun or N.cyan]) end
  for _, x in ipairs({ 9, 19 }) do
    part(img, function(t)
      G.poly(t, { { X(x), 48 + hb }, { X(x + 5), 48 + hb }, { X(x + 1), 57 + hb }, { X(x - 5), 60 + hb }, { X(x - 2), 54 + hb } }, C[N.white])
    end)
  end
  -- Near foreleg: this is the one that smashes
  local fx, fy = 26 + st, 69
  if p.atk == 1 then fx, fy = 22, 58 elseif p.atk == 2 then fx, fy = 14, 30 elseif p.atk >= 3 then fx, fy = 15, 69 end
  limb(img, { { X(36), 42 + b }, { X((36 + fx) / 2 + 4), (42 + fy) / 2 + b }, { X(fx + 1), fy - 3 } }, 11, N.steel1, N.steel2)
  paw(X(fx), fy, N.steel1, N.silver)
  if p.atk == 3 or p.atk == 4 then shock(img, 17, N.cyan); paw(X(fx), fy - 1, N.steel1, N.silver) end
end, true)

-- -------------------------------------------------------------------------
-- Coral Juggernaut: armoured giant crab carrying a reef on its shell
-- -------------------------------------------------------------------------
save_boss("coral_juggernaut", function(img, p)
  local cx, b, st = 42 + p.dx, p.bob, p.st
  local cy = 48 + b
  local function branch(t, x, y, ang, len, w, col)
    local a = math.rad(ang)
    local x1, y1 = x + math.cos(a) * len, y + math.sin(a) * len
    G.line(t, x, y, x1, y1, col, w)
    if len > 5 then
      branch(t, x1, y1, ang - 28, len * 0.62, math.max(1.6, w - 1), col)
      branch(t, x1, y1, ang + 30, len * 0.62, math.max(1.6, w - 1), col)
    end
  end
  -- Reef on the shell
  part(img, function(t) branch(t, cx - 11, cy - 15, 252, 11, 4, C[N.red1]) end)
  part(img, function(t) branch(t, cx + 13, cy - 14, 292, 11, 4, C[N.orange]) end)
  part(img, function(t) branch(t, cx + 1, cy - 17, 271, 13, 4, C[N.orchid]) end)
  -- Legs
  for _, s in ipairs({ -1, 1 }) do
    for k = 0, 2 do
      local lift = ((p.i + k) % 2 == 0 and st ~= 0) and 2 or 0
      local bx = cx + s * (13 + k * 4)
      limb(img, { { cx + s * (12 + k * 3), cy + 7 }, { bx + s * 5, cy + 8 + k * 2 }, { bx + s * (5 - k * 3), 73 - lift } }, 4, N.sky1, k == 2 and N.azure or nil)
    end
  end
  -- Claws
  local function claw(s, hx, hy, r, ang)
    limb(img, { { cx + s * 18, cy + 2 }, { cx + s * 26, cy - 2 }, { hx, hy } }, 7, N.sky1, N.azure)
    local q = xf(hx, hy, ang)
    part(img, function(t) -- fixed finger
      G.poly(t, { q(-r * 0.6, -r * 0.9), q(r * 0.7, -r * 1.05), q(r * 1.9, -r * 0.25), q(r * 0.7, -r * 0.2), q(r * 0.2, 0), q(-r * 0.8, 0) }, C[N.azure])
      G.poly(t, { q(-r * 0.4, -r * 0.7), q(r * 0.6, -r * 0.85), q(r * 1.4, -r * 0.4), q(0, -r * 0.35) }, C[N.cyan])
    end)
    part(img, function(t) -- moving finger
      G.poly(t, { q(-r * 0.8, 0), q(r * 0.2, 0), q(r * 0.7, r * 0.45), q(r * 1.7, r * 0.5), q(r * 0.6, r * 1.05), q(-r * 0.5, r * 0.9) }, C[N.azure])
      seg(t, q(r * 0.3, r * 0.5), q(r * 1.2, r * 0.6), C[N.cyan], 1)
    end)
  end
  if p.atk == 0 or p.atk == 5 then
    claw(1, cx + 29, cy - 14 - b, 6.5, 290)
  else
    claw(1, cx + 29, cy - 18, 6.5, 280)
  end
  -- Shell
  part(img, function(t)
    G.ellipse(t, cx, cy, 24, 16, C[N.sky1])
    G.ellipse(t, cx - 1, cy - 3, 22, 12.5, C[N.azure])
    G.ellipse(t, cx - 5, cy - 8, 13, 5, C[N.cyan])
    for k = -2, 2 do G.line(t, cx + k * 5, cy - 14 + math.abs(k) * 1.5, cx + k * 9, cy + 1, C[N.sky1], 1) end
    -- Under-shell and barnacles
    G.poly(t, { { cx - 20, cy + 5 }, { cx + 20, cy + 5 }, { cx + 13, cy + 15 }, { cx - 13, cy + 15 } }, C[N.skin1])
    G.poly(t, { { cx - 20, cy + 5 }, { cx + 20, cy + 5 }, { cx + 18, cy + 8 }, { cx - 18, cy + 8 } }, C[N.skin0])
    G.circle(t, cx + 15, cy - 4, 2.5, C[N.silver]); G.px(t, cx + 15, cy - 4, C[N.ink])
    G.circle(t, cx + 10, cy - 8, 1.8, C[N.silver]); G.px(t, cx + 10, cy - 8, C[N.ink])
  end)
  -- Face
  for _, s in ipairs({ -1, 1 }) do
    local ex = cx - 3 + s * 7
    part(img, function(t)
      G.circle(t, ex + s, cy - 4, 4.2, C[N.white])
    end)
    if p.fall < 4 then G.rect(img, ex + s - 3, cy - 5, 4, 4, C[p.atk == 3 and N.red1 or N.ink]) end
    G.poly(img, { { ex + s - 5, cy - 10 }, { ex + s + 5, cy - 10 }, { ex + s + 5, cy - 6 + (s == 1 and -2 or 1) }, { ex + s - 5, cy - 6 + (s == 1 and 1 or -2) } }, C[N.sky1])
  end
  G.rect(img, cx - 11, cy + 8, 17, (p.atk == 2 or p.atk == 3) and 5 or 2, C[N.ink])
  for k = 0, 3 do G.rect(img, cx - 9 + k * 4, cy + 8, 2, 2, C[N.white]) end
  -- Giant crusher claw in front
  if p.atk == 1 then claw(-1, cx - 25, cy - 14, 10, 262)
  elseif p.atk == 2 then claw(-1, cx - 20, cy - 26, 10, 258)
  elseif p.atk == 3 or p.atk == 4 then
    shock(img, 17, N.cyan); claw(-1, cx - 22, cy + 13 - b, 10, 150)
  else claw(-1, cx - 27, cy - 7 - b * 0.5, 10, 262) end
end, true)

-- -------------------------------------------------------------------------
-- Storm Herald: hovering hooded prophet with feathered wings and a bolt staff
-- -------------------------------------------------------------------------
save_boss("storm_herald", function(img, p)
  local hov = math.floor(math.sin(p.i * 1.57) * 2 + 0.5)
  local cx, b = 44 + p.dx, p.bob + hov - 3
  if p.fall > 0 then b = 0 end
  local flap = ({ 0, 2, 4, 2 })[(p.i - 1) % 4 + 1] - (p.atk == 2 and 6 or 0)
  -- Wings
  for _, s in ipairs({ 1, -1 }) do
    part(img, function(t)
      local rx = cx + s * 8
      for k = 0, 4 do -- layered feathers
        local len = 27 - k * 3.4
        local a = math.rad((s == 1 and -48 or 228) + s * (k * 21 + flap * 2))
        local tx, ty = rx + math.cos(a) * len, 34 + b + math.sin(a) * len
        local nx, ny = -math.sin(a), math.cos(a)
        local mx, my = rx + math.cos(a) * len * 0.65, 34 + b + math.sin(a) * len * 0.65
        G.poly(t, { { rx - nx * 2, 34 + b - ny * 2 }, { mx - nx * 4, my - ny * 4 }, { tx, ty }, { mx + nx * 4, my + ny * 4 },
          { rx + nx * 2, 34 + b + ny * 2 } }, C[k % 2 == 0 and N.steel2 or N.silver])
        G.line(t, rx, 34 + b, tx, ty, C[N.steel0], 1)
      end
    end)
  end
  -- Robe, fading to a torn tail that floats above the ground
  part(img, function(t)
    G.poly(t, { { cx - 10, 28 + b }, { cx + 10, 28 + b }, { cx + 13, 50 + b }, { cx + 17, 66 + b }, { cx + 11, 62 + b }, { cx + 8, 71 + b },
      { cx + 2, 64 + b }, { cx - 3, 73 + b }, { cx - 8, 63 + b }, { cx - 14, 67 + b }, { cx - 12, 50 + b } }, C[N.sky0])
    G.poly(t, { { cx - 9, 28 + b }, { cx + 3, 28 + b }, { cx + 1, 48 + b }, { cx - 1, 62 + b }, { cx - 11, 62 + b }, { cx - 11, 48 + b } }, C[N.sky1])
    G.line(t, cx - 11, 60 + b, cx + 14, 60 + b, C[N.gold], 1)
    G.rect(t, cx - 11, 41 + b, 23, 3, C[N.steel0]); G.rect(t, cx - 3, 41 + b, 4, 3, C[N.gold])
    -- Bolt emblem
    G.poly(t, { { cx + 2, 46 + b }, { cx - 6, 53 + b }, { cx - 2, 53 + b }, { cx - 5, 59 + b }, { cx + 4, 51 + b }, { cx, 51 + b } }, C[N.white])
  end)
  -- Hood with a shadowed face and lit eyes
  part(img, function(t)
    G.poly(t, { { cx - 12, 30 + b }, { cx - 10, 15 + b }, { cx - 4, 8 + b }, { cx + 5, 7 + b }, { cx + 11, 14 + b }, { cx + 12, 30 + b }, { cx, 35 + b } }, C[N.sky1])
    G.poly(t, { { cx - 10, 28 + b }, { cx - 9, 16 + b }, { cx - 3, 9 + b }, { cx + 4, 8 + b }, { cx + 1, 14 + b }, { cx - 1, 31 + b } }, C[N.azure])
  end)
  G.ellipse(img, cx - 3, 21 + b, 6.5, 7.5, C[N.ink])
  if p.fall < 4 then
    G.rect(img, cx - 7, 19 + b, 3, 3, C[N.sun]); G.rect(img, cx - 1, 19 + b, 3, 3, C[N.sun])
    G.px(img, cx - 7, 20 + b, C[N.white]); G.px(img, cx - 1, 20 + b, C[N.white])
  end
  -- Floating halo of lightning
  part(img, function(t)
    local z = (p.i % 2 == 0) and 1 or -1
    local pts = { { -13, 6 }, { -9, 2 }, { -5, 5 }, { 0, 0 }, { 5, 5 }, { 9, 2 }, { 13, 6 } }
    for k = 1, #pts - 1 do
      G.line(t, cx + pts[k][1], pts[k][2] + b + 3 + (k % 2) * z, cx + pts[k + 1][1], pts[k + 1][2] + b + 3 + ((k + 1) % 2) * z, C[N.sun], 1.6)
    end
  end)
  -- Far arm raised in blessing, near arm on the staff
  limb(img, { { cx + 10, 32 + b }, { cx + 18, 40 + b }, { cx + 21, 33 + b } }, 6, N.sky0, N.sky1)
  part(img, function(t) G.circle(t, cx + 21, 31 + b, 2.6, C[N.steel2]) end)
  local hx, hy, deg = cx - 19, 42 + b, 270
  if p.atk == 1 then hx, hy, deg = cx - 19, 38 + b, 266 end
  if p.atk == 2 then hx, hy, deg = cx - 20, 32 + b, 260 end
  if p.atk == 3 or p.atk == 4 then hx, hy, deg = cx - 18, 46, 128 end
  if p.atk == 5 then hx, hy, deg = cx - 19, 42 + b, 250 end
  local q = xf(hx, hy, deg)
  local up = (p.atk == 2) and 14 or 20
  part(img, function(t)
    seg(t, q(-26, 0), q(up, 0), C[N.bronze], 2)
    G.poly(t, { q(up + 13, -1), q(up + 4, -6), q(up + 5, -1), q(up - 3, -2), q(up + 5, 6), q(up + 5, 1) }, C[N.sun])
    seg(t, q(up + 1, 0), q(up + 9, -1), C[N.white], 1)
  end)
  limb(img, { { cx - 10, 32 + b }, { cx - 15, 40 + b }, { hx, hy } }, 6, N.sky0, N.azure)
  part(img, function(t) G.circle(t, hx, hy, 2.8, C[N.steel2]) end)
  if p.atk == 3 or p.atk == 4 then shock(img, 13, N.sun) end
end)

-- -------------------------------------------------------------------------
-- Abyssal Sovereign: crowned lich king in a long mantle, wielding a scythe
-- -------------------------------------------------------------------------
save_boss("abyssal_sovereign", function(img, p)
  local cx, b, st = 45 + p.dx, p.bob, p.st
  -- Mantle
  part(img, function(t)
    G.poly(t, { { cx - 11, 27 + b }, { cx + 13, 27 + b }, { cx + 21, 50 + b }, { cx + 27 + st * 0.5, 74 }, { cx + 19, 71 }, { cx + 12, 74 }, { cx - 12, 74 }, { cx - 18 + st * 0.4, 74 }, { cx - 14, 50 + b } }, C[N.abyss])
    G.poly(t, { { cx + 10, 30 + b }, { cx + 14, 30 + b }, { cx + 21, 52 + b }, { cx + 24 + st * 0.5, 71 }, { cx + 16, 68 } }, C[N.wine])
  end)
  -- Robe front with a violet stole
  part(img, function(t)
    G.poly(t, { { cx - 10, 28 + b }, { cx + 9, 28 + b }, { cx + 8, 46 + b }, { cx + 12 - st * 0.4, 74 }, { cx - 14 + st * 0.6, 74 }, { cx - 9, 46 + b } }, C[N.wine])
    G.poly(t, { { cx - 9, 28 + b }, { cx, 28 + b }, { cx - 1, 46 + b }, { cx - 4 + st * 0.4, 73 }, { cx - 13 + st * 0.6, 73 }, { cx - 8, 46 + b } }, C[N.red0])
    G.poly(t, { { cx - 4, 30 + b }, { cx + 2, 30 + b }, { cx + 3, 73 }, { cx - 5, 73 } }, C[N.violet0])
    G.rect(t, cx - 2, 31 + b, 2, 40, C[N.violet1])
    G.rect(t, cx - 10, 45 + b, 19, 3, C[N.gold])
    G.circle(t, cx - 1, 46 + b, 3, C[N.red1]); G.px(t, cx - 2, 45 + b, C[N.white])
  end)
  -- Bone ribs showing at the chest
  for k = 0, 2 do
    G.line(img, cx - 8, 33 + k * 4 + b, cx - 5, 34 + k * 4 + b, C[N.silver], 1)
    G.line(img, cx + 3, 34 + k * 4 + b, cx + 6, 33 + k * 4 + b, C[N.steel2], 1)
  end
  -- High collar
  part(img, function(t)
    G.poly(t, { { cx - 13, 31 + b }, { cx - 15, 17 + b }, { cx - 8, 24 + b }, { cx + 7, 24 + b }, { cx + 15, 15 + b }, { cx + 14, 31 + b }, { cx, 34 + b } }, C[N.violet0])
    G.line(t, cx - 14, 19 + b, cx - 12, 30 + b, C[N.orchid], 1); G.line(t, cx + 14, 17 + b, cx + 13, 30 + b, C[N.orchid], 1)
  end)
  -- Skull
  part(img, function(t)
    G.ellipse(t, cx - 1, 18 + b, 8.5, 7.5, C[N.steel2]); G.ellipse(t, cx - 2, 17 + b, 7, 6, C[N.silver])
    G.rect(t, cx - 7, 23 + b, 10, 5, C[N.steel2]); G.rect(t, cx - 7, 23 + b, 7, 4, C[N.silver])
  end)
  G.ellipse(img, cx - 5, 18 + b, 2.6, 2.6, C[N.ink]); G.ellipse(img, cx + 2, 18 + b, 2.6, 2.6, C[N.ink])
  if p.fall < 4 then
    local e = p.atk == 3 and N.sun or N.red1
    G.rect(img, cx - 6, 18 + b, 2, 2, C[e]); G.rect(img, cx + 1, 18 + b, 2, 2, C[e])
  end
  G.rect(img, cx - 3, 21 + b, 2, 2, C[N.ink])
  for k = 0, 3 do G.rect(img, cx - 6 + k * 2, 25 + b, 1, 2, C[N.ink]) end
  -- Crown
  part(img, function(t)
    G.poly(t, { { cx - 10, 13 + b }, { cx - 12, 4 + b }, { cx - 6, 8 + b }, { cx - 1, 2 + b }, { cx + 4, 8 + b }, { cx + 10, 4 + b }, { cx + 8, 13 + b } }, C[N.gold])
    G.rect(t, cx - 10, 11 + b, 18, 2, C[N.bronze])
    G.line(t, cx - 10, 7 + b, cx - 8, 10 + b, C[N.sun], 1)
    G.rect(t, cx - 2, 8 + b, 3, 3, C[N.red1])
  end)
  -- Far hand holds a void orb
  limb(img, { { cx + 12, 33 + b }, { cx + 19, 43 + b }, { cx + 23, 40 + b } }, 6, N.abyss, N.dusk)
  part(img, function(t)
    local r = 4.5 + (p.i % 2)
    G.circle(t, cx + 25, 34 + b, r, C[N.violet1]); G.circle(t, cx + 24, 33 + b, r - 2.2, C[N.orchid]); G.px(t, cx + 23, 32 + b, C[N.white])
  end)
  -- Scythe
  local hx, hy, deg = cx - 19, 44 + b, 270
  if p.atk == 1 then hx, hy, deg = cx - 19, 40 + b, 268 end
  if p.atk == 2 then hx, hy, deg = cx - 20, 36 + b, 274 end
  if p.atk == 3 or p.atk == 4 then hx, hy, deg = cx - 17, 46 + b, 158 end
  if p.atk == 5 then hx, hy, deg = cx - 19, 42 + b, 235 end
  local q = xf(hx, hy, deg)
  local up = (p.atk == 0 or p.atk == 5) and 32 or 24
  if p.atk == 5 then up = 24 end
  part(img, function(t)
    seg(t, q(-27, 0), q(up, 0), C[N.dusk], 2)
    G.poly(t, { q(up + 3, 1), q(up + 3, -9), q(up - 2, -16), q(up - 10, -20), q(up - 6, -13), q(up - 4, -7), q(up - 4, 1) }, C[N.steel1])
    G.poly(t, { q(up - 4, -2), q(up - 4, -7), q(up - 6, -13), q(up - 10, -20), q(up - 4, -14), q(up - 2, -7), q(up - 2, -2) }, C[N.orchid])
  end)
  limb(img, { { cx - 11, 33 + b }, { cx - 16, 41 + b }, { hx, hy } }, 6, N.abyss, N.dusk)
  part(img, function(t) G.circle(t, hx, hy, 3, C[N.silver]) end)
  for _, s in ipairs({ 1, -1 }) do
    part(img, function(t)
      G.ellipse(t, cx + s * 12, 30 + b, 6, 4, C[N.violet0]); G.line(t, cx + s * 9, 28 + b, cx + s * 14, 28 + b, C[N.gold], 1)
    end)
  end
  if p.atk == 3 or p.atk == 4 then shock(img, 17, N.red1) end
end)
