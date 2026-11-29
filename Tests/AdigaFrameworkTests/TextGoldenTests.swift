#if os(macOS)
import Testing
#if canImport(Darwin)
import Foundation
#else
import FoundationEssentials
#endif
import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSkia
import AdigaTesting

@testable import AdigaFramework

/// Surface that ignores presented frames. The golden reads the framebuffer returned by `pumpFrame()`.
private final class TextGoldenSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

private let textRed = Color(value: 0xFFE5_3935)
private let textBlue = Color(value: 0xFF1E_88E5)

/// Mounts `app` in a `width` x `height` surface and paints one frame with Skia, which is the only backend that draws
/// text (E12-S3-T3). Text golden baselines therefore depend on the macOS font manager.
@MainActor
private func renderWithSkia(_ app: any Widget, width: Int, height: Int) -> Framebuffer {
    let runtime = runApp(
        app,
        host: HeadlessPlatform(),
        surface: TextGoldenSurface(width: width, height: height),
        backend: SkiaBackend())
    guard let framebuffer = runtime.pumpFrame() else {
        preconditionFailure("the first frame must present a framebuffer")
    }
    return framebuffer
}

/// Compares `framebuffer` with `Goldens/<name>.rgba` beside this file. Regenerate with `ADIGA_UPDATE_GOLDENS=1`.
private func assertTextGolden(_ framebuffer: Framebuffer, _ name: String, file: String = #filePath) {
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
                "Golden '\(name)' changed: expected \(expected), got \(actual), \(ratio) of pixels differ. See Goldens/_failures/\(name).png")
        }
    } catch {
        Issue.record("Golden '\(name)' could not be checked: \(error)")
    }
}

/// The scenes used by both the test and the baseline generator. Keep them identical.
@MainActor
enum TextGoldenScenes {
    /// A paragraph wrapped at 200 points.
    static func wrappedParagraph() -> any Widget {
        SizedBox(width: 200, child: Text("Hello adiga text layout world, wrapped across several lines."))
    }

    /// Inherited blue 18 point text, with a bold italic red run.
    static func inheritedAndRunStyle() -> any Widget {
        DefaultTextStyle(
            style: TextStyle(fontSize: 18, color: textBlue),
            child: Column(children: [
                SizedBox(width: 240, child: Text("Inherited default style.")),
                SizedBox(
                    width: 240,
                    child: Text(
                        "Bold italic run",
                        style: TextStyle(fontSize: 22, weight: .bold, italic: true, color: textRed))),
            ]))
    }
}

// Local-only: the baselines come from the developer's macOS, and CI's macOS runner renders text differently.
// GitHub Actions sets CI, so these tests are skipped there.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["CI"] == nil, "text goldens are checked locally only"))
@MainActor struct TextGoldenTests {
    @Test func wrappedParagraphMatchesGolden() {
        let framebuffer = renderWithSkia(TextGoldenScenes.wrappedParagraph(), width: 240, height: 140)
        assertTextGolden(framebuffer, "text_wrapped_paragraph")
    }

    @Test func inheritedAndRunStyleMatchGolden() {
        let framebuffer = renderWithSkia(TextGoldenScenes.inheritedAndRunStyle(), width: 260, height: 100)
        assertTextGolden(framebuffer, "text_inherited_and_run_style")
    }
}
#endif
