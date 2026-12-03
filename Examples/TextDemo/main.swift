#if os(macOS) || os(Linux)
import AdigaFoundation
import AdigaFramework
import AdigaPlatform
import AdigaSkia
#if os(macOS)
import AdigaMacOS
#else
import AdigaWayland
#endif

// On-screen check for E12 text. See TextDemoApp for the rows to look for.
#if os(macOS)
let host = MacHost(
    config: WindowConfig(title: "Adiga Text Demo", width: 480, height: 360),
    presentation: .metal
)
let clipboard: (any Clipboard)? = host.clipboard
#else
// Linux: a Wayland window. Without a compositor (or libwayland) there is no window, so stop with the reason.
let host: WaylandHost
do {
    host = try WaylandHost(config: WindowConfig(title: "Adiga Text Demo", width: 480, height: 360))
} catch {
    fatalError("Adiga could not open a Wayland window: \(error)")
}
let clipboard: (any Clipboard)? = try? WaylandClipboard(connection: host.connection)
#endif

let runtime = runApp(
    TextDemoApp(clipboard: clipboard),
    host: host, surface: host.surface, backend: SkiaBackend())
withExtendedLifetime(runtime) {
    host.run()
}
#else
print("TextDemo runs on macOS and Linux only.")
#endif
