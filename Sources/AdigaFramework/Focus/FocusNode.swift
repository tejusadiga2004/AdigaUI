import AdigaFoundation
import AdigaPlatform

/// A keyboard shortcut: one key with an exact set of held modifiers. Modifier names are `Shortcut.command`,
/// `Shortcut.shift`, `Shortcut.option` and `Shortcut.control`. Letters match without regard to case.
public struct Shortcut: Sendable {
    /// The modifier names used in `modifiers`.
    public static let command = "Command"
    public static let shift = "Shift"
    public static let option = "Option"
    public static let control = "Control"

    /// The key name, as the platform reports it (for example "s", "Enter", "Escape", "ArrowUp").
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
    /// Called with the text an input method is composing while this node has focus. Nil ends the composition.
    public var onComposition: (@MainActor (String?) -> Void)?
    /// Keyboard shortcuts, tried in order when `onKey` does not use the key.
    public var shortcuts: [Shortcut] = []

    /// The focus manager of the app this node is mounted in, or nil when not mounted.
    weak var manager: FocusManager?

    /// Whether the modifier named `modifier` (for example `Shortcut.shift`) is held down, as the manager sees it.
    public func isModifierHeld(_ modifier: String) -> Bool {
        manager?.isModifierHeld(modifier) ?? false
    }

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
/// A key that no node uses is dropped, except Tab, which moves focus through the attached nodes in attach order.
@MainActor
public final class FocusManager {
    /// The node that receives keys, or nil.
    public private(set) var primaryFocus: FocusNode?

    /// The modifier names currently held, from key-down and key-up events.
    private var heldModifiers: Set<String> = []

    /// Whether the modifier named `modifier` (for example `Shortcut.shift`) is held down.
    public func isModifierHeld(_ modifier: String) -> Bool {
        heldModifiers.contains(modifier)
    }

    /// Nodes that can take focus, in the order they were attached. Tab moves through them.
    private var traversal: [FocusNode] = []

    /// Window-level shortcuts, in the order they were registered. Each belongs to one owner object (a mounted
    /// `KeyboardShortcut` widget), so it can be replaced or removed with it.
    private var globalShortcuts: [(owner: ObjectIdentifier, shortcut: Shortcut)] = []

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

    /// Routes the composition text of an input method to the focused node. Returns `true` when a node took it.
    @discardableResult
    public func handleComposition(_ text: String?) -> Bool {
        guard let node = primaryFocus, let onComposition = node.onComposition else { return false }
        onComposition(text)
        return true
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
        guard event.isDown else { return false }
        if let node = primaryFocus {
            if node.onKey?(event) == true {
                return true
            }
            if let shortcut = node.shortcuts.first(where: { matches($0, key: event.key) }) {
                shortcut.action()
                return true
            }
        }
        // Window-level shortcuts work without focus. They come after the focused node, so a text field keeps its keys.
        if let entry = globalShortcuts.first(where: { matches($0.shortcut, key: event.key) }) {
            entry.shortcut.action()
            return true
        }
        // Tab moves focus when the focused node did not use it. Shift-Tab moves backward.
        if event.key == "Tab" {
            focusNext(backward: heldModifiers.contains(Shortcut.shift))
            return true
        }
        return false
    }

    /// Registers a window-level shortcut for `owner`, replacing the one `owner` registered before. It runs whenever the
    /// key is pressed and the focused node, if any, did not use the key.
    public func registerGlobal(_ shortcut: Shortcut, owner id: ObjectIdentifier) {
        if let index = globalShortcuts.firstIndex(where: { $0.owner == id }) {
            globalShortcuts[index].shortcut = shortcut
        } else {
            globalShortcuts.append((id, shortcut))
        }
    }

    /// Removes the window-level shortcut registered for `owner`, if any.
    public func unregisterGlobal(owner id: ObjectIdentifier) {
        globalShortcuts.removeAll { $0.owner == id }
    }

    /// Adds `node` to the traversal order, in attach order. Called when a `Focus` widget attaches.
    public func register(_ node: FocusNode) {
        guard !traversal.contains(where: { $0 === node }) else { return }
        traversal.append(node)
    }

    /// Removes `node` from the traversal order and clears its focus. Called when a `Focus` widget detaches.
    public func unregister(_ node: FocusNode) {
        traversal.removeAll { $0 === node }
        release(node)
    }

    /// Moves focus to the next node in traversal order, or the previous one when `backward`. Wraps around.
    public func focusNext(backward: Bool) {
        guard !traversal.isEmpty else { return }
        let count = traversal.count
        let next: Int
        if let current = primaryFocus, let index = traversal.firstIndex(where: { $0 === current }) {
            next = backward ? (index + count - 1) % count : (index + 1) % count
        } else {
            next = backward ? count - 1 : 0
        }
        requestFocus(traversal[next])
    }

    private func matches(_ shortcut: Shortcut, key: String) -> Bool {
        shortcut.key.lowercased() == key.lowercased() && shortcut.modifiers == heldModifiers
    }
}
