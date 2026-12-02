import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// Surface that ignores presented frames.
private final class ScrollbarSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

/// Thumb drag on the scrollbar (core widget plan, Phase 5: P5-2, the drag part).
@MainActor
@Suite("Scrollbar thumb drag (P5-2)")
struct ScrollbarDragTests {
    @Test func aThumbMoveConvertsToAContentMoveAlongTheSpareTrack() {
        // Track 100, viewport 50 of 200: the thumb is 25 long, so 75 points of track cover 150 points of content.
        let delta = ScrollbarGeometry.contentDelta(
            forThumbDelta: 15, trackLength: 100, viewportExtent: 50, contentExtent: 200, maxScrollExtent: 150)
        #expect(abs(delta - 30) < 0.0001)
    }

    @Test func noThumbMoveWhenTheContentFits() {
        let delta = ScrollbarGeometry.contentDelta(
            forThumbDelta: 15, trackLength: 100, viewportExtent: 50, contentExtent: 40, maxScrollExtent: 0)
        #expect(delta == 0)
    }

    @Test func draggingTheBarScrollsTheContentByTheThumbRatio() {
        // 20 rows of 30 points (600 content) in a 100 x 50 view. The thumb is 24 long (the minimum), so 26 points of
        // track cover 550 points of content, and a 10-point drag on the bar moves the content by about 211.5.
        let controller = ScrollController()
        let rows: [any Widget] = (0..<20).map { _ in SizedBox(height: 30, child: ColoredBox(color: .black)) }
        let runtime = runApp(
            ScrollView(controller: controller, slivers: [SliverList(children: rows)]),
            host: HeadlessPlatform(), surface: ScrollbarSurface(width: 100, height: 50), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        // The bar's LayoutBuilder builds its child one frame after it learns its size, so the drag handler is in place
        // only from the second frame.
        _ = runtime.pumpFrame()

        _ = runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 96, dy: 25)))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 96, dy: 35)))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 96, dy: 35)))
        _ = runtime.pumpFrame()

        // Only the bar's drag moves the content: the outer drag would move it by the same 10 points, unscaled.
        #expect(abs(controller.offset - 211.5) < 1)
        runtime.stop()
    }
}
