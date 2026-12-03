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

// On-screen checks for E13. See InputDemoApp for what each row does and what to expect on the console.
#if os(macOS)
let host = MacHost(
    config: WindowConfig(title: "Adiga Input Demo", width: 480, height: 360),
    presentation: .metal
)
#else
// Linux: a Wayland window. Without a compositor (or libwayland) there is no window, so stop with the reason.
let host: WaylandHost
do {
    host = try WaylandHost(config: WindowConfig(title: "Adiga Input Demo", width: 480, height: 360))
} catch {
    fatalError("Adiga could not open a Wayland window: \(error)")
}
#endif

let alpha = FocusNode()
let beta = FocusNode()
let gamma = FocusNode()

// Every focused row logs keys. Returning false lets Tab still move focus.
for node in [alpha, beta, gamma] {
    node.onKey = { event in
        print("key \(event.key) \(event.isDown ? "down" : "up")")
        return false
    }
}
alpha.shortcuts = [
    Shortcut(key: "s", modifiers: [Shortcut.command]) { print("save") }
]

let runtime = runApp(
    InputDemoApp(alpha: alpha, beta: beta, gamma: gamma),
    host: host, surface: host.surface, backend: SkiaBackend())
withExtendedLifetime(runtime) {
    host.run()
}
#else
print("InputDemo runs on macOS and Linux only.")
#endif
