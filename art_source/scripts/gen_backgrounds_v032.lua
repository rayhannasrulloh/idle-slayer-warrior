-- Generates CC0 1.0 original parallax backgrounds for all eight zones (v0.3.2).
-- 360x290, layers: sky / clouds / far_mountains / mid_trees / ground.
-- Everything wraps at x = 360. Combat stands on y = 240.
-- Shapes come from periodic noise and uneven spacing, so nothing sits on a grid,
-- and each zone is built around one landmark that explains its name.

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N
local OUT_DIR = app.fs.joinPath(root_dir, "art_source/backgrounds")
G.ensure_dir(OUT_DIR)

local W, H = 360, 290
local FLOOR = 240

-- =========================================================================
-- Periodic noise
-- =========================================================================
local function hash(n)
  local x = math.sin(n * 127.1 + 311.7) * 43758.5453123
  return x - math.floor(x)
end

local function n1(x, cells, seed)
  local u = (x % W) / W * cells
  local i = math.floor(u)
  local f = u - i
  f = f * f * (3 - 2 * f)
  local a, b = hash(i % cells + seed * 57.3), hash((i + 1) % cells + seed * 57.3)
  return a + (b - a) * f
end

local function fbm(x, cells, seed, oct)
  local s, amp, tot = 0, 1, 0
  for o = 0, (oct or 3) - 1 do
    s = s + n1(x, cells * 2 ^ o, seed + o * 3.7) * amp
    tot = tot + amp; amp = amp * 0.5
  end
  return s / tot
end

local function n2(x, y, cells, ys, seed)
  local v = y / ys
  local j = math.floor(v)
  local f = v - j
  f = f * f * (3 - 2 * f)
  local a, b = n1(x, cells, seed + j * 1.31), n1(x, cells, seed + (j + 1) * 1.31)
  return a + (b - a) * f
end

-- =========================================================================
-- Wrapping primitives
-- =========================================================================
local function P(img, x, y, c) G.px_wrap_x(img, x, y, C[c]) end

local function box(img, x, y, w, h, c)
  for yy = 0, h - 1 do for xx = 0, w - 1 do P(img, x + xx, y + yy, c) end end
end

-- Ellipse with a ragged, noisy rim: foliage, clouds, boulders.
local function blob(img, cx, cy, rx, ry, c, rough, seed)
  rough, seed = rough or 0, seed or 0
  for y = math.floor(cy - ry * 1.3), math.ceil(cy + ry * 1.3) do
    for x = math.floor(cx - rx * 1.3), math.ceil(cx + rx * 1.3) do
      local nx, ny = (x - cx) / rx, (y - cy) / ry
      local k = 1
      if rough > 0 then
        local a = (math.atan(ny, nx) + math.pi) * 1.9
        local i = math.floor(a)
        local f = a - i
        k = 1 + ((hash(i % 12 + seed) * (1 - f) + hash((i + 1) % 12 + seed) * f) - 0.5) * rough
      end
      if nx * nx + ny * ny <= k * k then P(img, x, y, c) end
    end
  end
end

local function stroke(img, x0, y0, x1, y1, c, w0, w1)
  w0 = w0 or 1; w1 = w1 or w0
  local steps = math.max(math.abs(x1 - x0), math.abs(y1 - y0), 1)
  for i = 0, steps do
    local t = i / steps
    local x, y, w = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, w0 + (w1 - w0) * t
    if w <= 1.2 then P(img, x, y, c)
    else
      local r = w / 2
      for dy = -math.floor(r), math.floor(r) do
        for dx = -math.floor(r), math.floor(r) do
          if dx * dx + dy * dy <= r * r + 0.3 then P(img, x + dx, y + dy, c) end
        end
      end
    end
  end
end

local function wpoly(img, pts, c)
  local y0, y1 = 1e9, -1e9
  for _, p in ipairs(pts) do y0 = math.min(y0, p[2]); y1 = math.max(y1, p[2]) end
  for y = math.floor(y0), math.ceil(y1) do
    local xs, j = {}, #pts
    for i = 1, #pts do
      local a, b = pts[i], pts[j]
      if (a[2] <= y + 0.5) ~= (b[2] <= y + 0.5) then
        xs[#xs + 1] = a[1] + (y + 0.5 - a[2]) / (b[2] - a[2]) * (b[1] - a[1])
      end
      j = i
    end
    table.sort(xs)
    for i = 1, #xs - 1, 2 do
      for x = math.floor(xs[i] + 0.5), math.floor(xs[i + 1] - 0.5) do P(img, x, y, c) end
    end
  end
end

-- =========================================================================
-- Scenery
-- =========================================================================

-- Bands of colour whose borders wander, with only a thin dither between them.
local function sky_bands(img, cols, bottom)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local v = (y + (fbm(x, 3, 91, 2) - 0.5) * 14) / bottom * (#cols - 1)
      v = math.max(0, math.min(#cols - 1.001, v))
      local i = math.floor(v)
      local t = math.max(0, math.min(1, (v - i - 0.3) / 0.4))
      img:drawPixel(x, y, G.bayer_pick(x, y, t, C[cols[i + 1]], C[cols[math.min(#cols, i + 2)]]))
    end
  end
end

local function stars(img, n, ymax, seed, a, b)
  for i = 1, n do
    P(img, hash(i * 3.1 + seed) * W, 4 + hash(i * 7.3 + seed) ^ 1.4 * ymax, hash(i * 11.7) > 0.7 and a or b)
  end
end

local function halo(img, cx, cy, r0, r1, c)
  for y = -r1, r1 do
    for x = -r1, r1 do
      local d = math.sqrt(x * x + y * y)
      if d > r0 and d <= r1 then
        local th = (G.BAYER4[((cy + y) % 4) + 1][((cx + x) % 4) + 1] + 0.5) / 16
        if (1 - (d - r0) / (r1 - r0)) * 0.8 > th then P(img, cx + x, cy + y, c) end
      end
    end
  end
end

-- Cumulus: puffs on a flat base, lit from the top left.
local function cloud(img, cx, cy, s, cols, seed)
  local n = 5 + math.floor(hash(seed) * 3)
  local puffs = {}
  for i = 0, n - 1 do
    local t = i / (n - 1) * 2 - 1
    local r = s * (0.42 + 0.5 * (1 - t * t)) * (0.75 + 0.5 * hash(seed + i * 2.3))
    puffs[#puffs + 1] = { cx + t * s * 2.1, cy - r * 0.45, r * 1.25, r }
  end
  local layers = { { 0, 0, 1, cols[1] }, { -1, -s * 0.16, 0.9, cols[2] }, { -s * 0.14, -s * 0.34, 0.66, cols[3] } }
  for _, l in ipairs(layers) do
    if l[4] then
      for k, q in ipairs(puffs) do
        for y = math.floor(q[2] - q[4]), math.floor(cy) do
          for x = math.floor(q[1] - q[3]), math.ceil(q[1] + q[3]) do
            local nx, ny = (x - q[1] - l[1]) / (q[3] * l[3]), (y - q[2] - l[2]) / (q[4] * l[3])
            if nx * nx + ny * ny <= 1 then P(img, x, y, l[4]) end
          end
        end
      end
    end
  end
end

-- Mountain range. The lit/shaded border follows each peak down its own crooked
-- spine, which is what makes a ridge look like rock instead of a zigzag line.
local function range(img, o)
  local top = {}
  for x = 0, W - 1 do
    local r = 0
    local amp, tot = 1, 0
    for k = 0, 3 do
      local v = 1 - math.abs(2 * n1(x + 7 * k, o.cells * 2 ^ k, o.seed + k * 5.1) - 1)
      r = r + v * amp; tot = tot + amp; amp = amp * 0.42
    end
    r = r / tot
    for _, pk in ipairs(o.peaks or {}) do
      local d = math.abs((x - pk[1] + W * 1.5) % W - W / 2)
      if d < pk[3] then r = math.max(r, pk[2] * (1 - (d / pk[3]) ^ 1.15) + (r - 0.5) * 0.22) end
    end
    top[x] = o.base - r * o.h
  end
  local function T(x) return top[math.floor(x) % W] end
  for x = 0, W - 1 do
    local t0 = math.floor(top[x])
    for y = t0, o.bottom or 246 do
      local d = y - t0
      local wig = (n2(x, y, o.grain or 24, 11, o.seed + 9) - 0.5)
      local sx = x + wig * (5 + math.min(d, 26) * 0.5)
      local slope = T(sx + 3) - T(sx - 3)
      local v = -slope * 0.16 + wig * 0.75
      local c = o.cols[2]
      if v > 0.28 then c = o.cols[3] elseif v < -0.22 then c = o.cols[1] end
      if o.snow then
        local line = o.snow * (0.55 + n2(x, y, 40, 7, o.seed + 4) * 0.9) * math.max(0, (o.base - t0) / o.h - 0.25) * 1.6
        if d < line then c = v > -0.12 and o.snow_cols[1] or o.snow_cols[2] end
      end
      if d <= 1 and o.rim and v > -0.1 then c = o.rim end
      local pix = C[c]
      if o.haze then
        local t = (y - (o.haze_y or o.base - 20)) / (o.haze_len or 45)
        if t > 0 then pix = G.bayer_pick(x, y, math.min(1, t), pix, C[o.haze]) end
      end
      img:drawPixel(x, math.max(0, y), pix)
    end
  end
  return T
end

-- Rolling ground swell; returns its height function so props can stand on it.
local function hills(img, o)
  local function f(x) return math.floor(o.y - (fbm(x, o.cells, o.seed, 3) - 0.5) * 2 * o.amp + 0.5) end
  for x = 0, W - 1 do
    local t0 = f(x)
    for y = t0, 250 do
      local d = y - t0
      local v = n2(x + d * 0.8, y, 30, 5, o.seed + 2)
      local c = o.cols[2]
      if d < 2 + v * 3 then c = o.cols[3] elseif d > 7 + v * 12 then c = o.cols[1] end
      img:drawPixel(x, y, C[c])
    end
  end
  return f
end

local function pine(img, x, base, h, cols, seed, snow)
  local lean = (hash(seed) - 0.5) * h * 0.08
  stroke(img, x, base, x, base - 5, cols.trunk, 3, 2)
  local y, tier = base - 4, 0
  local top = base - h
  while y > top do
    local t = (y - top) / h
    local span = math.max(1, t * h * 0.3 * (0.8 + hash(seed + tier * 3.1) * 0.45))
    local th = math.max(4, h * 0.17 * (0.85 + hash(seed + tier) * 0.3))
    for d = 0, th do
      local s = span * (d / th) ^ 0.75
      local cx = x + lean * (1 - t)
      for dx = -math.floor(s + 0.5), math.floor(s + 0.5) do
        local droop = math.abs(dx) / math.max(1, span) * 2.4
        local c = dx < -s * 0.15 and cols.lit or cols.dark
        if snow and d < th * 0.45 + hash(dx * 1.7 + seed + tier) * 2 and dx < s * 0.5 then c = snow end
        P(img, cx + dx, y - th + d + droop, c)
      end
    end
    y = y - th * 0.58; tier = tier + 1
  end
end

-- Broadleaf tree: forked trunk under clumps of leaves lit from the top left.
local function oak(img, x, base, h, cols, seed)
  local cy = base - h * 0.68
  stroke(img, x, base, x + (hash(seed) - 0.5) * 6, cy, cols.trunk, h * 0.11, h * 0.07)
  stroke(img, x, base - h * 0.28, x - h * 0.2, cy, cols.trunk, 3, 1.5)
  stroke(img, x, base - h * 0.32, x + h * 0.2, cy + 2, cols.trunk, 3, 1.5)
  local cl = {}
  for i = 0, 6 do
    local a = i / 7 * math.pi * 2 + hash(seed + i)
    local rr = i == 6 and 0 or h * 0.22
    cl[#cl + 1] = { x + math.cos(a) * rr * 1.35, cy + math.sin(a) * rr * 0.75, h * (0.17 + hash(seed + i * 5) * 0.07) }
  end
  for k, q in ipairs(cl) do blob(img, q[1], q[2] + 2, q[3] * 1.15, q[3], cols.dark, 0.4, seed + k) end
  for k, q in ipairs(cl) do blob(img, q[1] - 1, q[2] - 1, q[3] * 0.9, q[3] * 0.72, cols.mid, 0.5, seed + k * 2) end
  for k, q in ipairs(cl) do
    if q[2] <= cy + 2 then blob(img, q[1] - q[3] * 0.3, q[2] - q[3] * 0.35, q[3] * 0.48, q[3] * 0.32, cols.lit, 0.6, seed + k * 3) end
  end
end

local function dead_tree(img, x, base, h, c, seed, lit)
  local function br(x0, y0, a, len, w, depth)
    local x1, y1 = x0 + math.cos(a) * len, y0 + math.sin(a) * len
    stroke(img, x0, y0, x1, y1, c, w, math.max(1, w * 0.65))
    if lit and w > 2 then stroke(img, x0 - w / 2, y0, x1 - w / 3, y1, lit, 1) end
    if depth > 0 then
      br(x1, y1, a - 0.35 - hash(seed + depth) * 0.5, len * 0.66, w * 0.62, depth - 1)
      br(x1, y1, a + 0.3 + hash(seed + depth * 7) * 0.55, len * 0.6, w * 0.6, depth - 1)
    end
  end
  br(x, base, -math.pi / 2 + (hash(seed) - 0.5) * 0.35, h * 0.42, h * 0.11, 3)
end

local function rock(img, x, base, w, h, cols, seed)
  local pts, lit = {}, {}
  for i = 0, 7 do
    local a = math.pi + i / 7 * math.pi
    local k = 0.82 + hash(seed + i) * 0.36
    pts[#pts + 1] = { x + math.cos(a) * w * k, base + math.sin(a) * h * k }
  end
  wpoly(img, pts, cols[1])
  for i = 1, 5 do lit[i] = { pts[i][1] + 1, pts[i][2] + 1 } end
  lit[6] = { x - w * 0.1, base - h * 0.35 }
  wpoly(img, lit, cols[2])
  if cols[3] then for i = 2, 4 do stroke(img, pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], cols[3], 1) end end
end

-- Grass, ferns, frost: short curved blades in uneven clumps.
local function tufts(img, n, yfn, hmin, hmax, cols, seed)
  for i = 1, n do
    local x = hash(i * 4.7 + seed) * W
    if n1(x, 9, seed + 3) > 0.35 then
      local h = hmin + hash(i * 9.1 + seed) * (hmax - hmin)
      local bend = (hash(i * 2.9 + seed) - 0.5) * h * 0.9
      for k = 0, h do P(img, x + bend * (k / h) ^ 2, yfn(x) - k, cols[k > h * 0.55 and 2 or 1]) end
    end
  end
end

-- Natural floor: uneven lip, soil in drifting strata, scattered stones.
local function soil(img, o)
  for x = 0, W - 1 do
    local lip = 237 + math.floor(fbm(x, 14, o.seed, 2) * 2.6)
    local edge = 243 + math.floor(fbm(x, 22, o.seed + 5, 2) * 6)
    for y = lip, H - 1 do
      local c
      if y == lip then c = o.top[1]
      elseif y < edge then c = (y - lip < 3) and o.top[2] or o.top[3]
      else
        local v = n2(x, y, 15, 4, o.seed + 8) + (y - 262) / 46
        c = v > 1.02 and o.deep[2] or (v > 0.72 and o.deep[1] or (v > 0.4 and o.dirt[2] or o.dirt[1]))
      end
      img:drawPixel(x, y, C[c])
    end
  end
  for i = 1, o.stones or 22 do
    local x, y = hash(i * 5.3 + o.seed) * W, 249 + hash(i * 8.9 + o.seed) * 16
    local r = 1.5 + hash(i * 3.7 + o.seed) * 3
    blob(img, x, y, r * 1.5, r * 0.8, o.stone[1], 0.4, i)
    blob(img, x - 0.5, y - 0.8, r * 1.1, r * 0.45, o.stone[2], 0.3, i)
  end
end

-- Worn flagstones of uneven width, for the zones people built.
local function paving(img, o)
  for x = 0, W - 1 do for y = 237, H - 1 do
    img:drawPixel(x, y, C[y > 272 and o.deep[2] or o.deep[1]])
  end end
  for x = 0, W - 1 do
    P(img, x, 237, o.lip[1]); P(img, x, 238, o.lip[2]); P(img, x, 239, o.lip[2])
    for y = 240, 242 do P(img, x, y, o.lip[3]) end
  end
  local rows = { { 243, 9 }, { 253, 8 }, { 262, 7 } }
  for r, q in ipairs(rows) do
    local x, k = -hash(r * 3 + o.seed) * 20, 0
    local x_end = x + W
    while x < x_end - 1 do
      local w = 15 + hash(k * 2.7 + r * 13 + o.seed) * 22
      if x + w > x_end - 12 then w = x_end - x end
      local tone = hash(k * 5.1 + r * 7 + o.seed)
      local c = tone > 0.62 and o.tile[3] or (tone > 0.25 and o.tile[2] or o.tile[1])
      if not (r == 3 and tone < 0.45) then
        box(img, x + 1, q[1], math.floor(w) - 1, q[2], c)
        box(img, x + 1, q[1], math.floor(w) - 1, 1, o.tile[4])
        P(img, x + 1, q[1], o.deep[1]); P(img, x + w - 1, q[1], o.deep[1])
        if tone > 0.8 then stroke(img, x + w * 0.3, q[1], x + w * 0.5, q[1] + q[2] - 2, o.deep[1], 1) end
      end
      x = x + w; k = k + 1
    end
  end
end

-- Castle tower with uneven masonry; roof: "cone", "flat" or "broken".
local function tower(img, x, base, w, h, cols, roof, seed, win)
  local top = base - h
  for y = top, base do
    for dx = 0, w - 1 do
      local t = dx / w
      local c = t < 0.28 and cols[3] or (t < 0.68 and cols[2] or cols[1])
      if hash(math.floor(y / 4) * 7 + math.floor((dx + (math.floor(y / 4) % 2) * 3) / 6) * 13 + seed) > 0.88 then c = cols[1] end
      if roof == "broken" and y < top + hash(math.floor(dx / 3) + seed) * w * 0.7 then c = nil end
      if c then P(img, x + dx, y, c) end
    end
  end
  if roof == "cone" then
    local rh = w * 1.25
    for d = 0, rh do
      local s = (d / rh) ^ 1.15 * (w / 2 + 3)
      for dx = -s, s do P(img, x + w / 2 + dx, top - rh + d, dx < -s * 0.2 and cols.roof[2] or cols.roof[1]) end
    end
    stroke(img, x + w / 2, top - rh, x + w / 2, top - rh - 5, cols[1], 1)
  elseif roof == "flat" then
    box(img, x - 2, top - 3, w + 4, 4, cols[2]); box(img, x - 2, top - 3, w + 4, 1, cols[3])
    for dx = -2, w, 5 do box(img, x + dx, top - 6, 3, 3, cols[2]); P(img, x + dx, top - 6, cols[3]) end
  end
  for i = 1, win or 0 do
    local wx, wy = x + math.floor(w * (0.3 + hash(seed + i * 3) * 0.3)), top + 8 + (i - 1) * (h - 14) / math.max(1, win) + hash(seed + i) * 5
    box(img, wx, wy, 3, 5, cols.glow); P(img, wx + 1, wy - 1, cols.glow); P(img, wx, wy, cols[1])
  end
end

local function column(img, x, base, w, h, cols, seed, broken)
  for y = base - h, base do
    for dx = 0, w - 1 do
      local jag = broken and hash(dx * 1.3 + seed) * 7 or 0
      if y > base - h + jag then
        P(img, x + dx, y, (dx % 3 == 2) and cols[1] or (dx < w * 0.55 and cols[3] or cols[2]))
      end
    end
  end
  box(img, x - 2, base - 3, w + 4, 4, cols[2]); box(img, x - 2, base - 3, w + 4, 1, cols[3])
  if not broken then box(img, x - 3, base - h - 3, w + 6, 4, cols[2]); box(img, x - 3, base - h - 3, w + 6, 1, cols[3]) end
end

local function torch(img, x, y)
  stroke(img, x, y, x, y + 7, N.bark, 2)
  halo(img, math.floor(x), math.floor(y - 3), 4, 10, N.red0)
  blob(img, x, y - 3, 3, 4.5, N.orange, 0.4, x); blob(img, x, y - 2, 1.6, 2.6, N.sun)
end

local function save(name, L)
  local names = { "sky", "clouds", "far_mountains", "mid_trees", "ground" }
  local spr = G.new_sprite(W, H, 1, names)
  for i, n in ipairs(names) do G.set_cel(spr, i, 1, L[n]) end
  spr:saveAs(app.fs.joinPath(OUT_DIR, name .. ".aseprite")); spr:close()
  print("Generated " .. name)
end

local function layers()
  local L = {}
  for _, n in ipairs({ "sky", "clouds", "far_mountains", "mid_trees", "ground" }) do L[n] = G.new_img(W, H) end
  return L, L.sky, L.clouds, L.far_mountains, L.mid_trees, L.ground
end

-- =========================================================================
-- 1. Sunlit Meadow: a bright morning, rolling farmland, a windmill on the hill
-- =========================================================================
do
  local L, sky, clouds, far, mid, ground = layers()
  sky_bands(sky, { N.sky1, N.azure, N.azure, N.cyan, N.silver, N.sun }, 200)
  halo(sky, 268, 74, 13, 34, N.sun); blob(sky, 268, 74, 14, 14, N.sun); blob(sky, 267, 73, 11, 11, N.white)
  for i, q in ipairs({ { 40, 82, 13 }, { 128, 62, 9 }, { 196, 100, 15 }, { 305, 112, 10 } }) do
    cloud(clouds, q[1], q[2], q[3], { N.steel2, N.silver, N.white }, i * 7.7)
  end
  range(far, { cells = 4, seed = 3, base = 190, h = 78, cols = { N.sky1, N.azure, N.steel2 }, rim = N.silver, snow = 13,
    snow_cols = { N.white, N.steel2 }, haze = N.cyan, haze_y = 160, haze_len = 60 })
  hills(far, { y = 196, amp = 13, cells = 4, seed = 8, cols = { N.moss, N.moss, N.leaf } })
  for i = 0, 17 do
    local x = hash(i * 2.3 + 4) * W
    blob(far, x, 199 - hash(i) * 5, 5 + hash(i * 3) * 5, 5, N.moss, 0.5, i); blob(far, x - 1, 197 - hash(i) * 5, 3.5, 3, N.leaf, 0.5, i)
  end
  local f = hills(mid, { y = 219, amp = 11, cells = 3, seed = 21, cols = { N.moss, N.leaf, N.sprout } })
  -- Windmill
  local wx = 92
  local wb = f(wx) + 3
  wpoly(mid, { { wx - 11, wb }, { wx - 7, wb - 36 }, { wx + 7, wb - 36 }, { wx + 11, wb } }, N.steel1)
  wpoly(mid, { { wx - 11, wb }, { wx - 7, wb - 36 }, { wx, wb - 36 }, { wx - 1, wb } }, N.silver)
  wpoly(mid, { { wx - 10, wb - 35 }, { wx, wb - 48 }, { wx + 10, wb - 35 } }, N.red0)
  wpoly(mid, { { wx - 10, wb - 35 }, { wx, wb - 48 }, { wx, wb - 35 } }, N.red1)
  box(mid, wx - 3, wb - 9, 6, 10, N.bark); box(mid, wx - 2, wb - 24, 4, 5, N.sky0)
  for k = 0, 3 do
    local a = 0.45 + k * math.pi / 2
    local cx, cy = wx, wb - 37
    local dx, dy = math.cos(a), math.sin(a)
    for t = 6, 27 do for s = 0, 5 do P(mid, cx + dx * t - dy * s, cy + dy * t + dx * s, (t % 5 == 0 or s == 5) and N.leather or N.white) end end
    stroke(mid, cx, cy, cx + dx * 28, cy + dy * 28, N.wood, 2, 1)
  end
  blob(mid, wx, wb - 37, 2.4, 2.4, N.bark)
  local leaf = { trunk = N.bark, dark = N.moss, mid = N.leaf, lit = N.sprout }
  for i, q in ipairs({ { 24, 48 }, { 52, 34 }, { 176, 56 }, { 206, 38 }, { 290, 44 }, { 318, 60 }, { 349, 36 } }) do
    oak(mid, q[1], f(q[1]) + 6, q[2], leaf, i * 4.4)
  end
  -- Leaning farm fence
  for i = 0, 6 do
    local x = 226 + i * 9
    local y = f(x) + 7
    stroke(mid, x, y, x + hash(i) * 2 - 1, y - 9, N.wood, 2)
    if i < 6 then
      stroke(mid, x, y - 7, x + 9, f(x + 9), N.leather, 1); stroke(mid, x, y - 3, x + 9, f(x + 9) + 4, N.leather, 1)
    end
  end
  soil(ground, { seed = 5, top = { N.sprout, N.leaf, N.moss }, dirt = { N.wood, N.leather }, deep = { N.bark, N.dusk }, stone = { N.steel0, N.steel2 } })
  tufts(ground, 130, function() return 239 end, 2, 6, { N.leaf, N.sprout }, 2)
  for i = 0, 15 do
    local x, y = hash(i * 6.1 + 2) * W, 233 + hash(i * 2.2) * 3
    local c = ({ N.red1, N.sun, N.white })[i % 3 + 1]
    stroke(ground, x, 238, x, y, N.moss, 1)
    P(ground, x - 1, y, c); P(ground, x + 1, y, c); P(ground, x, y - 1, c); P(ground, x, y + 1, c); P(ground, x, y, N.gold)
  end
  save("bg_meadow", L)
end

-- =========================================================================
-- 2. Mossy Hollow: inside an old forest, misty light between mossy giants
-- =========================================================================
do
  local L, sky, clouds, far, mid, ground = layers()
  sky_bands(sky, { N.pine, N.pine, N.moss, N.leaf, N.moss, N.pine }, 225)
  -- Sunbeams slanting through a break in the canopy
  for i, q in ipairs({ { 150, 16 }, { 196, 30 }, { 246, 14 }, { 96, 12 } }) do
    for y = 0, 225 do
      local w = q[2] * (0.5 + y / 160)
      for dx = 0, w do
        local x = q[1] + dx - y * 0.34
        if 0.75 * (1 - y / 250) * (1 - math.abs(dx / w * 2 - 1) * 0.55) > (G.BAYER4[(y % 4) + 1][(math.floor(x) % 4) + 1] + 0.5) / 16 then
          P(sky, x, y, (y > 70 and i == 2) and N.sprout or N.leaf)
        end
      end
    end
  end
  -- Low mist drifts
  for i, q in ipairs({ { 60, 176, 26 }, { 170, 188, 30 }, { 300, 180, 24 } }) do
    for k = -3, 3 do
      for x = -q[3] * 2, q[3] * 2 do
        local yy = q[2] + k + math.sin(x * 0.09 + i) * 3
        if math.abs(x) < q[3] * 2 - math.abs(k) * 12 and G.BAYER4[(math.floor(yy) % 4) + 1][((q[1] + x) % 4) + 1] < 7 then P(clouds, q[1] + x, yy, N.sprout) end
      end
    end
  end
  local function trunk(img, x, w, cols, seed, roots)
    for y = 0, 246 do
      local sway = math.sin(y * 0.018 + seed) * w * 0.35 + math.sin(y * 0.05 + seed * 2) * 1.5
      local flare = math.max(0, (y - 195) / 50) ^ 2 * w * 0.55
      local half = w / 2 * (0.86 + 0.14 * math.sin(y * 0.07 + seed)) + flare
      for dx = -math.floor(half), math.floor(half) do
        local t = dx / half
        local bark = hash(math.floor((dx + sway) / 2.5) * 3.3 + math.floor(y / 13 + dx * 0.2) + seed)
        local c = t < -0.45 and cols[3] or (t < 0.35 and cols[2] or cols[1])
        if bark > 0.78 then c = cols[1] end
        P(img, x + sway + dx, y, c)
      end
      if cols[4] and hash(math.floor(y / 6) + seed) > 0.4 then
        for d = 0, 2 + hash(y + seed) * 3 do P(img, x + sway - half + d, y, cols[4]) end
      end
    end
    if roots then
      for s = -1, 1, 2 do stroke(img, x + s * w * 0.6, 226, x + s * w * 1.5, 243, cols[2], w * 0.35, 2) end
    end
  end
  for i, q in ipairs({ { 16, 11 }, { 62, 8 }, { 101, 13 }, { 150, 7 }, { 262, 9 }, { 289, 14 }, { 338, 8 } }) do
    trunk(far, q[1], q[2], { N.pine, N.moss, N.moss }, i * 2.9)
  end
  hills(far, { y = 212, amp = 9, cells = 5, seed = 14, cols = { N.pine, N.pine, N.moss } })
  local bark = { N.ink, N.pine, N.moss, N.leaf } -- green-black, so brown bosses stand out
  trunk(mid, 42, 25, bark, 1.2, true); trunk(mid, 256, 31, bark, 4.1, true); trunk(mid, 330, 17, bark, 7.7, true)
  stroke(mid, 262, 92, 304, 66, N.pine, 9, 4); stroke(mid, 36, 104, 2, 84, N.pine, 8, 3)
  -- Fallen mossy log
  stroke(mid, 122, 233, 196, 224, N.bark, 15, 12); stroke(mid, 124, 233, 194, 224, N.wood, 9, 6); stroke(mid, 122, 228, 194, 219, N.moss, 6, 4); stroke(mid, 124, 225, 176, 219, N.leaf, 2)
  blob(mid, 121, 233, 5, 7.5, N.wood); blob(mid, 121, 233, 3, 5, N.leather); blob(mid, 121, 233, 1.2, 2.2, N.bark)
  -- Canopy
  for x = 0, W - 1 do for y = 0, math.floor(8 + n1(x, 6, 33) * 28) do P(mid, x, y, N.pine) end end
  for i = 0, 34 do
    local x = i * 10.6 + hash(i) * 9
    local y = 4 + n1(x, 6, 33) * 30
    blob(mid, x, y, 16, 13, N.pine, 0.5, i)
  end
  for i = 0, 40 do
    local x = i * 9 + hash(i * 3) * 8
    blob(mid, x, n1(x, 6, 33) * 28 - 1, 10, 8, i % 3 == 0 and N.leaf or N.moss, 0.6, i * 2)
  end
  for i = 0, 9 do -- hanging vines
    local x, len = hash(i * 7.7 + 1) * W, 22 + hash(i * 3.1) * 46
    for y = 0, len do
      P(mid, x + math.sin(y * 0.12 + i) * 2, 22 + y, N.moss)
      if y % 5 == 0 then P(mid, x + 1 + math.sin(y * 0.12 + i) * 2, 22 + y, N.leaf); P(mid, x - 1 + math.sin(y * 0.12 + i) * 2, 23 + y, N.leaf) end
    end
  end
  -- Mushrooms at the roots, ferns on the floor
  for i, q in ipairs({ { 72, 13 }, { 80, 8 }, { 214, 16 }, { 224, 10 }, { 304, 11 } }) do
    local x, h = q[1], q[2]
    stroke(mid, x, 241, x + 1, 241 - h, N.silver, 3, 2)
    for d = 0, h * 0.5 do
      local s = math.sqrt(math.max(0, 1 - (1 - d / (h * 0.5)) ^ 2)) * h * 0.65
      for dx = -s, s do P(mid, x + 1 + dx, 241 - h * 1.35 + d, dx < -s * 0.2 and N.cyan or N.azure) end
    end
    P(mid, x - 1, 241 - h * 1.1, N.white); P(mid, x + 3, 241 - h, N.white)
  end
  for i = 0, 11 do
    local x = hash(i * 5.9 + 3) * W
    for s = -2, 2 do
      for k = 0, 13 do
        local px, py = x + s * k * 0.55, 241 - math.sin(k / 13 * 2.2) * (13 - math.abs(s) * 2.5)
        P(mid, px, py, N.leaf); if k % 2 == 0 then P(mid, px, py + 1, N.moss); P(mid, px, py - 1, N.sprout) end
      end
    end
  end
  soil(ground, { seed = 12, top = { N.sprout, N.moss, N.pine }, dirt = { N.bark, N.wood }, deep = { N.bark, N.ink }, stone = { N.pine, N.leaf } })
  tufts(ground, 90, function() return 239 end, 2, 5, { N.moss, N.sprout }, 7)
  save("bg_hollow", L)
end

-- =========================================================================
-- 3. Ashen Ridge: an erupting volcano over burnt woodland
-- =========================================================================
do
  local L, sky, clouds, far, mid, ground = layers()
  sky_bands(sky, { N.abyss, N.wine, N.wine, N.red0, N.red1, N.orange }, 205)
  for i, q in ipairs({ { 70, 60, 14 }, { 190, 44, 10 }, { 300, 78, 12 } }) do
    cloud(clouds, q[1], q[2], q[3], { N.abyss, N.dusk, N.slate }, i * 5.1)
  end
  -- Volcano: concave slopes, open crater, lava running down
  local vx, vt = 214, 92
  -- Smoke column and glow: on the volcano's own layer, so they stay over the crater
  halo(far, vx, vt - 4, 6, 46, N.orange)
  for i = 0, 13 do
    local t = i / 13
    local x, y, r = vx + t * t * 62 + math.sin(i * 1.7) * 4, vt - 6 - t * 88, 7 + t * 17
    blob(far, x, y, r * 1.2, r, N.dusk, 0.4, i); blob(far, x - r * 0.3, y + r * 0.2, r * 0.7, r * 0.55, t < 0.35 and N.red0 or N.slate, 0.5, i * 2)
  end
  for y = vt, 246 do
    local t = (y - vt) / 130
    local half = 17 + t ^ 1.7 * 128
    for dx = -math.floor(half), math.floor(half) do
      local wig = n2(vx + dx, y, 26, 9, 6) - 0.5
      local v = -dx / half + wig * 1.5
      local lip = vt + math.floor(n1(vx + dx, 50, 3) * 5)
      if y >= lip then P(far, vx + dx, y, v > 0.45 and N.steel0 or (v > -0.15 and N.slate or N.dusk)) end
    end
  end
  blob(far, vx, vt + 3, 14, 3, N.orange); blob(far, vx, vt + 3, 9, 1.8, N.sun)
  for i, q in ipairs({ { -3, 1, 96 }, { 7, 2.6, 62 }, { -9, 4.4, 44 } }) do
    local x = vx + q[1]
    for k = 0, q[3] do
      x = x + math.sin(k * 0.13 + q[2]) * 0.8 + q[1] * 0.045
      local w = k < q[3] * 0.4 and 2 or 1
      for s = -w, w do P(far, x + s, vt + 5 + k, math.abs(s) == w and N.red1 or (k < q[3] * 0.6 and N.sun or N.orange)) end
    end
  end
  range(far, { cells = 5, seed = 17, base = 214, h = 44, cols = { N.abyss, N.dusk, N.slate }, rim = N.red1 })
  local f = hills(mid, { y = 222, amp = 9, cells = 4, seed = 31, cols = { N.ink, N.abyss, N.wine } })
  for i, q in ipairs({ { 22, 74 }, { 66, 46 }, { 148, 60 }, { 262, 40 }, { 296, 82 }, { 344, 50 } }) do
    dead_tree(mid, q[1], f(q[1]) + 5, q[2], N.ink, i * 3.3, N.wine)
  end
  for i, q in ipairs({ { 98, 15, 13 }, { 116, 9, 8 }, { 196, 13, 10 }, { 240, 18, 15 } }) do
    rock(mid, q[1], 243, q[2], q[3] * 1.4, { N.abyss, N.dusk, N.red0 }, i * 2.2)
  end
  soil(ground, { seed = 23, top = { N.steel0, N.slate, N.dusk }, dirt = { N.abyss, N.dusk }, deep = { N.abyss, N.ink }, stone = { N.dusk, N.steel0 }, stones = 26 })
  for i = 0, 8 do -- lava cracks that branch and wander
    local x, y = hash(i * 9.7 + 6) * W, 246 + hash(i * 3) * 6
    for k = 0, 10 + hash(i) * 14 do
      P(ground, x, y, k % 5 < 3 and N.orange or N.sun); P(ground, x, y + 1, N.red0)
      x = x + 1; y = math.max(244, math.min(264, y + math.floor(hash(k * 2.1 + i * 17) * 3) - 1))
    end
  end
  save("bg_ridge", L)
end

-- =========================================================================
-- 4. Obsidian Keep: one great castle on its rock, seen from the outer wall
-- =========================================================================
do
  local L, sky, clouds, far, mid, ground = layers()
  sky_bands(sky, { N.ink, N.abyss, N.dusk, N.violet0, N.violet1, N.violet0 }, 215)
  stars(sky, 60, 130, 2, N.white, N.steel1)
  halo(sky, 86, 76, 20, 40, N.violet1); blob(sky, 86, 76, 21, 21, N.steel2); blob(sky, 84, 74, 18, 18, N.silver)
  for _, q in ipairs({ { 79, 70, 4 }, { 92, 79, 5 }, { 84, 84, 3 }, { 91, 67, 2 } }) do blob(sky, q[1], q[2], q[3], q[3] * 0.85, N.steel2) end
  for i, q in ipairs({ { 120, 96, 11 }, { 250, 66, 13 }, { 20, 118, 9 } }) do cloud(clouds, q[1], q[2], q[3], { N.abyss, N.dusk, N.slate }, i * 8.3) end
  range(far, { cells = 5, seed = 41, base = 210, h = 46, cols = { N.abyss, N.dusk, N.slate } })
  -- Castle rock and keep
  wpoly(far, { { 142, 246 }, { 156, 206 }, { 170, 196 }, { 184, 178 }, { 292, 178 }, { 304, 192 }, { 322, 204 }, { 338, 246 } }, N.abyss)
  for i = 0, 26 do local x = 156 + hash(i) * 162; stroke(far, x, 184 + hash(i * 3) * 24, x + hash(i * 5) * 9 - 4, 206 + hash(i * 7) * 28, N.dusk, 2, 1) end
  local st = { N.ink, N.abyss, N.slate, roof = { N.ink, N.violet0 }, glow = N.sun }
  tower(far, 226, 182, 26, 96, st, "cone", 3, 4)
  tower(far, 204, 182, 17, 66, st, "cone", 7, 2); tower(far, 256, 182, 19, 74, st, "cone", 9, 3)
  tower(far, 184, 184, 15, 40, st, "flat", 12, 1); tower(far, 280, 184, 16, 46, st, "flat", 15, 1)
  box(far, 196, 156, 90, 28, N.abyss); box(far, 196, 156, 90, 1, N.slate)
  for x = 196, 284, 6 do box(far, x, 152, 3, 4, N.abyss); P(far, x, 152, N.slate) end
  for y = 0, 17 do local s = y < 6 and math.sqrt(36 - (6 - y) ^ 2) or 6; for dx = -s, s do P(far, 239 + dx, 166 + y, N.ink) end end
  for k = -2, 2 do stroke(far, 239 + k * 2, 170, 239 + k * 2, 183, N.steel0, 1) end
  for _, x in ipairs({ 222, 256 }) do box(far, x, 162, 3, 5, N.sun) end
  -- Outer wall in front, some merlons knocked off
  local st2 = { N.ink, N.abyss, N.dusk }
  for x = 0, W - 1 do
    local top = 211 - ((x % 15 < 8) and 6 or 0) + (hash(math.floor(x / 15) + 3) > 0.75 and 5 or 0)
    for y = top, 246 do
      local row = math.floor((y - 200) / 6)
      local bx = math.floor((x + row % 2 * 7) / 13)
      local tone = hash(bx * 3.1 + row * 11)
      local seam = (y - 200) % 6 == 0 or (x + row % 2 * 7) % 13 == 0
      P(mid, x, y, y == top and N.steel0 or (seam and N.ink or (tone > 0.6 and N.dusk or N.abyss)))
    end
  end
  tower(mid, 10, 246, 34, 78, st2, "flat", 21, 0); tower(mid, 318, 246, 28, 62, st2, "broken", 25, 0)
  for i, x in ipairs({ 27, 176, 282 }) do -- torn banners
    local y0 = i == 1 and 178 or 214
    stroke(mid, x - 7, y0, x + 7, y0, N.bronze, 1)
    for d = 0, 24 do for dx = -5, 5 do
      if d < 19 + hash(dx + i * 9) * 6 then P(mid, x + dx + math.sin(d * 0.3 + i), y0 + 1 + d, dx < -1 and N.red0 or N.wine) end
    end end
    blob(mid, x, y0 + 10, 2.5, 3.5, N.gold)
  end
  for _, x in ipairs({ 68, 154, 214, 304 }) do torch(mid, x, 224) end
  paving(ground, { seed = 4, lip = { N.steel2, N.steel1, N.steel0 }, tile = { N.dusk, N.slate, N.steel0, N.steel1 }, deep = { N.abyss, N.ink } })
  save("bg_keep", L)
end

-- =========================================================================
-- 5. Frostfang Pass: snowy gorge under an aurora
-- =========================================================================
do
  local L, sky, clouds, far, mid, ground = layers()
  sky_bands(sky, { N.ink, N.abyss, N.sky0, N.sky0, N.sky1, N.azure }, 210)
  stars(sky, 80, 140, 6, N.white, N.steel2)
  for k = 0, 1 do -- aurora: hanging curtains, bright at the lower hem
    for x = 0, W - 1 do
      local y1 = (k == 0 and 82 or 58) + math.sin(x / W * math.pi * 4 + k * 2) * 13 + math.sin(x / W * math.pi * 10 + k) * 4
      local len = 22 + n1(x, 60, 5 + k) * 34
      for d = 0, len do
        local t = 1 - d / len
        if t * (0.45 + n1(x, 90, 8 + k) * 0.55) > (G.BAYER4[(math.floor(y1 - d) % 4) + 1][(x % 4) + 1] + 0.5) / 16 then
          P(sky, x, y1 - d, d < 5 and N.sprout or (d < len * 0.55 and (k == 0 and N.leaf or N.azure) or (k == 0 and N.azure or N.violet1)))
        end
      end
    end
  end
  for i, q in ipairs({ { 90, 138, 9 }, { 270, 126, 11 } }) do cloud(clouds, q[1], q[2], q[3], { N.sky1, N.steel1, N.steel2 }, i * 3.7) end
  range(far, { cells = 4, seed = 52, base = 206, h = 112, peaks = { { 62, 1.02, 74 }, { 270, 1.12, 88 } }, cols = { N.sky0, N.sky1, N.azure }, rim = N.white,
    snow = 46, snow_cols = { N.white, N.steel2 }, haze = N.azure, haze_y = 184, haze_len = 60 })
  local f = hills(mid, { y = 217, amp = 12, cells = 3, seed = 61, cols = { N.steel1, N.steel2, N.white } })
  local pc = { trunk = N.bark, dark = N.pine, lit = N.moss }
  for i, q in ipairs({ { 14, 58 }, { 34, 38 }, { 52, 66 }, { 118, 44 }, { 136, 30 }, { 226, 50 }, { 243, 70 }, { 262, 40 }, { 334, 48 } }) do
    pine(mid, q[1], f(q[1]) + 7, q[2], pc, i * 5.7, N.silver)
  end
  -- Ice fangs that give the pass its name
  for i, q in ipairs({ { 166, 15, 44, -9 }, { 183, 11, 28, 6 }, { 152, 9, 20, -7 }, { 300, 13, 36, 9 }, { 314, 8, 20, 6 } }) do
    local x, w, h, lean = q[1], q[2], q[3], q[4]
    local b = f(x) + 12
    wpoly(mid, { { x - w * 0.6, b }, { x - w * 0.35 + lean * 0.4, b - h * 0.55 }, { x + lean, b - h }, { x + w * 0.4 + lean * 0.3, b - h * 0.4 }, { x + w * 0.6, b } }, N.azure)
    wpoly(mid, { { x - w * 0.5, b }, { x - w * 0.3 + lean * 0.4, b - h * 0.55 }, { x + lean, b - h }, { x + lean * 0.4, b - h * 0.4 }, { x, b } }, N.cyan)
    stroke(mid, x - w * 0.2, b - h * 0.3, x + lean, b - h, N.white, 1)
  end
  for x = 0, W - 1 do -- drift in front of every base
    local y0 = 233 - math.floor(fbm(x, 6, 71, 2) * 9)
    for y = y0, 246 do P(mid, x, y, y < y0 + 2 and N.white or (n2(x, y, 30, 4, 2) > 0.62 and N.steel2 or N.silver)) end
  end
  soil(ground, { seed = 66, top = { N.white, N.silver, N.steel2 }, dirt = { N.azure, N.steel1 }, deep = { N.sky1, N.sky0 }, stone = { N.sky1, N.cyan } })
  save("bg_frostfang", L)
end

-- =========================================================================
-- 6. Sunken Bastion: a drowned fortress on the sea bed
-- =========================================================================
do
  local L, sky, clouds, far, mid, ground = layers()
  sky_bands(sky, { N.cyan, N.azure, N.azure, N.sky1, N.sky1, N.sky0 }, 215)
  for i = 0, 26 do -- rippling surface
    local x, y, w = hash(i * 3.9) * W, hash(i * 7.1) * 18, 6 + hash(i) * 16
    for k = 0, w do P(sky, x + k, y + math.sin(k * 0.4 + i) * 1.2, N.silver) end
  end
  for i, q in ipairs({ { 40, 15, 0.35 }, { 118, 26, 0.42 }, { 214, 12, 0.3 }, { 286, 30, 0.38 } }) do -- fanned light shafts
    for y = 6, 200 do
      local w = q[2] * (0.4 + y / 170)
      local fade = 0.7 * (1 - y / 135)
      for dx = 0, w do
        if fade * (1 - math.abs(dx / w * 2 - 1) * 0.6) > (G.BAYER4[(y % 4) + 1][(math.floor(q[1] + dx - y * q[3]) % 4) + 1] + 0.5) / 16 then
          P(sky, q[1] + dx - y * q[3], y, N.cyan)
        end
      end
    end
  end
  -- A shoal, drifting with the cloud layer
  for i = 0, 22 do
    local a, r = hash(i * 2.7) * 6.28, hash(i * 5.3) ^ 0.5
    local x, y = 250 + math.cos(a) * r * 34, 112 + math.sin(a) * r * 12
    for k = 0, 3 do P(clouds, x + k, y, N.sky0) end
    P(clouds, x + 1, y - 1, N.sky0); P(clouds, x + 5, y - 1, N.sky0); P(clouds, x + 5, y + 1, N.sky0); P(clouds, x + 4, y, N.sky0)
  end
  range(far, { cells = 5, seed = 77, base = 218, h = 40, cols = { N.sky0, N.sky0, N.sky1 } })
  -- The bastion: gatehouse between two towers, one of them fallen in
  local st = { N.sky0, N.sky1, N.azure, roof = { N.sky0, N.sky1 }, glow = N.sprout }
  box(far, 118, 164, 116, 74, N.sky1)
  for y = 164, 238 do for x = 118, 233 do
    local row = math.floor(y / 7)
    if y % 7 == 0 or (x + row % 2 * 6) % 15 == 0 then if hash(x * 0.3 + row) > 0.35 then P(far, x, y, N.sky0) end
    elseif hash(math.floor((x + row % 2 * 6) / 15) * 3 + row * 7) > 0.8 then P(far, x, y, N.azure) end
  end end
  for x = 118, 230, 9 do if hash(x) > 0.25 then box(far, x, 158, 5, 6, N.sky1); box(far, x, 158, 5, 1, N.azure) end end
  tower(far, 98, 240, 27, 118, st, "flat", 5, 3); tower(far, 226, 240, 30, 86, st, "broken", 8, 2)
  tower(far, 158, 166, 20, 36, st, "cone", 11, 1)
  for y = 0, 40 do local s = y < 15 and math.sqrt(225 - (15 - y) ^ 2) or 15; for dx = -s, s do P(far, 170 + dx, 198 + y, N.ink) end end
  for k = -2, 2 do stroke(far, 170 + k * 6, 202 + math.abs(k) * 3, 170 + k * 6, 214 + hash(k + 9) * 10, N.steel0, 1) end
  for i = 0, 8 do -- weed hanging off the wall tops
    local x = 100 + hash(i * 4) * 150
    for y = 0, 12 + hash(i) * 16 do P(far, x + math.sin(y * 0.3 + i), 166 + y, N.moss) end
  end
  hills(far, { y = 232, amp = 6, cells = 4, seed = 83, cols = { N.sky0, N.sky1, N.sky1 } })
  -- Near ruins
  local cc = { N.sky1, N.steel1, N.steel2 }
  column(mid, 38, 243, 13, 74, cc, 3, false); column(mid, 76, 243, 13, 46, cc, 6, true); column(mid, 296, 243, 14, 60, cc, 9, true)
  wpoly(mid, { { 32, 168 }, { 72, 158 }, { 76, 163 }, { 35, 175 } }, N.steel1); stroke(mid, 33, 168, 72, 158, N.steel2, 1)
  stroke(mid, 236, 238, 276, 228, N.steel0, 13); stroke(mid, 236, 234, 274, 224, N.steel2, 3); blob(mid, 235, 238, 4, 6.5, N.steel2); blob(mid, 235, 238, 2, 4, N.steel1)
  for i, q in ipairs({ { 18, 62 }, { 26, 44 }, { 104, 54 }, { 112, 70 }, { 121, 40 }, { 204, 36 }, { 322, 76 }, { 332, 52 }, { 341, 64 } }) do
    for y = 0, q[2] do -- kelp with paired leaves
      local x = q[1] + math.sin(y * 0.09 + i * 1.3) * (2 + y * 0.05)
      P(mid, x, 242 - y, N.moss); P(mid, x + 1, 242 - y, N.leaf)
      if y % 7 == 3 then local s = (math.floor(y / 7) % 2 == 0) and 1 or -1; for k = 1, 5 do P(mid, x + s * k, 242 - y - k * 0.7, k < 3 and N.leaf or N.sprout) end end
    end
  end
  local function coral(x, y, a, len, w, c, seed, d)
    local x1, y1 = x + math.cos(a) * len, y + math.sin(a) * len
    stroke(mid, x, y, x1, y1, c, w)
    if d > 0 then coral(x1, y1, a - 0.5 - hash(seed) * 0.2, len * 0.7, w * 0.75, c, seed + 1, d - 1); coral(x1, y1, a + 0.45 + hash(seed + 2) * 0.2, len * 0.72, w * 0.75, c, seed + 3, d - 1) end
  end
  coral(58, 243, -1.6, 9, 4, N.red1, 1, 2); coral(154, 243, -1.45, 11, 4, N.orange, 5, 2); coral(222, 243, -1.7, 7, 3, N.orchid, 8, 2); coral(284, 243, -1.5, 10, 4, N.red1, 12, 2)
  for i, q in ipairs({ { 138, 12, 9 }, { 180, 9, 6 }, { 260, 8, 6 }, { 350, 12, 10 } }) do rock(mid, q[1], 243, q[2], q[3] * 1.3, { N.sky0, N.steel0, N.azure }, i * 3) end
  soil(ground, { seed = 88, top = { N.sun, N.skin1, N.skin0 }, dirt = { N.leather, N.skin0 }, deep = { N.wood, N.sky0 }, stone = { N.steel0, N.steel2 }, stones = 14 })
  for i = 0, 9 do -- starfish and shells
    local x, y = hash(i * 6.7 + 1) * W, 246 + hash(i * 2.9) * 10
    if i % 3 == 0 then for k = 0, 4 do stroke(ground, x, y, x + math.cos(k * 1.257 - 1.57) * 3, y + math.sin(k * 1.257 - 1.57) * 2.4, N.red1, 1) end
    else blob(ground, x, y, 2.6, 1.8, N.white); P(ground, x, y, N.orchid); P(ground, x - 1, y + 1, N.steel2) end
  end
  save("bg_sunken", L)
end

-- =========================================================================
-- 7. Stormspire Heights: rock pillars above a sea of cloud, a lightning tower
-- =========================================================================
do
  local L, sky, clouds, far, mid, ground = layers()
  sky_bands(sky, { N.ink, N.abyss, N.dusk, N.slate, N.steel0, N.steel1 }, 225)
  for i = 0, 11 do -- storm ceiling
    local x = i * 31 + hash(i * 3) * 18
    blob(sky, x, 8 + hash(i) * 12, 34, 17, N.abyss, 0.35, i); blob(sky, x - 5, 13 + hash(i * 5) * 12, 22, 8, N.dusk, 0.5, i * 2)
  end
  for i, q in ipairs({ { 50, 74, 13 }, { 170, 92, 10 }, { 300, 66, 15 } }) do cloud(clouds, q[1], q[2], q[3], { N.abyss, N.dusk, N.slate }, i * 6.1) end
  -- Weathered pillars: bulging, tilted, flat-topped, each one different
  local function pillar(img, x, base, w, h, cols, seed, grass)
    for y = base - h, base do
      local t = (base - y) / h
      local half = w / 2 * (1.25 - t * 0.55 + (n1(y * 3 + seed * 40, 40, seed) - 0.5) * 0.5)
      local cx = x + math.sin(t * 2.4 + seed) * w * 0.18
      for dx = -math.floor(half), math.floor(half) do
        local strata = n1(y * 5 + dx * 0.8, 60, seed + 3)
        local v = dx / half + (hash(math.floor(dx / 3) + math.floor(y / 9) * 5 + seed) - 0.5) * 0.7
        local c = v < -0.35 and cols[3] or (v < 0.35 and cols[2] or cols[1])
        if strata > 0.82 then c = cols[1] end
        P(img, cx + dx, y, c)
      end
      if y < base - h + 3 and grass then for dx = -math.floor(half) - 1, math.floor(half) + 1 do P(img, cx + dx, y - 1, y == base - h and grass[2] or grass[1]) end end
    end
  end
  local fc = { N.dusk, N.slate, N.steel0 }
  for i, q in ipairs({ { 24, 26, 92 }, { 58, 15, 58 }, { 138, 21, 108 }, { 160, 14, 66 }, { 262, 28, 84 }, { 318, 18, 118 }, { 340, 12, 60 } }) do
    pillar(far, q[1], 232, q[2], q[3], fc, i * 1.9, { N.steel1, N.steel2 })
  end
  -- Stormspire itself: a spiralled tower drawing the lightning
  local sx = 212
  pillar(far, sx, 236, 46, 62, { N.abyss, N.dusk, N.slate }, 9.3)
  for y = 82, 178 do
    local half = 6 + (y - 82) * 0.075
    for dx = -math.floor(half), math.floor(half) do
      local band = (y + math.floor(dx * 0.8)) % 15 < 2
      P(far, sx + dx, y, band and N.gold or (dx < -half * 0.3 and N.steel0 or (dx < half * 0.4 and N.dusk or N.abyss)))
    end
  end
  box(far, sx - 10, 80, 21, 4, N.steel0); wpoly(far, { { sx - 8, 80 }, { sx, 54 }, { sx + 8, 80 } }, N.dusk); wpoly(far, { { sx - 8, 80 }, { sx, 54 }, { sx - 1, 80 } }, N.steel0)
  stroke(far, sx, 56, sx, 40, N.gold, 2); blob(far, sx, 40, 3, 3, N.sun); halo(far, sx, 40, 3, 13, N.cyan)
  for _, q in ipairs({ { -2, 96 }, { 1, 118 }, { -3, 142 }, { 1, 163 } }) do box(far, sx + q[1], q[2], 3, 5, N.sun) end
  -- Sea of cloud between the far pillars and the near ledge
  for k = 0, 2 do
    for i = 0, 8 do
      local x, y = i * 40 + hash(i * 3 + k * 40) * 30 + k * 13, 212 + k * 13 + hash(i + k * 7) * 6
      cloud(mid, x, y, 11 + hash(i * 5 + k * 9) * 6, ({ { N.dusk, N.slate, N.steel0 }, { N.slate, N.steel0, N.steel1 }, { N.slate, N.steel1, N.steel2 } })[k + 1], i * 3.7 + k * 20)
    end
    for x = 0, W - 1 do for y = 212 + k * 13 + math.floor(n1(x, 9, k + 60) * 5), 248 do P(mid, x, y, ({ N.slate, N.steel0, N.steel1 })[k + 1]) end end
  end
  pillar(mid, 108, 250, 26, 62, { N.ink, N.abyss, N.slate }, 3.1, { N.moss, N.leaf }); pillar(mid, 288, 250, 32, 46, { N.ink, N.abyss, N.slate }, 5.7, { N.moss, N.leaf })
  pine(mid, 104, 191, 26, { trunk = N.bark, dark = N.pine, lit = N.moss }, 4)
  dead_tree(mid, 292, 206, 34, N.ink, 8)
  -- Rope bridge posts and sagging rope along the ledge
  local posts = { 14, 58, 150, 196, 244, 340 }
  for i, x in ipairs(posts) do
    stroke(mid, x, 242, x + (hash(i) - 0.5) * 4, 220, N.wood, 3, 2); P(mid, x, 219, N.leather)
    local nx = posts[i % #posts + 1]; if nx < x then nx = nx + W end
    if i ~= 3 then for t = 0, nx - x do local u = t / (nx - x); P(mid, x + t, 223 + math.sin(u * math.pi) * 9, N.leather) end end
  end
  soil(ground, { seed = 97, top = { N.steel2, N.steel1, N.steel0 }, dirt = { N.slate, N.steel0 }, deep = { N.dusk, N.abyss }, stone = { N.dusk, N.steel1 }, stones = 30 })
  tufts(ground, 50, function() return 239 end, 2, 5, { N.moss, N.leaf }, 15)
  save("bg_stormspire", L)
end

-- =========================================================================
-- 8. Abyssal Throne: a colossal throne beneath a black sun
-- =========================================================================
do
  local L, sky, clouds, far, mid, ground = layers()
  sky_bands(sky, { N.ink, N.abyss, N.wine, N.wine, N.red0, N.red1 }, 225)
  stars(sky, 34, 100, 8, N.orchid, N.red1)
  local ex, ey = 196, 76
  for i = 0, 29 do -- uneven corona
    local a, r = i / 30 * 6.283, 27 + hash(i * 3.3) * 17
    stroke(sky, ex + math.cos(a) * 22, ey + math.sin(a) * 22, ex + math.cos(a + 0.12) * r, ey + math.sin(a + 0.12) * r, i % 3 == 0 and N.orange or N.red1, 3, 1)
  end
  halo(sky, ex, ey, 24, 52, N.red1); blob(sky, ex, ey, 25, 25, N.orange); blob(sky, ex, ey, 23.5, 23.5, N.sun); blob(sky, ex + 0.5, ey + 0.5, 22, 22, N.ink)
  for i, q in ipairs({ { 50, 70, 12 }, { 130, 112, 9 }, { 310, 88, 14 } }) do cloud(clouds, q[1], q[2], q[3], { N.ink, N.abyss, N.dusk }, i * 9.1) end
  range(far, { cells = 6, seed = 105, base = 214, h = 66, peaks = { { 40, 1.25, 34 }, { 330, 1.35, 38 }, { 96, 0.95, 26 } }, cols = { N.ink, N.abyss, N.dusk }, rim = N.red0 })
  -- Stepped dais
  for k = 0, 5 do
    local hw, y = 38 + k * 11, 186 + k * 9
    box(far, ex - hw, y, hw * 2, 10, N.abyss); box(far, ex - hw, y, hw * 2, 2, k < 2 and N.steel0 or N.slate)
    for i = 0, 3 do stroke(far, ex - hw + hash(i + k * 9) * hw * 2, y + 2, ex - hw + hash(i + k * 9) * hw * 2 + 2, y + 9, N.ink, 1) end
  end
  for k = 0, 5 do box(far, ex - 9 - k, 186 + k * 9, 18 + k * 2, 10, k % 2 == 0 and N.red0 or N.wine); box(far, ex - 9 - k, 186 + k * 9, 18 + k * 2, 1, N.red1) end
  -- Throne: tall winged back, arms, seat, violet jewel
  wpoly(far, { { ex - 21, 187 }, { ex - 24, 132 }, { ex - 34, 108 }, { ex - 20, 116 }, { ex - 13, 98 }, { ex - 7, 112 }, { ex, 88 }, { ex + 7, 112 }, { ex + 13, 98 }, { ex + 20, 116 }, { ex + 34, 108 }, { ex + 24, 132 }, { ex + 21, 187 } }, N.dusk)
  wpoly(far, { { ex - 21, 187 }, { ex - 24, 132 }, { ex - 34, 108 }, { ex - 20, 116 }, { ex - 13, 98 }, { ex - 7, 112 }, { ex, 88 }, { ex - 1, 124 }, { ex - 14, 134 }, { ex - 14, 187 } }, N.steel0)
  wpoly(far, { { ex - 13, 170 }, { ex - 14, 134 }, { ex, 120 }, { ex + 14, 134 }, { ex + 13, 170 } }, N.wine); wpoly(far, { { ex - 10, 168 }, { ex - 11, 136 }, { ex, 125 }, { ex + 2, 168 } }, N.red0)
  blob(far, ex, 113, 4, 5, N.violet1); blob(far, ex - 1, 112, 2, 2.6, N.orchid)
  box(far, ex - 16, 168, 32, 6, N.steel1); box(far, ex - 14, 174, 28, 13, N.abyss)
  for _, s in ipairs({ -1, 1 }) do box(far, ex + s * 22 - 5, 158, 10, 29, s < 0 and N.steel0 or N.dusk); box(far, ex + s * 22 - 6, 155, 12, 4, N.steel1); blob(far, ex + s * 22, 152, 4, 4, N.steel2); P(far, ex + s * 22 - 2, 152, N.ink); P(far, ex + s * 22 + 1, 152, N.ink) end
  -- Broken colonnade
  local cc = { N.ink, N.abyss, N.slate }
  column(mid, 22, 243, 20, 118, cc, 4, true); column(mid, 72, 243, 18, 62, cc, 8, true); column(mid, 292, 243, 20, 96, cc, 15, true); column(mid, 338, 243, 17, 44, cc, 18, true)
  -- Slack chains
  local function chain(x0, y0, x1, y1, sag)
    local n = math.floor(math.abs(x1 - x0) / 5)
    for i = 0, n do
      local t = i / n
      local x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + math.sin(t * math.pi) * sag
      if i % 2 == 0 then box(mid, x, y, 4, 3, N.steel0); P(mid, x + 1, y + 1, N.abyss); P(mid, x + 2, y + 1, N.abyss) else box(mid, x, y + 1, 5, 1, N.steel1) end
    end
  end
  chain(38, 142, 78, 196, 16); chain(302, 164, 382, 146, 34)
  for i, q in ipairs({ { 104, 14, 12 }, { 120, 8, 7 }, { 270, 11, 9 }, { 322, 10, 8 } }) do rock(mid, q[1], 243, q[2], q[3] * 1.3, { N.ink, N.dusk, N.steel0 }, i * 4) end
  -- Skulls among the rubble
  for _, q in ipairs({ { 112, 238 }, { 264, 239 }, { 278, 239 } }) do
    blob(mid, q[1], q[2], 4, 3.6, N.steel2); box(mid, q[1] - 2, q[2] + 2, 5, 3, N.steel2); box(mid, q[1] - 2, q[2], 2, 2, N.ink); box(mid, q[1] + 1, q[2], 2, 2, N.ink)
  end
  for i, x in ipairs({ 142, 250 }) do -- braziers flanking the stair
    stroke(mid, x - 5, 243, x, 226, N.slate, 2); stroke(mid, x + 5, 243, x, 226, N.slate, 2)
    wpoly(mid, { { x - 9, 218 }, { x + 9, 218 }, { x + 5, 227 }, { x - 5, 227 } }, N.steel0); halo(mid, x, 211, 6, 19, N.red1)
    blob(mid, x, 212, 7, 9, N.orange, 0.5, i * 3); blob(mid, x, 214, 4, 5.5, N.sun, 0.4, i * 5)
  end
  paving(ground, { seed = 9, lip = { N.steel1, N.steel0, N.slate }, tile = { N.abyss, N.dusk, N.slate, N.steel0 }, deep = { N.ink, N.ink } })
  for i = 0, 6 do
    local x, y = hash(i * 8.1) * W, 244 + hash(i * 4) * 5
    for k = 0, 8 + hash(i) * 12 do P(ground, x, y, N.red1); x = x + 1; y = math.min(266, y + math.floor(hash(k * 3 + i * 5) * 3) - 0.4) end
  end
  save("bg_abyssal", L)
end
