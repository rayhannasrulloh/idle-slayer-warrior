-- Generates CC0 1.0 weapons and UI kit .aseprite sources:
--   weapons.aseprite (32x16, 6 layers)
--   weapons_icons.aseprite (24x24, 6 layers)
--   ui_kit.aseprite (128x128 atlas with named slices)

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N

local WEAP_DIR = app.fs.joinPath(root_dir, "art_source/weapons")
local UI_DIR = app.fs.joinPath(root_dir, "art_source/ui")
G.ensure_dir(WEAP_DIR)
G.ensure_dir(UI_DIR)

local TIERS = {
  -- 1. Common: Iron Shortblade
  { name="common", blade0=N.steel0, blade1=N.steel1, blade2=N.steel2, edge=N.silver,
    guard=N.steel0, guard_hi=N.steel1, grip=N.bark, pommel=N.steel1, len=20, w=2.0 },
  -- 2. Uncommon: Mossfang Blade
  { name="uncommon", blade0=N.moss, blade1=N.leaf, blade2=N.sprout, edge=N.silver,
    guard=N.bronze, guard_hi=N.gold, grip=N.wood, pommel=N.sprout, len=22, w=2.4, fang=true },
  -- 3. Rare: Frostbrand Saber
  { name="rare", blade0=N.sky1, blade1=N.azure, blade2=N.cyan, edge=N.white,
    guard=N.steel2, guard_hi=N.cyan, grip=N.sky0, pommel=N.cyan, len=23, w=2.4, curved=true },
  -- 4. Epic: Amethyst Cleaver
  { name="epic", blade0=N.violet0, blade1=N.violet1, blade2=N.orchid, edge=N.white,
    guard=N.gold, guard_hi=N.sun, grip=N.abyss, pommel=N.orchid, len=24, w=3.2, broad=true },
  -- 5. Legendary: Sunfire Greatsword
  { name="legendary", blade0=N.red1, blade1=N.orange, blade2=N.gold, edge=N.sun,
    guard=N.gold, guard_hi=N.sun, grip=N.wine, pommel=N.sun, len=26, w=3.4, winged=true },
  -- 6. Mythic: Astral Starbreaker
  { name="mythic", blade0=N.abyss, blade1=N.violet1, blade2=N.cyan, edge=N.white,
    guard=N.orchid, guard_hi=N.sun, grip=N.ink, pommel=N.white, len=27, w=3.8, mythic=true },
}

-- Draw horizontal in-hand sword (32x16), grip at (5, 8), tip pointing right
local function draw_inhand_weapon(t)
  local W, H = 32, 16
  local img = G.new_img(W, H)
  local gy = 8

  -- Pommel & grip
  G.circle(img, 2, gy, 1.4, C[t.pommel])
  G.rect(img, 3, gy - 1, 5, 2, C[t.grip])
  G.px(img, 4, gy - 1, C[N.leather])
  G.px(img, 6, gy - 1, C[N.leather])

  -- Crossguard
  if t.winged or t.mythic then
    G.poly(img, {{7, gy-4}, {11, gy-6}, {10, gy-1}, {10, gy+1}, {11, gy+6}, {7, gy+4}}, C[t.guard])
    G.line(img, 8, gy - 3, 10, gy - 5, C[t.guard_hi], 1)
    G.line(img, 8, gy + 3, 10, gy + 5, C[t.guard_hi], 1)
    G.px(img, 9, gy, C[N.white])
  else
    G.rect(img, 7, gy - 4, 3, 9, C[t.guard])
    G.rect(img, 8, gy - 3, 1, 7, C[t.guard_hi])
  end

  -- Blade body
  local bx0 = 10
  local tip_x = math.min(W - 2, 4 + t.len)
  local half = t.w
  if t.curved then
    G.qbezier(img, {bx0, gy}, {bx0 + 10, gy + 1}, {tip_x, gy - 2}, C[t.blade0], function() return half * 0.72 end)
    G.qbezier(img, {bx0, gy - 1}, {bx0 + 10, gy}, {tip_x, gy - 2}, C[t.blade2], function(u) return (1 - u * 0.5) * 1.1 end)
    G.qbezier(img, {bx0 + 1, gy - 2}, {bx0 + 10, gy - 1}, {tip_x, gy - 2}, C[t.edge], function() return 0.5 end)
  elseif t.broad then
    G.poly(img, {
      {bx0, gy - 2}, {tip_x - 7, gy - 4}, {tip_x, gy - 1},
      {tip_x - 4, gy + 3}, {bx0, gy + 2}
    }, C[t.blade0])
    G.poly(img, {
      {bx0 + 1, gy - 1}, {tip_x - 7, gy - 3}, {tip_x - 1, gy - 1},
      {bx0 + 1, gy + 1}
    }, C[t.blade1])
    G.line(img, bx0 + 1, gy - 2, tip_x - 6, gy - 3, C[t.blade2], 1)
    G.line(img, tip_x - 6, gy - 3, tip_x, gy - 1, C[t.edge], 1)
    G.px(img, tip_x - 5, gy, C[N.white])
  elseif t.mythic then
    -- Broad starry voidblade with glowing cyan fuller & orchid flame edge!
    G.poly(img, {
      {bx0, gy - 3}, {bx0 + 8, gy - 4}, {tip_x - 6, gy - 3}, {tip_x, gy},
      {tip_x - 6, gy + 3}, {bx0 + 8, gy + 4}, {bx0, gy + 3}
    }, C[t.blade0])
    G.line(img, bx0 + 1, gy - 2, tip_x - 5, gy - 2, C[N.orchid], 1)
    G.line(img, bx0 + 1, gy + 2, tip_x - 5, gy + 2, C[N.orchid], 1)
    G.line(img, bx0 + 2, gy, tip_x - 2, gy, C[N.cyan], 1.5)
    G.line(img, bx0 + 3, gy, tip_x - 5, gy, C[N.white], 1)
    G.px(img, bx0 + 7, gy - 3, C[N.sun])
    G.px(img, bx0 + 12, gy + 2, C[N.sun])
    G.px(img, tip_x, gy, C[N.white])
  else
    G.poly(img, {
      {bx0, gy - half}, {tip_x - 4, gy - half * 0.85}, {tip_x, gy},
      {tip_x - 4, gy + half * 0.85}, {bx0, gy + half}
    }, C[t.blade0])
    G.line(img, bx0 + 1, gy, tip_x - 2, gy, C[t.blade1], math.max(1, half - 0.5))
    G.line(img, bx0 + 1, gy - math.floor(half * 0.5), tip_x - 3, gy - 0.5, C[t.blade2], 1)
    G.line(img, tip_x - 4, gy - 1, tip_x, gy, C[t.edge], 1)
    if t.fang then
      G.px(img, bx0 + 6, gy - 3, C[N.sprout])
      G.px(img, bx0 + 11, gy + 3, C[N.sprout])
    end
    if t.winged then
      G.line(img, bx0 + 2, gy, tip_x - 5, gy, C[N.sun], 1)
      G.px(img, bx0 + 5, gy - 3, C[N.red1])
      G.px(img, bx0 + 10, gy + 3, C[N.orange])
      G.px(img, tip_x, gy, C[N.white])
    end
  end

  return G.outline(img, C[N.ink])
end

-- Draw diagonal showcase weapon icon (24x24) from bottom-left to top-right
local function draw_weapon_icon(t)
  local W, H = 24, 24
  local img = G.new_img(W, H)

  -- Subtle rarity glow backdrop halo for Rare..Mythic
  if t.name == "rare" then
    G.circle(img, 14, 10, 6, C[N.sky0])
  elseif t.name == "epic" then
    G.circle(img, 14, 10, 6.5, C[N.violet0])
  elseif t.name == "legendary" then
    G.circle(img, 14, 10, 7, C[N.wine])
  elseif t.name == "mythic" then
    G.circle(img, 14, 10, 7.5, C[N.violet0])
    G.px(img, 5, 5, C[N.sun])
    G.px(img, 19, 17, C[N.cyan])
    G.px(img, 19, 4, C[N.white])
  end

  -- Grip & pommel (bottom-left -> center)
  G.circle(img, 4, 19, 1.5, C[t.pommel])
  G.line(img, 5, 18, 8, 15, C[t.grip], 2.2)
  G.px(img, 6, 17, C[N.leather])

  -- Diagonal crossguard
  G.line(img, 6, 12, 11, 17, C[t.guard], 2.5)
  G.line(img, 7, 13, 10, 16, C[t.guard_hi], 1.2)
  if t.winged or t.mythic then
    G.px(img, 5, 11, C[t.guard_hi])
    G.px(img, 12, 18, C[t.guard_hi])
  end

  -- Diagonal blade from (9, 14) to (20, 3)
  local bw = (t.broad or t.winged or t.mythic) and 3.4 or 2.5
  G.line(img, 9, 14, 18, 5, C[t.blade0], bw)
  G.line(img, 10, 13, 19, 4, C[t.blade1], math.max(1.2, bw - 1.0))
  G.line(img, 10, 12, 19, 3, C[t.blade2], 1.0)
  G.line(img, 17, 5, 20, 3, C[t.edge], 1.0)
  G.px(img, 20, 3, C[N.white])

  if t.mythic then
    G.line(img, 10, 13, 18, 5, C[N.cyan], 1)
    G.px(img, 14, 9, C[N.white])
    G.px(img, 16, 7, C[N.orchid])
  elseif t.winged then
    G.line(img, 11, 12, 18, 5, C[N.sun], 1)
    G.px(img, 18, 9, C[N.orange])
  elseif t.fang then
    G.px(img, 12, 9, C[N.sprout])
    G.px(img, 15, 11, C[N.sprout])
  elseif t.curved then
    G.px(img, 13, 8, C[N.white])
  end

  return G.outline(img, C[N.ink])
end

local function build_weapons()
  local names = {}
  for _, t in ipairs(TIERS) do names[#names + 1] = t.name end

  local spr_inhand = G.new_sprite(32, 16, 1, names)
  local spr_icons  = G.new_sprite(24, 24, 1, names)
  for i, t in ipairs(TIERS) do
    G.set_cel(spr_inhand, i, 1, draw_inhand_weapon(t))
    G.set_cel(spr_icons,  i, 1, draw_weapon_icon(t))
  end
  spr_inhand:saveAs(app.fs.joinPath(WEAP_DIR, "weapons.aseprite"))
  spr_inhand:close()
  spr_icons:saveAs(app.fs.joinPath(WEAP_DIR, "weapons_icons.aseprite"))
  spr_icons:close()
  print("Generated weapons.aseprite & weapons_icons.aseprite")
end

-- =========================================================================
-- UI KIT (128x128 atlas with named Aseprite slices)
-- =========================================================================
local function draw_ui_panel(img, ox, oy, w, h, fill, rim_hi, rim_lo, corner_col)
  G.rect(img, ox, oy, w, h, C[N.ink])
  G.rect(img, ox + 1, oy + 1, w - 2, h - 2, C[rim_lo])
  G.rect(img, ox + 2, oy + 2, w - 4, h - 4, C[fill])
  -- Beveled top/left highlight
  G.line(img, ox + 2, oy + 1, ox + w - 3, oy + 1, C[rim_hi], 1)
  G.line(img, ox + 1, oy + 2, ox + 1, oy + h - 3, C[rim_hi], 1)
  -- Bottom/right shadow
  G.line(img, ox + 2, oy + h - 2, ox + w - 3, oy + h - 2, C[N.abyss], 1)
  G.line(img, ox + w - 2, oy + 2, ox + w - 2, oy + h - 3, C[N.abyss], 1)
  -- Corner rivets
  if corner_col then
    G.px(img, ox + 2, oy + 2, C[corner_col])
    G.px(img, ox + w - 3, oy + 2, C[corner_col])
    G.px(img, ox + 2, oy + h - 3, C[corner_col])
    G.px(img, ox + w - 3, oy + h - 3, C[corner_col])
  end
end

local function draw_button(img, ox, oy, w, h, pressed)
  G.rect(img, ox, oy, w, h, C[N.ink])
  if not pressed then
    G.rect(img, ox + 1, oy + 1, w - 2, h - 2, C[N.bronze])
    G.rect(img, ox + 2, oy + 2, w - 4, h - 5, C[N.slate])
    G.line(img, ox + 2, oy + 1, ox + w - 3, oy + 1, C[N.gold], 1)
    G.line(img, ox + 2, oy + 2, ox + w - 3, oy + 2, C[N.steel1], 1)
    G.rect(img, ox + 1, oy + h - 3, w - 2, 2, C[N.bark])
  else
    G.rect(img, ox + 1, oy + 1, w - 2, h - 2, C[N.bark])
    G.rect(img, ox + 2, oy + 3, w - 4, h - 4, C[N.dusk])
    G.line(img, ox + 2, oy + 2, ox + w - 3, oy + 2, C[N.ink], 1)
    G.line(img, ox + 2, oy + h - 2, ox + w - 3, oy + h - 2, C[N.bronze], 1)
  end
end

local function draw_bar(img, ox, oy, w, h, c0, c1, c2)
  G.rect(img, ox, oy, w, h, C[N.ink])
  G.rect(img, ox + 1, oy + 1, w - 2, h - 2, C[c0])
  G.rect(img, ox + 1, oy + 1, w - 2, math.max(1, h - 4), C[c1])
  G.line(img, ox + 2, oy + 1, ox + w - 3, oy + 1, C[c2], 1)
end

local function make_icon(draw_fn)
  local im = G.new_img(16, 16)
  draw_fn(im)
  return G.outline(im, C[N.ink])
end

local function add_slice(spr, name, x, y, w, h, center_rect)
  local sl = spr:newSlice(Rectangle(x, y, w, h))
  sl.name = name
  if center_rect then
    sl.center = Rectangle(center_rect[1], center_rect[2], center_rect[3], center_rect[4])
  end
end

local function build_ui_kit()
  local spr = G.new_sprite(128, 128, 1, { "atlas" })
  local img = G.new_img(128, 128)

  -- Panel 9-slice (0,0,24,24)
  draw_ui_panel(img, 0, 0, 24, 24, N.dusk, N.steel1, N.slate, N.gold)
  -- Buttons normal & pressed
  draw_button(img, 28, 0, 32, 20, false)
  draw_button(img, 64, 0, 32, 20, true)
  -- Item slot frame (100,0,24,24)
  draw_ui_panel(img, 100, 0, 24, 24, N.abyss, N.steel0, N.slate, N.steel1)
  G.rect(img, 103, 3, 18, 18, C[N.ink])
  G.rect(img, 104, 4, 16, 16, C[N.abyss])

  -- 8 crisp 16x16 icons at y = 32
  local icons = {
    -- gold coin
    { name="icon_gold", x=0, fn=function(im)
      G.circle(im, 7.5, 7.5, 5.2, C[N.bronze])
      G.circle(im, 7.5, 7.0, 4.4, C[N.gold])
      G.circle(im, 7.0, 6.2, 2.8, C[N.sun])
      G.rect(im, 7, 5, 2, 5, C[N.bronze])
      G.px(im, 6, 4, C[N.white])
    end },
    -- diamond (cyan gem)
    { name="icon_diamond", x=16, fn=function(im)
      G.poly(im, {{7.5,2},{13,6.5},{7.5,13},{2,6.5}}, C[N.azure])
      G.poly(im, {{7.5,2},{11,6},{7.5,9},{4,6}}, C[N.cyan])
      G.poly(im, {{7.5,2},{9.5,5.5},{6.5,5.5}}, C[N.white])
    end },
    -- emerald
    { name="icon_emerald", x=32, fn=function(im)
      G.poly(im, {{5,2},{10,2},{13,5},{13,10},{10,13},{5,13},{2,10},{2,5}}, C[N.moss])
      G.poly(im, {{5,3},{10,3},{11,6},{11,10},{8,12},{4,9},{4,5}}, C[N.leaf])
      G.rect(im, 5, 4, 4, 4, C[N.sprout])
      G.px(im, 6, 4, C[N.white])
    end },
    -- weapon shard (violet crystal)
    { name="icon_shard", x=48, fn=function(im)
      G.poly(im, {{8,1},{12,6},{10,13},{5,13},{3,7}}, C[N.violet0])
      G.poly(im, {{8,2},{10,6},{8,12},{5,7}}, C[N.violet1])
      G.poly(im, {{8,2},{9,6},{7,6}}, C[N.orchid])
      G.px(im, 8, 3, C[N.white])
    end },
    -- sword icon (doubles as app icon!)
    { name="icon_sword", x=64, fn=function(im)
      G.line(im, 2, 13, 5, 10, C[N.bark], 2.4)
      G.circle(im, 2, 13, 1.1, C[N.gold])
      G.line(im, 3, 7, 9, 13, C[N.bronze], 2.4)
      G.line(im, 4, 8, 8, 12, C[N.gold], 1.4)
      G.line(im, 6, 10, 12, 4, C[N.steel0], 3.4)
      G.line(im, 6, 9, 13, 2, C[N.steel2], 2.2)
      G.line(im, 7, 8, 13, 2, C[N.silver], 1.2)
      G.px(im, 13, 2, C[N.white])
    end },
    -- skill icon (ember flame orb)
    { name="icon_skill", x=80, fn=function(im)
      G.circle(im, 8, 9, 4.6, C[N.red1])
      G.poly(im, {{8,2},{11,7},{8,12},{5,7}}, C[N.orange])
      G.poly(im, {{8,5},{10,9},{8,12},{6,9}}, C[N.gold])
      G.px(im, 8, 8, C[N.white])
    end },
    -- boss skull
    { name="icon_boss_skull", x=96, fn=function(im)
      -- horns
      G.poly(im, {{4,6},{1,2},{5,4}}, C[N.bronze])
      G.poly(im, {{11,6},{14,2},{10,4}}, C[N.bronze])
      -- skull
      G.ellipse(im, 7.5, 7.5, 4.6, 4.2, C[N.steel2])
      G.rect(im, 5, 10, 6, 3, C[N.silver])
      G.px(im, 6, 12, C[N.ink])
      G.px(im, 8, 12, C[N.ink])
      -- glowing crimson eyes
      G.rect(im, 5, 7, 2, 2, C[N.red1])
      G.rect(im, 9, 7, 2, 2, C[N.red1])
      G.px(im, 5, 7, C[N.sun])
      G.px(im, 9, 7, C[N.sun])
      G.px(im, 7, 9, C[N.ink])
    end },
    -- lock
    { name="icon_lock", x=112, fn=function(im)
      G.ellipse(im, 7.5, 5.5, 3.0, 3.2, C[N.steel1])
      G.ellipse(im, 7.5, 5.8, 1.5, 2.0, C[N.ink])
      G.rect(im, 4, 7, 8, 6, C[N.bronze])
      G.rect(im, 5, 7, 6, 4, C[N.gold])
      G.line(im, 5, 7, 10, 7, C[N.sun], 1)
      G.rect(im, 7, 9, 2, 3, C[N.ink])
    end },
  }

  -- Soul Ember: a glowing coal with a small flame (own row, the first is full)
  table.insert(icons, { name="icon_ember", x=0, y=104, fn=function(im)
    G.poly(im, {{8,1},{11,5},{10,9},{5,9},{5,5}}, C[N.orange])
    G.poly(im, {{8,4},{9,7},{8,9},{6,8}}, C[N.gold])
    G.poly(im, {{3,8},{12,8},{14,11},{11,14},{4,14},{1,11}}, C[N.wine])
    G.poly(im, {{4,9},{11,9},{12,11},{10,13},{5,13},{3,11}}, C[N.red1])
    G.line(im, 5, 10, 8, 12, C[N.gold], 1)
    G.line(im, 8, 12, 10, 10, C[N.orange], 1)
    G.px(im, 8, 6, C[N.white])
  end })

  for _, ic in ipairs(icons) do
    local iy = ic.y or 32
    local im = make_icon(ic.fn)
    G.blit(img, im, ic.x, iy)
    add_slice(spr, ic.name, ic.x, iy, 16, 16)
  end

  -- Bars (for sleek HUD & combat health bars)
  draw_bar(img, 0, 56, 48, 8, N.ink, N.abyss, N.dusk)
  draw_bar(img, 0, 68, 48, 8, N.wine, N.red1, N.orange)
  draw_bar(img, 0, 80, 48, 8, N.sky0, N.azure, N.cyan)
  draw_bar(img, 0, 92, 48, 8, N.bronze, N.gold, N.sun)

  -- Tab buttons (active & inactive)
  draw_ui_panel(img, 56, 56, 28, 20, N.slate, N.gold, N.bronze, N.sun)
  draw_ui_panel(img, 88, 56, 28, 20, N.abyss, N.steel0, N.dusk, nil)

  G.set_cel(spr, 1, 1, img)

  -- Register named slices
  add_slice(spr, "panel_9slice",  0,  0, 24, 24, {6, 6, 12, 12})
  add_slice(spr, "btn_normal",   28,  0, 32, 20, {6, 6, 20, 8})
  add_slice(spr, "btn_pressed",  64,  0, 32, 20, {6, 6, 20, 8})
  add_slice(spr, "slot_frame",  100,  0, 24, 24, {5, 5, 14, 14})
  add_slice(spr, "bar_bg",        0, 56, 48,  8, {3, 2, 42, 4})
  add_slice(spr, "bar_hp",        0, 68, 48,  8, {3, 2, 42, 4})
  add_slice(spr, "bar_mp",        0, 80, 48,  8, {3, 2, 42, 4})
  add_slice(spr, "bar_exp",       0, 92, 48,  8, {3, 2, 42, 4})
  add_slice(spr, "tab_active",   56, 56, 28, 20, {5, 5, 18, 10})
  add_slice(spr, "tab_inactive", 88, 56, 28, 20, {5, 5, 18, 10})

  spr:saveAs(app.fs.joinPath(UI_DIR, "ui_kit.aseprite"))
  spr:close()
  print("Generated ui_kit.aseprite")
end

build_weapons()
build_ui_kit()
