#if os(macOS)
import AdigaFoundation
import AdigaFramework
import AdigaGraphics
import AdigaMacOS
import AdigaPlatform
import AdigaRenderer
import AdigaSkia
import Foundation
import Synchronization

/// Wraps a surface and records when each frame is presented, for the frame-rate report.
final class TimedSurface: RenderSurface, @unchecked Sendable {
    let inner: MacSurface
    private let presentTimes = Mutex<[ContinuousClock.Instant]>([])

    init(inner: MacSurface) {
        self.inner = inner
    }

    var descriptor: NativeSurfaceDescriptor { inner.descriptor }

    func present(_ framebuffer: Framebuffer) {
        let now = ContinuousClock.now
        presentTimes.withLock { $0.append(now) }
        inner.present(framebuffer)
    }

    /// Frame intervals in milliseconds, in presentation order.
    var intervalsMilliseconds: [Double] {
        let times = presentTimes.withLock { $0 }
        guard times.count > 1 else { return [] }
        return zip(times, times.dropFirst()).map { milliseconds(from: $0, to: $1) }
    }

    var presentCount: Int { presentTimes.withLock { $0.count } }
    var firstPresent: ContinuousClock.Instant? { presentTimes.withLock { $0.first } }
    var lastPresent: ContinuousClock.Instant? { presentTimes.withLock { $0.last } }
}

func milliseconds(from start: ContinuousClock.Instant, to end: ContinuousClock.Instant) -> Double {
    let parts = (end - start).components
    return Double(parts.seconds) * 1000 + Double(parts.attoseconds) / 1e15
}

/// Reads `--name value` from the command line, or nil when absent.
func numericOption(_ name: String) -> Double? {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
    return Double(arguments[index + 1])
}

@MainActor
func printReport(_ surface: TimedSurface, tapsPerSecond: Double) {
    let intervals = surface.intervalsMilliseconds.sorted()
    guard let first = surface.firstPresent, let last = surface.lastPresent, !intervals.isEmpty else {
        print("frames presented: \(surface.presentCount); not enough frames to report")
        return
    }
    let elapsed = milliseconds(from: first, to: last) / 1000
    let mean = intervals.reduce(0, +) / Double(intervals.count)
    let p95 = intervals[min(intervals.count - 1, Int(Double(intervals.count) * 0.95))]
    let worst = intervals[intervals.count - 1]
    let fps = Double(surface.presentCount - 1) / elapsed
    print("taps per second requested: \(tapsPerSecond)")
    print("frames presented: \(surface.presentCount) over \(String(format: "%.2f", elapsed)) s")
    print("presented frames per second: \(String(format: "%.1f", fps))")
    print("frame interval ms: " + stats(mean: mean, p95: p95, worst: worst))
}

/// Formats mean, 95th-percentile and worst values in milliseconds.
func stats(mean: Double, p95: Double, worst: Double) -> String {
    let parts = [("mean", mean), ("p95", p95), ("worst", worst)]
    return parts.map { name, value in "\(name) \(String(format: "%.2f", value))" }.joined(separator: ", ")
}

/// Milliseconds in `duration`.
func milliseconds(_ duration: Duration) -> Double {
    let parts = duration.components
    return Double(parts.seconds) * 1000 + Double(parts.attoseconds) / 1e15
}

/// Prints the spacing of display-link ticks. Steady ticks mean the vsync source is fine.
func printTickReport(_ ticks: [Duration]) {
    let intervals = zip(ticks, ticks.dropFirst()).map { milliseconds($1 - $0) }.sorted()
    guard let worst = intervals.last else {
        print("display link ticks: \(ticks.count); not enough ticks to report")
        return
    }
    let mean = intervals.reduce(0, +) / Double(intervals.count)
    let p95 = intervals[min(intervals.count - 1, Int(Double(intervals.count) * 0.95))]
    print("display link ticks: \(ticks.count)")
    print("tick interval ms: " + stats(mean: mean, p95: p95, worst: worst))
}

/// Prints the mean, 95th-percentile and worst per-frame cost against the 60 Hz budget.
@MainActor
func printFrameCosts(_ costs: [Double]) {
    let sorted = costs.sorted()
    guard let worst = sorted.last else { return }
    let mean = costs.reduce(0, +) / Double(costs.count)
    let p95 = sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
    print("frames run: \(costs.count)")
    print("frame cost ms: " + stats(mean: mean, p95: p95, worst: worst))
    print("60 Hz budget: 16.67 ms; frames over budget: \(costs.filter { $0 > 16.67 }.count)")
}

// Top-level code runs on the main actor.
let host = MacHost(config: WindowConfig(title: "Adiga Counter", width: 480, height: 320))
let surface = TimedSurface(inner: host.surface)
let runtime = runApp(CounterApp(), host: host, surface: surface, backend: SkiaBackend())

// Optional measurement mode: `--seconds S` runs for S seconds and prints a report, and
// `--taps-per-second T` sends synthetic taps through the runtime's pointer path (hit test, listener, rebuild, frame).
let runSeconds = numericOption("--seconds") ?? 0
let tapsPerSecond = numericOption("--taps-per-second") ?? 0

if tapsPerSecond > 0 {
    Task { @MainActor in
        var left = false
        while true {
            try? await Task.sleep(for: .milliseconds(Int(1000 / tapsPerSecond)))
            left.toggle()
            runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: left ? 120 : 360, dy: 200)))
        }
    }
}

if runSeconds > 0 {
    Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(Int(runSeconds * 1000)))
        printReport(surface, tapsPerSecond: tapsPerSecond)
        printTickReport(host.recentTicks)
        exit(0)
    }
}

// Frame-cost mode: `--pump-frames N` runs N frames back to back, each after a synthetic tap, and reports how long
// each frame takes (rebuild, layout, paint, Skia raster and present). It does not wait for vsync, so it measures
// the work per frame, not the display cadence.
let pumpFrames = numericOption("--pump-frames") ?? 0
if pumpFrames > 0 {
    Task { @MainActor in
        let clock = ContinuousClock()
        var costs: [Double] = []
        var left = false
        for _ in 0..<Int(pumpFrames) {
            left.toggle()
            runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: left ? 120 : 360, dy: 200)))
            let start = clock.now
            runtime.pumpFrame()
            costs.append(milliseconds(from: start, to: clock.now))
        }
        printFrameCosts(costs)
        exit(0)
    }
}

host.run()
#else
print("Counter runs on macOS only; the M1 embedder is AdigaMacOS.")
#endif
