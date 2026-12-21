# Build Android APK (signed Release when GODOT_ANDROID_KEYSTORE_RELEASE_* env vars are set,
# otherwise Debug APK for local sideload testing). Never stores keystore secrets in Git.
# Usage: powershell -ExecutionPolicy Bypass -File scripts/build_android.ps1

param(
    [string]$GodotExe = "C:\Games\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe",
    [string]$OutApk = ""
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $GodotExe)) {
    throw "Godot console executable not found at $GodotExe"
}

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ProjDir = Join-Path $RepoRoot "godot"
$OutDir = Join-Path $RepoRoot "build\android"
New-Item -ItemType Directory -Force $OutDir | Out-Null

# Fall back to the credentials file written by create_release_keystore.ps1 -Generate.
$credFile = Join-Path $env:USERPROFILE ".android\idle-slayer-warrior-release.jks.credentials"
if ([string]::IsNullOrWhiteSpace($env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH) -and (Test-Path $credFile)) {
    foreach ($line in Get-Content $credFile) {
        if ($line -match '^(GODOT_ANDROID_KEYSTORE_RELEASE_[A-Z]+)=(.*)$') {
            Set-Item -Path ("env:" + $Matches[1]) -Value $Matches[2]
        }
    }
    Write-Host "Using release keystore credentials from $credFile"
}

$ksPath = $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH
$ksUser = $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER
$ksPass = $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
$useRelease = (-not [string]::IsNullOrWhiteSpace($ksPath)) -and (-not [string]::IsNullOrWhiteSpace($ksUser)) -and (-not [string]::IsNullOrWhiteSpace($ksPass))

if ($useRelease) {
    $fullKs = [IO.Path]::GetFullPath($ksPath)
    $fullRepo = [IO.Path]::GetFullPath($RepoRoot)
    if ($fullKs.StartsWith($fullRepo, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing to use a release keystore inside the repository."
    }
    if (-not (Test-Path $fullKs)) {
        throw "Release keystore not found at $fullKs"
    }
    if ([string]::IsNullOrWhiteSpace($OutApk)) {
        $OutApk = Join-Path $OutDir "idle-slayer-warrior-release.apk"
    }
    Write-Host "=== Exporting SIGNED RELEASE Android APK ==="
    & $GodotExe --headless --path $ProjDir --export-release "Android" $OutApk | Out-Host
} else {
    if ([string]::IsNullOrWhiteSpace($OutApk)) {
        $OutApk = Join-Path $OutDir "idle-slayer-warrior.apk"
    }
    Write-Host "=== Exporting DEBUG Android APK (set GODOT_ANDROID_KEYSTORE_RELEASE_* for signed release) ==="
    & $GodotExe --headless --path $ProjDir --export-debug "Android" $OutApk | Out-Host
}

if ($LASTEXITCODE -ne 0) {
    throw "Godot Android export failed (exit $LASTEXITCODE)"
}

$mb = [math]::Round(((Get-Item $OutApk).Length / 1MB), 2)
Write-Host "APK built: $OutApk ($mb MB)"

$apksigner = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" -Recurse -Filter "apksigner.bat" -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending | Select-Object -First 1
if ($apksigner) {
    & $apksigner.FullName verify --print-certs $OutApk | Select-Object -First 5 | Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw "apksigner verification failed!"
    }
}
