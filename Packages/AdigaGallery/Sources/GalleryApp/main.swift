#if os(macOS)
import Adiga
import AdigaFramework
import AdigaMacOS
import AdigaPlatform
import AdigaSkia

// The widget gallery (E21-S2-T4). Same entry point shape as Examples/TodoDemo.
let host = MacHost(
    config: WindowConfig(title: "Adiga Gallery", width: 360, height: 640),
    presentation: .metal
)
let runtime = runApp(GalleryApp(), host: host, surface: host.surface, backend: SkiaBackend())
// Command-Shift-I prints the element and render trees with their sizes (E19-S3).
runtime.inspectorShortcutEnabled = true
withExtendedLifetime(runtime) {
    host.run()
}
#else
print("GalleryApp runs on macOS only.")
#endif
