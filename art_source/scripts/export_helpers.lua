-- Native Aseprite CLI helper to extract:
-- 1) hero_anchors.json from hero.aseprite `weapon_anchor` layer
-- 2) individual UI slice PNGs from ui_kit.aseprite
-- 3) individual weapon PNGs from weapons.aseprite & weapons_icons.aseprite

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local pc = app.pixelColor

local function ensure_dir(path)
  local win = path:gsub("/", "\\")
  os.execute('mkdir "' .. win .. '" 2>NUL')
end

-- Suggested weapon rotation angles (degrees, Godot clockwise-positive) per hero frame
-- Aligns the horizontal right-pointing sword with each attack/cast pose
local HERO_ANGLES = {
  -- idle (4)
  -18, -20, -19, -18,
  -- run (4)
  -32, -26, -34, -24,
  -- attack_1 (4): overhead windup -> forward -> down cleave -> follow-through
  -135, -55, 22, 48,
  -- attack_2 (4): low crouch -> mid thrust -> uppercut -> recover
  45, -4, -68, -28,
  -- cast (3): charge -> raise skyward -> release forward
  -70, -92, -16,
  -- hit (2): recoil
  -38, 12,
}

local function export_hero_anchors()
  local src = app.fs.joinPath(root_dir, "art_source/characters/hero.aseprite")
  local dst_dir = app.fs.joinPath(root_dir, "godot/assets/sprites/hero")
  ensure_dir(dst_dir)
  local spr = app.open(src)
  local anchor_layer = nil
  for _, l in ipairs(spr.layers) do
    if l.name == "weapon_anchor" then anchor_layer = l break end
  end
  if not anchor_layer then
    error("weapon_anchor layer missing in hero.aseprite")
  end

  local lines = {}
  lines[#lines + 1] = "{"
  lines[#lines + 1] = '  "canvas": { "w": ' .. spr.width .. ', "h": ' .. spr.height .. ' },'
  lines[#lines + 1] = '  "weapon_grip": { "x": 5, "y": 8 },'
  lines[#lines + 1] = '  "frames": ['

  for f = 1, #spr.frames do
    local cel = anchor_layer:cel(f)
    local ax, ay = 28, 29
    if cel then
      local img = cel.image
      local found = false
      for y = 0, img.height - 1 do
        for x = 0, img.width - 1 do
          if pc.rgbaA(img:getPixel(x, y)) > 0 then
            ax = cel.position.x + x
            ay = cel.position.y + y
            found = true
            break
          end
        end
        if found then break end
      end
    end
    local tag_name = ""
    for _, t in ipairs(spr.tags) do
      if f >= t.fromFrame.frameNumber and f <= t.toFrame.frameNumber then
        tag_name = t.name
        break
      end
    end
    local ang = HERO_ANGLES[f] or -18
    local comma = (f < #spr.frames) and "," or ""
    lines[#lines + 1] = string.format(
      '    { "frame": %d, "tag": "%s", "x": %d, "y": %d, "angle_deg": %d, "duration_ms": %d }%s',
      f - 1, tag_name, ax, ay, ang, math.floor(spr.frames[f].duration * 1000 + 0.5), comma
    )
  end
  lines[#lines + 1] = "  ]"
  lines[#lines + 1] = "}"
  spr:close()

  local out_path = app.fs.joinPath(dst_dir, "hero_anchors.json")
  local fh = assert(io.open(out_path, "w"))
  fh:write(table.concat(lines, "\n") .. "\n")
  fh:close()
  print("Exported hero_anchors.json")
end

local function export_ui_slices()
  local src = app.fs.joinPath(root_dir, "art_source/ui/ui_kit.aseprite")
  local dst_dir = app.fs.joinPath(root_dir, "godot/assets/sprites/ui")
  ensure_dir(dst_dir)
  local spr = app.open(src)
  local full = Image(spr.spec)
  full:drawSprite(spr, 1)
  for _, sl in ipairs(spr.slices) do
    local b = sl.bounds
    local sub = Image(b.width, b.height, ColorMode.RGB)
    sub:drawImage(full, Point(-b.x, -b.y))
    sub:saveAs(app.fs.joinPath(dst_dir, sl.name .. ".png"))
  end
  spr:close()
  print("Exported ui_kit individual slices")
end

local function export_weapon_layers(src_name, prefix, sheet_name)
  local src = app.fs.joinPath(root_dir, "art_source/weapons/" .. src_name)
  local dst_dir = app.fs.joinPath(root_dir, "godot/assets/sprites/weapons")
  ensure_dir(dst_dir)
  local spr = app.open(src)
  local w, h = spr.width, spr.height
  local count = #spr.layers
  local sheet = Image(w * count, h, ColorMode.RGB)
  local lines = {}
  lines[#lines + 1] = '{ "frames": ['
  for i, l in ipairs(spr.layers) do
    local cel = l:cel(1)
    local out = Image(w, h, ColorMode.RGB)
    if cel then
      out:drawImage(cel.image, cel.position)
    end
    out:saveAs(app.fs.joinPath(dst_dir, prefix .. "_" .. l.name .. ".png"))
    sheet:drawImage(out, Point((i - 1) * w, 0))
    local comma = (i < count) and "," or ""
    lines[#lines + 1] = string.format(
      '  { "filename": "%s", "frame": { "x": %d, "y": 0, "w": %d, "h": %d }, "rotated": false, "trimmed": false, "spriteSourceSize": { "x": 0, "y": 0, "w": %d, "h": %d }, "sourceSize": { "w": %d, "h": %d }, "duration": 100 }%s',
      l.name, (i - 1) * w, w, h, w, h, w, h, comma
    )
  end
  lines[#lines + 1] = '],'
  lines[#lines + 1] = string.format(
    '"meta": { "app": "Aseprite", "version": "1.3.10.1-x64", "image": "%s.png", "format": "RGBA8888", "size": { "w": %d, "h": %d }, "scale": "1" } }',
    sheet_name, w * count, h
  )
  sheet:saveAs(app.fs.joinPath(dst_dir, sheet_name .. ".png"))
  local fh = assert(io.open(app.fs.joinPath(dst_dir, sheet_name .. ".json"), "w"))
  fh:write(table.concat(lines, "\n") .. "\n")
  fh:close()
  spr:close()
  print("Exported weapon sheet & individual PNGs for " .. src_name)
end

export_hero_anchors()
export_ui_slices()
export_weapon_layers("weapons.aseprite", "weapon", "weapons_inhand")
export_weapon_layers("weapons_icons.aseprite", "icon", "weapons_icons")
