import AdigaFoundation

/// Holds the value of one editable field and tells listeners when it changes (Flutter's TextEditingController).
/// Share one controller between a `TextField` and the code that reads or sets its text.
@MainActor
public final class TextEditingController: ChangeNotifier {
    /// The text and selection. Setting a new value notifies listeners.
    public var value: TextEditingValue {
        didSet {
            if value != oldValue {
                notifyListeners()
            }
        }
    }

    /// The text an input method is composing. It is drawn at the caret until it is committed, and is not part of `value`.
    /// Nil when nothing is composing.
    /// Moves the caret one line up (`-1`) or down (`1`) in multi-line text, and returns whether it did. Set by the
    /// multi-line render object that shows the text. Nil when the text is single-line.
    public var verticalMove: (@MainActor (Int) -> Bool)?

    /// The text an input method is composing, drawn at the caret until it is committed, and not part of `value`.
    public var composition: String? {
        didSet {
            if composition != oldValue {
                notifyListeners()
            }
        }
    }

    /// Creates a controller for `text`, with the caret at the end.
    public init(text: String = "") {
        value = TextEditingValue(text: text)
        super.init()
    }

    /// The text in the field.
    public var text: String {
        get { value.text }
        set { value = TextEditingValue(text: newValue) }
    }
}
