-- Shared helpers for generating CC0 1.0 original Aseprite assets
-- Uses art_source/palette/main_32.gpl (32-color dark-fantasy palette)

local M = {}

local pc = app.pixelColor

function M.rgba(r, g, b, a)
  return pc.rgba(r, g, b, a == nil and 255 or a)
end

-- Exact 32 colors matching main_32.gpl
M.PALETTE = {
  [0]  = {  20,  16,  31 }, -- 00_ink (#14101f)
  [1]  = {  31,  26,  51 }, -- 01_abyss
  [2]  = {  46,  38,  71 }, -- 02_dusk_plum
  [3]  = {  67,  57,  99 }, -- 03_slate_violet
  [4]  = {  95,  87, 120 }, -- 04_steel_dark
  [5]  = { 135, 128, 158 }, -- 05_steel_mid
  [6]  = { 181, 177, 201 }, -- 06_steel_light
  [7]  = { 223, 226, 240 }, -- 07_frost_silver
  [8]  = { 245, 247, 255 }, -- 08_moonwhite
  [9]  = {  29,  45,  78 }, -- 09_sky_night
  [10] = {  47,  75, 120 }, -- 10_sky_indigo
  [11] = {  73, 122, 168 }, -- 11_azure
  [12] = { 112, 199, 232 }, -- 12_glacial_cyan
  [13] = {  30,  51,  42 }, -- 13_deep_pine
  [14] = {  47,  87,  61 }, -- 14_forest_moss
  [15] = {  79, 135,  79 }, -- 15_meadow_leaf
  [16] = { 142, 199,  99 }, -- 16_spring_sprout
  [17] = {  59,  37,  32 }, -- 17_dark_bark
  [18] = { 102,  64,  48 }, -- 18_warm_wood
  [19] = { 158, 107,  71 }, -- 19_ochre_leather
  [20] = {  79,  27,  43 }, -- 20_bloodwine
  [21] = { 140,  38,  56 }, -- 21_crimson_dark
  [22] = { 209,  64,  69 }, -- 22_crimson_bright
  [23] = { 242, 124,  61 }, -- 23_blaze_orange
  [24] = { 184, 108,  37 }, -- 24_bronze
  [25] = { 230, 168,  53 }, -- 25_crown_gold
  [26] = { 252, 228, 126 }, -- 26_pale_sun
  [27] = {  92,  40, 110 }, -- 27_amethyst_dark
  [28] = { 155,  66, 184 }, -- 28_arcane_violet
  [29] = { 232, 107, 226 }, -- 29_mythic_orchid
  [30] = { 201, 136, 107 }, -- 30_skin_shadow
  [31] = { 240, 191, 160 }, -- 31_skin_light
}

M.C = {}
for i = 0, 31 do
  local p = M.PALETTE[i]
  M.C[i] = M.rgba(p[1], p[2], p[3], 255)
end
M.TRANSPARENT = M.rgba(0, 0, 0, 0)
M.INK = M.C[0]
M.ANCHOR_MARKER = M.rgba(255, 0, 255, 255)

-- Named aliases for readability
M.N = {
  ink=0, abyss=1, dusk=2, slate=3,
  steel0=4, steel1=5, steel2=6, silver=7, white=8,
  sky0=9, sky1=10, azure=11, cyan=12,
  pine=13, moss=14, leaf=15, sprout=16,
  bark=17, wood=18, leather=19,
  wine=20, red0=21, red1=22, orange=23,
  bronze=24, gold=25, sun=26,
  violet0=27, violet1=28, orchid=29,
  skin0=30, skin1=31,
}

function M.apply_palette(sprite)
  local pal = Palette(32)
  for i = 0, 31 do
    local p = M.PALETTE[i]
    pal:setColor(i, Color{ r=p[1], g=p[2], b=p[3], a=255 })
  end
  sprite:setPalette(pal)
end

function M.new_sprite(w, h, num_frames, layer_names)
  local spr = Sprite(w, h, ColorMode.RGB)
  M.apply_palette(spr)
  -- Create requested layers (bottom to top)
  local first = spr.layers[1]
  first.name = layer_names[1]
  for i = 2, #layer_names do
    local lyr = spr:newLayer()
    lyr.name = layer_names[i]
  end
  -- Create frames
  for f = 2, num_frames do
    spr:newEmptyFrame()
  end
  return spr
end

function M.new_img(w, h)
  return Image(w, h, ColorMode.RGB)
end

function M.px(img, x, y, col)
  x = math.floor(x + 0.5)
  y = math.floor(y + 0.5)
  if x >= 0 and y >= 0 and x < img.width and y < img.height then
    img:drawPixel(x, y, col)
  end
end

function M.px_wrap_x(img, x, y, col)
  local w = img.width
  x = math.floor(x + 0.5) % w
  y = math.floor(y + 0.5)
  if y >= 0 and y < img.height then
    img:drawPixel(x, y, col)
  end
end

function M.get_a(img, x, y)
  if x < 0 or y < 0 or x >= img.width or y >= img.height then return 0 end
  return pc.rgbaA(img:getPixel(x, y))
end

function M.rect(img, x, y, w, h, col)
  for dy = 0, h - 1 do
    for dx = 0, w - 1 do
      M.px(img, x + dx, y + dy, col)
    end
  end
end

function M.rect_wrap_x(img, x, y, w, h, col)
  for dy = 0, h - 1 do
    for dx = 0, w - 1 do
      M.px_wrap_x(img, x + dx, y + dy, col)
    end
  end
end

function M.ellipse(img, cx, cy, rx, ry, col)
  if rx <= 0 or ry <= 0 then return end
  local x0, x1 = math.floor(cx - rx - 1), math.ceil(cx + rx + 1)
  local y0, y1 = math.floor(cy - ry - 1), math.ceil(cy + ry + 1)
  for y = y0, y1 do
    for x = x0, x1 do
      local nx = (x - cx) / rx
      local ny = (y - cy) / ry
      if nx * nx + ny * ny <= 1.0 then
        M.px(img, x, y, col)
      end
    end
  end
end

function M.circle(img, cx, cy, r, col)
  M.ellipse(img, cx, cy, r, r, col)
end

function M.line(img, x0, y0, x1, y1, col, thickness)
  thickness = thickness or 1
  local dx = x1 - x0
  local dy = y1 - y0
  local steps = math.max(math.abs(dx), math.abs(dy), 1)
  local r = (thickness - 1) * 0.5
  for i = 0, steps do
    local t = i / steps
    local x = x0 + dx * t
    local y = y0 + dy * t
    if thickness <= 1 then
      M.px(img, x, y, col)
    else
      M.circle(img, x, y, r + 0.15, col)
    end
  end
end

-- Stamp an opaque/transparent image over dst
function M.blit(dst, src, ox, oy)
  ox = math.floor(ox or 0)
  oy = math.floor(oy or 0)
  for y = 0, src.height - 1 do
    for x = 0, src.width - 1 do
      local c = src:getPixel(x, y)
      if pc.rgbaA(c) > 0 then
        M.px(dst, ox + x, oy + y, c)
      end
    end
  end
end

-- Add a 1px dark colored outline (#14101f) around all non-transparent pixels (4-connected)
function M.outline(img, outline_col)
  outline_col = outline_col or M.INK
  local w, h = img.width, img.height
  local out = img:clone()
  local dirs = { {1,0}, {-1,0}, {0,1}, {0,-1} }
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if pc.rgbaA(img:getPixel(x, y)) == 0 then
        for _, d in ipairs(dirs) do
          if M.get_a(img, x + d[1], y + d[2]) > 0 then
            out:drawPixel(x, y, outline_col)
            break
          end
        end
      end
    end
  end
  return out
end

-- Draw a 1px outline around the combined silhouette of several images,
-- or composite them then outline
function M.composite(w, h, imgs)
  local out = M.new_img(w, h)
  for _, im in ipairs(imgs) do
    M.blit(out, im, 0, 0)
  end
  return out
end

-- Add outline strictly onto the bottom-most visible layer where pixels aren't covered,
-- or simply draw outline pixels into each target layer using combined silhouette
function M.apply_combined_outline(layers_imgs, w, h, target_idx, outline_col)
  outline_col = outline_col or M.INK
  local comp = M.composite(w, h, layers_imgs)
  local target = layers_imgs[target_idx]
  local dirs = { {1,0}, {-1,0}, {0,1}, {0,-1} }
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if pc.rgbaA(comp:getPixel(x, y)) == 0 then
        for _, d in ipairs(dirs) do
          if M.get_a(comp, x + d[1], y + d[2]) > 0 then
            target:drawPixel(x, y, outline_col)
            break
          end
        end
      end
    end
  end
end

-- Draw ASCII art using a char -> palette-index map
function M.draw_ascii(img, ox, oy, rows, cmap)
  for r = 1, #rows do
    local line = rows[r]
    for c = 1, #line do
      local ch = line:sub(c, c)
      local v = cmap[ch]
      if v ~= nil then
        if type(v) == "number" and v <= 31 then
          M.px(img, ox + c - 1, oy + r - 1, M.C[v])
        else
          M.px(img, ox + c - 1, oy + r - 1, v)
        end
      end
    end
  end
end

-- 4x4 Bayer matrix normalized [0..15]
M.BAYER4 = {
  {  0,  8,  2, 10 },
  { 12,  4, 14,  6 },
  {  3, 11,  1,  9 },
  { 15,  7, 13,  5 },
}

function M.bayer_pick(x, y, t, c0, c1)
  local thresh = (M.BAYER4[(y % 4) + 1][(x % 4) + 1] + 0.5) / 16.0
  return (t > thresh) and c1 or c0
end

function M.set_cel(spr, layer_idx, frame_idx, img, duration_ms)
  spr:newCel(spr.layers[layer_idx], spr.frames[frame_idx], img, Point(0, 0))
  if duration_ms then
    spr.frames[frame_idx].duration = duration_ms / 1000.0
  end
end

function M.add_tag(spr, name, from_f, to_f, fps)
  local tag = spr:newTag(from_f, to_f)
  tag.name = name
  tag.aniDir = AniDir.FORWARD
  local dur = 1.0 / fps
  for f = from_f, to_f do
    spr.frames[f].duration = dur
  end
end

-- Ensure directory exists (works on Windows via os.execute)
function M.ensure_dir(path)
  local win = path:gsub("/", "\\")
  os.execute('mkdir "' .. win .. '" 2>NUL')
end

-- Helper to get grayscale RGBA with optional alpha
function M.gray(v, a)
  return M.rgba(v, v, v, a == nil and 255 or a)
end

-- Polygon scanline fill (list of {x, y})
function M.poly(img, pts, col)
  if #pts < 3 then return end
  local min_y, max_y = pts[1][2], pts[1][2]
  for i = 2, #pts do
    if pts[i][2] < min_y then min_y = pts[i][2] end
    if pts[i][2] > max_y then max_y = pts[i][2] end
  end
  min_y = math.max(0, math.floor(min_y))
  max_y = math.min(img.height - 1, math.ceil(max_y))
  for y = min_y, max_y do
    local nodes = {}
    local j = #pts
    for i = 1, #pts do
      local yi, yj = pts[i][2], pts[j][2]
      local xi, xj = pts[i][1], pts[j][1]
      if (yi < y + 0.5 and yj >= y + 0.5) or (yj < y + 0.5 and yi >= y + 0.5) then
        nodes[#nodes + 1] = xi + (y + 0.5 - yi) / (yj - yi) * (xj - xi)
      end
      j = i
    end
    table.sort(nodes)
    for i = 1, #nodes - 1, 2 do
      local x0 = math.max(0, math.ceil(nodes[i] - 0.5))
      local x1 = math.min(img.width - 1, math.floor(nodes[i + 1] - 0.5))
      for x = x0, x1 do
        M.px(img, x, y, col)
      end
    end
  end
end

-- Thick quadratic bezier curve
function M.qbezier(img, p0, p1, p2, col_fn, width_fn, steps)
  steps = steps or 60
  for i = 0, steps do
    local t = i / steps
    local u = 1 - t
    local x = u*u*p0[1] + 2*u*t*p1[1] + t*t*p2[1]
    local y = u*u*p0[2] + 2*u*t*p1[2] + t*t*p2[2]
    local r = width_fn and width_fn(t) or 1
    local c = type(col_fn) == "function" and col_fn(t) or col_fn
    if r <= 0.6 then
      M.px(img, x, y, c)
    else
      M.circle(img, x, y, r, c)
    end
  end
end

return M
