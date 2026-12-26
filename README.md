<img src="Resources/CaptureView.png" alt="" width="110">

# CaptureView 5.0.1

A macOS app for playing a console through a USB video capture card. CaptureView opens a live preview, plays the card’s audio and measures frame pacing and latency. It uses Swift, AppKit, AVFoundation, Core Image and Metal.

[Instrukcja po polsku](README.pl.txt) · English and Polish UI · [Download for Apple Silicon](https://github.com/kubanowalski/CaptureView/releases/latest)

[![macOS build and tests](https://github.com/kubanowalski/CaptureView/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/kubanowalski/CaptureView/actions/workflows/ci.yml) · [MIT license](LICENSE) · [Changes](CHANGELOG.md) · [Privacy](PRIVACY.md) · [Security](SECURITY.md)

## Install or upgrade

Download **CaptureView-5.0.1-macOS-arm64.zip** from [Releases](https://github.com/kubanowalski/CaptureView/releases), extract it, and drag **CaptureView.app** to Applications. This is a local ad hoc build without Apple notarization. If macOS blocks the downloaded app, you can build it locally using the instructions below.

If you already use 5.0, replace the app and keep your settings. To verify the download, run `shasum -a 256 CaptureView-5.0.1-macOS-arm64.zip` in the download folder and compare the result with the SHA-256 in the release notes.

**Upgrading from before 5.0?** Version 5.0 introduced a new bundle identifier. macOS may request camera and microphone access again. To bring over your profiles, keep the old app until you have selected **CaptureView → Import settings…**. Choose the previous CaptureView app or its preferences file, then choose whether to add missing settings or replace matching ones. Reopen the app to apply the imported settings. Existing logs stay in place.

## Start here

1. Connect the console to the HDMI input on the card. Connect the card to your Mac over USB.
2. Open **CaptureView.app**. If you cloned the repository, build it first using the instructions below.
3. Allow camera access for the video preview. If you want sound, enable **Sound** and allow microphone access.
4. Press **⌘1** for 720p60 with Direct, NV12 and VSync. For finer details, try 1080p with Direct or Direct + FX. The bottom bar shows what the card actually delivers.

Use **CaptureView → Language / Język** to choose English, Polski or the system default. Quit and reopen the app to apply your choice. The system default uses the first supported language in macOS preferences and falls back to English.

## Picture and motion controls

Open **Options → Picture** to compare scalers. In **Motion**, turn on VSync if the image tears, then try even pacing for a 30 FPS signal. These screenshots show the settings with the preview disconnected.

[<img src="Docs/picture.png" width="46%" align="top" alt="Picture controls with Direct selected and five scaling modes explained">](Docs/picture.png)
[<img src="Docs/motion.png" width="46%" align="top" alt="Motion controls with VSync and even pacing enabled, and frame generation off">](Docs/motion.png)

## Tested setup and limits

During development we tested a PlayStation connected over HDMI to a generic **USB Video** capture card on an Apple Silicon MacBook Air with a 60 Hz display. The card exposed **USB Digital Audio** for sound. These observations apply to this setup.

| Input selection | Observed video from the card | Where to start |
| --- | --- | --- |
| 1280 × 720 at 60 FPS | About 60 FPS | Direct with NV12 and VSync for responsive play |
| 1920 × 1080 at 30 or 60 FPS | About 30 FPS, even in the nominal 60 FPS mode | Direct + FX for scaling, even pacing for 30 FPS |

Generating intermediate frames can make movement look smoother. It cannot increase the number of frames captured from the console.

- The 5.0.1 build targets macOS 14 or later on Apple Silicon. Earlier macOS versions in that range have not been tested individually. Build on a recent macOS installation with Apple Command Line Tools and an SDK that includes MetalFX and AppKit display links.
- The current video discovery code looks for an external device whose name contains **USB Video**. Audio monitoring expects one matching USB audio input. Other cards may require adapting the device filters.
- A card may advertise 60 FPS while delivering 30. The top selector marks that case with **60 → 30 FPS**. The frame rate of the game itself can be lower.
- **Direct** processes NV12 in one pass. **Direct + FX** adds MetalFX when the picture needs enlarging. **MetalFX**, **Lanczos** and **Fast** offer alternative scaling paths.
- Optional 30 → 60 frame generation needs a 30 FPS input, a 60 Hz display, NV12, VSync and Direct or Direct + FX. It can add latency and introduce visual artifacts. It starts disabled.

## Build and test

The repository contains source code and resources. The build script creates an ad hoc signed app in a temporary directory. It does not install dependencies or modify system settings.

```bash
./build.command --test
./build.command --build-only
```

The second command prints the app path. Copy that app to your Applications folder if you want to keep it. Running `./build.command` without arguments builds and launches the preview. The bundle is locally signed and has no Apple notarization.

The test script runs the suite in both languages without opening the capture card. Hardware-dependent tests print a skip message where Metal, MetalFX or Core Image is unavailable. Use the in-app comparisons to verify the live preview.

## Controls

In Options, search all five tabs by typing a term such as **VSync** or **NV12**. Clear the query to return to the current tab. In a narrow window, hover over a toolbar icon to see its action. The benchmark results window lets you copy the full report or go directly to the logs.

| Shortcut | Action |
| --- | --- |
| ⌘0 | Auto-hide controls in windowed mode. Move the pointer to reveal them |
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

Orange chart bars mark long intervals using the same thresholds as the reports, about 25 ms at 60 FPS and 50 ms at 30 FPS. The chart resets when its target rate changes.

CaptureView stores CSV metrics and test summaries in `~/Library/Logs/CaptureView`. No images or sound are included in these logs. A PNG is only written when you choose a destination. The app does not stream to a server. After a denied camera or microphone request, explicitly choosing **Ask Again** may reset that single permission for this app.


## Reporting problems

For a playback problem, [open an issue](https://github.com/kubanowalski/CaptureView/issues/new) with your macOS version, Mac model, card name, selected input and observed FPS. Remove identifying details from reports and screenshots. For sensitive problems, follow the [security policy](SECURITY.md).

## License

CaptureView is available under the [MIT License](LICENSE). A copy is included in the app bundle.
