import Adiga

/// One button at the foot of an alert. Pressing it runs `onPressed`, then closes the alert.
public struct CupertinoDialogAction: Sendable {
    /// The button text.
    public var label: String
    /// Whether the action deletes or discards something, so it is drawn in red.
    public var isDestructive: Bool
    /// Runs when the button is pressed, before the alert closes.
    public var onPressed: (@MainActor () -> Void)?

    /// Creates an action.
    public init(_ label: String, isDestructive: Bool = false, onPressed: (@MainActor () -> Void)? = nil) {
        self.label = label
        self.isDestructive = isDestructive
        self.onPressed = onPressed
    }
}

/// A Cupertino alert (E20-S3-T2): a title, a message and buttons side by side, on a dimmed scrim.
///
/// The alert is 270 points wide, with a 13-point corner and the alert background. Pressing an action runs its handler
/// and then `onDismiss`; tapping the scrim does the same when `barrierDismissible` is true. Show it above a screen with
/// `OverlayController.showCupertinoDialog`, which needs an `Overlay` above the screen.
///
/// The alert has no text input, and its buttons are laid out in one row, so more than two or three actions will
/// not fit well.
public struct CupertinoDialog: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The heading.
    public var title: String
    /// The text under the heading.
    public var message: String
    /// The buttons, from left to right.
    public var actions: [CupertinoDialogAction]
    /// Whether tapping the scrim closes the alert.
    public var barrierDismissible: Bool
    /// Runs when the alert should close.
    public var onDismiss: (@MainActor () -> Void)?

    /// Creates an alert.
    public init(
        key: Key? = nil,
        title: String,
        message: String,
        actions: [CupertinoDialogAction] = [],
        barrierDismissible: Bool = true,
        onDismiss: (@MainActor () -> Void)? = nil
    ) {
        self.key = key
        self.title = title
        self.message = message
        self.actions = actions
        self.barrierDismissible = barrierDismissible
        self.onDismiss = onDismiss
    }

    public func build(context: any BuildContext) -> any Widget {
        let theme = context.cupertinoTheme
        var titleStyle = theme.body
        titleStyle.weight = .semibold
        titleStyle.color = theme.label
        var messageStyle = theme.body
        messageStyle.fontSize = 13
        messageStyle.color = theme.label

        let dismiss = onDismiss
        var buttons: [any Widget] = []
        for (position, action) in actions.enumerated() {
            if position > 0 {
                buttons.append(SizedBox(width: 1, child: ColoredBox(color: CupertinoColors.separator)))
            }
            var style = theme.body
            style.color = action.isDestructive ? CupertinoColors.systemRed : theme.primary
            var press: (@MainActor () -> Void)?
            if let handler = action.onPressed {
                press = {
                    handler()
                    dismiss?()
                }
            } else {
                press = { dismiss?() }
            }
            let cell = GestureDetector(onTap: press, child: SizedBox(height: 44, child: Center(child:
                Text(action.label, style: style).multilineTextAlignment(.center))))
            buttons.append(cell.expanded())
        }

        let card = SizedBox(width: 270, child: DecoratedBox(
            color: CupertinoColors.alertBackground, cornerRadius: 13,
            child: Column(mainAxisSize: .min, children: [
                // No nested Column here: a Column fills the height it is given, which pushed the button row out.
                Padding(padding: EdgeInsets(top: 19, left: 16, bottom: 0, right: 16),
                        child: Text(title, style: titleStyle).multilineTextAlignment(.center)),
                Padding(padding: EdgeInsets(top: 6, left: 16, bottom: 19, right: 16),
                        child: Text(message, style: messageStyle).multilineTextAlignment(.center)),
                SizedBox(height: 1, child: ColoredBox(color: CupertinoColors.separator)),
                SizedBox(height: 44, child: Row(children: buttons)),
            ])
        ))

        let scrimTap: (@MainActor () -> Void)? = barrierDismissible ? dismiss : nil
        // Positioned on all four edges so the scrim covers the whole screen; a ColoredBox with no child would be 0 x 0.
        let scrim = GestureDetector(onTap: scrimTap, child: ColoredBox(color: Color(alpha: 82, red: 0, green: 0, blue: 0)))
            .positioned(left: 0, top: 0, right: 0, bottom: 0)
        return Stack(children: [
            scrim,
            Center(child: Semantics(label: title, role: .text, child: card)),
        ])
    }
}

/// The holder a Cupertino alert's dismiss callback reads its overlay entry from. It is set once the entry is inserted.
@MainActor
private final class CupertinoDialogEntryBox {
    var entry: OverlayEntry?
}

extension OverlayController {
    /// Shows a `CupertinoDialog` above the overlay's child and returns its entry. The alert closes when an action is
    /// pressed or, if `barrierDismissible` is true, when the scrim is tapped.
    @discardableResult
    public func showCupertinoDialog(
        title: String,
        message: String,
        actions: [CupertinoDialogAction] = [],
        barrierDismissible: Bool = true
    ) -> OverlayEntry {
        let box = CupertinoDialogEntryBox()
        let entry = insert { _ in
            CupertinoDialog(
                title: title, message: message, actions: actions, barrierDismissible: barrierDismissible,
                onDismiss: { box.entry?.remove() })
        }
        box.entry = entry
        return entry
    }
}
