# CaptureView

A macOS app for playing a console through a USB video capture card. CaptureView opens a live preview, plays the card’s audio and measures frame pacing and latency. It uses Swift, AppKit, AVFoundation, Core Image and Metal.

[Instrukcja po polsku](Czytaj.txt) · English and Polish UI · Version 4.9

## Start here

1. Connect the console to the HDMI input on the card. Connect the card to your Mac over USB.
2. Open **CaptureView.app**. If you cloned the repository, build it first using the instructions below.
3. Allow camera access for the video preview. If you want sound, enable **Sound** and allow microphone access.
4. Press **⌘1** for 720p60 with Direct, NV12 and VSync. For finer details, try 1080p with Direct or Direct + FX. The bottom bar shows what the card actually delivers.

Use **CaptureView → Language / Język** to choose English, Polski or the system default. Quit and reopen the app to apply your choice. The system default uses the first supported language in macOS preferences and falls back to English.

### Hardware and limits

- Designed for Apple Silicon Macs. Build on a recent macOS installation with Apple Command Line Tools and an SDK that includes MetalFX and AppKit display links.
- The current video discovery code looks for an external device whose name contains **USB Video**. Audio monitoring expects one matching USB audio input. Other cards may require adapting the device filters.
- A card may advertise 60 FPS while delivering 30. The top selector marks that case with **60 → 30 FPS**. The frame rate of the game itself can be lower.
- **Direct** processes NV12 in one pass. **Direct + FX** adds MetalFX when the picture needs enlarging. **MetalFX**, **Lanczos** and **Fast** offer alternative scaling paths.
- Optional 30 → 60 frame generation needs a 30 FPS input, a 60 Hz display, NV12, VSync and Direct or Direct + FX. It can add latency and introduce visual artifacts. It starts disabled.

## Build and test

The repository contains source code and resources. The build script creates an ad hoc signed app in a temporary directory. It does not install dependencies or modify system settings.

```bash
./Uruchom.command --test
./Uruchom.command --build-only
```

The second command prints the app path. Copy that app to your Applications folder if you want to keep it. Running `./Uruchom.command` without arguments builds and launches the preview. The bundle is locally signed and has no Apple notarization.

The test script runs the suite in both languages without opening the capture card. Hardware-dependent tests print a skip message where Metal, MetalFX or Core Image is unavailable. Use the in-app comparisons to verify the live preview.

## Controls

| Shortcut | Action |
| --- | --- |
| ⌘1 | Set Direct, NV12, VSync and 720p60 |
| ⌘2 | Open picture modes |
| ⌘3 | Compare Direct with Direct + FX using the same frame generation |
| ⌘, | Return to the last settings tab |
| ⌘F | Toggle full screen |
| ⌘R | Reconnect the card and apply a pending pixel format change |
| ⌘D | Toggle the draggable performance overlay. Double-click it to reset its position |
| ⌘G | Toggle frame generation |
| ⌘P | Compare 30 FPS with the 4.5 and 4.6 generation algorithms |
| ⌘T / ⌘B | Compare scaling with VSync or with the current VSync setting |
| ⌘J / ⌘U | Toggle even pacing or the lower latency option at 30 FPS |
| ⌘S | Save a single source frame to a PNG file |
| ⌘L | Open local results and logs |

## Measurements and privacy

P50 is the median and P95 is the 95th percentile. App latency starts when a frame arrives in the app and ends at the presentation time reported by Metal. It excludes console processing, USB transport and panel response time. Generated frames contribute to displayed FPS and pacing, while the latency report tracks original frames.

CaptureView stores CSV metrics and test summaries in `~/Library/Logs/CaptureView`. No images or sound are included in these logs. A PNG is only written when you choose a destination. The app does not stream to a server. After a denied camera or microphone request, explicitly choosing **Ask Again** may reset that single permission for this app.

### Upgrading from PadView

Quit the old version before opening CaptureView. The bundle identifier stays the same to keep saved profiles and preferences. Existing logs remain in `~/Library/Logs/PadView`. macOS may ask for permissions again after a locally signed rebuild.
