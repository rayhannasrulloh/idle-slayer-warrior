-- Generates CC0 1.0 v0.3.0 zone content (all original designs; mobs and bosses are in gen_creatures_v032.lua):
--   4 parallax backgrounds (360x290, layers sky / far_mountains / mid_trees / ground)
-- Zones: Frostfang Pass, Sunken Bastion,
--        Stormspire Heights, Abyssal Throne.

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N

local BG_DIR = app.fs.joinPath(root_dir, "art_source/backgrounds")
G.ensure_dir(BG_DIR)

local function hash(n)
  local x = math.sin(n * 127.1 + 311.7) * 43758.5453123
  return x - math.floor(x)
end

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
