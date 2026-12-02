import AdigaFoundation
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// Runs ticks by hand, with a time the test chooses.
@MainActor
private final class ManualTickers: TickerScheduler {
    private var pending: [@MainActor (Duration) -> Void] = []
    var pendingCount: Int { pending.count }

    func scheduleTick(_ callback: @escaping @MainActor (Duration) -> Void) {
        pending.append(callback)
    }

    func tick(at milliseconds: Int) {
        let run = pending
        pending = []
        for callback in run { callback(.milliseconds(milliseconds)) }
    }
}

@Suite("Animation values: curves, tweens, lerp")
struct AnimationValueTests {
    @Test func curvesStartAtZeroAndEndAtOne() {
        for curve in [Curve.linear, .easeIn, .easeOut, .easeInOut, .fastOutSlowIn, .bounceOut] {
            #expect(curve.transform(0) == 0)
            #expect(curve.transform(1) == 1)
        }
        #expect(Curve.linear.transform(0.25) == 0.25)
    }

    @Test func easeInIsSlowAtFirstAndEaseOutIsFast() {
        #expect(Curve.easeIn.transform(0.25) < 0.25)
        #expect(Curve.easeOut.transform(0.25) > 0.25)
        let middle = Curve.easeInOut.transform(0.5)
        #expect(abs(middle - 0.5) < 0.001)
    }

    @Test func flippedAndIntervalReshapeACurve() {
        #expect(abs(Curve.easeIn.flipped.transform(0.25) - (1 - Curve.easeIn.transform(0.75))) < 1e-9)
        let late = Curve.linear.interval(0.5, 1)
        #expect(late.transform(0.25) == 0)
        #expect(abs(late.transform(0.75) - 0.5) < 1e-9)
    }

    @Test func tweensBlendTheirTypes() {
        #expect(Tween(begin: 10.0, end: 20.0).transform(0.5) == 15)
        #expect(Tween(begin: Offset(dx: 0, dy: 0), end: Offset(dx: 10, dy: 20)).transform(0.5) == Offset(dx: 5, dy: 10))
        let color = Tween(begin: Color(value: 0xFF00_0000), end: Color(value: 0xFFFF_FFFF)).transform(0.5)
        #expect(color.red == 128 && color.green == 128 && color.blue == 128 && color.alpha == 255)
        #expect(EdgeInsets.lerp(.zero, .all(10), 0.5) == .all(5))
    }
}

@Suite("AnimationController")
@MainActor
struct AnimationControllerTests {
    @Test func forwardRunsFromLowerToUpperOverTheDuration() {
        let tickers = ManualTickers()
        let controller = AnimationController(scheduler: tickers, duration: .milliseconds(100))
        var statuses: [AnimationStatus] = []
        controller.onStatusChanged = { statuses.append($0) }
        controller.forward()
        #expect(controller.status == .forward)
        tickers.tick(at: 1000)  // start time
        #expect(controller.value == 0)
        tickers.tick(at: 1050)
        #expect(abs(controller.value - 0.5) < 1e-9)
        tickers.tick(at: 1100)
        #expect(controller.value == 1)
        #expect(controller.status == .completed)
        #expect(statuses == [.forward, .completed])
        #expect(tickers.pendingCount == 0)
    }

    @Test func reverseRunsBackToTheLowerBound() {
        let tickers = ManualTickers()
        let controller = AnimationController(scheduler: tickers, duration: .milliseconds(100), initialValue: 1)
        #expect(controller.status == .completed)
        controller.reverse()
        tickers.tick(at: 0)
        tickers.tick(at: 100)
        #expect(controller.value == 0)
        #expect(controller.status == .dismissed)
    }

    @Test func listenersHearEveryStep() {
        let tickers = ManualTickers()
        let controller = AnimationController(scheduler: tickers, duration: .milliseconds(100))
        var heard = 0
        controller.addListener { heard += 1 }
        controller.forward()
        tickers.tick(at: 0)
        tickers.tick(at: 50)
        tickers.tick(at: 100)
        #expect(heard == 2)  // the first tick sets the start time and does not move
    }

    @Test func stopHaltsWhereItIs() {
        let tickers = ManualTickers()
        let controller = AnimationController(scheduler: tickers, duration: .milliseconds(100))
        controller.forward()
        tickers.tick(at: 0)
        tickers.tick(at: 40)
        controller.stop()
        tickers.tick(at: 80)
        #expect(abs(controller.value - 0.4) < 1e-9)
        #expect(!controller.isAnimating || controller.status != .completed)
    }

    @Test func repeatWithReverseTurnsAroundAtEachEnd() {
        let tickers = ManualTickers()
        let controller = AnimationController(scheduler: tickers, duration: .milliseconds(100))
        controller.repeat(reverse: true)
        tickers.tick(at: 0)
        tickers.tick(at: 100)
        #expect(controller.value == 1)
        tickers.tick(at: 100)
        tickers.tick(at: 150)
        #expect(abs(controller.value - 0.5) < 1e-9)
        controller.stop()
    }

    @Test func plainRepeatJumpsBackToTheStart() {
        let tickers = ManualTickers()
        let controller = AnimationController(scheduler: tickers, duration: .milliseconds(100))
        controller.repeat()
        tickers.tick(at: 0)
        tickers.tick(at: 100)
        #expect(controller.value == 0)
        #expect(controller.isAnimating)
        controller.stop()
    }

    @Test func withNoSchedulerAMoveJumpsToTheTarget() {
        let controller = AnimationController(scheduler: nil, duration: .milliseconds(100))
        controller.forward()
        #expect(controller.value == 1)
        #expect(controller.status == .completed)
    }

    @Test func animateToUsesTheCurve() {
        let tickers = ManualTickers()
        let controller = AnimationController(scheduler: tickers, duration: .milliseconds(100))
        controller.animate(to: 1, duration: .milliseconds(100), curve: .easeIn)
        tickers.tick(at: 0)
        tickers.tick(at: 50)
        #expect(controller.value < 0.5)
    }

    @Test func disposeCancelsPendingTicks() {
        let tickers = ManualTickers()
        let controller = AnimationController(scheduler: tickers, duration: .milliseconds(100))
        controller.forward()
        controller.dispose()
        tickers.tick(at: 0)
        tickers.tick(at: 100)
        #expect(controller.value == 0)
    }
}

/// Reads the width that `TweenAnimationBuilder` builds with.
@MainActor
private final class WidthLog {
    var widths: [Double] = []
}

@MainActor
private final class FlipProbe {
    var flip: (@MainActor () -> Void)?
}

/// Switches the target between `low` and `high` when `flip` runs.
private struct Flipper: ComponentWidget {
    var key: Key?
    let log: WidthLog
    let probe: FlipProbe
    @State var high = false

    func initState(context: any BuildContext) {
        probe.flip = { high.toggle() }
    }

    func build(context: any BuildContext) -> any Widget {
        let log = log
        return TweenAnimationBuilder(value: high ? 200.0 : 100.0, duration: .milliseconds(160)) { _, width in
            log.widths.append(width)
            return SizedBox(width: width, height: 10)
        }
    }
}

private struct FadeFlipper: ComponentWidget {
    var key: Key?
    let probe: FlipProbe
    @State var visible = true

    func initState(context: any BuildContext) {
        probe.flip = { visible.toggle() }
    }

    func build(context: any BuildContext) -> any Widget {
        AnimatedOpacity(
            opacity: visible ? 1 : 0, duration: .milliseconds(100), child: SizedBox(width: 10, height: 10))
    }
}

@Suite("Implicit animations in a running app")
@MainActor
struct ImplicitAnimationTests {
    private func start(_ widget: any Widget) -> AppRuntime {
        let runtime = runApp(
            widget, host: HeadlessPlatform(), surface: HeadlessSurface(width: 300, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        return runtime
    }

    @Test func theFirstBuildShowsTheValueWithNoAnimation() {
        let log = WidthLog()
        let runtime = start(Flipper(log: log, probe: FlipProbe()))
        #expect(log.widths.last == 100)
        #expect(log.widths.allSatisfy { $0 == 100 })
        runtime.stop()
    }

    @Test func aChangedTargetIsReachedStepByStep() {
        let log = WidthLog()
        let probe = FlipProbe()
        let runtime = start(Flipper(log: log, probe: probe))
        probe.flip?()
        for _ in 0..<20 { _ = runtime.pumpFrame() }
        let seen = log.widths
        #expect(seen.last == 200)
        let between = seen.filter { $0 > 100 && $0 < 200 }
        #expect(between.count >= 3)
        #expect(between == between.sorted())
        runtime.stop()
    }

    @Test func aChangeMidwayTurnsAroundFromTheValueOnShow() {
        let log = WidthLog()
        let probe = FlipProbe()
        let runtime = start(Flipper(log: log, probe: probe))
        probe.flip?()
        for _ in 0..<5 { _ = runtime.pumpFrame() }
        let midway = log.widths.last ?? 0
        #expect(midway > 100 && midway < 200)
        probe.flip?()
        for _ in 0..<20 { _ = runtime.pumpFrame() }
        #expect(log.widths.last == 100)
        runtime.stop()
    }

    @Test func withoutARuntimeAChangeShowsTheNewValueAtOnce() {
        let log = WidthLog()
        let owner = BuildOwner(
            scheduler: FrameScheduler(vsync: SchedulingFakeVsync(), runLoop: ManualRunLoop(), clock: FakeClock()))
        let first = TweenAnimationBuilder(value: 100.0, duration: .milliseconds(100)) { _, width in
            log.widths.append(width)
            return SizedBox(width: width, height: 10)
        }
        let root = first.createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        root.update(
            TweenAnimationBuilder(value: 200.0, duration: .milliseconds(100)) { _, width in
                log.widths.append(width)
                return SizedBox(width: width, height: 10)
            })
        #expect(log.widths.last == 200)
    }

    @Test func animatedOpacityFadesToTheNewValue() {
        let probe = FlipProbe()
        let runtime = start(FadeFlipper(probe: probe))
        probe.flip?()
        _ = runtime.pumpFrame()
        _ = runtime.pumpFrame()
        _ = runtime.pumpFrame()
        let partial = runtime.inspect()
        #expect(partial.contains("RenderOpacity"))
        for _ in 0..<12 { _ = runtime.pumpFrame() }
        #expect(runtime.inspect().contains("RenderOpacity"))
        runtime.stop()
    }
}
