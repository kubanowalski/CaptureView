# CaptureView privacy

CaptureView processes the preview on your Mac. It has no account, analytics SDK, telemetry upload or streaming service.

| Data | How CaptureView uses it | What stays on disk |
| --- | --- | --- |
| Camera permission | macOS treats the USB capture card as a camera. The app reads frames for display, scaling, motion estimation and optional comparisons. | Only a PNG that you explicitly save with **⌘S**. |
| Microphone permission | The app monitors the card’s audio through your Mac when you enable sound. | No audio recordings. |
| Preferences | The app remembers language, controls and settings for different resolutions. Import reads a previous app’s settings or a preferences file you select. | Local macOS preferences for CaptureView. |
| Diagnostics | The app writes timestamped CSV measurements and benchmark summaries, including input modes, frame rates, timing, display dimensions and settings. | Files under `~/Library/Logs/CaptureView`. They contain no video frames or audio. |

## Your controls

- Review access in **System Settings → Privacy & Security → Camera** or **Microphone**. After a denial, **Ask Again** can reset the selected permission for CaptureView so macOS can prompt again.
- Press **⌘L** to locate the logs. Quit CaptureView before removing old files in Finder. New sessions create fresh diagnostics.
- Save frames only when you want to keep them. Delete the PNG at the location you chose. A destination synced to a cloud drive follows that drive’s settings.
- Review copied reports, file paths and screenshots before sharing them. GitHub issues are public. Use the [security policy](SECURITY.md) for sensitive reports.
