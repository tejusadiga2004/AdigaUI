import AdigaFoundation

/// Runs `action` when a key is pressed anywhere in the window, with or without keyboard focus.
///
/// The shortcut is active while this widget is in the tree. A focused widget gets the key first (a text field keeps the
/// characters it types), then the window-level shortcuts, then Tab handling. When two shortcuts use the same key, the one
/// that was mounted first runs. Modifier names are `Shortcut.command`, `Shortcut.shift`, `Shortcut.option` and
/// `Shortcut.control`; the held modifiers must match exactly. Letters match without regard to case.
///
/// ```swift
/// Text("Save").keyboardShortcut("s", modifiers: [Shortcut.command], action: save)
/// ```
public struct KeyboardShortcut: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The key name, as the platform reports it (for example "s", "Enter", "Escape").
    public var shortcutKey: String
    /// The modifiers that must be held, exactly. Empty means none.
    public var modifiers: Set<String>
    /// Runs when the shortcut is pressed.
    public var action: @MainActor () -> Void
    /// The widget the shortcut belongs to. It is shown unchanged.
    public var child: (any Widget)?

    /// Creates a window-level shortcut around `child`.
    public init(
        key: Key? = nil, shortcutKey: String, modifiers: Set<String> = [],
        action: @escaping @MainActor () -> Void, child: (any Widget)? = nil
    ) {
        self.key = key
        self.shortcutKey = shortcutKey
        self.modifiers = modifiers
        self.action = action
        self.child = child
    }

    /// Creates a window-level shortcut for `shortcutKey` around `child`.
    public init(
        key: Key? = nil, shortcutKey: KeyboardKey, modifiers: Set<String> = [],
        action: @escaping @MainActor () -> Void, child: (any Widget)? = nil
    ) {
        self.init(key: key, shortcutKey: shortcutKey.rawValue, modifiers: modifiers, action: action, child: child)
    }

    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderKeyboardShortcut(shortcut: Shortcut(key: shortcutKey, modifiers: modifiers, action: action))
    }

    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderKeyboardShortcut)?.setShortcut(
            Shortcut(key: shortcutKey, modifiers: modifiers, action: action))
    }
}

/// A transparent box that registers a window-level shortcut with the owner's focus manager while it is in the tree.
public final class RenderKeyboardShortcut: RenderProxyBox {
    private var shortcut: Shortcut
    private var isBound = false

    init(shortcut: Shortcut) {
        self.shortcut = shortcut
        super.init()
    }

    /// Replaces the shortcut. If the box is mounted, the registration is replaced too.
    func setShortcut(_ newShortcut: Shortcut) {
        shortcut = newShortcut
        guard isBound, let manager = owner?.focusManager else { return }
        let id = ObjectIdentifier(self)
        MainActor.assumeIsolated { manager.registerGlobal(newShortcut, owner: id) }
    }

    override func attach(to owner: PipelineOwner) {
        super.attach(to: owner)
        guard let manager = owner.focusManager else { return }
        let current = shortcut
        let id = ObjectIdentifier(self)
        MainActor.assumeIsolated { manager.registerGlobal(current, owner: id) }
        isBound = true
    }

    override func detach() {
        if isBound, let manager = owner?.focusManager {
            let id = ObjectIdentifier(self)
            MainActor.assumeIsolated { manager.unregisterGlobal(owner: id) }
        }
        isBound = false
        super.detach()
    }
}
