# Android Device QA Checklist

Run on a physical phone before every release. Copy the table into the release PR or issue and fill it in.

## Setup
```powershell
# Signed release APK (uses ~/.android/idle-slayer-warrior-release.jks.credentials when present)
powershell -ExecutionPolicy Bypass -File scripts/build_android.ps1
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r build/android/idle-slayer-warrior-release.apk
```
A phone that has a **debug-signed** build installed (v0.2.2 and earlier) must uninstall it first: Android refuses to update an app signed with a different key. Cloud saves survive the reinstall; a `LOCAL_ONLY` save does not.

## Checklist

| # | Check | How | Expected | Result |
|---|---|---|---|---|
| 1 | Safe area | Open on a phone with a notch or punch-hole camera; also with gesture navigation | Top HUD (Gold/Diamond/Boss) and bottom tabs are fully visible and tappable | |
| 2 | Back closes popups | Open RANK popup, press Back; open it again, press Back twice | First Back closes the popup only; app stays open | |
| 3 | Back on offline popup | Close the app for > 5 min, reopen, press Back on the OFFLINE REWARD popup | Reward is claimed (toast), not discarded | |
| 4 | Back exits with save | On the main screen press Back, reopen | App exits; Gold/stage equal to the moment of exit | |
| 5 | Pause/resume save | Home button mid-fight, swipe the app away, reopen | Progress kept (at most ~10 s lost) | |
| 6 | BGM loop | Leave the game running 30 s with BGM on | Music loops every 8 s with no cut at ~3 s | |
| 7 | Audio toggles | RANK → SFX/BGM off, restart app | Settings persist | |
| 8 | Boss gate | Before the wave is full, tap BOSS | Button is dimmed; toast "Clear the wave first!" | |
| 9 | Cloud sync | RANK → SYNC NOW, then reinstall or open on Web with the same account | Status SYNCED; progress restored | |
| 10 | Performance | Farm 5 min on the Quest tab | No visible stutter; tapping CLAIM always works | |
| 11 | Rotation | Rotate the phone | Stays portrait | |

## Last run
| Date | Device / Android | Build | Tester | Notes |
|---|---|---|---|---|
| — | — | — | — | Not run yet (no device connected during v0.3.0 M0) |
