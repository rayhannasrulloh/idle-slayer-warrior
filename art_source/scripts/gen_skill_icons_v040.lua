-- One 32x32 icon per skill (v0.4.0). CC0 1.0 original work.
-- Writes art_source/ui/skill_icons.aseprite (one layer per skill) and exports
-- godot/assets/sprites/skills/<skill_id>.png.
--
-- Every icon shows what the skill does as one large shape on a dark backdrop in
-- its element's color: Ember wine, Frost night blue, Storm violet, Gale pine.
-- Passives have a round backdrop, castable skills a square one.

local script_dir = debug.getinfo(1, "S").source:match("@?(.*[/\\])") or "./"
local G = dofile(script_dir .. "common.lua")
local C, N = G.C, G.N
local ROOT = app.fs.normalizePath(app.fs.joinPath(script_dir, "../.."))

local BACK = { Ember = N.wine, Frost = N.sky0, Storm = N.violet0, Gale = N.pine }
local RIM = { Ember = N.red0, Frost = N.sky1, Storm = N.violet1, Gale = N.moss }

local function P(im, pts, c) G.poly(im, pts, C[c]) end
local function L(im, x0, y0, x1, y1, c, w) G.line(im, x0, y0, x1, y1, C[c], w or 1) end
local function O(im, x, y, r, c) G.circle(im, x, y, r, C[c]) end

-- Arc made of short segments; angles in degrees, 0 = right, 90 = down.
local function arc(im, cx, cy, r, a0, a1, c, w)
  local px, py
  for a = a0, a1, 6 do
    local x, y = cx + r * math.cos(math.rad(a)), cy + r * math.sin(math.rad(a))
    if px then L(im, px, py, x, y, c, w) end
    px, py = x, y
  end
end

local function flame(im, x, y, s)
  P(im, {{x, y - 9 * s}, {x + 5 * s, y - 2 * s}, {x + 4 * s, y + 4 * s}, {x, y + 6 * s}, {x - 4 * s, y + 4 * s}, {x - 5 * s, y - 2 * s}}, N.red1)
  P(im, {{x + 1 * s, y - 5 * s}, {x + 3 * s, y}, {x + 2 * s, y + 4 * s}, {x - 2 * s, y + 4 * s}, {x - 3 * s, y}}, N.orange)
  P(im, {{x, y - 1 * s}, {x + 1.5 * s, y + 2 * s}, {x, y + 4 * s}, {x - 1.5 * s, y + 2 * s}}, N.sun)
end

local SKILLS = {
  -- A wide sweeping slash of fire
  { "ember_arc", "Ember", function(im)
    P(im, {{4,22},{6,12},{14,5},{25,4},{29,8},{19,10},{12,15},{9,25}}, N.red1)
    P(im, {{6,21},{8,13},{15,7},{25,6},{17,9},{11,14},{8,22}}, N.orange)
    P(im, {{8,17},{12,11},{20,7},{13,11},{9,18}}, N.sun)
    O(im, 15, 21, 1.6, N.orange); O(im, 21, 16, 1.6, N.red1); O(im, 22, 24, 1.1, N.orange)
  end },
  -- A spear of ice thrusting to the upper right
  { "frost_lance", "Frost", function(im)
    L(im, 5, 27, 17, 15, N.azure, 3.4)
    L(im, 5, 27, 17, 15, N.cyan, 1.4)
    P(im, {{28,4},{24,17},{19,18},{14,13},{15,8}}, N.azure)
    P(im, {{28,4},{21,15},{17,14},{17,10}}, N.cyan)
    P(im, {{28,4},{20,12},{18,11}}, N.white)
    L(im, 9, 17, 15, 23, N.silver, 1.6)
  end },
  -- A burning rock falling from the sky
  { "cinder_burst", "Ember", function(im)
    P(im, {{29,2},{21,6},{12,14},{19,21},{26,12}}, N.red1)
    P(im, {{27,4},{20,8},{14,14},{19,19},{24,12}}, N.orange)
    P(im, {{24,7},{18,12},{19,16}}, N.sun)
    O(im, 12, 20, 7, N.bark); O(im, 11, 19, 5, N.wood)
    L(im, 8, 18, 12, 22, N.orange, 1.2); L(im, 12, 22, 15, 19, N.gold, 1.2)
    L(im, 3, 29, 23, 29, N.orange, 1.4)
  end },
  -- One bolt jumping between three points
  { "static_chain", "Storm", function(im)
    L(im, 5, 9, 13, 19, N.violet1, 4); L(im, 13, 19, 17, 11, N.violet1, 4); L(im, 17, 11, 27, 23, N.violet1, 4)
    L(im, 5, 9, 13, 19, N.orchid, 2); L(im, 13, 19, 17, 11, N.orchid, 2); L(im, 17, 11, 27, 23, N.orchid, 2)
    for _, p in ipairs({ {5,9}, {15,15}, {27,23} }) do O(im, p[1], p[2], 3.2, N.orchid); O(im, p[1], p[2], 1.6, N.white) end
  end },
  -- A winged boot
  { "gale_tempo", "Gale", function(im)
    P(im, {{13,7},{20,7},{20,18},{27,21},{27,25},{12,25}}, N.wood)
    P(im, {{14,8},{18,8},{18,19},{24,22},{14,22}}, N.leather)
    L(im, 12, 26, 27, 26, N.bark, 2)
    P(im, {{14,17},{3,7},{4,13},{7,15},{5,17},{9,19}}, N.sprout)
    L(im, 13, 17, 5, 10, N.white, 1); L(im, 12, 18, 7, 16, N.leaf, 1)
  end },
  -- A clenched gauntlet
  { "iron_resolve", "Gale", function(im)
    P(im, {{8,9},{23,9},{25,13},{24,20},{9,20},{7,15}}, N.steel1)
    for i = 0, 3 do G.rect(im, 9 + i * 4, 8, 3, 6, C[N.steel2]); L(im, 9 + i * 4, 8, 11 + i * 4, 8, N.white, 1) end
    P(im, {{7,14},{16,14},{17,18},{8,19}}, N.silver)
    G.rect(im, 10, 21, 13, 6, C[N.steel0]); L(im, 10, 21, 22, 21, N.gold, 1.4); L(im, 10, 26, 22, 26, N.bronze, 1.4)
  end },
  -- An hourglass wrapped by a quickening arrow
  { "battle_trance", "Storm", function(im)
    G.rect(im, 10, 6, 12, 2, C[N.gold]); G.rect(im, 10, 24, 12, 2, C[N.gold])
    P(im, {{11,8},{21,8},{16,16}}, N.silver); P(im, {{16,16},{21,24},{11,24}}, N.silver)
    P(im, {{13,10},{19,10},{16,15}}, N.orchid); P(im, {{16,20},{20,24},{12,24}}, N.orchid)
    arc(im, 16, 16, 12.5, -60, 60, N.cyan, 2); P(im, {{25,24},{19,28},{26,30}}, N.cyan)
    arc(im, 16, 16, 12.5, 120, 240, N.cyan, 2); P(im, {{7,8},{13,4},{6,2}}, N.cyan)
  end },
  -- A cracked heart that still burns
  { "last_stand", "Ember", function(im)
    flame(im, 16, 10, 1.1)
    O(im, 11, 15, 5.4, N.red0); O(im, 21, 15, 5.4, N.red0); P(im, {{6,17},{26,17},{16,29}}, N.red0)
    O(im, 11, 15, 4, N.red1); O(im, 21, 15, 4, N.red1); P(im, {{8,17},{24,17},{16,26}}, N.red1)
    L(im, 16, 12, 13, 17, N.ink, 1.6); L(im, 13, 17, 18, 20, N.ink, 1.6); L(im, 18, 20, 15, 26, N.ink, 1.6)
    L(im, 8, 13, 10, 12, N.skin1, 1.4)
  end },
  -- Three wind blades spreading like a fan
  { "windshear_fan", "Gale", function(im)
    for _, t in ipairs({ {12,3}, {22,5}, {29,14} }) do
      local dx, dy = t[1] - 6, t[2] - 27
      local l = math.sqrt(dx * dx + dy * dy); local nx, ny = -dy / l * 3.4, dx / l * 3.4
      local mx, my = 6 + dx * 0.62, 27 + dy * 0.62
      P(im, {{6,27},{mx + nx, my + ny},{t[1],t[2]},{mx - nx, my - ny}}, N.leaf)
      P(im, {{6,27},{mx + nx, my + ny},{t[1],t[2]}}, N.sprout)
      L(im, 8, 25, t[1], t[2], N.white, 1)
    end
    O(im, 6, 27, 2, N.gold)
  end },
  -- A diving raptor's claw
  { "falling_talon", "Gale", function(im)
    P(im, {{10,3},{22,3},{21,11},{11,11}}, N.leaf); L(im, 13, 4, 13, 9, N.sprout, 1.4); L(im, 18, 4, 18, 9, N.sprout, 1.4)
    for _, k in ipairs({ {11,12,5,19,9,27}, {16,13,15,21,17,30}, {21,12,27,19,24,27} }) do
      L(im, k[1], k[2], k[3], k[4], N.bronze, 4); P(im, {{k[3]-2,k[4]-1},{k[3]+2,k[4]},{k[5],k[6]}}, N.silver)
      L(im, k[1], k[2], k[3], k[4], N.gold, 2); L(im, k[3], k[4], k[5], k[6], N.white, 1)
    end
  end },
  -- Ice spikes standing in a ring
  { "hoarfrost_ring", "Frost", function(im)
    for i = 0, 7 do
      local a = math.rad(i * 45); local ca, sa = math.cos(a), math.sin(a)
      local bx, by = 16 + ca * 7, 16 + sa * 7
      P(im, {{bx - sa * 3, by + ca * 3},{16 + ca * 14, 16 + sa * 14},{bx + sa * 3, by - ca * 3}}, N.cyan)
      L(im, bx, by, 16 + ca * 12, 16 + sa * 12, N.white, 1)
    end
    arc(im, 16, 16, 7, 0, 360, N.azure, 2.6); arc(im, 16, 16, 7, 0, 360, N.silver, 1)
  end },
  -- A target mark struck by lightning
  { "storm_brand", "Storm", function(im)
    arc(im, 16, 18, 10, 0, 360, N.orchid, 2.2)
    for _, k in ipairs({ {3,18,8,18}, {24,18,29,18}, {16,26,16,30} }) do L(im, k[1], k[2], k[3], k[4], N.orchid, 2) end
    P(im, {{20,1},{10,17},{15,17},{12,28},{23,13},{17,13}}, N.gold)
    P(im, {{19,4},{12,16},{16,16},{14,23},{21,14},{16,14}}, N.sun)
  end },
  -- A drop over calm ripples
  { "still_waters", "Frost", function(im)
    G.ellipse(im, 16, 24, 11, 4, C[N.azure]); G.ellipse(im, 16, 24, 9, 2.8, C[N.sky1])
    G.ellipse(im, 16, 24, 6, 1.9, C[N.cyan]); G.ellipse(im, 16, 24, 4, 1.1, C[N.sky1])
    P(im, {{16,3},{21,12},{11,12}}, N.cyan); O(im, 16, 14, 5.4, N.cyan)
    O(im, 17, 15, 3.6, N.azure); L(im, 13, 12, 13, 15, N.white, 1.6)
  end },
  -- Warm hands-off heal: a cross glowing inside a flame
  { "ember_mending", "Ember", function(im)
    flame(im, 16, 18, 1.75)
    G.rect(im, 13, 12, 6, 16, C[N.wine]); G.rect(im, 8, 17, 16, 6, C[N.wine])
    G.rect(im, 14, 13, 4, 14, C[N.white]); G.rect(im, 9, 18, 14, 4, C[N.white])
  end },
}

local names = {}
for i, s in ipairs(SKILLS) do names[i] = s[1] end
local spr = G.new_sprite(32, 32, 1, names)
local out = app.fs.joinPath(ROOT, "godot/assets/sprites/skills")
G.ensure_dir(out)
local PASSIVE = { gale_tempo = true, iron_resolve = true, still_waters = true }
for i, s in ipairs(SKILLS) do
  local id, el, draw = s[1], s[2], s[3]
  local fg = G.new_img(32, 32)
  draw(fg)
  fg = G.outline(fg, C[N.ink])
  local im = G.new_img(32, 32)
  if PASSIVE[id] then
    O(im, 15.5, 15.5, 15.4, RIM[el]); O(im, 15.5, 15.5, 14.2, BACK[el])
  else
    G.rect(im, 1, 0, 30, 32, C[RIM[el]]); G.rect(im, 0, 1, 32, 30, C[RIM[el]]); G.rect(im, 1, 1, 30, 30, C[BACK[el]])
  end
  im:drawImage(fg, Point(0, 0))
  G.set_cel(spr, i, 1, im)
  im:saveAs(app.fs.joinPath(out, id .. ".png"))
end
spr:saveAs(app.fs.joinPath(ROOT, "art_source/ui/skill_icons.aseprite"))
spr:close()
print("Generated skill_icons.aseprite and " .. #SKILLS .. " icons")
