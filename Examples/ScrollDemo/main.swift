#if os(macOS)
import AdigaFoundation
import AdigaFramework
import AdigaMacOS
import AdigaPlatform
import AdigaSkia

// Drag-direction check for E14-S2-T4. Drag and wheel-scroll the list, then compare the rows' direction with your
// fingers. Each drag prints its deltas to the console.
let host = MacHost(
    config: WindowConfig(title: "Adiga Scroll Demo", width: 480, height: 320),
    presentation: .metal
)
let controller = ScrollController()
let runtime = runApp(
    ScrollDemoApp(controller: controller), host: host, surface: host.surface, backend: SkiaBackend())
withExtendedLifetime(runtime) {
    host.run()
}
#else
print("ScrollDemo runs on macOS only.")
#endif
