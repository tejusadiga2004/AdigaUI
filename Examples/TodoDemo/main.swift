#if os(macOS)
import AdigaFoundation
import AdigaFramework
import AdigaMacOS
import AdigaPlatform
import AdigaSkia
import AdigaTodo

// The M2 exit app. Command-Shift-I prints the element and render trees. Click a todo to open it, type in the field and press Add, and use the check and Delete buttons.
let host = MacHost(
    config: WindowConfig(title: "Adiga Todo", width: 360, height: 480),
    presentation: .metal
)

let model = TodoModel(titles: ["Check the M2 exit criteria", "Try the text field", "Open a todo"])
let runtime = runApp(
    TodoApp(model: model),
    host: host, surface: host.surface, backend: SkiaBackend())
// Command-Shift-I prints the element and render trees to the console (E19-S3).
runtime.inspectorShortcutEnabled = true
withExtendedLifetime(runtime) {
    host.run()
}
#else
print("TodoDemo runs on macOS only.")
#endif
