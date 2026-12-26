import Foundation

enum GuidePage:Int,CaseIterable {
    case picture, playback, device, diagnostics, help
    static func restored(_ name:String?) -> Self {
        allCases.first{String(describing:$0) == name} ?? .playback
    }
    var name:String {[L("Picture"),L("Motion"),L("Card"),L("Tests"),L("Help")][rawValue]}
    var title:String {
        [L("Picture mode"),L("Motion and latency"),L("Capture card and permissions"),L("Tests and statistics"),L("How do I set up the preview?")][rawValue]
    }
    var entries:[GuideEntry] {
        switch self {
        case .picture: return [
            .mode(3,L("Everyday gaming"),L("Direct displays the input in a single pass. It gently smooths pixels when enlarging the picture and keeps GPU load low. Start here for responsive controls.")),
            .mode(4,L("More detail on a large display"),L("Uses Direct for color and MetalFX for upscaling. Try full screen if text looks soft. When the input already fits without upscaling, Direct handles the whole picture.")),
            .mode(2,L("MetalFX upscaling"),L("Your Mac prepares the colors and sharpness before Apple’s upscaler enlarges the picture to fit the window. Colors may differ from Direct + FX. This mode does not generate extra frames.")),
            .mode(0,L("Defined edges"),L("Lanczos estimates each pixel from several neighboring pixels. It can make small text easier to read. Strong sharpening can introduce halos around letters.")),
            .mode(1,L("Simple scaling"),L("A basic filter fits the image to the window. Fine details may look softer. Try this if the other modes put too much load on your Mac.")),
            .action(.preset,L("Quick setup for 720p60"),L("Selects Direct, 1280 × 720 at 60 FPS, NV12 and VSync. Turns off duplicate frame detection."),L("Apply")),
            .toggle(.adaptive,L("Adaptive sharpening at 720p"),L("In Direct, sharpening adjusts to local contrast to reduce halos at edges and noise in flat areas. Set Sharpness to zero to disable it."))
        ]
        case .playback:return [
            .toggle(.vsync,L("Vertical synchronization (VSync)"),L("VSync waits for the display to refresh before showing the next frame. This keeps the top and bottom of the picture in sync. It may add a little input lag. Leave it on for frame generation.")),
            .toggle(.generate,L("Frame generation 30 → 60 (beta)"),L("Your Mac estimates motion and inserts an image between two input frames. Movement can look smoother, but aiming may feel less responsive. Fast turns can cause visual artifacts.")),
            .toggle(.pace,L("Even pacing at 30 FPS"),L("At 30 FPS, the app shows a new frame every second refresh on a 60 Hz screen. This can reduce judder during camera movement while preserving the original frame rate.")),
            .toggle(.fast,L("Lower latency at 30 FPS"),L("Prepares frames earlier when even pacing is enabled. If motion becomes uneven, CaptureView can temporarily switch back to standard pacing.")),
            .toggle(.awake,L("Keep the display awake during play"),L("Your Mac keeps the screen on while the live preview is visible. Minimize the window if the card still sends a standby image after you turn off the console."))
        ]
        case .device:return [
            .action(.refresh,L("Refresh USB capture card"),L("Searches for the card again and tries to restore your input mode. Use this after reconnecting the cable or if the picture disappears."),L("Refresh")),
            .toggle(.nv,L("Prefer NV12"),L("NV12 carries brightness and color data from the card. Direct and frame generation require it. Your choice takes effect when you refresh the card (⌘R) or change the input.")),
            .action(.camera,L("Video from the card"),L("macOS treats the capture card as a camera. This permission lets CaptureView display your console’s video."),L("Access")),
            .action(.mic,L("Audio from the card"),L("macOS treats the audio input as a microphone. Only audio monitoring requires this permission. Use the main toolbar to adjust the volume."),L("Access")),
            .action(.snapshot,L("Save a source frame"),L("Saves one PNG at the capture card’s resolution. The image excludes the interface, sharpening and generated frames."),L("Save…"))
        ]
        case .diagnostics:return [
            .action(.rendererTest,L("Direct or Direct + FX at 30 → 60?"),L("About 70 seconds. Each mode runs twice using the same frame generation algorithm. Move the camera in a similar way to compare smoothness and latency."),L("Run")),
            .action(.motionTest,L("Frame generation in 4.5 and 4.6"),L("About 70 seconds. Compares regular 30 FPS with frame generation from versions 4.5 and 4.6. Use similar camera movements in all three trials."),L("Run")),
            .action(.latencyTest,L("Picture modes with VSync"),L("About 50 seconds. Compares available modes with VSync enabled. Shows latency and dropped frames."),L("Run")),
            .action(.scaleTest,L("All picture modes"),L("Includes Fast mode. Keeps your current VSync setting so you can test your usual setup."),L("Run")),
            .action(.routeTest,L("Pacing at 30 FPS"),L("About 25 seconds. Compares even frame pacing with the lower latency option. Keeps your current picture mode."),L("Run")),
            .toggle(.overlay,L("Show performance overlay"),L("Shows FPS, latency and a chart of frame intervals. Drag the overlay to move it. Double-click to restore its original position.")),
            .toggle(.analysis,L("Detect duplicate frames"),L("Compares successive frames to check whether the card delivers 60 different images per second at 60 FPS. Use a scene with continuous motion for a meaningful result.")),
            .action(.logs,L("Results and logs"),L("Opens the folder containing test summaries and CSV measurements. Logs contain no audio or video."),L("Open"))
        ]
        case .help:return [
            .note(L("Play in a window"),L("Use ⌘0 to auto-hide the controls while playing in a window. Move the pointer to show them. Press ⌘0 again to keep them visible.")),
            .note(L("Reading the graph"),L("Each bar is the time between two frames. Orange marks long gaps, about 25 ms at 60 FPS or 50 ms at 30 FPS. Drag the graph to reposition it. Double-click to reset.")),
            .note(L("Change the language"),L("Choose CaptureView → Language / Język, then reopen the app. You can use English, Polish or your system preference.")),
            .note(L("Want more responsive controls?"),L("Select 720p60 and Direct. Press ⌘1 to set both or ⌘2 to change the picture mode. This is a good starting point for precise aiming.")),
            .note(L("Want to see more detail?"),L("Select 1080p30 and Direct. Compare it with Direct + FX in full screen. Sharpness emphasizes edges. Lower it if you see halos around text.")),
            .note(L("Want smoother camera movement?"),L("With 30 FPS input, choose Direct or Direct + FX. In Motion, enable VSync and frame generation (⌘G). Press ⌘P to compare the results.")),
            .note(L("What is VSync?"),L("VSync means vertical synchronization. A 60 Hz display refreshes every 16.7 ms. VSync swaps entire frames at that moment. Turning it off can cause horizontal tearing when you pan the camera. VSync alone does not increase FPS.")),
            .note(L("What is the green dot?"),L("macOS shows a green dot when an app uses a camera. USB Video cards count as cameras. Check Control Center to see which app is using the camera.")),
            .note(L("What does 60 → 30 FPS mean?"),L("The card offers a 60 FPS mode and currently delivers about 30 frames per second. In the status bar, Card shows the input rate and Display includes frames added by your Mac.")),
            .note(L("Why is a different mode active?"),L("The toolbar shows your selection. The bottom bar shows the active mode. If no upscaling is needed, Direct + FX uses Direct and MetalFX uses Lanczos. Direct requires NV12.")),
            .note(L("How do I read test results?"),L("FPS means frames per second. Even spacing is about 16.7 ms at 60 FPS or 33.3 ms at 30 FPS. A longer interval may cause a visible hitch.")),
            .note(L("Latency, P50 and P95"),L("P50 is the median preview latency. 95% of measurements are at or below P95. Lower is better. Timing starts inside the app, so console processing and USB transfer are excluded.")),
            .note(L("GPU and dropped frames"),L("The GPU is your Mac’s graphics processor. GPU time measures how long it takes to prepare the image. Drops count frames skipped before display.")),
            .note(L("Shortcuts"),L("⌘F toggles full screen. Move the mouse to reveal the toolbar. ⌘R refreshes the card, ⌘S saves a frame, ⌘D shows statistics and ⌘L opens the logs."))
        ]
        }
    }
}

enum GuideCommand:CaseIterable {
    case preset,adaptive,vsync,generate,pace,fast,awake,refresh,nv,camera,mic,snapshot
    case rendererTest,motionTest,latencyTest,scaleTest,routeTest,overlay,analysis,logs
    var needsMotion:Bool {self == .rendererTest || self == .motionTest}
    var closesPanel:Bool {startsTest || [.logs,.snapshot,.camera,.mic,.refresh,.preset].contains(self)}
    var startsTest:Bool {[Self.rendererTest,.motionTest,.latencyTest,.scaleTest,.routeTest].contains(self)}
}

struct GuideEntry {
    let title,body:String
    let index:Int?
    let command:GuideCommand?
    let button:String?
    static func mode(_ i:Int,_ subtitle:String,_ body:String) -> GuideEntry {
        GuideEntry(title:TestLeg.names[i]+"   ·   "+subtitle,body:body,index:i,command:nil,button:L("Select"))
    }
    static func action(_ cmd:GuideCommand,_ title:String,_ body:String,_ button:String) -> GuideEntry {
        GuideEntry(title:title,body:body,index:nil,command:cmd,button:button)
    }
    static func toggle(_ cmd:GuideCommand,_ title:String,_ body:String) -> GuideEntry {
        GuideEntry(title:title,body:body,index:nil,command:cmd,button:nil)
    }
    static func note(_ title:String,_ body:String) -> GuideEntry {
        GuideEntry(title:title,body:body,index:nil,command:nil,button:nil)
    }
}

enum GuideLabel {
    static func input(width w:Int32,height h:Int32,fps:Double,subtype:String,limited:Bool) -> String {
        let size = w*9 == h*16 ? "\(h)p" : "\(w) × \(h)"
        let speed = limited ? "60 → 30" : abs(fps-fps.rounded()) < 0.005 ? String(Int(fps.rounded())) : String(format:"%.2f",fps)
        let code = ["420v":"NV12","420f":L("NV12 full"),"2vuy":"UYVY","yuvs":"YUYV"][subtype] ?? subtype
        return "\(size)  ·  \(speed) FPS  ·  \(code)"
    }
}

extension GuidePage {
    private static let searchIndex = allCases.flatMap { page in
        page.entries.map{ (entry:$0,title:normalized($0.title),body:normalized($0.body)) }
    }
    private static func normalized(_ text:String) -> String {
        text.folding(options:[.diacriticInsensitive,.caseInsensitive],locale:Locale(identifier:"en_US_POSIX"))
            .replacingOccurrences(of:"ł",with:"l")
    }
    static func find(_ query:String) -> [GuideEntry] {
        let terms = normalized(query).split(whereSeparator:{$0.isWhitespace}).map(String.init)
        guard !terms.isEmpty else {return []}
        var titles = [GuideEntry](),descriptions = [GuideEntry]()
        for row in searchIndex {
            if terms.allSatisfy({row.title.contains($0)}) {titles.append(row.entry)}
            else if terms.allSatisfy({row.title.contains($0) || row.body.contains($0)}) {descriptions.append(row.entry)}
        }
        return titles+descriptions
    }
}
