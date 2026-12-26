import Foundation

// Estimate the USB stream from timestamps, not the number of frames the GPU displayed.
struct InputRate {
    private var candidate = 0, count = 0
    private(set) var hz = 0
    mutating func observe(meanMS:Double, frames:Int) {
        let next:Int
        if frames >= 8 && (31...35.5).contains(meanMS) { next = 30 }
        else if frames >= 16 && (15.5...17.8).contains(meanMS) { next = 60 }
        else { next = 0 }
        if next != candidate {count = 0;candidate = next}
        count = min(count+1,2)
        if count == 2 || frames == 0 {hz = next}
    }
    func limited(_ requested:Double) -> Bool { hz == 30 && requested >= 55 }
}

enum Route:String {
    case generated = "motion46", reference = "motion45", direct = "standard", legacy = "cadence43", timed = "timed30"
    var interpolates:Bool {self == .generated || self == .reference}
    var label:String {
        switch self {
        case .generated: return " · 30 → 60"
        case .direct: return ""
        case .legacy: return L(" · Even 30")
        case .timed: return L(" · Auto 30")
        case .reference: return " · 30 → 60 (4.5)"
        }
    }
    static func select(hz:Int,refresh:Int,sync:Bool,pace:Bool,optimized:Bool,visible:Bool) -> Route {
        guard visible && sync && (59...61).contains(refresh) else {return .direct}
        if hz == 30 && pace {return optimized ? .timed:.legacy}
        return .direct
    }
}

// Keep one phase for each adjacent pair of refreshes. The latest callback may
// refer to the penultimate input when the GPU reports a frame after 33 ms.
struct PresentationClock {
    private var previous = 0.0, older = 0.0, phase = 0.0
    private var lastFeedback = 0.0, late = 0, missing = 0
    private(set) var adjustments = 0
    mutating func target(arrival:Double, now:Double, shown:Double, period:Double,
                         source:Double? = nil) -> Double? {
        guard arrival.isFinite,now.isFinite,now >= arrival,(0.016...0.0175).contains(period) else {
            self = PresentationClock();return nil
        }
        let gap = arrival-previous
        let prev = previous, prev2 = older
        older = previous;previous = arrival
        guard prev > 0, gap > period*1.1, gap < period*2.9, now-arrival < period else {
            phase = 0;late = 0;missing = 0;older = 0;return nil
        }
        let index = source == nil || source == prev ? 1 : (source == prev2 && prev2 > 0 ? 2:0)
        var goal = phase > 0 ? phase+period*2 : 0
        if index > 0 && shown.isFinite && shown > lastFeedback && shown <= now && now-shown < 3*period {
            lastFeedback = shown;missing = 0
            let observed = shown + Double(index)*2*period
            if goal == 0 || abs(observed-goal) < 0.40*period {
                goal = observed;late = 0
            } else {
                // A single missed deadline must not shift all subsequent frames.
                late = observed > goal ? late+1:0
                if late >= 3 && observed-arrival < 2.4*period {
                    goal = observed;late = 0;adjustments += 1
                }
            }
        } else {missing += 1}
        guard goal > 0 && missing <= 4 else {phase = 0;return nil}
        // Shift by a single refresh only when the USB/display clocks drift apart.
        if goal-arrival > 2.4*period {goal -= period;adjustments += 1}
        else if goal-arrival < 1.15*period {goal += period;adjustments += 1}
        let request = goal-0.25*period
        guard request > now && goal-arrival <= period*2.4 else {phase = 0;return nil}
        phase = goal
        return request
    }
}

enum FrameGap {
    static func long(_ ms:Double,hz:Int) -> Bool {
        // Count a three-refresh gap at 30 Hz even at 49.999 ms.
        hz > 0 && ms >= 1500/Double(hz)-0.25
    }
}

struct TimingGuard {
    private var losses = 0, uneven = 0
    private(set) var reason = ""
    mutating func unstable(_ sample:Sample, seconds:Double, hz:Int) -> Bool {
        guard seconds > 0,seconds <= 1.6,sample.received >= 8,hz > 0 else {self = TimingGuard();return false}
        let loss = Double(sample.skipped+sample.drops+sample.failures)/Double(sample.received)
        let slow = Double(sample.presented) < 0.94*Double(sample.received)
        let gaps = sample.intervals.filter{FrameGap.long($0,hz:hz)}.count
        let fraction = Double(gaps)/Double(max(1,sample.intervals.count))
        losses = slow || loss > 0.055 ? losses+1:0
        uneven = fraction >= 0.05 ? uneven+1:0
        if sample.presented == 0 {reason = "stall"}
        else if losses >= 3 {reason = "loss"}
        else if uneven >= 5 {reason = "jitter"}
        else {reason = ""}
        return !reason.isEmpty
    }
}

// Temporary fallback is scoped to the current stream. Only playback with a
// visible, stable preview contributes to the cooldown. No retries during tests.
struct RouteRecovery {
    private(set) var reason = ""
    private(set) var attempts = 0
    private var stable = 0.0
    private static let waits = [8,20,45]
    var active:Bool {!reason.isEmpty}
    var remaining:Int? {
        guard active, attempts < Self.waits.count else {return nil}
        return max(0,Self.waits[attempts]-Int(stable))
    }
    mutating func fail(_ why:String) {
        if !active {reason = why}
        stable = 0
    }
    mutating func monitor(_ sample:Sample,seconds:Double,hz:Int,enabled:Bool) {
        guard enabled,seconds > 0,seconds <= 1.6,hz > 0,sample.failures == 0,
              Double(sample.received) >= Double(hz)*seconds*0.9,
              Double(sample.presented) >= Double(sample.received)*0.92,
              sample.drops+sample.skipped <= max(1,sample.received/20),
              let p95 = percentile(sample.intervals,0.95),!FrameGap.long(p95,hz:hz) else {
            stable = 0;return
        }
        stable += seconds
        if active && remaining == 0 {
            attempts += 1;reason = "";stable = 0
        } else if !active && stable >= 30 {self = RouteRecovery()}
    }
    func afterTest(cancelled:Bool,enabled:Bool,verified:Bool,trial:RouteRecovery) -> RouteRecovery {
        if cancelled || !enabled {return self}
        if trial.active {return trial}
        return verified ? RouteRecovery():self
    }
}

// Bound the wait for each USB pair. A delayed main thread never replays a backlog.
struct PairClock {
    private var next = 0.0
    static let step = 1.0/60
    mutating func midpoint(arrival:Double,now:Double) -> Double {
        let target = arrival+0.0015
        if next == 0 || abs(next-target) > 0.004 {next = target}
        else {next += max(-0.0002,min(0.0002,(target-next)*0.1))}
        let time = max(now,min(next,arrival+0.0035))
        next += 2*Self.step
        return time
    }
    static func original(midpoint:Double,arrival:Double,now:Double) -> Double {
        max(now,min(midpoint+step,arrival+0.022))
    }
}
