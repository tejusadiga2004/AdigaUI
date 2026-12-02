import AdigaFoundation
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

@MainActor
private final class TapLog {
    var local: [Offset] = []
    var plain = 0
}

@Suite("Tap position and global frame (P8)")
@MainActor
struct TapPositionTests {
    private func start(_ widget: any Widget) -> AppRuntime {
        let runtime = runApp(
            widget, host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        return runtime
    }

    private func tap(_ runtime: AppRuntime, at point: Offset) {
        _ = runtime.handlePointerEvent(PointerEvent(phase: .down, position: point))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .up, position: point))
        _ = runtime.pumpFrame()
    }

    @Test func aTapReportsWhereItLandedInTheWidgetsOwnCoordinates() {
        let log = TapLog()
        let app = Padding(
            padding: EdgeInsets(top: 10, left: 30, bottom: 0, right: 0),
            child: GestureDetector(
                onTap: { log.plain += 1 }, onTapAt: { log.local.append($0) },
                child: SizedBox(width: 50, height: 40, child: ColoredBox(color: .black))))
        let runtime = start(app)
        tap(runtime, at: Offset(dx: 40, dy: 25))
        #expect(log.local == [Offset(dx: 10, dy: 15)])
        #expect(log.plain == 1)
        tap(runtime, at: Offset(dx: 75, dy: 45))
        #expect(log.local.last == Offset(dx: 45, dy: 35))
        runtime.stop()
    }

    @Test func aTapOutsideTheWidgetReportsNothing() {
        let log = TapLog()
        let app = Padding(
            padding: EdgeInsets(top: 10, left: 30, bottom: 0, right: 0),
            child: GestureDetector(
                onTapAt: { log.local.append($0) }, child: SizedBox(width: 50, height: 40, child: ColoredBox(color: .black))))
        let runtime = start(app)
        tap(runtime, at: Offset(dx: 5, dy: 5))
        #expect(log.local.isEmpty)
        runtime.stop()
    }

    @Test func anElementKnowsItsFrameInTheWindow() throws {
        let app = Align(
            alignment: .topLeft,
            child: Padding(
                padding: EdgeInsets(top: 10, left: 30, bottom: 0, right: 0),
                child: SizedBox(width: 50, height: 40, child: ColoredBox(color: .black))))
        let runtime = start(app)
        var sized: Element?
        func visit(_ element: Element) {
            if element.widget is SizedBox, sized == nil { sized = element }
            element.visitChildren(visit)
        }
        if let root = runtime.rootElement { visit(root) }
        let frame = try #require(sized?.globalFrame)
        #expect(frame == Rect.fromLTWH(30, 10, 50, 40), "actual \(frame)")
        runtime.stop()
    }
}
