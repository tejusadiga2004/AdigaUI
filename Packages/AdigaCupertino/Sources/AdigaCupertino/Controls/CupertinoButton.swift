import Adiga

/// The two Cupertino button styles (E20-S3-T1).
public enum CupertinoButtonStyle: Hashable, Sendable {
    /// Blue text on no background, for most actions.
    case plain
    /// White text on a blue rounded rectangle, for the main action.
    case filled
}

/// A Cupertino button with a text label (E20-S3-T1).
///
/// While it is pressed it fades to 40 percent, as on iOS; the fade switches at once, with no animation. With `onPressed`
/// nil the button is disabled: it is drawn at 30 percent and ignores the pointer. The colour comes from the nearest
/// `CupertinoTheme`.
public struct CupertinoButton: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The text shown on the button and read by screen readers.
    public var label: String
    /// Plain or filled.
    public var style: CupertinoButtonStyle
    /// Runs when the button is tapped. Nil disables the button.
    public var onPressed: (@MainActor () -> Void)?

    @State var pressed = false

    /// Creates a button.
    public init(
        _ label: String,
        style: CupertinoButtonStyle = .plain,
        key: Key? = nil,
        onPressed: (@MainActor () -> Void)? = nil
    ) {
        self.key = key
        self.label = label
        self.style = style
        self.onPressed = onPressed
    }

    public func build(context: any BuildContext) -> any Widget {
        let theme = context.cupertinoTheme
        let enabled = onPressed != nil
        let filled = style == .filled
        let content = filled ? CupertinoColors.white : theme.primary
        var textStyle = theme.body
        textStyle.color = content
        let background = filled ? theme.primary : Color.transparent

        let face = SizedBox(height: 44, child: DecoratedBox(color: background, cornerRadius: 10, child:
            Padding(padding: EdgeInsets(top: 10, left: 16, bottom: 10, right: 16), child: Text(label, style: textStyle))))
        let faded = Opacity(opacity: pressed ? 0.4 : 1, child: face)

        var tapAction: (@MainActor () -> Void)?
        if let action = onPressed {
            tapAction = { [self] in
                pressed = false
                action()
            }
        }
        let tappable = GestureDetector(onTap: tapAction, child: faded)
        let body: any Widget
        if enabled {
            body = Listener(
                onPointerDown: { [self] in pressed = true },
                onHoverExit: { [self] in pressed = false },
                child: tappable
            )
        } else {
            body = tappable
        }
        let semantic = Semantics(label: label, role: .button, onTap: onPressed, child: body)
        if enabled {
            return semantic
        }
        return Opacity(opacity: 0.3, child: semantic)
    }
}
