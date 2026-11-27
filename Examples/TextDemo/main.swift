#if os(macOS)
import AdigaFoundation
import AdigaFramework
import AdigaMacOS
import AdigaPlatform
import AdigaSkia

// On-screen check for E12 text. See TextDemoApp for the rows to look for.
let host = MacHost(
    config: WindowConfig(title: "Adiga Text Demo", width: 480, height: 360),
    presentation: .metal
)

let runtime = runApp(
    TextDemoApp(clipboard: host.clipboard),
    host: host, surface: host.surface, backend: SkiaBackend())
withExtendedLifetime(runtime) {
    host.run()
}
#else
print("TextDemo runs on macOS only.")
#endif
