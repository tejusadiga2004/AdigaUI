import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// `NativeWidget`: layout, the window rectangle it reports, and its registration with the pipeline owner.
@MainActor
@Suite struct NativeWidgetTests {
    private func fixed(_ width: Double, _ height: Double) -> RenderConstrainedBox {
        RenderConstrainedBox(additionalConstraints: .tightFor(width: width, height: height))
    }

    @Test func fillsTheOfferedSpaceWithNoPreferredSize() {
        let native = RenderNativeWidget(id: "map")
        let owner = layoutRoot(native, BoxConstraints(maxWidth: 200, maxHeight: 100))
        #expect(native.size == Size(width: 200, height: 100))
        #expect(owner.nativeLayers == [NativeLayerDescriptor(id: "map", rect: Rect.fromLTWH(0, 0, 200, 100))])
    }

    @Test func usesThePreferredSizeWithinTheConstraints() {
        let native = RenderNativeWidget(id: "map", preferredWidth: 50, preferredHeight: 500)
        _ = layoutRoot(native, BoxConstraints(maxWidth: 200, maxHeight: 100))
        #expect(native.size == Size(width: 50, height: 100))
    }

    @Test func reportsTheRectangleInWindowCoordinates() {
        let before = fixed(30, 10)
        let native = RenderNativeWidget(id: "map", preferredWidth: 20, preferredHeight: 10)
        let row = RenderFlex(direction: .horizontal, spacing: 5)
        row.setChildren([before, native])
        let owner = layoutRoot(row, BoxConstraints(maxWidth: 100, maxHeight: 50))
        #expect(owner.nativeLayers.map(\.rect) == [Rect.fromLTWH(35, 0, 20, 10)])
    }

    @Test func tracksAWidgetThatMovesWithoutRepainting() {
        let before = fixed(30, 10)
        let native = RenderNativeWidget(id: "map", preferredWidth: 20, preferredHeight: 10)
        let row = RenderFlex(direction: .horizontal)
        row.setChildren([before, native])
        let owner = layoutRoot(row, BoxConstraints(maxWidth: 100, maxHeight: 50))
        #expect(owner.nativeLayers.first?.rect.left == 30)

        row.spacing = 10
        owner.flushLayout()
        #expect(owner.nativeLayers.first?.rect.left == 40)
    }

    @Test func leavesTheRegistryWhenItIsDetached() {
        let native = RenderNativeWidget(id: "map")
        let row = RenderFlex(direction: .horizontal)
        row.setChildren([native])
        let owner = layoutRoot(row, BoxConstraints(maxWidth: 100, maxHeight: 50))
        #expect(owner.nativeLayers.count == 1)

        row.setChildren([])
        #expect(owner.nativeLayers.isEmpty)
    }

    @Test func ordersLayersByIdAndKeepsBoth() {
        let a = RenderNativeWidget(id: "b", preferredWidth: 10, preferredHeight: 10)
        let b = RenderNativeWidget(id: "a", preferredWidth: 10, preferredHeight: 10)
        let row = RenderFlex(direction: .horizontal)
        row.setChildren([a, b])
        let owner = layoutRoot(row, BoxConstraints(maxWidth: 100, maxHeight: 50))
        #expect(owner.nativeLayers.map(\.id) == ["a", "b"])
    }

    @Test func paintsAClearBlendRectOverItsBox() {
        let native = RenderNativeWidget(id: "map", preferredWidth: 20, preferredHeight: 10)
        _ = layoutRoot(native, BoxConstraints(maxWidth: 100, maxHeight: 50))
        var canvas = Canvas()
        native.paint(into: &canvas, offset: Offset(dx: 5, dy: 5))
        let commands = canvas.finish().commands
        #expect(commands.count == 1)
        guard case .drawRect(let rect, let paint) = commands.first else {
            Issue.record("Expected one drawRect command")
            return
        }
        #expect(rect == Rect.fromLTWH(5, 5, 20, 10))
        #expect(paint.blendMode == .clear)
    }

    // MARK: Transform and clip

    @Test func reportsTheBoundingBoxUnderATransform() {
        let native = RenderNativeWidget(id: "map", preferredWidth: 20, preferredHeight: 10)
        let transform = RenderTransform(matrix: Matrix4.scale(2, 2), pivot: .topLeft, child: native)
        let owner = layoutRoot(transform, BoxConstraints(maxWidth: 100, maxHeight: 50))
        #expect(owner.nativeLayers.map(\.rect) == [Rect.fromLTWH(0, 0, 40, 20)])
    }

    @Test func convertsWindowPositionsThroughATranslation() {
        let native = RenderNativeWidget(id: "map", preferredWidth: 20, preferredHeight: 10)
        let transform = RenderTransform(matrix: Matrix4.translation(5, 7), pivot: .topLeft, child: native)
        _ = layoutRoot(transform, BoxConstraints(maxWidth: 100, maxHeight: 50))
        #expect(native.localPosition(ofWindow: Offset(dx: 25, dy: 17)) == Offset(dx: 20, dy: 10))
    }

    @Test func visibleRectIsTheRectLimitedByTheClip() {
        let rect = Rect.fromLTWH(0, 0, 100, 50)
        #expect(NativeLayerDescriptor(id: "a", rect: rect).visibleRect == rect)
        let clipped = NativeLayerDescriptor(id: "a", rect: rect, clip: Rect(left: 10, top: 10, right: 60, bottom: 40))
        #expect(clipped.visibleRect == Rect(left: 10, top: 10, right: 60, bottom: 40))
        let outside = NativeLayerDescriptor(id: "a", rect: rect, clip: Rect(left: 200, top: 0, right: 300, bottom: 50))
        #expect(outside.visibleRect == nil)
    }

    // MARK: Software backend

    @Test func theSoftwareBackendClearsPixelsUnderAClearRect() {
        var canvas = Canvas()
        canvas.drawRect(Rect.fromLTWH(0, 0, 10, 10), Paint(color: Color(value: 0xFFFF_0000)))
        canvas.drawRect(Rect.fromLTWH(2, 2, 4, 4), Paint(color: .transparent, isAntiAlias: false, blendMode: .clear))
        var framebuffer = Framebuffer(width: 10, height: 10, fill: .transparent)
        SoftwareBackend().render(canvas.finish(), into: &framebuffer)

        #expect(framebuffer.color(x: 3, y: 3).alpha == 0)
        #expect(framebuffer.color(x: 0, y: 0).alpha == 255)
        #expect(framebuffer.color(x: 7, y: 7).alpha == 255)
    }

    // MARK: Pointer events

    @Test func forwardsAPressAndItsCaptureInWidgetCoordinates() {
        let log = EventLog()
        let app = Center(
            child: NativeWidget(id: "map", width: 40, height: 40, onPointer: { log.events.append($0) }))
        let runtime = makeNativeRuntime(app, width: 120, height: 80)
        runtime.pumpFrame()

        // The widget covers (40, 20) to (80, 60) in the 120 x 80 window.
        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 60, dy: 40)))
        runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 100, dy: 70)))
        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 100, dy: 70)))
        // Released: a later move is no longer delivered.
        runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 50, dy: 30)))

        #expect(log.events.map(\.phase) == [.down, .move, .up])
        #expect(log.events.map(\.position) == [Offset(dx: 20, dy: 20), Offset(dx: 60, dy: 50), Offset(dx: 60, dy: 50)])
    }

    @Test func ignoresPressesOutsideTheWidget() {
        let log = EventLog()
        let app = Center(
            child: NativeWidget(id: "map", width: 40, height: 40, onPointer: { log.events.append($0) }))
        let runtime = makeNativeRuntime(app, width: 120, height: 80)
        runtime.pumpFrame()

        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 5, dy: 5)))
        runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 60, dy: 40)))
        #expect(log.events.isEmpty)
    }

    @Test func aWidgetWithoutAHandlerLetsHitsFallThrough() {
        let tally = EventLog()
        let app = Stack(fit: .expand) {
            Listener(onPointerDown: { tally.downs += 1 }, child: ColoredBox(color: Color(value: 0xFFFF_0000)))
            NativeWidget(id: "map")
        }
        let runtime = makeNativeRuntime(app, width: 100, height: 100)
        runtime.pumpFrame()

        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50)))
        #expect(tally.downs == 1)
    }
}

/// Collects what a native widget's handler receives, and counts presses on a listener beneath it.
@MainActor
private final class EventLog {
    var events: [PointerEvent] = []
    var downs = 0
}

/// Surface that ignores frames. These tests read the runtime, not the pixels.
private final class NativeQuietSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

@MainActor
private func makeNativeRuntime(_ app: any Widget, width: Int, height: Int) -> AppRuntime {
    runApp(
        app, host: HeadlessPlatform(), surface: NativeQuietSurface(width: width, height: height),
        backend: SoftwareBackend())
}
