#if os(macOS) || os(Windows) || os(Linux)
import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaFramework
import AdigaRenderer
#if os(macOS)
import AdigaMacOS
#elseif os(Windows)
import AdigaWin32
#else
import AdigaWayland
#endif
import AdigaSkia

// E22-S1 check: each window runs its own widget with its own runtime. "Open another window" adds one.
// Runs on macOS (Metal) and Windows (Direct3D 12).

/// The content of one window: its title and a button that opens another window.
struct WindowContent: ComponentWidget {
    let title: String
    let openAnother: @MainActor () -> Void

    func build(context: any BuildContext) -> any Widget {
        Padding(padding: .all(16)) {
            Column {
                Semantics(label: title, role: .text) {
                    Text(title, style: TextStyle(fontSize: 24, weight: .bold))
                }
                SizedBox(height: 16)
                Semantics(label: "Open another window", role: .button, onTap: openAnother) {
                    SizedBox(height: 44) {
                        GestureDetector(onTap: openAnother) {
                            ColoredBox(color: Color(value: 0xFF1E_88E5)) {
                                Text("Open another window", style: TextStyle(fontSize: 16, color: .white))
                            }
                        }
                    }
                }
            }
        }
    }
}

#if os(macOS)
let host = MacHost(config: WindowConfig(title: "Adiga Window 1", width: 360, height: 200), presentation: .metal)
let firstHost: any PlatformHost = host.primary
let firstSurface: any RenderSurface = host.primary.surface

/// Opens a window through the host and returns it as a platform host with its surface.
@MainActor func makeWindow(_ config: WindowConfig) -> (any PlatformHost, any RenderSurface) {
    let window = host.openWindow(config: config, presentation: .metal)
    return (window, window.surface)
}
#elseif os(Windows)
let host = Win32Host(config: WindowConfig(title: "Adiga Window 1", width: 360, height: 200), presentation: .d3d12)
let firstHost: any PlatformHost = host.primary
let firstSurface: any RenderSurface = host.primary.surface

/// Opens a window through the host and returns it as a platform host with its surface.
@MainActor func makeWindow(_ config: WindowConfig) -> (any PlatformHost, any RenderSurface) {
    let window = host.openWindow(config: config, presentation: .d3d12)
    return (window, window.surface)
}
#else
// Linux: the windows share one Wayland connection. The compositor places each window on a monitor.
let host = try! WaylandHost(config: WindowConfig(title: "Adiga Window 1", width: 360, height: 200))
let firstHost: any PlatformHost = host
let firstSurface: any RenderSurface = host.surface

/// Opens a window through the host and returns it as a platform host with its surface.
@MainActor func makeWindow(_ config: WindowConfig) -> (any PlatformHost, any RenderSurface) {
    let window = try! host.openWindow(config: config)
    return (window, window.surface)
}
#endif

var runtimes: [AppRuntime] = []
var windowCount = 1

/// Opens a window with its own runtime. The runtimes are kept in `runtimes` so they live as long as the app.
@MainActor func openAnotherWindow() {
    windowCount += 1
    let number = windowCount
    let (window, surface) = makeWindow(WindowConfig(title: "Adiga Window \(number)", width: 360, height: 200))
    runtimes.append(
        runApp(
            WindowContent(title: "Window \(number)", openAnother: openAnotherWindow),
            host: window, surface: surface, backend: SkiaBackend()))
}

runtimes.append(
    runApp(
        WindowContent(title: "Window 1", openAnother: openAnotherWindow),
        host: firstHost, surface: firstSurface, backend: SkiaBackend()))
withExtendedLifetime(runtimes) {
    host.run()
}
#endif
