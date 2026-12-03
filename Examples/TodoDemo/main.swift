#if os(macOS) || os(Windows) || os(Linux)
import Adiga
import AdigaTodo

// The M2 exit app. Click a todo to open it, type in the field and press Add, and use the check and Delete buttons.
// Command-Shift-I prints the element and render trees on macOS (E19-S3).
let model = TodoModel(titles: ["Check the M2 exit criteria", "Try the text field", "Open a todo"])
runApp(TodoApp(model: model), config: WindowConfig(title: "Adiga Todo", width: 360, height: 480), inspectorShortcut: true)
#else
print("TodoDemo runs on macOS, Windows and Linux only.")
#endif
