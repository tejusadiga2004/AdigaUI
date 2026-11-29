import Adiga

/// The Apple system colours used by Cupertino widgets on macOS (light appearance). Not main-actor isolated, so they can
/// be default arguments and shared freely.
public enum CupertinoColors {
    /// The system blue, `#007AFF`.
    public static let systemBlue = Color(value: 0xFF00_7AFF)
    /// The grouped background, `#F2F2F7`.
    public static let systemGroupedBackground = Color(value: 0xFFF2_F2F7)
    /// The primary label colour, black.
    public static let labelColor = Color(value: 0xFF00_0000)
    /// The system green that a switch uses when it is on, `#34C759`.
    public static let systemGreen = Color(value: 0xFF34_C759)
    /// The track of a switch that is off, `#E9E9EA`.
    public static let switchOffTrack = Color(value: 0xFFE9_E9EA)
    /// White, for switch thumbs and text on filled buttons.
    public static let white = Color(value: 0xFFFF_FFFF)
    /// The system red for destructive actions, `#FF3B30`.
    public static let systemRed = Color(value: 0xFFFF_3B30)
    /// The background of an alert, `#F9F9F9`.
    public static let alertBackground = Color(value: 0xFFF9_F9F9)
    /// The hairline between parts of a bar or alert, `#C6C6C8`.
    public static let separator = Color(value: 0xFFC6_C6C8)
}

/// The Apple system colours and text style that Cupertino widgets use on macOS (E20-S1, theme part of S3).
///
/// Values are the light appearance of the system colours. Dark appearance is not yet provided.
public struct CupertinoTheme: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The accent colour for buttons and switches on.
    public var primary: Color
    /// The window background.
    public var background: Color
    /// The colour of primary text.
    public var label: Color
    /// The text style for body text.
    public var body: TextStyle
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a Cupertino theme. The defaults are the light system colours.
    public init(
        key: Key? = nil,
        primary: Color = CupertinoColors.systemBlue,
        background: Color = CupertinoColors.systemGroupedBackground,
        label: Color = CupertinoColors.labelColor,
        body: TextStyle = TextStyle(fontSize: 17, color: CupertinoColors.labelColor),
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.primary = primary
        self.background = background
        self.label = label
        self.body = body
        self.child = child
    }

    /// Rebuilds the widgets that read the theme when any value changes.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        guard let old = oldWidget as? CupertinoTheme else { return true }
        return old.primary != primary || old.background != background || old.label != label || old.body != body
    }
}

@MainActor
extension BuildContext {
    /// The nearest `CupertinoTheme`, or the light defaults. Registers the caller as a dependent.
    public var cupertinoTheme: CupertinoTheme {
        dependOnInheritedWidget(of: CupertinoTheme.self) ?? CupertinoTheme()
    }
}
