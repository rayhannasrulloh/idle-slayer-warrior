# Export single-threaded Web build with content-hashed filenames for safe long-term CDN caching.
# Preserves build/web/.vercel/ link directory when present.
# Usage: powershell -ExecutionPolicy Bypass -File scripts/build_web.ps1

param(
    [string]$GodotExe = "C:\Games\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe",
    [string]$Version = ""
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $GodotExe)) {
    throw "Godot console executable not found at $GodotExe"
}

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ProjDir = Join-Path $RepoRoot "godot"
$OutDir = Join-Path $RepoRoot "build\web"
$VercelConfig = Join-Path $RepoRoot "web\vercel.json"

# Version comes from application/config/version in project.godot (single source of truth).
if ([string]::IsNullOrWhiteSpace($Version)) {
    $verLine = Select-String -Path (Join-Path $ProjDir "project.godot") -Pattern '^config/version="([^"]+)"' | Select-Object -First 1
    if ($null -eq $verLine) { throw "application/config/version missing in project.godot" }
    $Version = $verLine.Matches[0].Groups[1].Value
}

New-Item -ItemType Directory -Force $OutDir | Out-Null

# Remove previous hashed/unhashed bundle artifacts while keeping .vercel/
Get-ChildItem -Path $OutDir -File | Where-Object {
    $_.Name -match '^index(\.[0-9a-f]{8})?\.(js|wasm|pck|audio\.worklet\.js|audio\.position\.worklet\.js)$' -or
    $_.Name -eq 'version.json'
} | Remove-Item -Force

Write-Host "=== Exporting Web (Release, Single-Threaded) ==="
& $GodotExe --headless --path $ProjDir --export-release "Web" (Join-Path $OutDir "index.html") | Out-Host
if ($LASTEXITCODE -ne 0) {
    throw "Godot Web export failed (exit $LASTEXITCODE)"
}

# Compute single deterministic 8-char SHA-256 hash across all runtime bundle artifacts
$bundleExts = @(".js", ".wasm", ".pck", ".audio.worklet.js", ".audio.position.worklet.js")
$sha = [Security.Cryptography.SHA256]::Create()
$ms = New-Object IO.MemoryStream
try {
    foreach ($ext in $bundleExts) {
        $p = Join-Path $OutDir ("index" + $ext)
        if (Test-Path $p) {
            $fh = [IO.File]::ReadAllBytes($p)
            $ms.Write($fh, 0, $fh.Length)
        }
    }
    $hashBytes = $sha.ComputeHash($ms.ToArray())
    $hash = ([BitConverter]::ToString($hashBytes)).Replace("-", "").ToLowerInvariant().Substring(0, 8)
} finally {
    $ms.Dispose()
    $sha.Dispose()
}

$prefix = "index.$hash"
foreach ($ext in $bundleExts) {
    $src = Join-Path $OutDir ("index" + $ext)
    if (Test-Path $src) {
        Move-Item -Path $src -Destination (Join-Path $OutDir ($prefix + $ext)) -Force
    }
}

$htmlPath = Join-Path $OutDir "index.html"
$html = [IO.File]::ReadAllText($htmlPath, [Text.Encoding]::UTF8)
$html = $html.Replace('<script src="index.js"></script>', "<script src=`"$prefix.js`"></script>")
$html = $html.Replace('"executable":"index"', "`"executable`":`"$prefix`"")
$html = $html.Replace('"index.pck"', "`"$prefix.pck`"")
$html = $html.Replace('"index.wasm"', "`"$prefix.wasm`"")
$html = $html.Replace('__GAME_VERSION__', $Version)
$utf8NoBom = New-Object Text.UTF8Encoding($false)
[IO.File]::WriteAllText($htmlPath, $html, $utf8NoBom)

$meta = @{
    version  = $Version
    hash     = $hash
    prefix   = $prefix
    built_at = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
} | ConvertTo-Json
[IO.File]::WriteAllText((Join-Path $OutDir "version.json"), $meta, $utf8NoBom)

Copy-Item $VercelConfig (Join-Path $OutDir "vercel.json") -Force

Write-Host "=== Cache-busted Web build ready ($prefix) ==="
Get-ChildItem $OutDir -File | Select-Object Name, @{Name="MB";Expression={[math]::Round($_.Length/1MB,2)}} | Format-Table -AutoSize
