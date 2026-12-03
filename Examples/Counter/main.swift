#if os(macOS) || os(Windows) || os(Linux)
import AdigaFoundation
import AdigaFramework
import AdigaGraphics
#if os(macOS)
import AdigaMacOS
#elseif os(Windows)
import AdigaWin32
#else
import AdigaWayland
#endif
import AdigaPlatform
import AdigaRenderer
import AdigaSkia
import Foundation
import Synchronization

/// Wraps a surface and records when each frame is presented, for the frame-rate report.
final class TimedSurface: RenderSurface, @unchecked Sendable {
    let inner: any RenderSurface
    private let presentTimes = Mutex<[ContinuousClock.Instant]>([])

    init(inner: any RenderSurface) {
        self.inner = inner
    }

    var descriptor: NativeSurfaceDescriptor { inner.descriptor }

    func present(_ framebuffer: Framebuffer) {
        recordPresent()
        inner.present(framebuffer)
    }

    func recordPresent() {
        let now = ContinuousClock.now
        presentTimes.withLock { $0.append(now) }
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

/// Picture-surface counterpart of `TimedSurface`. `AppRuntime` sends pictures only to a `PictureSurface`, so the
/// wrapper around a Metal surface must conform too. `timing` records the times for the report.
final class TimedPictureSurface: PictureSurface, @unchecked Sendable {
    let inner: any PictureSurface
    let timing: TimedSurface

    init(inner: any PictureSurface) {
        self.inner = inner
        timing = TimedSurface(inner: inner)
    }

    var descriptor: NativeSurfaceDescriptor { inner.descriptor }

    func present(_ framebuffer: Framebuffer) {
        inner.present(framebuffer)
    }

    func present(picture: Picture, width: Int, height: Int, background: Color) {
        timing.recordPresent()
        inner.present(picture: picture, width: width, height: height, background: background)
    }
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

/// True when the command line contains `name` as a bare flag.
func flagOption(_ name: String) -> Bool {
    CommandLine.arguments.contains(name)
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
    // Where the slow frames are: the first intervals, and the position of the worst one (1 is the first interval).
    let ordered = surface.intervalsMilliseconds
    let worstIndex = (ordered.firstIndex(of: worst) ?? 0) + 1
    print("first intervals ms: " + ordered.prefix(5).map { String(format: "%.2f", $0) }.joined(separator: ", "))
    print("worst interval is number \(worstIndex) of \(ordered.count)")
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

#if os(macOS)
/// Prints mean, p95 and worst for each Metal stage (drawable wait, Skia render, present commit).
func printMetalStages(_ stages: [MetalFrameStages]) {
    guard !stages.isEmpty else { return }
    func summary(_ values: [Double]) -> String {
        let sorted = values.sorted()
        let mean = values.reduce(0, +) / Double(values.count)
        let p95 = sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
        return stats(mean: mean, p95: p95, worst: sorted.last ?? 0)
    }
    print("metal drawable wait ms: " + summary(stages.map(\.drawableWaitMs)))
    print("metal render ms: " + summary(stages.map(\.renderMs)))
    print("metal commit ms: " + summary(stages.map(\.commitMs)))
}
#endif

/// Prints the GPU time of the frames whose timestamps were read (Direct3D path only). Values lag by a frame or two.
func printGpuTimes(_ times: [Double]) {
    guard !times.isEmpty else {
        print("gpu frame time ms: no timestamps read")
        return
    }
    let sorted = times.sorted()
    let mean = times.reduce(0, +) / Double(times.count)
    let p95 = sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
    print("gpu frame samples: \(times.count)")
    print("gpu frame time ms: " + stats(mean: mean, p95: p95, worst: sorted.last ?? 0))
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
// Pictures are presented on the GPU by default (Metal on macOS, Direct3D 12 on Windows); `--cpu` selects the CPU path.
#if os(macOS)
let host = MacHost(
    config: WindowConfig(title: "Adiga Counter", width: 480, height: 320),
    presentation: flagOption("--cpu") ? .cpu : .metal
)
#elseif os(Windows)
let host = Win32Host(
    config: WindowConfig(title: "Adiga Counter", width: 480, height: 320),
    presentation: flagOption("--cpu") ? .cpu : .d3d12
)
#else
// Linux: a Wayland window, always on the CPU path (`--cpu` has no effect here). Without a compositor there is no
// window, so stop with the reason.
let host: WaylandHost
do {
    host = try WaylandHost(config: WindowConfig(title: "Adiga Counter", width: 480, height: 320))
} catch {
    fatalError("Adiga could not open a Wayland window: \(error)")
}
#endif

#if os(macOS)
// `--cursor-demo` shows an I-beam over the left half and a pointing hand over the right half, to check cursor regions.
if flagOption("--cursor-demo") {
    host.setCursorRegions([
        CursorRegion(rect: Rect(left: 0, top: 80, right: 240, bottom: 320), shape: .iBeam),
        CursorRegion(rect: Rect(left: 240, top: 80, right: 480, bottom: 320), shape: .pointingHand),
    ])
}
#endif
let surface: TimedSurface
let runtimeSurface: any RenderSurface
if let pictureSurface = host.surface as? any PictureSurface {
    let timed = TimedPictureSurface(inner: pictureSurface)
    surface = timed.timing
    runtimeSurface = timed
} else {
    surface = TimedSurface(inner: host.surface)
    runtimeSurface = surface
}
let runtime = runApp(CounterApp(), host: host, surface: runtimeSurface, backend: SkiaBackend())

#if os(Windows)
// `--simulate-device-loss N` rebuilds the Direct3D presenter every Nth frame, to exercise the device-loss path.
if let d3d = host.surface as? Win32D3DSurface {
    d3d.simulatedLossInterval = Int(numericOption("--simulate-device-loss") ?? 0)
}
#endif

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
        #if os(macOS)
        printTickReport(host.recentTicks)
        #elseif os(Windows)
        if let d3d = host.surface as? Win32D3DSurface {
            print("presenter rebuilds after device loss: \(d3d.rebuildCount)")
        }
        #endif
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
        #if os(macOS)
        if let metal = host.surface as? MetalSurface {
            printMetalStages(metal.stages)
        }
        #elseif os(Windows)
        if let d3d = host.surface as? Win32D3DSurface {
            printGpuTimes(d3d.gpuMilliseconds)
        }
        #endif
        exit(0)
    }
}

host.run()
#else
print("Counter runs on macOS, Windows and Linux only.")
#endif
