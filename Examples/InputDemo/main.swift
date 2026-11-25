#if os(macOS)
import AdigaFoundation
import AdigaFramework
import AdigaMacOS
import AdigaPlatform
import AdigaSkia

// On-screen checks for E13. See InputDemoApp for what each row does and what to expect on the console.
let host = MacHost(
    config: WindowConfig(title: "Adiga Input Demo", width: 480, height: 360),
    presentation: .metal
)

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
print("InputDemo runs on macOS only.")
#endif
