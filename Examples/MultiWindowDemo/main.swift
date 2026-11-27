#if os(macOS)
import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaFramework
import AdigaMacOS
import AdigaSkia

// E22-S1 check: each window runs its own widget with its own runtime. "Open another window" adds one.

/// The content of one window: its title and a button that opens another window.
struct WindowContent: ComponentWidget {
    let title: String
    let openAnother: @MainActor () -> Void

    func build(context: any BuildContext) -> any Widget {
        Padding(
            padding: .all(16),
            child: Column(children: [
                Text(title, style: TextStyle(fontSize: 24, weight: .bold)),
                SizedBox(height: 16),
                SizedBox(
                    height: 44,
                    child: GestureDetector(
                        onTap: openAnother,
                        child: ColoredBox(
                            color: Color(value: 0xFF1E_88E5),
                            child: Text("Open another window", style: TextStyle(fontSize: 16, color: .white))))),
            ]))
    }
}

let host = MacHost(config: WindowConfig(title: "Adiga Window 1", width: 360, height: 200), presentation: .metal)
var runtimes: [AppRuntime] = []
var windowCount = 1

/// Opens a window with its own runtime. The runtimes are kept in `runtimes` so they live as long as the app.
@MainActor func openAnotherWindow() {
    windowCount += 1
    let number = windowCount
    let window = host.openWindow(
        config: WindowConfig(title: "Adiga Window \(number)", width: 360, height: 200), presentation: .metal)
    runtimes.append(
        runApp(
            WindowContent(title: "Window \(number)", openAnother: openAnotherWindow),
            host: window, surface: window.surface, backend: SkiaBackend()))
}

runtimes.append(
    runApp(
        WindowContent(title: "Window 1", openAnother: openAnotherWindow),
        host: host, surface: host.surface, backend: SkiaBackend()))
withExtendedLifetime(runtimes) {
    host.run()
}
#else
print("MultiWindowDemo runs on macOS only.")
#endif
