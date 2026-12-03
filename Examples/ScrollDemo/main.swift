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

// Drag-direction check for E14-S2-T4. Drag and wheel-scroll the list, then compare the rows' direction with your
// fingers. Each drag prints its deltas to the console.
#if os(macOS)
let host = MacHost(
    config: WindowConfig(title: "Adiga Scroll Demo", width: 480, height: 320),
    presentation: .metal
)
#else
// Linux: a Wayland window. Without a compositor (or libwayland) there is no window, so stop with the reason.
let host: WaylandHost
do {
    host = try WaylandHost(config: WindowConfig(title: "Adiga Scroll Demo", width: 480, height: 320))
} catch {
    fatalError("Adiga could not open a Wayland window: \(error)")
}
#endif
let controller = ScrollController()
let runtime = runApp(
    ScrollDemoApp(controller: controller), host: host, surface: host.surface, backend: SkiaBackend())
withExtendedLifetime(runtime) {
    host.run()
}
#else
print("ScrollDemo runs on macOS and Linux only.")
#endif
