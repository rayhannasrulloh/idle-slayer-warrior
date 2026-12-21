-- Generates CC0 1.0 background parallax and grayscale tintable VFX .aseprite sources:
--   bg_meadow.aseprite (360x290, 4 seamless horizontal layers)
--   vfx_slash.aseprite (64x48, play 4f@16fps)
--   vfx_burst.aseprite (48x48, play 5f@14fps)
--   vfx_bolt.aseprite  (32x96, play 5f@16fps)
--   vfx_aura.aseprite  (48x48, play 4f@10fps)

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N

local BG_DIR = app.fs.joinPath(root_dir, "art_source/backgrounds")
local VFX_DIR = app.fs.joinPath(root_dir, "art_source/vfx")
G.ensure_dir(BG_DIR)
G.ensure_dir(VFX_DIR)

-- Deterministic periodic hash for seamless horizontal placement
local function hash(n)
  local x = math.sin(n * 127.1 + 311.7) * 43758.5453123
  return x - math.floor(x)
end

-- =========================================================================
-- 1. BACKGROUND: bg_meadow.aseprite (360x290, 4 seamless layers)
-- Ground walkable line: y = 240
-- =========================================================================
local function build_bg_meadow()
  local W, H = 360, 290
  local sky = G.new_img(W, H)
  local mountains = G.new_img(W, H)
  local trees = G.new_img(W, H)
  local ground = G.new_img(W, H)

  local function sky_col(x, y)
    local fy = y / 220.0
    if fy < 0.25 then
      return G.bayer_pick(x, y, fy / 0.25, C[N.abyss], C[N.sky0])
    elseif fy < 0.62 then
      return G.bayer_pick(x, y, (fy - 0.25) / 0.37, C[N.sky0], C[N.sky1])
    elseif fy < 0.90 then
      return G.bayer_pick(x, y, (fy - 0.62) / 0.28, C[N.sky1], C[N.azure])
    else
      return G.bayer_pick(x, y, math.min(1, (fy - 0.90) / 0.25), C[N.azure], C[N.slate])
    end
  end

  -- LAYER 1: sky (rich twilight indigo gradient + stars + crescent moon + seamless fluffy clouds)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      sky:drawPixel(x, y, sky_col(x, y))
    end
  end

  -- Soft multi-puff twilight clouds (periodic horizontally!)
  local clouds = {
    { x=52,  y=98,  puffs={ {-28,3,20,7}, {-8,-2,24,10}, {16,2,22,8}, {32,5,14,5} } },
    { x=162, y=72,  puffs={ {-34,4,22,7}, {-10,-3,28,11}, {18,-1,26,9}, {40,4,18,6} } },
    { x=278, y=110, puffs={ {-24,3,18,6}, {0,-3,25,9}, {24,2,20,7} } },
    { x=342, y=82,  puffs={ {-18,2,18,6}, {6,-2,22,8}, {22,3,14,5} } },
  }
  for _, cl in ipairs(clouds) do
    for _, pf in ipairs(cl.puffs) do
      local cx, cy, rx, ry = cl.x + pf[1], cl.y + pf[2], pf[3], pf[4]
      for dy = -ry, ry do
        for dx = -rx, rx do
          if (dx*dx)/(rx*rx) + (dy*dy)/(ry*ry) <= 1.0 then
            local col = C[N.sky1]
            if dy < -ry * 0.35 then
              col = C[N.azure]
            elseif dy > ry * 0.4 then
              col = C[N.sky0]
            end
            G.px_wrap_x(sky, cx + dx, cy + dy, col)
          end
        end
      end
    end
  end

  -- Twinkling stars (avoiding bottom horizon)
  for i = 1, 55 do
    local sx = math.floor(hash(i * 3.1) * W)
    local sy = math.floor(8 + hash(i * 7.3) * 115)
    local bright = hash(i * 11.7)
    if bright > 0.82 then
      G.px_wrap_x(sky, sx, sy, C[N.white])
      G.px_wrap_x(sky, sx - 1, sy, C[N.silver])
      G.px_wrap_x(sky, sx + 1, sy, C[N.silver])
      G.px_wrap_x(sky, sx, sy - 1, C[N.silver])
      G.px_wrap_x(sky, sx, sy + 1, C[N.silver])
    elseif bright > 0.5 then
      G.px_wrap_x(sky, sx, sy, C[N.sun])
    else
      G.px_wrap_x(sky, sx, sy, C[N.silver])
    end
  end

  -- Crescent moon with seamless dithered halo & exact sky-matched crescent cutout
  local mx, my = 266, 54
  for dy = -26, 26 do
    for dx = -26, 26 do
      local d = math.sqrt(dx*dx + dy*dy)
      if d <= 26 and d > 14 then
        local falloff = 1.0 - (d - 14) / 12.0
        local thresh = (G.BAYER4[((my + dy) % 4) + 1][((mx + dx) % 4) + 1] + 0.5) / 16.0
        if falloff * 0.65 > thresh then
          G.px_wrap_x(sky, mx + dx, my + dy, C[N.azure])
        end
      end
    end
  end
  G.circle(sky, mx, my, 15, C[N.sun])
  G.circle(sky, mx - 2, my - 2, 12, C[N.white])
  for dy = -16, 16 do
    for dx = -16, 16 do
      local nx = dx - 5
      local ny = dy + 3
      if nx*nx + ny*ny <= 13*13 then
        local sy = my + dy
        local sx = (mx + dx) % W
        if sy >= 0 and sy < H then
          sky:drawPixel(sx, sy, sky_col(sx, sy))
        end
      end
    end
  end

  -- LAYER 2: far_mountains (craggy sharp ridged peaks, 100% seamless period 360px)
  local two_pi = math.pi * 2 / W
  local function ridged_height(x, peaks)
    local best = 0
    for _, pk in ipairs(peaks) do
      local dx = math.abs(((x - pk[1] + W * 1.5) % W) - W * 0.5)
      if dx < pk[3] then
        local t = 1.0 - dx / pk[3]
        -- Slight craggy shoulder variation while staying sharp at peak
        local crag = math.sin(t * math.pi * 3) * 3.0 * (1.0 - t)
        local h = pk[2] * (t ^ 1.25) + crag
        if h > best then best = h end
      end
    end
    return best
  end
  local back_peaks = {
    {25, 76, 68}, {86, 54, 52}, {148, 86, 76}, {218, 62, 58}, {288, 78, 70}, {346, 48, 48}
  }
  local front_peaks = {
    {56, 58, 56}, {118, 48, 50}, {184, 62, 62}, {252, 50, 52}, {322, 64, 58}, {4, 42, 46}
  }
  for x = 0, W - 1 do
    -- Back range (sharp misty slate peaks with faceted lit/shadow faces)
    local h_b = ridged_height(x, back_peaks)
    local h_b_prev = ridged_height((x - 1) % W, back_peaks)
    local lit_b = (h_b >= h_b_prev)
    local y0 = math.floor(168 - h_b)
    for y = y0, 245 do
      if y <= y0 + 1 then
        mountains:drawPixel(x, y, lit_b and C[N.silver] or C[N.steel0])
      elseif y < y0 + 16 then
        mountains:drawPixel(x, y, lit_b and C[N.steel1] or C[N.slate])
      else
        local t = math.min(1, (y - y0 - 16) / 62)
        mountains:drawPixel(x, y, G.bayer_pick(x, y, t, lit_b and C[N.slate] or C[N.dusk], C[N.dusk]))
      end
    end
    -- Front ridge (darker twilight indigo crags with cyan moonlight rim)
    local h_f = ridged_height(x, front_peaks)
    local h_f_prev = ridged_height((x - 1) % W, front_peaks)
    local lit_f = (h_f >= h_f_prev)
    local yf = math.floor(204 - h_f)
    for y = yf, 248 do
      if y <= yf + 1 then
        mountains:drawPixel(x, y, lit_f and C[N.azure] or C[N.sky0])
      elseif y < yf + 22 then
        mountains:drawPixel(x, y, lit_f and C[N.slate] or C[N.dusk])
      else
        mountains:drawPixel(x, y, G.bayer_pick(x, y, math.min(1, (y - yf - 22) / 30), C[N.dusk], C[N.abyss]))
      end
    end
  end

  -- LAYER 3: mid_trees (rolling hills + ruined stone arch + twilight pines + fireflies)
  for x = 0, W - 1 do
    local a = x * two_pi
    local hill = math.floor(214 - math.sin(a * 2 + 0.8) * 14 - math.sin(a * 4 + 2.3) * 6 - math.sin(a * 11) * 1.5)
    for y = hill, 248 do
      if y <= hill + 2 then
        trees:drawPixel(x, y, C[N.moss])
      elseif y <= hill + 10 then
        trees:drawPixel(x, y, C[N.pine])
      else
        trees:drawPixel(x, y, C[N.abyss])
      end
    end
  end

  -- Ancient ruined stone arch (subtle dark-fantasy landmark at x=210)
  local ax, ay = 206, 200
  G.rect_wrap_x(trees, ax - 14, ay - 20, 7, 36, C[N.dusk])
  G.rect_wrap_x(trees, ax - 13, ay - 20, 3, 34, C[N.steel0])
  G.rect_wrap_x(trees, ax + 8,  ay - 12, 7, 28, C[N.dusk])
  G.rect_wrap_x(trees, ax + 9,  ay - 12, 2, 26, C[N.steel0])
  G.rect_wrap_x(trees, ax - 16, ay - 23, 18, 5, C[N.steel0])
  G.rect_wrap_x(trees, ax - 16, ay - 24, 15, 2, C[N.moss]) -- moss cap
  -- Broken hanging vine
  G.line(trees, ax - 2, ay - 19, ax - 2, ay - 6, C[N.pine], 1)

  -- Stylized layered pines wrapped seamlessly around 360px
  local pine_pos = {
    { x=18,  h=42, w=12 }, { x=36,  h=32, w=9 }, { x=78,  h=46, w=13 },
    { x=112, h=30, w=9 },  { x=144, h=50, w=14 }, { x=166, h=35, w=10 },
    { x=244, h=40, w=11 }, { x=268, h=52, w=14 }, { x=298, h=36, w=10 },
    { x=326, h=44, w=12 }, { x=349, h=34, w=9 },
  }
  for _, p in ipairs(pine_pos) do
    local a = p.x * two_pi
    local base_y = math.floor(216 - math.sin(a * 2 + 0.8) * 14 - math.sin(a * 4 + 2.3) * 6)
    -- Trunk
    G.rect_wrap_x(trees, p.x - 1, base_y - 8, 3, 14, C[N.bark])
    -- 4 triangular pine bough tiers
    for t = 1, 4 do
      local ty = base_y - 6 - (t - 1) * math.floor(p.h * 0.21)
      local th = math.floor(p.h * 0.36)
      local tw = math.floor(p.w * (1.15 - t * 0.18))
      for dy = 0, th do
        local span = math.floor(tw * (dy / th))
        for dx = -span, span do
          local col = C[N.pine]
          if dy < th * 0.35 and dx < 0 then
            col = C[N.moss]
          elseif dx > span * 0.5 then
            col = C[N.abyss]
          end
          G.px_wrap_x(trees, p.x + dx, ty - th + dy, col)
        end
      end
    end
  end

  -- Soft glowing firefly motes
  local flies = { {30,196}, {94,186}, {154,205}, {214,178}, {282,190}, {336,202} }
  for i, f in ipairs(flies) do
    G.px_wrap_x(trees, f[1], f[2], (i % 2 == 0) and C[N.sun] or C[N.sprout])
    G.px_wrap_x(trees, f[1] + 1, f[2], C[N.leaf])
  end

  -- LAYER 4: ground (walkable lane at y = 240, lush grass edge + cobble path + earth strata)
  for x = 0, W - 1 do
    -- Lush meadow turf overhang (y = 236..244)
    local grass_top = 236 + math.floor(hash(x * 0.71) * 2.1)
    for y = grass_top, 241 do
      ground:drawPixel(x, y, (y == grass_top) and C[N.sprout] or C[N.leaf])
    end
    for y = 242, 245 do
      ground:drawPixel(x, y, (y == 242 and hash(x * 1.9) > 0.4) and C[N.leaf] or C[N.moss])
    end
    -- Walkable dirt / cobble road band (y = 246..263)
    for y = 246, 263 do
      local n = hash(x * 3.3 + y * 5.7)
      local c = C[N.wood]
      if y == 246 then
        c = (hash(x * 2.3) > 0.35) and C[N.bark] or C[N.pine]
      elseif y < 252 then
        c = (n > 0.62) and C[N.leather] or C[N.wood]
      else
        c = (n > 0.75) and C[N.leather] or ((n < 0.25) and C[N.bark] or C[N.wood])
      end
      ground:drawPixel(x, y, c)
    end
    -- Deep subterranean rock strata (y = 264..289)
    for y = 264, H - 1 do
      local wave = math.floor(math.sin(x * two_pi * 6) * 1.5)
      if y < 267 + wave then
        ground:drawPixel(x, y, C[N.bark])
      elseif y < 276 then
        ground:drawPixel(x, y, G.bayer_pick(x, y, (y - 267) / 10, C[N.bark], C[N.abyss]))
      else
        ground:drawPixel(x, y, G.bayer_pick(x, y, math.min(1, (y - 276) / 14), C[N.abyss], C[N.ink]))
      end
    end
  end

  -- Seamless organic flagstones & scattered pebbles along road path
  for i = 0, 14 do
    local sx = i * 24 + math.floor(hash(i * 4.1) * 10)
    local sw = 7 + math.floor(hash(i * 2.7) * 9)
    local sy = 247 + math.floor(hash(i * 9.3) * 11)
    local sh = 3 + (i % 2)
    G.rect_wrap_x(ground, sx, sy, sw, sh, (i % 3 == 0) and C[N.dusk] or C[N.steel0])
    G.rect_wrap_x(ground, sx + 1, sy, sw - 2, math.max(1, sh - 2), C[N.steel1])
    G.rect_wrap_x(ground, sx + 1, sy + sh - 1, sw - 2, 1, C[N.bark])
  end
  for i = 1, 32 do
    local px = math.floor(hash(i * 7.7) * W)
    local py = 248 + math.floor(hash(i * 3.9) * 13)
    G.px_wrap_x(ground, px, py, (i % 2 == 0) and C[N.steel0] or C[N.bark])
  end

  -- Grass tufts & tiny twilight flowers along top edge
  for i = 1, 24 do
    local tx = math.floor(hash(i * 5.3) * W)
    G.px_wrap_x(ground, tx, 235, C[N.sprout])
    G.px_wrap_x(ground, tx + 1, 234, C[N.sprout])
    if i % 4 == 0 then
      G.px_wrap_x(ground, tx + 3, 235, C[N.leaf])
      G.px_wrap_x(ground, tx + 3, 234, (i % 8 == 0) and C[N.sun] or C[N.cyan])
    end
  end

  local spr = G.new_sprite(W, H, 1, { "sky", "far_mountains", "mid_trees", "ground" })
  G.set_cel(spr, 1, 1, sky)
  G.set_cel(spr, 2, 1, mountains)
  G.set_cel(spr, 3, 1, trees)
  G.set_cel(spr, 4, 1, ground)
  spr:saveAs(app.fs.joinPath(BG_DIR, "bg_meadow.aseprite"))
  spr:close()
  print("Generated bg_meadow.aseprite")
end

-- =========================================================================
-- 2. VFX: SLASH ARC (64x48, grayscale/white only, play 4f@16fps)
-- =========================================================================
local function build_vfx_slash()
  local W, H = 64, 48
  local spr = G.new_sprite(W, H, 4, { "vfx" })
  local configs = {
    { t0=0.00, t1=0.68, max_r=5.8, c_core=255, c_mid=205, c_out=130, alpha=255 },
    { t0=0.08, t1=0.98, max_r=8.2, c_core=255, c_mid=220, c_out=145, alpha=255 },
    { t0=0.30, t1=1.00, max_r=5.8, c_core=245, c_mid=185, c_out=115, alpha=230 },
    { t0=0.58, t1=1.00, max_r=3.0, c_core=220, c_mid=150, c_out=95,  alpha=175 },
  }
  for f, cfg in ipairs(configs) do
    local im = G.new_img(W, H)
    local p0, p1, p2 = {4, 42}, {62, 28}, {14, 4}
    local steps = 90
    -- Outer soft halo sweep
    for i = 0, steps do
      local t = cfg.t0 + (cfg.t1 - cfg.t0) * (i / steps)
      local u = 1 - t
      local x = u*u*p0[1] + 2*u*t*p1[1] + t*t*p2[1]
      local y = u*u*p0[2] + 2*u*t*p1[2] + t*t*p2[2]
      local prof = math.sin((i / steps) * math.pi)
      local r = cfg.max_r * (0.25 + 0.75 * prof)
      G.circle(im, x, y, r, G.gray(cfg.c_out, math.floor(cfg.alpha * 0.6)))
    end
    -- Mid bright crescent
    for i = 0, steps do
      local t = cfg.t0 + (cfg.t1 - cfg.t0) * (i / steps)
      local u = 1 - t
      local x = u*u*p0[1] + 2*u*t*p1[1] + t*t*p2[1]
      local y = u*u*p0[2] + 2*u*t*p1[2] + t*t*p2[2]
      local prof = math.sin((i / steps) * math.pi)
      local r = cfg.max_r * 0.62 * prof
      G.circle(im, x + 2, y, r, G.gray(cfg.c_mid, cfg.alpha))
    end
    -- Razor white leading edge
    for i = 0, steps do
      local t = cfg.t0 + (cfg.t1 - cfg.t0) * (i / steps)
      local u = 1 - t
      local x = u*u*p0[1] + 2*u*t*p1[1] + t*t*p2[1]
      local y = u*u*p0[2] + 2*u*t*p1[2] + t*t*p2[2]
      local prof = math.sin((i / steps) * math.pi)
      local r = cfg.max_r * 0.30 * prof
      G.circle(im, x + 4, y - 0.5, r, G.gray(cfg.c_core, cfg.alpha))
    end
    -- Spark flecks flying off tip
    if f >= 2 then
      G.px(im, 48 + f, 12 - f, G.gray(255, 240))
      G.px(im, 53, 21 - f * 2, G.gray(225, 210))
      G.px(im, 40 - f, 6, G.gray(255, 200))
    end
    G.set_cel(spr, 1, f, im)
  end
  G.add_tag(spr, "play", 1, 4, 16)
  spr:saveAs(app.fs.joinPath(VFX_DIR, "vfx_slash.aseprite"))
  spr:close()
  print("Generated vfx_slash.aseprite")
end

-- =========================================================================
-- 3. VFX: BURST / FIRE (48x48, grayscale/white only, play 5f@14fps)
-- =========================================================================
local function build_vfx_burst()
  local W, H = 48, 48
  local spr = G.new_sprite(W, H, 5, { "vfx" })
  local cx, cy = 24, 24
  for f = 1, 5 do
    local im = G.new_img(W, H)
    local t = f / 5.0
    local outer_r = 6 + t * 15
    -- Spiky starburst rays
    local rays = 8
    for i = 0, rays - 1 do
      local ang = (i / rays) * math.pi * 2 + f * 0.22
      local len = outer_r * (i % 2 == 0 and 1.15 or 0.78)
      local x1 = cx + math.cos(ang) * len
      local y1 = cy + math.sin(ang) * len
      if f <= 4 then
        G.line(im, cx + math.cos(ang) * (t * 4), cy + math.sin(ang) * (t * 4), x1, y1,
               G.gray(f <= 2 and 245 or 190, math.floor(255 * (1 - t * 0.25))), math.max(1, 3.8 - t * 2.5))
      else
        G.circle(im, x1, y1, 1.5, G.gray(170, 160))
      end
    end
    -- Expanding core puff -> hollow shockwave ring
    if f == 1 then
      G.circle(im, cx, cy, 8, G.gray(180, 220))
      G.circle(im, cx, cy, 5, G.gray(255, 255))
    elseif f == 2 then
      G.circle(im, cx, cy, 13, G.gray(165, 220))
      G.circle(im, cx, cy, 9, G.gray(225, 255))
      G.circle(im, cx, cy, 5, G.gray(255, 255))
    elseif f == 3 then
      G.circle(im, cx, cy, 16, G.gray(145, 200))
      G.circle(im, cx, cy, 12, G.gray(215, 230))
      G.circle(im, cx, cy, 7, G.gray(0, 0)) -- carve hollow center
      G.circle(im, cx, cy, 3, G.gray(255, 200))
    elseif f == 4 then
      -- Broken shockwave crescent shards instead of dotted wheel
      local segs = { {0,50}, {72,130}, {152,208}, {230,295}, {315,350} }
      for _, sg in ipairs(segs) do
        for a = sg[1], sg[2], 3 do
          local rad = a * math.pi / 180
          local r = 16.5 + math.sin(rad * 3) * 1.2
          G.circle(im, cx + math.cos(rad) * r, cy + math.sin(rad) * r, 1.8, G.gray(205, 195))
          G.px(im, cx + math.cos(rad) * (r + 1), cy + math.sin(rad) * (r + 1), G.gray(255, 220))
        end
      end
      for i = 0, 5 do
        local ang = (i / 6) * math.pi * 2 + 0.4
        G.px(im, cx + math.cos(ang) * 20, cy + math.sin(ang) * 20, G.gray(255, 185))
      end
    else
      for i = 0, 9 do
        local ang = (i / 10) * math.pi * 2 + 0.3
        local r = 17 + (i % 3) * 2
        G.px(im, cx + math.cos(ang) * r, cy + math.sin(ang) * r, G.gray(215, 150))
        G.px(im, cx + math.cos(ang) * (r + 1), cy + math.sin(ang) * (r + 1), G.gray(150, 110))
      end
    end
    G.set_cel(spr, 1, f, im)
  end
  G.add_tag(spr, "play", 1, 5, 14)
  spr:saveAs(app.fs.joinPath(VFX_DIR, "vfx_burst.aseprite"))
  spr:close()
  print("Generated vfx_burst.aseprite")
end

-- =========================================================================
-- 4. VFX: BOLT / STORM (32x96, grayscale/white only, play 5f@16fps)
-- =========================================================================
local function build_vfx_bolt()
  local W, H = 32, 96
  local spr = G.new_sprite(W, H, 5, { "vfx" })
  local spine_sets = {
    { {16,0}, {12,24}, {19,48}, {13,70}, {16,92} },
    { {16,0}, {21,18}, {11,42}, {20,66}, {15,92} },
    { {16,0}, {10,22}, {21,45}, {12,68}, {17,92} },
    { {16,0}, {19,24}, {12,48}, {18,72}, {15,92} },
    { {16,0}, {14,28}, {18,54}, {14,76}, {16,92} },
  }
  local thicks = { 2.5, 4.8, 3.8, 2.2, 1.0 }
  for f = 1, 5 do
    local im = G.new_img(W, H)
    local pts = spine_sets[f]
    local th = thicks[f]
    local alpha = (f == 5) and 150 or 255
    -- Outer glow sheath
    for i = 1, #pts - 1 do
      G.line(im, pts[i][1], pts[i][2], pts[i+1][1], pts[i+1][2], G.gray(145, math.floor(alpha * 0.55)), th + 3)
    end
    -- Mid arc
    for i = 1, #pts - 1 do
      G.line(im, pts[i][1], pts[i][2], pts[i+1][1], pts[i+1][2], G.gray(215, alpha), th + 1)
    end
    -- White-hot core
    for i = 1, #pts - 1 do
      G.line(im, pts[i][1], pts[i][2], pts[i+1][1], pts[i+1][2], G.gray(255, alpha), math.max(1, th - 0.8))
    end
    -- Side branches on peak frames
    if f == 2 or f == 3 then
      G.line(im, pts[2][1], pts[2][2], pts[2][1] - 9, pts[2][2] + 15, G.gray(215, 220), 1.5)
      G.line(im, pts[3][1], pts[3][2], pts[3][1] + 9, pts[3][2] + 14, G.gray(235, 220), 1.5)
      -- Ground impact flare
      G.ellipse(im, pts[5][1], 90, 12, 4, G.gray(175, 210))
      G.ellipse(im, pts[5][1], 90, 7, 2.5, G.gray(255, 255))
    elseif f == 4 then
      G.ellipse(im, pts[5][1], 90, 9, 3, G.gray(165, 160))
    end
    G.set_cel(spr, 1, f, im)
  end
  G.add_tag(spr, "play", 1, 5, 16)
  spr:saveAs(app.fs.joinPath(VFX_DIR, "vfx_bolt.aseprite"))
  spr:close()
  print("Generated vfx_bolt.aseprite")
end

-- =========================================================================
-- 5. VFX: AURA RING (48x48, grayscale/white only, play 4f@10fps)
-- =========================================================================
local function build_vfx_aura()
  local W, H = 48, 48
  local spr = G.new_sprite(W, H, 4, { "vfx" })
  local cx, cy = 24, 30
  for f = 1, 4 do
    local im = G.new_img(W, H)
    local t = (f - 1) / 3.0
    local rx = 14 + t * 5
    local ry = 6 + t * 2
    local alpha = math.floor(255 * (1.0 - t * 0.25))
    -- Ground perspective elliptical aura ring
    for a = 0, 359, 4 do
      local rad = a * math.pi / 180
      local px = cx + math.cos(rad) * rx
      local py = cy + math.sin(rad) * ry
      local bright = (math.sin(rad * 2 + f) > 0) and 255 or 195
      G.circle(im, px, py, 1.5 - t * 0.4, G.gray(bright, alpha))
    end
    -- Inner crisp ring
    for a = 0, 359, 6 do
      local rad = a * math.pi / 180
      G.px(im, cx + math.cos(rad) * (rx - 3), cy + math.sin(rad) * (ry - 1.5), G.gray(235, math.floor(alpha * 0.8)))
    end
    -- Rising energy wisps!
    for i = 0, 5 do
      local ang = (i / 6) * math.pi * 2 + f * 0.65
      local wx = cx + math.cos(ang) * (rx - 1)
      local wy0 = cy + math.sin(ang) * ry
      local wh = 8 + (i % 3) * 4 + f * 2
      G.line(im, wx, wy0, wx, wy0 - wh, G.gray(220, math.floor(alpha * 0.7)), 1.2)
      G.px(im, wx, wy0 - wh, G.gray(255, alpha))
    end
    G.set_cel(spr, 1, f, im)
  end
  G.add_tag(spr, "play", 1, 4, 10)
  spr:saveAs(app.fs.joinPath(VFX_DIR, "vfx_aura.aseprite"))
  spr:close()
  print("Generated vfx_aura.aseprite")
end

build_bg_meadow()
build_vfx_slash()
build_vfx_burst()
build_vfx_bolt()
build_vfx_aura()
