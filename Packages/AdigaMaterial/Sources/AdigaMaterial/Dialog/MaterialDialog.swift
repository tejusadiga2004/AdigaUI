import Adiga

/// One button at the foot of a dialog. Pressing it runs `onPressed`, then closes the dialog.
public struct MaterialDialogAction: Sendable {
    /// The button text.
    public var label: String
    /// Runs when the button is pressed, before the dialog closes. Nil only closes the dialog.
    public var onPressed: (@MainActor () -> Void)?

    /// Creates an action.
    public init(_ label: String, onPressed: (@MainActor () -> Void)? = nil) {
        self.label = label
        self.onPressed = onPressed
    }
}

/// A Material 3 dialog (E20-S2-T7): a title, a message and text buttons, on a dimmed scrim.
///
/// The dialog fills the space it is given. Show it above a screen with `OverlayController.showMaterialDialog`, which
/// needs an `Overlay` above the screen. Pressing an action, or tapping the scrim when `barrierDismissible` is true,
/// runs `onDismiss`; the app removes the dialog from there. The dialog is 320 points wide, with a 28-point corner.
public struct MaterialDialog: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The heading of the dialog.
    public var title: String
    /// The text under the heading.
    public var message: String
    /// A widget under the heading in place of `message`, or nil to show `message`.
    public var content: (any Widget)?
    /// The buttons at the foot, in order from left to right; the last one is the usual confirm action.
    public var actions: [MaterialDialogAction]
    /// Whether tapping the scrim closes the dialog.
    public var barrierDismissible: Bool
    /// Runs when the dialog should close.
    public var onDismiss: (@MainActor () -> Void)?

    /// Creates a dialog.
    public init(
        key: Key? = nil,
        title: String,
        message: String,
        actions: [MaterialDialogAction] = [],
        barrierDismissible: Bool = true,
        onDismiss: (@MainActor () -> Void)? = nil
    ) {
        self.key = key
        self.title = title
        self.message = message
        self.content = nil
        self.actions = actions
        self.barrierDismissible = barrierDismissible
        self.onDismiss = onDismiss
    }

    /// Creates a dialog whose body comes from a block, in place of a message. Several widgets are stacked in a column.
    public init(
        key: Key? = nil,
        title: String,
        actions: [MaterialDialogAction] = [],
        barrierDismissible: Bool = true,
        onDismiss: (@MainActor () -> Void)? = nil,
        @WidgetBuilder content: () -> [any Widget]
    ) {
        self.init(
            key: key, title: title, message: "", actions: actions, barrierDismissible: barrierDismissible,
            onDismiss: onDismiss)
        self.content = singleChild(content())
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let typography = context.materialTypography
        var titleStyle = typography.headlineSmall
        titleStyle.color = colors.onSurface
        var messageStyle = typography.bodyMedium
        messageStyle.color = colors.onSurfaceVariant

        let dismiss = onDismiss
        var buttons: [any Widget] = [Spacer()]
        for action in actions {
            buttons.append(MaterialButton(action.label, style: .text, onPressed: {
                action.onPressed?()
                dismiss?()
            }))
            buttons.append(SizedBox(width: 8))
        }

        let card = SizedBox(width: 320, child: DecoratedBox(
            color: colors.surface, cornerRadius: 28,
            child: Padding(padding: EdgeInsets.all(24), child: Column(mainAxisSize: .min, children: [
                Text(title, style: titleStyle),
                SizedBox(height: 16),
                content ?? Text(message, style: messageStyle),
                SizedBox(height: 24),
                Row(children: buttons),
            ]))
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

/// The holder a dialog's dismiss callback reads its overlay entry from. It is set once the entry is inserted.
@MainActor
private final class DialogEntryBox {
    var entry: OverlayEntry?
}

extension OverlayController {
    /// Shows a `MaterialDialog` above the overlay's child and returns its entry. The dialog closes when an action is
    /// pressed or, if `barrierDismissible` is true, when the scrim is tapped. Call `remove()` on the entry to close it
    /// from code.
    @discardableResult
    public func showMaterialDialog(
        title: String,
        message: String,
        actions: [MaterialDialogAction] = [],
        barrierDismissible: Bool = true
    ) -> OverlayEntry {
        let box = DialogEntryBox()
        let entry = insert { _ in
            MaterialDialog(
                title: title, message: message, actions: actions, barrierDismissible: barrierDismissible,
                onDismiss: { box.entry?.remove() })
        }
        box.entry = entry
        return entry
    }

    /// Shows a `MaterialDialog` whose body comes from a block, and returns its entry. See `showMaterialDialog(title:message:...)`.
    @discardableResult
    public func showMaterialDialog(
        title: String,
        actions: [MaterialDialogAction] = [],
        barrierDismissible: Bool = true,
        @WidgetBuilder content: () -> [any Widget]
    ) -> OverlayEntry {
        let body = singleChild(content())
        let box = DialogEntryBox()
        let entry = insert { _ in
            var dialog = MaterialDialog(
                title: title, message: "", actions: actions, barrierDismissible: barrierDismissible,
                onDismiss: { box.entry?.remove() })
            dialog.content = body
            return dialog
        }
        box.entry = entry
        return entry
    }
}
