-- Shared 18-frame 80x80 boss builder (CC0 1.0, original designs).
-- Used by gen_biomes_v020.lua (v0.2 zone bosses) and gen_zones_v030.lua.
-- Styles: treant, titan, sentinel (default), frost, coral, storm, abyss.

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N

local K = {}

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

function K.build_themed_boss(out_dir, filename, cfg)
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
        elseif cfg.style == "frost" then
          -- Jagged ice shards jutting from each pauldron
          G.poly(body, {{px-4,py-4},{px+s*3,py-16},{px+2,py-4}}, C[N.cyan])
          G.poly(body, {{px+s*1,py-4},{px+s*10,py-12},{px+s*5,py-2}}, C[N.silver])
          G.px(glow, px + s * 3, py - 14, C[N.white])
        elseif cfg.style == "coral" then
          -- Branching coral growths and a barnacle cluster
          G.line(body, px, py - 4, px + s * 6, py - 14, cfg.trim, 2)
          G.line(body, px + s * 3, py - 9, px + s * 10, py - 11, cfg.trim, 1.5)
          G.line(body, px + s * 5, py - 12, px + s * 3, py - 17, C[N.orchid], 1)
          G.circle(body, px - s * 3, py + 2, 1.5, C[N.silver])
          G.px(glow, px + s * 6, py - 14, C[N.orchid])
        elseif cfg.style == "storm" then
          -- Lightning-rod prongs crackling with charge
          G.line(body, px, py - 4, px + s * 4, py - 17, cfg.trim, 2)
          G.line(body, px + s * 4, py - 17, px + s * 8, py - 13, cfg.trim, 1)
          G.px(glow, px + s * 4, py - 18, C[N.sun])
          G.px(glow, px + s * 8, py - 14, C[N.cyan])
        elseif cfg.style == "abyss" then
          -- Hooked obsidian spikes with an ember eye
          G.poly(body, {{px-4,py-4},{px+s*12,py-18},{px+s*2,py-7},{px+5,py-3}}, cfg.trim)
          G.circle(body, px, py, 2.5, C[N.ink])
          G.px(glow, px, py, C[N.red1])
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
      elseif cfg.style == "frost" then
        -- Crown of icicle tusks
        G.poly(body, {{hx-9,hy-5},{hx-14,hy-18},{hx-5,hy-6}}, C[N.cyan])
        G.poly(body, {{hx-3,hy-6},{hx-1,hy-20},{hx+1,hy-6}}, C[N.white])
        G.poly(body, {{hx+4,hy-6},{hx+13,hy-17},{hx+8,hy-5}}, C[N.cyan])
        G.px(glow, hx - 1, hy - 19, C[N.white])
      elseif cfg.style == "coral" then
        -- Fan-shaped fin crest
        G.poly(body, {{hx-8,hy-5},{hx-4,hy-17},{hx+2,hy-19},{hx+8,hy-15},{hx+9,hy-5}}, cfg.trim)
        G.line(body, hx - 3, hy - 6, hx - 3, hy - 15, C[N.orchid], 1)
        G.line(body, hx + 2, hy - 6, hx + 3, hy - 17, C[N.orchid], 1)
        G.line(body, hx + 6, hy - 6, hx + 7, hy - 13, C[N.orchid], 1)
      elseif cfg.style == "storm" then
        -- Forked lightning horns
        G.line(body, hx - 6, hy - 5, hx - 11, hy - 12, cfg.trim, 2)
        G.line(body, hx - 11, hy - 12, hx - 8, hy - 15, cfg.trim, 2)
        G.line(body, hx - 8, hy - 15, hx - 13, hy - 21, cfg.trim, 1)
        G.line(body, hx + 5, hy - 5, hx + 10, hy - 12, cfg.trim, 2)
        G.line(body, hx + 10, hy - 12, hx + 7, hy - 15, cfg.trim, 2)
        G.line(body, hx + 7, hy - 15, hx + 12, hy - 21, cfg.trim, 1)
        G.px(glow, hx - 13, hy - 21, C[N.sun])
        G.px(glow, hx + 12, hy - 21, C[N.sun])
      elseif cfg.style == "abyss" then
        -- Tall spiked crown with a burning gem
        for i = -2, 2 do
          local tip = 16 + (2 - math.abs(i)) * 4
          G.poly(body, {{hx+i*4-2,hy-5},{hx+i*4,hy-tip},{hx+i*4+2,hy-5}}, (i == 0) and cfg.trim or cfg.lit)
        end
        G.rect(body, hx - 9, hy - 7, 18, 3, cfg.trim)
        G.circle(glow, hx, hy - 10, 1.5, C[N.red1])
        G.px(glow, hx, hy - 10, C[N.sun])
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
  spr:saveAs(app.fs.joinPath(out_dir, filename))
  spr:close()
  print("Generated " .. filename)
end


return K
