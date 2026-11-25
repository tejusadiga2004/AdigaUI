import Testing
#if canImport(Darwin)
import Foundation
#else
import FoundationEssentials
#endif
import AdigaFoundation
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting

@testable import AdigaFramework

/// Surface that ignores presented frames. The golden reads the framebuffer returned by `pumpFrame()`.
private final class ScrollGoldenSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

private let scrollRed = Color(value: 0xFFE5_3935)
private let scrollGreen = Color(value: 0xFF43_A047)
private let scrollBlue = Color(value: 0xFF1E_88E5)
private let scrollAmber = Color(value: 0xFFFF_B300)

/// Four 40-point rows, one colour each, so each row's position is visible in the golden.
@MainActor
private func fourRows() -> [any Widget] {
    [scrollRed, scrollGreen, scrollBlue, scrollAmber].map { color in
        SizedBox(height: 40, child: ColoredBox(color: color))
    }
}

/// Mounts `app`, runs one frame, optionally scrolls by `scrollBy` points, runs another frame, and returns it.
@MainActor
private func renderScrolled(
    _ app: any Widget, controller: ScrollController, scrollBy: Double, width: Int, height: Int
) -> Framebuffer {
    let runtime = runApp(
        app,
        host: HeadlessPlatform(),
        surface: ScrollGoldenSurface(width: width, height: height),
        backend: SoftwareBackend())
    _ = runtime.pumpFrame()
    if scrollBy != 0 {
        controller.scrollBy(scrollBy)
    }
    guard let framebuffer = runtime.pumpFrame() else {
        preconditionFailure("a pumped frame must present a framebuffer")
    }
    runtime.stop()
    return framebuffer
}

/// Compares `framebuffer` with `Goldens/<name>.rgba` beside this file. Regenerate with `ADIGA_UPDATE_GOLDENS=1`.
private func assertScrollGolden(_ framebuffer: Framebuffer, _ name: String, file: String = #filePath) {
    let directory = URL(fileURLWithPath: file)
        .deletingLastPathComponent()
        .appendingPathComponent("Goldens")
        .path
    do {
        switch try Golden.check(framebuffer, name: name, directory: directory, tolerance: GoldenTolerance()) {
        case .matched, .updated:
            break
        case .missing(let actual):
            Issue.record("No golden for '\(name)' (actual \(actual)). Run with ADIGA_UPDATE_GOLDENS=1 to create it.")
        case .mismatched(let expected, let actual, let ratio):
            Issue.record(
                "Golden '\(name)' changed: expected \(expected), got \(actual), \(ratio) of pixels differ. See Goldens/_failures/\(name).png and .diff.png"
            )
        }
    } catch {
        Issue.record("Golden check for '\(name)' threw: \(error)")
    }
}

@Suite("Scroll goldens (E14-S3-T4)")
@MainActor
struct ScrollGoldenTests {
    @Test func scrollViewAtTheTop() {
        let controller = ScrollController()
        let app = ScrollView(controller: controller, slivers: [SliverList(children: fourRows())])
        let framebuffer = renderScrolled(app, controller: controller, scrollBy: 0, width: 200, height: 100)
        assertScrollGolden(framebuffer, "scroll_view_top")
    }

    @Test func scrollViewAfterScrollingDown() {
        let controller = ScrollController()
        let app = ScrollView(controller: controller, slivers: [SliverList(children: fourRows())])
        let framebuffer = renderScrolled(app, controller: controller, scrollBy: 50, width: 200, height: 100)
        assertScrollGolden(framebuffer, "scroll_view_scrolled_50")
    }

    @Test func lazyListAtRow400() {
        let controller = ScrollController()
        let list = ListView.builder(controller: controller, itemExtent: 40, itemCount: 1000) { index in
            let color = index % 2 == 0 ? scrollRed : scrollBlue
            return SizedBox(height: 40, child: ColoredBox(color: color))
        }
        // Row 400 starts at 16 000 points; the scrollable range is 1000 rows minus the viewport.
        let framebuffer = renderScrolled(list, controller: controller, scrollBy: 16_000, width: 200, height: 100)
        assertScrollGolden(framebuffer, "lazy_list_row_400")
    }
}
