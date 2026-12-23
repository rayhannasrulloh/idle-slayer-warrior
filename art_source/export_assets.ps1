# Export all .aseprite source files to godot/assets/sprites/ (PNG + JSON metadata)
# Usage: powershell -ExecutionPolicy Bypass -File art_source/export_assets.ps1
# Optional: -Regenerate to rebuild .aseprite files from art_source/scripts/ first

param(
    [switch]$Regenerate
)

$ErrorActionPreference = "Stop"

$Aseprite = "C:\Program Files\Aseprite\Aseprite.exe"
if (-not (Test-Path $Aseprite)) {
    throw "Aseprite CLI not found at $Aseprite"
}

$RepoRoot = Split-Path -Parent $PSScriptRoot
$SpriteOut = Join-Path $RepoRoot "godot\assets\sprites"

# Run Aseprite reliably on Windows (Wait for GUI-subsystem exe exit code)
function Invoke-Aseprite {
    param([string[]]$AseArgs)
    & $Aseprite @AseArgs | Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw "Aseprite failed (exit $LASTEXITCODE): $($AseArgs -join ' ')"
    }
}

if ($Regenerate) {
    Write-Host "=== Regenerating .aseprite sources from Lua scripts ==="
    foreach ($gen in @("gen_characters.lua", "gen_weapons_ui.lua", "gen_skill_icons_v040.lua", "gen_bg_vfx.lua", "gen_biomes_v020.lua", "gen_creatures_v032.lua", "gen_backgrounds_v032.lua")) {
        $scriptPath = Join-Path $PSScriptRoot "scripts\$gen"
        Invoke-Aseprite @("-b", "--script", $scriptPath)
    }
}

$Dirs = @("hero", "weapons", "enemies", "backgrounds", "vfx", "ui")
foreach ($d in $Dirs) {
    New-Item -ItemType Directory -Force -Path (Join-Path $SpriteOut $d) | Out-Null
}

Write-Host "=== Exporting characters ==="
# Hero sheet (exclude weapon_anchor guide layer so rendered hero is clean)
Invoke-Aseprite @(
    "-b", (Join-Path $PSScriptRoot "characters\hero.aseprite"),
    "--ignore-layer", "weapon_anchor",
    "--sheet", (Join-Path $SpriteOut "hero\hero.png"),
    "--data", (Join-Path $SpriteOut "hero\hero.json"),
    "--sheet-type", "horizontal",
    "--format", "json-array",
    "--list-tags", "--list-layers"
)

# Enemies & Bosses
foreach ($name in @(
    "slime", "goblin", "stone_warden", "mire_colossus", "ember_titan", "dread_sentinel",
    "gloom_imp", "dusk_bat", "frost_jelly", "rime_wolf", "tide_crab", "drowned_raider",
    "volt_wisp", "spire_lancer", "void_ooze", "abyss_hound",
    "rimeclaw_behemoth", "coral_juggernaut", "storm_herald", "abyssal_sovereign")) {
    Invoke-Aseprite @(
        "-b", (Join-Path $PSScriptRoot "characters\$name.aseprite"),
        "--sheet", (Join-Path $SpriteOut "enemies\$name.png"),
        "--data", (Join-Path $SpriteOut "enemies\$name.json"),
        "--sheet-type", "horizontal",
        "--format", "json-array",
        "--list-tags", "--list-layers"
    )
}

Write-Host "=== Exporting weapons (handled with per-layer horizontal sheets in export_helpers.lua) ==="

Write-Host "=== Exporting background parallax layers ==="
foreach ($bg in @("bg_meadow", "bg_hollow", "bg_ridge", "bg_keep", "bg_frostfang", "bg_sunken", "bg_stormspire", "bg_abyssal")) {
    Invoke-Aseprite @(
        "-b", (Join-Path $PSScriptRoot "backgrounds\$bg.aseprite"),
        "--split-layers",
        "--save-as", (Join-Path $SpriteOut "backgrounds\${bg}_{layer}.png")
    )
    # Also export a flattened composite reference for previewing
    Invoke-Aseprite @(
        "-b", (Join-Path $PSScriptRoot "backgrounds\$bg.aseprite"),
        "--save-as", (Join-Path $SpriteOut "backgrounds\${bg}_composite.png")
    )
}

Write-Host "=== Exporting grayscale VFX sheets ==="
foreach ($vfx in @("vfx_slash", "vfx_burst", "vfx_bolt", "vfx_aura")) {
    Invoke-Aseprite @(
        "-b", (Join-Path $PSScriptRoot "vfx\$vfx.aseprite"),
        "--sheet", (Join-Path $SpriteOut "vfx\$vfx.png"),
        "--data", (Join-Path $SpriteOut "vfx\$vfx.json"),
        "--sheet-type", "horizontal",
        "--format", "json-array",
        "--list-tags"
    )
}

Write-Host "=== Exporting UI atlas + metadata ==="
Invoke-Aseprite @(
    "-b", (Join-Path $PSScriptRoot "ui\ui_kit.aseprite"),
    "--sheet", (Join-Path $SpriteOut "ui\ui_kit.png"),
    "--data", (Join-Path $SpriteOut "ui\ui_kit.json"),
    "--format", "json-array",
    "--list-slices"
)

Write-Host "=== Exporting hero anchors, UI slices, and individual weapon PNGs ==="
Invoke-Aseprite @("-b", "--script", (Join-Path $PSScriptRoot "scripts\export_helpers.lua"))

Write-Host "=== Asset export complete ==="
