import AdigaGraphics
import AdigaPlatform

/// A single-line text field (E12-S4). Click it to focus it and place the caret. Typed text, Backspace, Delete, the
/// arrow keys, Home and End edit it, and Shift extends the selection. Keep the `controller` to read or set the text.
///
/// With no `style`, the text uses the nearest `DefaultTextStyle` above it, or the platform default. Not yet: copy,
/// paste, select-all shortcuts, and input methods.
public struct TextField: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Holds the text and the selection.
    public var controller: TextEditingController
    /// Keyboard focus for the field. Keys go to the field while its node has focus.
    public var focusNode: FocusNode
    /// The text style, or nil to use the `DefaultTextStyle` above.
    public var style: TextStyle?
    /// The most lines the field shows (Flutter's maxLines). 1 is a single line, which scrolls sideways. Nil or more than
    /// 1 is multi-line: the text wraps, Enter starts a new line, and the field grows to `maxLines` before it scrolls.
    public var maxLines: Int?
    /// The clipboard for Command-C, X and V. Nil disables those keys. Embedders pass their host's clipboard.
    public var clipboard: (any Clipboard)?

    /// Creates a text field.
    public init(
        key: Key? = nil, controller: TextEditingController, focusNode: FocusNode, style: TextStyle? = nil,
        maxLines: Int? = 1, clipboard: (any Clipboard)? = nil
    ) {
        self.key = key
        self.controller = controller
        self.focusNode = focusNode
        self.style = style
        self.maxLines = maxLines
        self.clipboard = clipboard
    }

    /// Routes keys to the controller and builds the focusable field.
    public func build(context: any BuildContext) -> any Widget {
        let resolved = style ?? context.defaultTextStyle ?? TextStyle()
        let controller = controller
        let node = focusNode
        let clipboard = clipboard
        let multiline = maxLines != 1
        node.onKey = { event in
            let commandOrControl = node.isModifierHeld(Shortcut.command) || node.isModifierHeld(Shortcut.control)
            return TextEditingKeys.apply(
                event, to: controller, shiftHeld: node.isModifierHeld(Shortcut.shift),
                commandOrControlHeld: commandOrControl, clipboard: clipboard, multiline: multiline)
        }
        node.onComposition = { text in
            controller.composition = (text?.isEmpty == false) ? text : nil
        }
        return Focus(
            node: node,
            child: ListenableBuilder(listenable: controller) { _ in
                ListenableBuilder(listenable: node) { _ in
                    TextEditableLeaf(
                        controller: controller, value: controller.value, focused: node.hasFocus, style: resolved,
                        composition: controller.composition, multiline: multiline, maxLines: maxLines)
                }
            })
    }
}

/// The leaf that owns a `RenderEditable`. `TextField` builds it with the current value, focus and style.
struct TextEditableLeaf: LeafRenderObjectWidget {
    var key: Key?
    var controller: TextEditingController
    var value: TextEditingValue
    var focused: Bool
    var style: TextStyle
    var composition: String?
    var multiline: Bool = false
    var maxLines: Int?

    func createRenderObject(context: any BuildContext) -> RenderObject {
        let box = RenderEditable(value: value, style: style, focused: focused)
        box.controller = controller
        box.composition = composition
        box.multiline = multiline
        box.maxLines = maxLines
        return box
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderEditable else { return }
        box.controller = controller
        box.value = value
        box.style = style
        box.focused = focused
        box.composition = composition
        box.multiline = multiline
        box.maxLines = maxLines
    }
}
