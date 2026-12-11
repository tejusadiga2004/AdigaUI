import Adiga

/// The three Material 3 button styles (E20-S2-T2).
public enum ButtonStyle: Hashable, Sendable {
    /// A filled button for the main action.
    case filled
    /// A button with an outline, for a secondary action.
    case outlined
    /// A button with no container, for a low-emphasis action.
    case text
}

/// A Material 3 button with a text label (E20-S2-T1, T2).
///
/// It shows a hover layer (8 percent of the content colour) and a pressed layer (12 percent). The layers switch at once,
/// with no animation. With `onPressed` nil the button is disabled: it is drawn faded and ignores the pointer.
///
/// The button has the `.button` accessibility role. VoiceOver reads the label; it does not announce a disabled state.
public struct Button: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The text shown on the button and read by screen readers.
    public var label: String
    /// The style: filled, outlined or text.
    public var style: ButtonStyle
    /// Runs when the button is tapped. Nil disables the button.
    public var onPressed: (@MainActor () -> Void)?

    @State var hovered = false
    @State var pressed = false

    /// Creates a button.
    public init(
        _ label: String,
        style: ButtonStyle = .filled,
        key: Key? = nil,
        onPressed: (@MainActor () -> Void)? = nil
    ) {
        self.key = key
        self.label = label
        self.style = style
        self.onPressed = onPressed
    }

    /// The button's face, state layers and label, with the gesture and semantics around them.
    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let typography = context.materialTypography
        let enabled = onPressed != nil
        let palette = Self.palette(for: style, colors: colors)

        var labelStyle = typography.labelLarge
        labelStyle.color = palette.content
        let layer = enabled ? (pressed ? 0.12 : (hovered ? 0.08 : 0)) : 0

        let face = SizedBox(height: 40, child: Stack(children: [
            DecoratedBox(color: palette.container, cornerRadius: 20,
                         borderWidth: palette.border == nil ? 0 : 1, borderColor: palette.border ?? .transparent)
                .positioned(left: 0, top: 0, right: 0, bottom: 0),
            DecoratedBox(color: Self.overlay(palette.content, alpha: layer), cornerRadius: 20)
                .positioned(left: 0, top: 0, right: 0, bottom: 0),
            // The label is the only text. Its box is as wide as the label (with the 24-point insets) and as tall as the
            // face, so the label sits in the middle both ways.
            Center(widthFactor: 1, child: Padding(padding: EdgeInsets(top: 0, left: 24, bottom: 0, right: 24),
                                                  child: Text(label, style: labelStyle))),
        ]))

        var tapAction: (@MainActor () -> Void)?
        if let action = onPressed {
            tapAction = { [self] in
                pressed = false
                action()
            }
        }
        let interactive = GestureDetector(onTap: tapAction, child: face)
        let pointer: any Widget
        if enabled {
            pointer = Listener(
                onPointerDown: { [self] in pressed = true },
                onHoverEnter: { [self] in hovered = true },
                onHoverExit: { [self] in
                    hovered = false
                    pressed = false
                },
                child: interactive
            )
        } else {
            pointer = interactive
        }
        let semantic = Semantics(label: label, role: .button, onTap: onPressed, child: pointer)
        if enabled {
            return semantic
        }
        return Opacity(opacity: 0.38, child: semantic)
    }

    /// The container, border and content colours for a style.
    static func palette(for style: ButtonStyle, colors: ColorScheme) -> (container: Color, content: Color, border: Color?) {
        switch style {
        case .filled:
            return (colors.primary, colors.onPrimary, nil)
        case .outlined:
            return (.transparent, colors.primary, colors.outline)
        case .text:
            return (.transparent, colors.primary, nil)
        }
    }

    /// The content colour at `alpha` (0 to 1), used as a state layer over the container.
    static func overlay(_ content: Color, alpha: Double) -> Color {
        Color(alpha: UInt8((alpha * 255).rounded()), red: content.red, green: content.green, blue: content.blue)
    }
}

extension Button {
    /// Returns the button with its style set: `.filled`, `.outlined` or `.text`.
    public func buttonStyle(_ style: ButtonStyle) -> Button {
        var copy = self
        copy.style = style
        return copy
    }

    /// Returns the button with its tap action set. Without one the button is disabled.
    public func onTap(_ action: @escaping @MainActor () -> Void) -> Button {
        var copy = self
        copy.onPressed = action
        return copy
    }
}

extension Button {
    /// Presses this button when `key` is pressed anywhere in the window, with or without focus.
    ///
    /// It runs the button's `onPressed`. A disabled button (nil `onPressed`) ignores the key. Call it on the `Button`
    /// itself, before other modifiers: `Button("Save", onPressed: save).keyboardShortcut("s", modifiers: [Shortcut.command])`.
    public func keyboardShortcut(_ key: String, modifiers: Set<String> = []) -> any Widget {
        let press = onPressed
        return KeyboardShortcut(shortcutKey: key, modifiers: modifiers, action: { press?() }, child: self)
    }

    /// Presses this button when `key` is pressed anywhere in the window, for example `.keyboardShortcut(.enter)`.
    public func keyboardShortcut(_ key: KeyboardKey, modifiers: Set<String> = []) -> any Widget {
        keyboardShortcut(key.rawValue, modifiers: modifiers)
    }
}
