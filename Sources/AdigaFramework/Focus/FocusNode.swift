import AdigaFoundation
import AdigaPlatform

/// A keyboard shortcut: one key with an exact set of held modifiers. Modifier names are `Shortcut.command`,
/// `Shortcut.shift`, `Shortcut.option` and `Shortcut.control`. Letters match without regard to case.
public struct Shortcut {
    /// The modifier names used in `modifiers`.
    public static let command = "Command"
    public static let shift = "Shift"
    public static let option = "Option"
    public static let control = "Control"

    /// The key name, as the platform reports it (for example "s", "Return", "Escape", "ArrowUp").
    public let key: String
    /// The modifiers that must be held, exactly. An empty set means no modifier.
    public let modifiers: Set<String>
    /// Runs when the shortcut is pressed while its node has focus.
    public let action: @MainActor () -> Void

    /// Creates a shortcut.
    public init(key: String, modifiers: Set<String> = [], action: @escaping @MainActor () -> Void) {
        self.key = key
        self.modifiers = modifiers
        self.action = action
    }
}

/// A place that can have keyboard focus (Flutter's FocusNode, without the tree of nodes).
///
/// A node receives key presses while it has focus. It first gets them in `onKey`; if that returns `false`, its
/// `shortcuts` are tried in order. Changes to focus notify the node's listeners, so a `ListenableBuilder` can redraw.
/// A node is attached to an app by a `Focus` widget. Before that, `requestFocus()` does nothing.
@MainActor
public final class FocusNode: ChangeNotifier {
    /// Called for each key press while this node has focus. Return `true` to use the key.
    public var onKey: (@MainActor (KeyEvent) -> Bool)?
    /// Keyboard shortcuts, tried in order when `onKey` does not use the key.
    public var shortcuts: [Shortcut] = []

    /// The focus manager of the app this node is mounted in, or nil when not mounted.
    weak var manager: FocusManager?

    /// Whether this node is the one that receives keys.
    public var hasFocus: Bool {
        manager?.primaryFocus === self
    }

    /// Gives this node keyboard focus, taking it from the node that had it.
    public func requestFocus() {
        manager?.requestFocus(self)
    }

    /// Gives up focus if this node has it.
    public func unfocus() {
        manager?.release(self)
    }
}

/// Holds the focused node for one app and routes key events to it (Flutter's FocusManager, one primary focus).
///
/// The manager also tracks the modifier keys held down, from the key events it sees, so shortcuts can match them.
/// A key that no node uses is dropped. Tab traversal between nodes is not built yet.
@MainActor
public final class FocusManager {
    /// The node that receives keys, or nil.
    public private(set) var primaryFocus: FocusNode?

    /// The modifier names currently held, from key-down and key-up events.
    private var heldModifiers: Set<String> = []

    private static let modifierNames: Set<String> = [
        Shortcut.command, Shortcut.shift, Shortcut.option, Shortcut.control,
    ]

    /// Creates a manager with nothing focused.
    public init() {}

    /// Makes `node` the primary focus. The previous node, if any, loses focus.
    public func requestFocus(_ node: FocusNode) {
        guard primaryFocus !== node else { return }
        let previous = primaryFocus
        primaryFocus = node
        previous?.notifyListeners()
        node.notifyListeners()
    }

    /// Clears focus if `node` has it.
    public func release(_ node: FocusNode) {
        guard primaryFocus === node else { return }
        primaryFocus = nil
        node.notifyListeners()
    }

    /// Routes one key event. Returns `true` when a handler used it. Modifier keys update the held set and are never
    /// used. Key releases are never used.
    @discardableResult
    public func handleKey(_ event: KeyEvent) -> Bool {
        if Self.modifierNames.contains(event.key) {
            if event.isDown {
                heldModifiers.insert(event.key)
            } else {
                heldModifiers.remove(event.key)
            }
            return false
        }
        guard event.isDown, let node = primaryFocus else { return false }
        if node.onKey?(event) == true {
            return true
        }
        guard let shortcut = node.shortcuts.first(where: { matches($0, key: event.key) }) else {
            return false
        }
        shortcut.action()
        return true
    }

    private func matches(_ shortcut: Shortcut, key: String) -> Bool {
        shortcut.key.lowercased() == key.lowercased() && shortcut.modifiers == heldModifiers
    }
}
