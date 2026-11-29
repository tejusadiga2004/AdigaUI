import Adiga

/// One line of a context menu. Choosing it runs `onPressed`, then closes the menu.
public struct MaterialMenuItem: Sendable {
    /// The text of the line.
    public var label: String
    /// Runs when the item is chosen.
    public var onPressed: (@MainActor () -> Void)?

    /// Creates a menu item.
    public init(_ label: String, onPressed: (@MainActor () -> Void)? = nil) {
        self.label = label
        self.onPressed = onPressed
    }
}

/// The menu itself: a card of items at a point, over a transparent scrim that closes it when tapped (E20-S2-T10).
///
/// `OverlayController.showMaterialContextMenu` places it at the window position of a right-click. The menu is 200 points
/// wide. If it would run off the window's right or bottom edge it is not moved, so keep the menu's area in view.
public struct MaterialContextMenu: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The window position of the top-left corner, from the right-click.
    public var position: Offset
    /// The lines of the menu, in order.
    public var items: [MaterialMenuItem]
    /// Runs when the menu should close: after an item is chosen, or when the scrim is tapped.
    public var onDismiss: (@MainActor () -> Void)?

    /// Creates a context menu.
    public init(key: Key? = nil, position: Offset, items: [MaterialMenuItem], onDismiss: (@MainActor () -> Void)? = nil) {
        self.key = key
        self.position = position
        self.items = items
        self.onDismiss = onDismiss
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let bodyStyle = context.materialTypography.bodyLarge
        var textStyle = bodyStyle
        textStyle.color = colors.onSurface

        let dismiss = onDismiss
        var rows: [any Widget] = []
        for item in items {
            rows.append(GestureDetector(onTap: {
                item.onPressed?()
                dismiss?()
            }, child: Padding(padding: EdgeInsets(top: 12, left: 16, bottom: 12, right: 16),
                              child: Text(item.label, style: textStyle))))
        }

        let card = SizedBox(width: 200, child: DecoratedBox(
            color: colors.surface, cornerRadius: 4, borderWidth: 1, borderColor: colors.outlineVariant,
            child: Column(mainAxisSize: .min, children: rows)
        ))
        let scrimTap: (@MainActor () -> Void)? = dismiss
        return Stack(children: [
            // Positioned on all four edges so the scrim covers the window and taps outside the menu close it.
            GestureDetector(onTap: scrimTap, child: ColoredBox(color: .transparent))
                .positioned(left: 0, top: 0, right: 0, bottom: 0),
            card.positioned(left: position.dx, top: position.dy),
        ])
    }
}

/// The holder a context menu's dismiss callback reads its overlay entry from. It is set once the entry is inserted.
@MainActor
private final class ContextMenuEntryBox {
    var entry: OverlayEntry?
}

extension OverlayController {
    /// Shows a context menu at `position` (a window position, such as a right-click's) above the overlay's child, and
    /// returns its entry. The menu closes when an item is chosen or the scrim is tapped.
    @discardableResult
    public func showMaterialContextMenu(at position: Offset, items: [MaterialMenuItem]) -> OverlayEntry {
        let box = ContextMenuEntryBox()
        let entry = insert { _ in
            MaterialContextMenu(position: position, items: items, onDismiss: { box.entry?.remove() })
        }
        box.entry = entry
        return entry
    }
}

/// Opens a context menu where the right button is released over `child` (E20-S2-T10).
///
/// The area is the child's box. Only the innermost context area under the pointer opens its menu, as with the
/// framework's secondary taps.
public struct MaterialContextArea: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The overlay the menu is shown in. An `Overlay` must sit above this area.
    public var controller: OverlayController
    /// The items to show.
    public var items: [MaterialMenuItem]
    /// The widget the menu is opened over.
    public var child: any Widget

    /// Creates a context menu area.
    public init(key: Key? = nil, controller: OverlayController, items: [MaterialMenuItem], child: any Widget) {
        self.key = key
        self.controller = controller
        self.items = items
        self.child = child
    }

    public func build(context: any BuildContext) -> any Widget {
        let controller = controller
        let items = items
        return Listener(
            onSecondaryTapAt: { position in
                controller.showMaterialContextMenu(at: position, items: items)
            },
            child: child
        )
    }
}
