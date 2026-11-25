import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Synchronization
import Testing

@testable import AdigaFramework

/// Surface that records every presented frame.
private final class CountingSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor
    private let frames = Mutex<[Framebuffer]>([])

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {
        frames.withLock { $0.append(framebuffer) }
    }

    var presentCount: Int { frames.withLock { $0.count } }
    var lastFrame: Framebuffer? { frames.withLock { $0.last } }
}

/// Holds the write action captured by the most recent build of a `ToggleBox`.
@MainActor
private final class ToggleProbe {
    var toggle: (() -> Void)?
}

/// Colored box whose color depends on `@State`. A write rebuilds it.
@MainActor
private struct ToggleBox: ComponentWidget {
    let probe: ToggleProbe
    @State var isOn = false

    func build(context: any BuildContext) -> any Widget {
        probe.toggle = { isOn = !isOn }
        return ColoredBox(color: isOn ? green : red)
    }
}

private let red = Color(value: 0xFFFF_0000)
private let green = Color(value: 0xFF00_FF00)

@MainActor
private func makeRuntime(
    _ app: any Widget, width: Int = 100, height: Int = 100
) -> (AppRuntime, HeadlessPlatform, CountingSurface) {
    let platform = HeadlessPlatform()
    let surface = CountingSurface(width: width, height: height)
    let runtime = runApp(app, host: platform, surface: surface, backend: SoftwareBackend())
    return (runtime, platform, surface)
}

@MainActor
private func pictureDrawsRect(_ picture: Picture?, color: Color) -> Bool {
    picture?.commands.contains { command in
        if case .drawRect(_, let paint) = command {
            return paint.color == color
        }
        return false
    } ?? false
}

@Suite @MainActor struct AppRuntimeTests {
    @Test func runAppPresentsFrameMatchingSurfaceWithAppContents() {
        // Center gives its child loose constraints. The root view is tight, so a bare SizedBox would fill it.
        let app = Center(child: SizedBox(width: 40, height: 20, child: ColoredBox(color: red)))
        let (runtime, _, surface) = makeRuntime(app, width: 120, height: 80)

        let frame = runtime.pumpFrame()

        #expect(frame?.width == 120)
        #expect(frame?.height == 80)
        #expect(surface.presentCount == 1)
        #expect(runtime.renderView?.child != nil)
        #expect(pictureDrawsRect(runtime.lastPicture, color: red))
        #expect(frame?.color(x: 60, y: 40) == red)
        #expect(frame?.color(x: 5, y: 5) == Color.white)
    }

    @Test func stateChangeSchedulesFrameAndChangesPresentedPixels() {
        let probe = ToggleProbe()
        let (runtime, _, surface) = makeRuntime(ToggleBox(probe: probe, isOn: false), width: 60, height: 60)
        runtime.pumpFrame()
        #expect(surface.lastFrame?.color(x: 30, y: 30) == red)
        #expect(!runtime.hasScheduledFrame)

        probe.toggle?()
        #expect(runtime.hasScheduledFrame)
        #expect(surface.presentCount == 1)

        runtime.pumpFrame()
        #expect(surface.presentCount == 2)
        #expect(surface.lastFrame?.color(x: 30, y: 30) == green)
        #expect(!runtime.hasScheduledFrame)
    }

    @Test func resizeChangesConstraintsAndPresentedFrameSize() {
        let (runtime, _, surface) = makeRuntime(ColoredBox(color: red), width: 200, height: 200)
        runtime.pumpFrame()
        #expect(surface.lastFrame?.width == 200)
        #expect(runtime.renderView?.constraints == BoxConstraints.tight(Size(width: 200, height: 200)))

        runtime.resize(width: 120, height: 80)
        #expect(runtime.hasScheduledFrame)
        let frame = runtime.pumpFrame()

        #expect(frame?.width == 120)
        #expect(frame?.height == 80)
        #expect(runtime.renderView?.viewportSize == Size(width: 120, height: 80))
        #expect(runtime.renderView?.constraints == BoxConstraints.tight(Size(width: 120, height: 80)))
        #expect(frame?.color(x: 119, y: 79) == red)
        #expect(surface.presentCount == 2)
    }

    @Test func pointerEventReturnsHitPath() {
        // The colored box sits at (30, 40) to (70, 60) in a 100 by 100 view.
        let app = Center(child: SizedBox(width: 40, height: 20, child: ColoredBox(color: red)))
        let (runtime, _, _) = makeRuntime(app, width: 100, height: 100)
        runtime.pumpFrame()

        let hit = runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50)))

        // Path is topmost first: the colored box, its SizedBox, the Center, then the view.
        #expect(hit.path.count == 4)
        #expect(hit.path.first?.target is RenderColoredBox)
        #expect(hit.path.first?.localPosition == Offset(dx: 20, dy: 10))
        #expect(hit.path.last?.target === runtime.renderView)
        #expect(runtime.lastPointerHit?.path.count == 4)

        let miss = runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 5, dy: 5)))
        #expect(miss.path.isEmpty)
    }

    @Test func idleRuntimeDoesNotPresentOnItsOwn() {
        let (runtime, platform, surface) = makeRuntime(ColoredBox(color: red), width: 50, height: 50)

        // The first frame is requested by runApp. The host delivers vsync, then its run loop runs the frame.
        #expect(platform.fakeVsync.tick() == 1)
        platform.manualRunLoop.advance(by: .zero)
        #expect(surface.presentCount == 1)

        runtime.pumpFrame()
        #expect(surface.presentCount == 2)

        // Nothing is dirty: further vsyncs and run-loop work present nothing.
        for _ in 0..<5 {
            platform.fakeVsync.tick()
            platform.manualRunLoop.advance(by: .milliseconds(16))
        }
        #expect(surface.presentCount == 2)
        #expect(!runtime.hasScheduledFrame)
    }

    @Test func renderChangeOutsideFrameRequestsFrame() {
        let (runtime, _, surface) = makeRuntime(ColoredBox(color: red), width: 50, height: 50)
        runtime.pumpFrame()
        #expect(!runtime.hasScheduledFrame)

        // The embedder changes a render object directly. No build runs, so only the pipeline hook can request a frame.
        let box = runtime.renderView?.child as? RenderColoredBox
        #expect(box != nil)
        box?.color = green
        #expect(runtime.hasScheduledFrame)

        runtime.pumpFrame()
        #expect(surface.lastFrame?.color(x: 25, y: 25) == green)
        #expect(!runtime.hasScheduledFrame)
    }

    @Test func inputEventsFromHostResizeAndHitTest() async {
        let app = Center(child: SizedBox(width: 40, height: 20, child: ColoredBox(color: red)))
        let (runtime, platform, _) = makeRuntime(app, width: 100, height: 100)
        runtime.pumpFrame()

        platform.inject(.pointer(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50))))
        for _ in 0..<50 where runtime.lastPointerHit == nil {
            await Task.yield()
        }
        #expect(runtime.lastPointerHit?.topmost is RenderColoredBox)

        platform.inject(.resized(width: 150, height: 60, scale: 1))
        for _ in 0..<50 where runtime.renderView?.viewportSize != Size(width: 150, height: 60) {
            await Task.yield()
        }
        #expect(runtime.renderView?.viewportSize == Size(width: 150, height: 60))
        runtime.stop()
    }

    @Test func systemInfoStartsFromTheHostAndFollowsChangeEvents() async {
        let (runtime, platform, _) = makeRuntime(ColoredBox(color: red), width: 100, height: 100)
        runtime.pumpFrame()
        #expect(runtime.systemInfo == platform.systemInfo)

        let dark = SystemInfo(devicePixelRatio: 2, isDarkMode: true, locale: "fr_FR")
        platform.inject(.systemInfoChanged(dark))
        for _ in 0..<50 where runtime.systemInfo != dark {
            await Task.yield()
        }
        #expect(runtime.systemInfo == dark)
        runtime.stop()
    }

    @Test func lifecycleStartsActiveAndFollowsHostEvents() async {
        let (runtime, platform, _) = makeRuntime(ColoredBox(color: red), width: 100, height: 100)
        #expect(runtime.lifecycle == .active)

        platform.inject(.lifecycleChanged(.inactive))
        for _ in 0..<50 where runtime.lifecycle != .inactive {
            await Task.yield()
        }
        #expect(runtime.lifecycle == .inactive)

        platform.inject(.lifecycleChanged(.terminating))
        for _ in 0..<50 where runtime.lifecycle != .terminating {
            await Task.yield()
        }
        #expect(runtime.lifecycle == .terminating)
        runtime.stop()
    }

    @Test func rootMediaQueryReachesWidgetsAndFollowsSystemChanges() async {
        let light = Color(value: 0xFF00_FF00)
        let app = Builder { context in
            ColoredBox(color: context.mediaQuery?.isDarkMode == true ? red : light)
        }
        let (runtime, platform, _) = makeRuntime(app, width: 20, height: 20)
        #expect(runtime.pumpFrame()?.color(x: 5, y: 5) == light)

        platform.inject(.systemInfoChanged(SystemInfo(devicePixelRatio: 1, isDarkMode: true, locale: "en_US")))
        for _ in 0..<50 where runtime.systemInfo.isDarkMode == false {
            await Task.yield()
        }
        #expect(runtime.pumpFrame()?.color(x: 5, y: 5) == red)
        runtime.stop()
    }
}
