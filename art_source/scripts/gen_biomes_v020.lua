-- Generates CC0 1.0 v0.2.0 biome parallax backgrounds and unique zone bosses:
--   bg_hollow.aseprite, bg_ridge.aseprite, bg_keep.aseprite (360x290, 4 seamless layers)
--   mire_colossus.aseprite, ember_titan.aseprite, dread_sentinel.aseprite (80x80, 18 frames)

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N

local BG_DIR = app.fs.joinPath(root_dir, "art_source/backgrounds")
local CHAR_DIR = app.fs.joinPath(root_dir, "art_source/characters")
G.ensure_dir(BG_DIR)
G.ensure_dir(CHAR_DIR)

local function hash(n)
  local x = math.sin(n * 127.1 + 311.7) * 43758.5453123
  return x - math.floor(x)
end

local function ridged_height(x, W, peaks)
  local best = 0
  for _, pk in ipairs(peaks) do
    local dx = math.abs(((x - pk[1] + W * 1.5) % W) - W * 0.5)
    if dx < pk[3] then
      local t = 1.0 - dx / pk[3]
      local crag = math.sin(t * math.pi * 3) * 3.0 * (1.0 - t)
      local h = pk[2] * (t ^ 1.2) + crag
      if h > best then best = h end
    end
  end
  return best
end

-- =========================================================================
-- BIOME 2: bg_hollow.aseprite (Mossy Hollow — deep emerald canopy & spores)
-- =========================================================================
local function build_bg_hollow()
  local W, H = 360, 290
  local sky, far, mid, ground = G.new_img(W, H), G.new_img(W, H), G.new_img(W, H), G.new_img(W, H)
  local two_pi = math.pi * 2 / W

  for y = 0, H - 1 do
    local fy = y / 225.0
    for x = 0, W - 1 do
      local c
      if fy < 0.35 then
        c = G.bayer_pick(x, y, fy / 0.35, C[N.ink], C[N.pine])
      elseif fy < 0.72 then
        c = G.bayer_pick(x, y, (fy - 0.35) / 0.37, C[N.pine], C[N.sky0])
      else
        c = G.bayer_pick(x, y, math.min(1, (fy - 0.72) / 0.30), C[N.sky0], C[N.moss])
      end
      sky:drawPixel(x, y, c)
    end
  end

  -- Soft diagonal canopy light shafts
  for _, sx in ipairs({ 58, 154, 248, 326 }) do
    for y = 0, 232 do
      local cx = sx + math.floor(y * 0.14)
      local hw = 7 + math.floor(y / 38)
      for dx = -hw, hw do
        local falloff = 1.0 - math.abs(dx) / (hw + 1)
        if falloff * 0.35 > (G.BAYER4[(y % 4) + 1][((cx + dx) % 4) + 1] + 0.5) / 16.0 then
          G.px_wrap_x(sky, cx + dx, y, (y < 110) and C[N.moss] or C[N.leaf])
        end
      end
    end
  end

  -- Floating bioluminescent spores
  for i = 1, 46 do
    local sx = math.floor(hash(i * 4.7) * W)
    local sy = math.floor(18 + hash(i * 9.1) * 195)
    local c = (i % 3 == 0) and C[N.cyan] or ((i % 2 == 0) and C[N.sprout] or C[N.sun])
    G.px_wrap_x(sky, sx, sy, c)
    if i % 5 == 0 then G.px_wrap_x(sky, sx + 1, sy, C[N.white]) end
  end

  -- Far ancient giant trunks & misty ridges
  local trunks = { {24,22}, {78,16}, {132,26}, {190,18}, {244,24}, {296,17}, {342,20} }
  for _, tr in ipairs(trunks) do
    local tx, tw = tr[1], tr[2]
    for y = 0, 246 do
      local sway = math.floor(math.sin(y * 0.025 + tx) * 4)
      local w_at = tw + math.floor(math.max(0, y - 160) * 0.12)
      for dx = -math.floor(w_at/2), math.floor(w_at/2) do
        local c = (dx < -w_at * 0.2) and C[N.sky0] or ((dx > w_at * 0.25) and C[N.ink] or C[N.pine])
        G.px_wrap_x(far, tx + sway + dx, y, c)
      end
    end
  end
  -- Canopy foliage overhang at top
  for x = 0, W - 1 do
    local a = x * two_pi
    local bot = math.floor(38 + math.sin(a * 4) * 10 + math.sin(a * 9 + 1.2) * 5)
    for y = 0, bot do
      far:drawPixel(x, y, (y > bot - 4) and C[N.moss] or ((y > bot - 12) and C[N.pine] or C[N.abyss]))
    end
  end

  -- Mid layer: rolling mossy mounds, shrine lantern, glowing mushrooms & hanging vines
  for x = 0, W - 1 do
    local a = x * two_pi
    local hill = math.floor(216 - math.sin(a * 3 + 0.5) * 12 - math.sin(a * 7 + 1.8) * 5)
    for y = hill, 248 do
      mid:drawPixel(x, y, (y <= hill + 2) and C[N.sprout] or ((y <= hill + 8) and C[N.moss] or C[N.pine]))
    end
    -- Hanging vines across upper/mid canopy
    if x % 19 == 0 then
      local vlen = 24 + math.floor(hash(x * 1.7) * 55)
      for y = 0, vlen do
        local vx = x + math.floor(math.sin(y * 0.15 + x) * 1.5)
        G.px_wrap_x(mid, vx, y, (y % 6 == 0) and C[N.leaf] or C[N.pine])
      end
      G.px_wrap_x(mid, x, vlen + 1, C[N.cyan])
    end
  end
  -- Giant glowing mushrooms
  for _, sh in ipairs({ {52,216,12}, {168,210,15}, {272,218,11}, {332,214,13} }) do
    local mx, my, mr = sh[1], sh[2], sh[3]
    G.rect_wrap_x(mid, mx - 2, my - 12, 4, 18, C[N.steel1])
    G.ellipse(mid, mx, my - 13, mr, 6, C[N.azure])
    G.ellipse(mid, mx, my - 14, mr - 2, 4, C[N.cyan])
    G.px_wrap_x(mid, mx - 4, my - 15, C[N.white])
    G.px_wrap_x(mid, mx + 3, my - 14, C[N.white])
  end

  -- Ground (y=240): lush sprout moss + damp bark earth + mossy stones
  for x = 0, W - 1 do
    local gt = 236 + math.floor(hash(x * 0.9) * 2.1)
    for y = gt, 241 do ground:drawPixel(x, y, (y == gt) and C[N.sprout] or C[N.leaf]) end
    for y = 242, 246 do ground:drawPixel(x, y, (y == 242 and hash(x * 2.1) > 0.4) and C[N.leaf] or C[N.moss]) end
    for y = 247, 263 do
      local n = hash(x * 2.9 + y * 4.3)
      ground:drawPixel(x, y, (n > 0.65) and C[N.wood] or ((n < 0.28) and C[N.pine] or C[N.bark]))
    end
    for y = 264, H - 1 do
      ground:drawPixel(x, y, G.bayer_pick(x, y, math.min(1, (y - 264) / 24), C[N.bark], C[N.ink]))
    end
  end
  for i = 0, 14 do
    local sx = i * 24 + math.floor(hash(i * 5.2) * 8)
    local sw = 8 + (i % 5) * 2
    G.rect_wrap_x(ground, sx, 248 + (i % 3) * 3, sw, 4, C[N.pine])
    G.rect_wrap_x(ground, sx + 1, 248 + (i % 3) * 3, sw - 2, 2, C[N.moss])
    if i % 3 == 0 then G.px_wrap_x(ground, sx + 3, 247 + (i % 3) * 3, C[N.cyan]) end
  end

  local spr = G.new_sprite(W, H, 1, { "sky", "far_mountains", "mid_trees", "ground" })
  G.set_cel(spr, 1, 1, sky); G.set_cel(spr, 2, 1, far); G.set_cel(spr, 3, 1, mid); G.set_cel(spr, 4, 1, ground)
  spr:saveAs(app.fs.joinPath(BG_DIR, "bg_hollow.aseprite")); spr:close()
  print("Generated bg_hollow.aseprite")
end

-- =========================================================================
-- BIOME 3: bg_ridge.aseprite (Ashen Ridge — volcanic dusk & lava veins)
-- =========================================================================
local function build_bg_ridge()
  local W, H = 360, 290
  local sky, far, mid, ground = G.new_img(W, H), G.new_img(W, H), G.new_img(W, H), G.new_img(W, H)
  local two_pi = math.pi * 2 / W

  for y = 0, H - 1 do
    local fy = y / 228.0
    for x = 0, W - 1 do
      local c
      if fy < 0.30 then
        c = G.bayer_pick(x, y, fy / 0.30, C[N.ink], C[N.wine])
      elseif fy < 0.62 then
        c = G.bayer_pick(x, y, (fy - 0.30) / 0.32, C[N.wine], C[N.red0])
      elseif fy < 0.86 then
        c = G.bayer_pick(x, y, (fy - 0.62) / 0.24, C[N.red0], C[N.orange])
      else
        c = G.bayer_pick(x, y, math.min(1, (fy - 0.86) / 0.20), C[N.orange], C[N.gold])
      end
      sky:drawPixel(x, y, c)
    end
  end

  -- Blood-amber sun low on horizon
  local mx, my = 110, 128
  for dy = -34, 34 do
    for dx = -34, 34 do
      local d = math.sqrt(dx*dx + dy*dy)
      if d <= 34 and d > 20 then
        local falloff = 1.0 - (d - 20) / 14.0
        if falloff * 0.6 > (G.BAYER4[((my + dy) % 4) + 1][((mx + dx) % 4) + 1] + 0.5) / 16.0 then
          G.px_wrap_x(sky, mx + dx, my + dy, C[N.orange])
        end
      end
    end
  end
  G.circle(sky, mx, my, 20, C[N.gold])
  G.circle(sky, mx, my - 2, 15, C[N.sun])

  -- Multi-puff volcanic ash clouds & drifting ember sparks
  local ridge_clouds = {
    { x=44,  y=64, puffs={ {-24,3,18,6}, {-4,-3,24,9}, {20,2,20,7} } },
    { x=182, y=52, puffs={ {-30,4,22,7}, {-6,-3,28,10}, {22,1,24,8}, {38,5,14,5} } },
    { x=298, y=78, puffs={ {-22,3,18,6}, {2,-3,24,9}, {24,2,18,6} } },
  }
  for _, cl in ipairs(ridge_clouds) do
    for _, pf in ipairs(cl.puffs) do
      local cx, cy, rx, ry = cl.x + pf[1], cl.y + pf[2], pf[3], pf[4]
      for dy = -ry, ry do
        for dx = -rx, rx do
          if (dx*dx)/(rx*rx) + (dy*dy)/(ry*ry) <= 1.0 then
            local col = (dy < -ry * 0.3) and C[N.red0] or ((dy > ry * 0.35) and C[N.abyss] or C[N.wine])
            G.px_wrap_x(sky, cx + dx, cy + dy, col)
          end
        end
      end
    end
  end
  for i = 1, 52 do
    local sx = math.floor(hash(i * 6.3) * W)
    local sy = math.floor(20 + hash(i * 11.7) * 200)
    G.px_wrap_x(sky, sx, sy, (i % 3 == 0) and C[N.sun] or C[N.orange])
  end

  -- Jagged obsidian volcano peaks with glowing magma vents
  local back_peaks = { {30,82,66}, {108,68,58}, {188,96,76}, {268,72,62}, {336,64,54} }
  local front_peaks = { {68,56,56}, {148,50,48}, {228,62,60}, {308,54,52}, {12,44,44} }
  for x = 0, W - 1 do
    local hb = ridged_height(x, W, back_peaks)
    local lit = hb >= ridged_height((x - 1) % W, W, back_peaks)
    local y0 = math.floor(172 - hb)
    for y = y0, 246 do
      if y <= y0 + 2 then
        far:drawPixel(x, y, lit and C[N.orange] or C[N.wine])
      elseif y < y0 + 20 then
        far:drawPixel(x, y, lit and C[N.red0] or C[N.abyss])
      else
        far:drawPixel(x, y, G.bayer_pick(x, y, math.min(1, (y - y0 - 20) / 52), C[N.wine], C[N.abyss]))
      end
    end
    local hf = ridged_height(x, W, front_peaks)
    local yf = math.floor(208 - hf)
    for y = yf, 248 do
      far:drawPixel(x, y, (y <= yf + 1) and C[N.red1] or ((y < yf + 16) and C[N.dusk] or C[N.abyss]))
    end
  end
  -- Glowing caldera stream on tall central peak (x=188)
  G.line(far, 188, 78, 194, 150, C[N.orange], 2)
  G.line(far, 188, 78, 192, 130, C[N.sun], 1)

  -- Mid ridges + charred dead trees
  for x = 0, W - 1 do
    local a = x * two_pi
    local hill = math.floor(218 - math.sin(a * 2 + 1.1) * 11 - math.sin(a * 5 + 0.4) * 6)
    for y = hill, 248 do
      mid:drawPixel(x, y, (y <= hill + 1) and C[N.leather] or ((y <= hill + 10) and C[N.bark] or C[N.wine]))
    end
  end
  for _, tx in ipairs({ 36, 94, 162, 232, 294, 342 }) do
    local by = 212
    G.rect_wrap_x(mid, tx - 1, by - 28, 3, 34, C[N.ink])
    G.line(mid, tx, by - 18, tx - 10, by - 28, C[N.ink], 2)
    G.line(mid, tx, by - 14, tx + 9, by - 24, C[N.ink], 2)
    G.px_wrap_x(mid, tx - 10, by - 28, C[N.orange])
    G.px_wrap_x(mid, tx + 9, by - 24, C[N.red1])
  end

  -- Ground (y=240): charred obsidian crust with organic branching lava veins
  for x = 0, W - 1 do
    local gt = 237 + math.floor(hash(x * 0.8) * 1.9)
    for y = gt, 243 do ground:drawPixel(x, y, (y == gt) and C[N.leather] or ((y <= 240) and C[N.bark] or C[N.dusk])) end
    for y = 244, 263 do
      local n = hash(x * 3.1 + y * 6.1)
      ground:drawPixel(x, y, (n > 0.72) and C[N.bark] or ((n < 0.25) and C[N.ink] or C[N.abyss]))
    end
    for y = 264, H - 1 do
      ground:drawPixel(x, y, G.bayer_pick(x, y, math.min(1, (y - 264) / 22), C[N.wine], C[N.ink]))
    end
  end
  -- Organic zig-zag magma cracks & basalt stones
  local cracks = {
    {{14,251},{24,254},{35,250},{46,256}},
    {{82,256},{96,252},{110,257}},
    {{156,249},{168,255},{179,253},{192,258}},
    {{234,254},{248,250},{260,255}},
    {{304,250},{318,256},{332,252},{344,257}},
  }
  for _, cr in ipairs(cracks) do
    for i = 1, #cr - 1 do
      G.line(ground, cr[i][1], cr[i][2], cr[i+1][1], cr[i+1][2], C[N.red1], 2)
      G.line(ground, cr[i][1], cr[i][2], cr[i+1][1], cr[i+1][2], C[N.orange], 1)
    end
    G.px_wrap_x(ground, cr[2][1], cr[2][2], C[N.sun])
  end
  for i = 0, 12 do
    local sx = i * 28 + math.floor(hash(i * 4.4) * 10)
    G.rect_wrap_x(ground, sx, 246 + (i % 3) * 4, 8 + (i % 4) * 2, 3, C[N.dusk])
    G.rect_wrap_x(ground, sx + 1, 246 + (i % 3) * 4, 5 + (i % 4) * 2, 1, C[N.steel0])
  end

  local spr = G.new_sprite(W, H, 1, { "sky", "far_mountains", "mid_trees", "ground" })
  G.set_cel(spr, 1, 1, sky); G.set_cel(spr, 2, 1, far); G.set_cel(spr, 3, 1, mid); G.set_cel(spr, 4, 1, ground)
  spr:saveAs(app.fs.joinPath(BG_DIR, "bg_ridge.aseprite")); spr:close()
  print("Generated bg_ridge.aseprite")
end

-- =========================================================================
-- BIOME 4: bg_keep.aseprite (Obsidian Keep — stormy violet citadel)
-- =========================================================================
local function build_bg_keep()
  local W, H = 360, 290
  local sky, far, mid, ground = G.new_img(W, H), G.new_img(W, H), G.new_img(W, H), G.new_img(W, H)

  for y = 0, H - 1 do
    local fy = y / 224.0
    for x = 0, W - 1 do
      local c
      if fy < 0.35 then
        c = G.bayer_pick(x, y, fy / 0.35, C[N.ink], C[N.abyss])
      elseif fy < 0.72 then
        c = G.bayer_pick(x, y, (fy - 0.35) / 0.37, C[N.abyss], C[N.violet0])
      else
        c = G.bayer_pick(x, y, math.min(1, (fy - 0.72) / 0.28), C[N.violet0], C[N.dusk])
      end
      sky:drawPixel(x, y, c)
    end
  end

  -- Eerie orchid-rimmed full moon
  local mx, my = 278, 58
  for dy = -28, 28 do
    for dx = -28, 28 do
      local d = math.sqrt(dx*dx + dy*dy)
      if d <= 28 and d > 15 then
        local falloff = 1.0 - (d - 15) / 13.0
        if falloff * 0.55 > (G.BAYER4[((my + dy) % 4) + 1][((mx + dx) % 4) + 1] + 0.5) / 16.0 then
          G.px_wrap_x(sky, mx + dx, my + dy, C[N.violet1])
        end
      end
    end
  end
  G.circle(sky, mx, my, 15, C[N.orchid])
  G.circle(sky, mx - 2, my - 2, 12, C[N.silver])
  G.circle(sky, mx - 3, my - 3, 9, C[N.white])

  -- Distant lightning fork
  G.line(sky, 88, 0, 78, 42, C[N.silver], 2)
  G.line(sky, 78, 42, 92, 78, C[N.white], 1)
  G.line(sky, 92, 78, 76, 122, C[N.orchid], 1)

  -- Stars
  for i = 1, 38 do
    local sx = math.floor(hash(i * 5.9) * W)
    local sy = math.floor(8 + hash(i * 8.3) * 110)
    G.px_wrap_x(sky, sx, sy, (i % 4 == 0) and C[N.orchid] or C[N.silver])
  end

  -- Gothic citadel towers & pointed spires
  local towers = {
    {22,30,118}, {68,20,92}, {122,38,142}, {178,24,104}, {226,34,132}, {286,22,96}, {334,26,112}
  }
  for _, tw in ipairs(towers) do
    local tx, w, h = tw[1], tw[2], tw[3]
    local top_y = 240 - h
    G.rect_wrap_x(far, tx - math.floor(w/2), top_y, w, h + 10, C[N.abyss])
    G.rect_wrap_x(far, tx - math.floor(w/2) + 2, top_y, 3, h + 10, C[N.slate])
    -- Pointed gothic roof spire
    for dy = 0, 32 do
      local span = math.floor((w * 0.55) * (dy / 32))
      for dx = -span, span do
        G.px_wrap_x(far, tx + dx, top_y - 32 + dy, (dx < 0) and C[N.violet0] or C[N.ink])
      end
    end
    -- Glowing lancet windows
    G.rect_wrap_x(far, tx - 2, top_y + 18, 4, 10, C[N.orchid])
    G.rect_wrap_x(far, tx - 1, top_y + 20, 2, 6, C[N.white])
    G.rect_wrap_x(far, tx - 2, top_y + 44, 4, 8, C[N.violet1])
  end

  -- Mid layer: ruined bastion walls, crenellations & crimson banners
  G.rect_wrap_x(mid, 0, 206, W, 44, C[N.ink])
  for x = 0, W - 1, 14 do
    G.rect_wrap_x(mid, x, 198, 9, 10, C[N.dusk])
    G.rect_wrap_x(mid, x, 198, 8, 2, C[N.steel0])
  end
  for _, bx in ipairs({ 48, 152, 256, 336 }) do
    G.rect_wrap_x(mid, bx - 4, 208, 9, 24, C[N.wine])
    G.rect_wrap_x(mid, bx - 3, 209, 6, 18, C[N.red0])
    G.rect_wrap_x(mid, bx - 1, 212, 2, 10, C[N.gold])
  end
  -- Glowing arcane portal archway at x=196
  G.rect_wrap_x(mid, 182, 178, 28, 62, C[N.dusk])
  G.ellipse(mid, 196, 184, 11, 12, C[N.ink])
  G.rect_wrap_x(mid, 185, 184, 22, 54, C[N.ink])
  G.ellipse(mid, 196, 192, 6, 8, C[N.violet1])
  G.ellipse(mid, 196, 192, 3, 5, C[N.orchid])

  -- Ground (y=240): dark slate dungeon cobblestones + arcane seam glints
  for x = 0, W - 1 do
    for y = 237, 242 do ground:drawPixel(x, y, (y == 237) and C[N.steel1] or C[N.steel0]) end
    for y = 243, 263 do
      local brick = ((math.floor(x / 18) + math.floor(y / 7)) % 2 == 0)
      local seam = (y % 7 == 0) or ((x + (math.floor(y / 7) % 2) * 9) % 18 == 0)
      ground:drawPixel(x, y, seam and C[N.ink] or (brick and C[N.dusk] or C[N.abyss]))
    end
    for y = 264, H - 1 do
      ground:drawPixel(x, y, G.bayer_pick(x, y, math.min(1, (y - 264) / 22), C[N.abyss], C[N.ink]))
    end
  end
  for i = 0, 11 do
    local rx = i * 30 + 8
    G.px_wrap_x(ground, rx, 249, C[N.orchid])
    G.px_wrap_x(ground, rx + 1, 249, C[N.violet1])
  end

  local spr = G.new_sprite(W, H, 1, { "sky", "far_mountains", "mid_trees", "ground" })
  G.set_cel(spr, 1, 1, sky); G.set_cel(spr, 2, 1, far); G.set_cel(spr, 3, 1, mid); G.set_cel(spr, 4, 1, ground)
  spr:saveAs(app.fs.joinPath(BG_DIR, "bg_keep.aseprite")); spr:close()
  print("Generated bg_keep.aseprite")
end

-- =========================================================================
-- Shared 18-frame boss helper (idle 1..4, walk 5..8, slam 9..13, dead 14..18)
-- =========================================================================
local BOSS_FRAMES = {
  { dy=0,  pulse=0.0 },
  { dy=-1, pulse=0.8 },
  { dy=-2, pulse=1.4 },
  { dy=-1, pulse=0.6 },
  { dy=-1, leg_l=-4, leg_r=4,  fl_y=49, fr_y=52, pulse=0.5 },
  { dy=0,  leg_l=-1, leg_r=1,  fl_y=51, fr_y=50, pulse=0.9 },
  { dy=-1, leg_l=4,  leg_r=-4, fl_y=53, fr_y=48, pulse=0.5 },
  { dy=0,  leg_l=1,  leg_r=-1, fl_y=51, fr_y=50, pulse=0.2 },
  { dx=1,  dy=-1, fl_x=22, fl_y=36, fr_x=60, fr_y=38, pulse=1.0 },
  { dx=2,  dy=-3, fl_x=24, fl_y=20, fr_x=62, fr_y=24, pulse=1.8 },
  { dx=-4, dy=4,  fl_x=18, fl_y=64, fr_x=56, fr_y=56, pulse=2.2, slam_peak=true },
  { dx=-3, dy=3,  fl_x=19, fl_y=63, fr_x=57, fr_y=55, pulse=1.2 },
  { dx=-1, dy=1,  fl_x=21, fl_y=56, fr_x=60, fr_y=52, pulse=0.5 },
  { dead=1 }, { dead=2 }, { dead=3 }, { dead=4 }, { dead=5 },
}

local function build_themed_boss(filename, cfg)
  local W, H = 80, 80
  local spr = G.new_sprite(W, H, #BOSS_FRAMES, { "body", "core_glow" })
  for idx, opts in ipairs(BOSS_FRAMES) do
    local body, glow = G.new_img(W, H), G.new_img(W, H)
    local cx = 40 + (opts.dx or 0)
    local by = opts.dy or 0
    local dead = opts.dead or 0
    local pulse = opts.pulse or 0

    if dead > 0 then
      local drop = math.min(dead * 6, 26)
      G.ellipse(body, cx, 66 + (drop * 0.25), 22 - dead, 8 + dead * 0.5, cfg.shade)
      G.poly(body, {{cx-15,72},{cx-10,60+drop*0.2},{cx+2,62+drop*0.2},{cx+14,72}}, cfg.main)
      G.circle(body, cx - 18, 70, 3.5, cfg.lit)
      G.circle(body, cx + 19, 71, 3.0, cfg.main)
      G.rect(body, cx - 8, 60 + drop * 0.15, 16, 4, cfg.trim)
      if dead < 5 then
        G.circle(glow, cx, 62 + drop * 0.15, 4 - dead * 0.5, cfg.glow_mid)
        G.px(glow, cx, 62 + drop * 0.15, C[N.white])
      end
    else
      local ll, lr = opts.leg_l or 0, opts.leg_r or 0
      local flx, fly = opts.fl_x or (cx - 21), opts.fl_y or (51 + by)
      local frx, fry = opts.fr_x or (cx + 20), opts.fr_y or (51 + by)

      -- Optional billowing cape behind body (Dread Sentinel)
      if cfg.cape then
        G.poly(body, {
          {cx - 18, 28 + by}, {cx + 18, 28 + by},
          {cx + 24 + ll * 0.5, 71}, {cx + 6, 68}, {cx - 6, 72}, {cx - 22 + lr * 0.5, 70}
        }, cfg.cape)
      end

      -- Legs / Hovering base
      if cfg.hover then
        local hover_y = math.floor(math.sin(idx * 1.3) * 2)
        G.poly(body, {{cx-11,53+by+hover_y},{cx+11,53+by+hover_y},{cx,72+hover_y}}, cfg.shade)
        G.ellipse(glow, cx, 71 + hover_y, 12, 3, cfg.glow_outer)
      else
        G.rect(body, cx - 15 + ll, 53, 12, 20, cfg.shade)
        G.rect(body, cx - 14 + ll, 54, 8, 17, cfg.main)
        G.rect(body, cx + 3 + lr, 53, 12, 20, cfg.shade)
        G.rect(body, cx + 4 + lr, 54, 8, 17, cfg.main)
      end

      -- Back arm
      G.line(body, cx + 15, 34 + by, frx, fry, cfg.shade, 8)
      G.ellipse(body, frx, fry, 7.5, 8.0, cfg.main)
      G.ellipse(body, frx - 1, fry - 2, 5.0, 4.5, cfg.lit)

      -- Torso
      G.poly(body, {{cx-19,25+by},{cx+19,25+by},{cx+13,55+by},{cx-13,55+by}}, cfg.main)
      G.poly(body, {{cx-16,26+by},{cx+7,26+by},{cx+4,51+by},{cx-11,51+by}}, cfg.lit)
      G.rect(body, cx - 12, 49 + by, 24, 5, cfg.shade)
      G.rect(body, cx - 5, 48 + by, 10, 6, cfg.trim)

      -- Chest recess
      G.ellipse(body, cx - 1, 38 + by, 8.0, 8.0, C[N.ink])

      -- Pauldrons & themed crests
      for _, s in ipairs({-1, 1}) do
        local px, py = cx + s * 18, 27 + by
        G.ellipse(body, px, py, 9.5, 8.0, cfg.main)
        G.ellipse(body, px - 1, py - 2, 6.5, 4.8, cfg.lit)
        if cfg.style == "treant" then
          G.ellipse(body, px, py - 6, 8.0, 3.0, C[N.moss])
          G.line(body, px + s * 4, py - 4, px + s * 6, py + 7, C[N.sprout], 1)
        elseif cfg.style == "titan" then
          G.poly(body, {{px-4,py-5},{px+s*8,py-15},{px+4,py-5}}, cfg.trim)
          G.px(glow, px + s * 4, py - 9, C[N.orange])
        else
          G.poly(body, {{px-3,py-5},{px+s*11,py-17},{px+5,py-3}}, cfg.trim)
          G.px(glow, px + s * 6, py - 11, C[N.orchid])
        end
      end

      -- Head & distinctive horns/antlers/crown
      local hx, hy = cx - 1, 18 + by
      if cfg.style == "treant" then
        G.line(body, hx - 8, hy - 5, hx - 18, hy - 14, C[N.bark], 3)
        G.line(body, hx - 13, hy - 10, hx - 12, hy - 17, C[N.wood], 2)
        G.line(body, hx + 8, hy - 5, hx + 17, hy - 14, C[N.bark], 3)
        G.line(body, hx + 12, hy - 10, hx + 15, hy - 16, C[N.wood], 2)
        G.px(glow, hx - 12, hy - 17, C[N.sprout])
        G.px(glow, hx + 15, hy - 16, C[N.sprout])
      elseif cfg.style == "titan" then
        G.poly(body, {{hx-7,hy-5},{hx-15,hy-16},{hx-3,hy-6}}, C[N.orange])
        G.poly(body, {{hx+6,hy-5},{hx+14,hy-16},{hx+2,hy-6}}, C[N.gold])
      else
        G.poly(body, {{hx-9,hy-5},{hx-12,hy-15},{hx-4,hy-7}}, cfg.lit)
        G.poly(body, {{hx-2,hy-6},{hx,hy-17},{hx+2,hy-6}}, cfg.trim)
        G.poly(body, {{hx+4,hy-7},{hx+12,hy-15},{hx+9,hy-5}}, cfg.lit)
      end
      G.poly(body, {{hx-9,hy-6},{hx+9,hy-6},{hx+7,hy+8},{hx-8,hy+8}}, cfg.main)
      G.rect(body, hx - 7, hy - 5, 13, 10, cfg.lit)
      G.rect(body, hx - 7, hy - 1, 12, 3, C[N.ink])

      -- Front slamming arm
      G.line(body, cx - 16, 33 + by, flx, fly, cfg.main, 9)
      G.ellipse(body, flx, fly, 8.8, 9.0, cfg.main)
      G.ellipse(body, flx - 1, fly - 2, 6.4, 5.8, cfg.lit)

      -- Glowing core + eyes + fissures
      local cr = 4.5 + pulse * 0.9
      G.poly(glow, {{cx-1,38+by-cr},{cx-1+cr,38+by},{cx-1,38+by+cr},{cx-1-cr,38+by}}, cfg.glow_outer)
      G.poly(glow, {{cx-1,38+by-(cr-1.5)},{cx-1+(cr-1.5),38+by},{cx-1,38+by+(cr-1.5)},{cx-1-(cr-1.5),38+by}}, cfg.glow_mid)
      G.rect(glow, cx - 2, 37 + by, 2, 2, C[N.white])
      local eye_c = opts.slam_peak and C[N.sun] or cfg.glow_mid
      G.rect(glow, hx - 6, hy, 4, 1, eye_c)
      G.rect(glow, hx, hy, 3, 1, eye_c)
      G.px(glow, flx - 2, fly, eye_c)
      if opts.slam_peak then
        G.ellipse(glow, flx, 73, 16, 3, cfg.glow_mid)
        G.ellipse(glow, flx, 73, 10, 2, C[N.white])
      end
    end

    G.apply_combined_outline({body, glow}, W, H, 1, C[N.ink])
    G.set_cel(spr, 1, idx, body)
    G.set_cel(spr, 2, idx, glow)
  end
  G.add_tag(spr, "idle", 1, 4, 5)
  G.add_tag(spr, "walk", 5, 8, 6)
  G.add_tag(spr, "slam", 9, 13, 10)
  G.add_tag(spr, "dead", 14, 18, 8)
  spr:saveAs(app.fs.joinPath(CHAR_DIR, filename))
  spr:close()
  print("Generated " .. filename)
end

build_bg_hollow()
build_bg_ridge()
build_bg_keep()

build_themed_boss("mire_colossus.aseprite", {
  style = "treant",
  shade = C[N.pine], main = C[N.bark], lit = C[N.wood], trim = C[N.moss],
  glow_outer = C[N.leaf], glow_mid = C[N.sprout],
})
build_themed_boss("ember_titan.aseprite", {
  style = "titan",
  shade = C[N.wine], main = C[N.dusk], lit = C[N.red0], trim = C[N.bronze],
  glow_outer = C[N.red1], glow_mid = C[N.orange],
})
build_themed_boss("dread_sentinel.aseprite", {
  style = "sentinel",
  hover = true,
  cape = C[N.wine],
  shade = C[N.abyss], main = C[N.dusk], lit = C[N.violet0], trim = C[N.violet1],
  glow_outer = C[N.violet1], glow_mid = C[N.orchid],
})
