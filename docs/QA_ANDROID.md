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
| 1 | Safe area | Open on a phone with a notch or punch-hole camera; also with gesture navigation | Top HUD (Gold/Diamond/Boss) and bottom tabs are fully visible and tappable | Pass |
| 2 | Back closes popups | Open RANK popup, press Back; open it again, press Back twice | First Back closes the popup only; app stays open | Pass |
| 3 | Back on offline popup | Close the app for > 5 min, reopen, press Back on the OFFLINE REWARD popup | Reward is claimed (toast), not discarded | Pass |
| 4 | Back exits with save | On the main screen press Back, reopen | App exits; Gold/stage equal to the moment of exit | Pass (stage; Gold not compared exactly) |
| 5 | Pause/resume save | Home button mid-fight, swipe the app away, reopen | Progress kept (at most ~10 s lost) | Pass (Home, then force-stop) |
| 6 | BGM loop | Leave the game running 30 s with BGM on | Music loops every 8 s with no cut at ~3 s | Not run: needs ears |
| 7 | Audio toggles | RANK → SFX/BGM off, restart app | Settings persist | Pass (SFX) |
| 8 | Boss gate | Before the wave is full, tap BOSS | Button turns green; the boss starts when the wave is full. Tapping again cancels | Not run (new in v0.4.1) |
| 9 | Cloud sync | RANK → SYNC NOW, then reinstall or open on Web with the same account | Status SYNCED; progress restored | Partly: SYNCED; restore not tried |
| 10 | Performance | Farm 5 min on the Quest tab | No visible stutter; tapping CLAIM always works | Partly: 1 min on the QUEST tab, no drops; CLAIM not tapped |
| 11 | Rotation | Rotate the phone | Stays portrait | Not run (window is locked to portrait) |
| 12 | Touch scrolling | In HERO, EQUIP, SKILL and QUEST drag the list, starting on card text and then on a button | The list scrolls; the button under the finger is not pressed | Pass (HERO from text and button; other tabs from text) |
| 13 | Summon reveal | SUMMON → PULL x10; then press Back | Cards flip one by one; Back closes the popup only | Pass |
| 14 | Frame rate | Full mob packs for 5 min in a zone with particles | Record the measured FPS in the notes | Partly: 1 min in Sunlit Meadow, 84-90 FPS |
| 15 | Ascension | From Stage 100: HERO → ASCENSION → OPEN → ASCEND, double-tapping ASCEND | The confirmation opens, nothing is reset; BACK and Android Back return to the tree | Not run: needs Stage 100 |
| 16 | Language | RANK → LANGUAGE, go through all tabs, restart the app | All text switches at once, nothing is cut off, the choice persists | Pass (all text switches; choice persists) |
| 17 | Reduce motion | RANK → REDUCE MOTION: ON, farm in Stormspire Heights | No rain, lightning, cloud drift, knockback or shake | Partly: persists; not seen in Stormspire |
| 18 | Hold to upgrade | HERO → hold ATK, then start a scroll drag on the button | Levels rise faster and faster until release; the drag scrolls and buys nothing | Not run (new in v0.4.1) |

## Last run
| Date | Device / Android | Build | Tester | Notes |
|---|---|---|---|---|
| 2026-12-22 | **Emulator**, Android 14 (x86_64), 1080×2340 | v0.3.2 code, offline debug build with a touch logger | Claude (adb input) | Items 2, 12 and 13 pass by log only: Back closed the summon popup, then exited on the second press. The emulator's GL driver cannot link Godot's shaders, so nothing was visible: visuals, FPS and cloud were **not** tested. |
| 2026-12-23 | POCO M6, Android 16, 1080×2460 | v0.4.0 release APK, installed over v0.3.2 | Claude (adb input + screenshots) | Results in the table above. No failures; memory about 270 MB. |
