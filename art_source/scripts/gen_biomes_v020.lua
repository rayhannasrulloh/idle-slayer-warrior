-- Generates the CC0 1.0 golem bosses mire_colossus and ember_titan (80x80, 18 frames).

local script_dir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local root_dir = app.fs.filePath(app.fs.filePath(script_dir))
local G = dofile(app.fs.joinPath(script_dir, "common.lua"))
local C, N = G.C, G.N

local CHAR_DIR = app.fs.joinPath(root_dir, "art_source/characters")
G.ensure_dir(CHAR_DIR)

local BossKit = dofile(app.fs.joinPath(script_dir, "boss_kit.lua"))
local function build_themed_boss(filename, cfg)
  BossKit.build_themed_boss(CHAR_DIR, filename, cfg)
end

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
