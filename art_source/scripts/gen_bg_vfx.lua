-- Generates CC0 1.0 grayscale tintable VFX .aseprite sources:
--   vfx_slash.aseprite (64x48, play 4f@16fps)
--   vfx_burst.aseprite (48x48, play 5f@14fps)
--   vfx_bolt.aseprite  (32x96, play 5f@16fps)
--   vfx_aura.aseprite  (48x48, play 4f@10fps)

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N

local VFX_DIR = app.fs.joinPath(root_dir, "art_source/vfx")
G.ensure_dir(VFX_DIR)

-- Deterministic periodic hash for seamless horizontal placement
local function hash(n)
  local x = math.sin(n * 127.1 + 311.7) * 43758.5453123
  return x - math.floor(x)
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

build_vfx_slash()
build_vfx_burst()
build_vfx_bolt()
build_vfx_aura()
