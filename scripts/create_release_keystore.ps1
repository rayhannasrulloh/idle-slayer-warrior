# Generate an Android release keystore strictly OUTSIDE the Git repository.
# Usage: powershell -ExecutionPolicy Bypass -File scripts/create_release_keystore.ps1
# Optional: -OutPath "D:\keys\idle-slayer-warrior-release.jks" -Alias "slayer_release"

param(
    [string]$OutPath = (Join-Path $env:USERPROFILE ".android\idle-slayer-warrior-release.jks"),
    [string]$Alias = "idle_slayer_release"
)

$ErrorActionPreference = "Stop"

$RepoRoot = [IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
$FullOut = [IO.Path]::GetFullPath($OutPath)

if ($FullOut.StartsWith($RepoRoot, [StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to create keystore inside the repository ($RepoRoot). Choose an external path."
}

if (Test-Path $FullOut) {
    throw "Keystore already exists at $FullOut. Back it up or pass a different -OutPath."
}

$Keytool = Get-Command keytool -ErrorAction SilentlyContinue
if (-not $Keytool) {
    $candidates = Get-ChildItem "C:\Program Files\Eclipse Adoptium", "C:\Program Files\Java" -Recurse -Filter "keytool.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($candidates) { $Keytool = $candidates.FullName }
    else { throw "keytool not found. Install JDK 17 (Temurin17) or add keytool to PATH." }
} else {
    $Keytool = $Keytool.Source
}

New-Item -ItemType Directory -Force (Split-Path -Parent $FullOut) | Out-Null

Write-Host "Creating Android release keystore OUTSIDE repo at:"
Write-Host "  $FullOut"
Write-Host "You will be prompted interactively for the keystore password."

& $Keytool -genkeypair -v `
    -keystore $FullOut `
    -alias $Alias `
    -keyalg RSA -keysize 2048 -validity 10000 `
    -storetype PKCS12

if ($LASTEXITCODE -ne 0) {
    throw "keytool failed with exit code $LASTEXITCODE"
}

Write-Host ""
Write-Host "Done! Back up BOTH the keystore file and password securely."
Write-Host "To build a signed release APK:"
Write-Host "  `$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = '$FullOut'"
Write-Host "  `$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = '$Alias'"
Write-Host "  `$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = '<your-password>'"
Write-Host "  powershell -ExecutionPolicy Bypass -File scripts/build_android.ps1"
