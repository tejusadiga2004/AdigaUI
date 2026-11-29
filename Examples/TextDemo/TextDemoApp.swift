import AdigaPlatform
import AdigaFoundation
import AdigaFramework
import AdigaGraphics

/// On-screen check for E12 text. Each row is a case to look at on screen:
/// - Wrapped paragraph: wraps at the 440-point column and keeps its line breaks.
/// - Default style: inherits the 18-point `DefaultTextStyle` from above, in blue.
/// - Bold italic run in red, with a line break in the middle.
/// - An empty text (the row stays blank) followed by a short label, to check zero-width text.
/// - A text field: click it, type, press Backspace, Delete, the arrow keys, Home, End and Shift-arrows. Command-A selects
///   all, Command-C, X and V copy, cut and paste.
@MainActor
public struct TextDemoApp: ComponentWidget {
    /// The text in the field row, and its focus.
    public let controller: TextEditingController
    public let focus: FocusNode

    /// The clipboard for the field's copy, cut and paste keys.
    public let clipboard: (any Clipboard)?

    /// Creates the demo with an editable field that starts with "Edit me".
    public init(clipboard: (any Clipboard)? = nil) {
        controller = TextEditingController(text: "Edit me")
        focus = FocusNode()
        self.clipboard = clipboard
    }

    /// Builds the rows under a blue default text style.
    public func build(context: any BuildContext) -> any Widget {
        DefaultTextStyle(style: TextStyle(fontSize: 18, color: Color(value: 0xFF1E_88E5))) {
            Column {
                SizedBox(width: 440) {
                    Text(
                        "This paragraph is long enough to wrap onto several lines at the column width. "
                            + "Line breaks are kept:\nthis sentence starts a new line.")
                }
                SizedBox(width: 440) {
                    Text("Inherited default style, 18 points, blue.")
                }
                SizedBox(width: 440) {
                    Text(
                        "Bold italic red run",
                        style: TextStyle(fontSize: 22, weight: .bold, italic: true, color: Color(value: 0xFFE5_3935)))
                }
                SizedBox(width: 440) {
                    Text("")
                }
                SizedBox(width: 440) {
                    Text("Short label after an empty text.")
                }
                SizedBox(width: 440, height: 36) {
                    ColoredBox(color: Color(value: 0xFFEE_EEEE)) {
                        TextField(
                            controller: controller, focusNode: focus, style: TextStyle(fontSize: 18), clipboard: clipboard)
                    }
                }
            }
        }
    }
}
