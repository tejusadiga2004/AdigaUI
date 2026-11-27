import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// Surface that ignores presented frames.
private final class InspectorSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

@Suite @MainActor struct InspectorTests {
    @Test func theDumpNamesTheElementAndRenderTreesAndTheirSizes() {
        let app = Semantics(label: "Add", role: .button, child: SizedBox(width: 50, height: 20))
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: InspectorSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        let dump = runtime.inspect()
        #expect(dump.hasPrefix("Elements\n"))
        #expect(dump.contains("\nRender\n"))
        #expect(dump.contains("Semantics"))
        #expect(dump.contains("RenderSemantics"))
        // The window's tight constraints force the box to the window size, so the dump reports that size.
        #expect(dump.contains("size: Size(width: 200.0, height: 100.0)"))
        runtime.stop()
    }

    @Test func aDumpBeforeAnyFrameStillDescribesTheMissingTrees() {
        let runtime = runApp(
            SizedBox(width: 10, height: 10), host: HeadlessPlatform(),
            surface: InspectorSurface(width: 200, height: 100), backend: SoftwareBackend())
        let dump = runtime.inspect()
        #expect(dump.hasPrefix("Elements\n"))
        runtime.stop()
    }
}
