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

    /// The dark appearance of the system colours.
    public enum Dark {
        /// The system blue, `#0A84FF`.
        public static let systemBlue = Color(value: 0xFF0A_84FF)
        /// The window background, black.
        public static let background = Color(value: 0xFF00_0000)
        /// The primary label colour, white.
        public static let label = Color(value: 0xFFFF_FFFF)
        /// The system green that a switch uses when it is on, `#30D158`.
        public static let systemGreen = Color(value: 0xFF30_D158)
        /// The track of a switch that is off, `#39393D`.
        public static let switchOffTrack = Color(value: 0xFF39_393D)
        /// The background of an alert, `#2C2C2E`.
        public static let alertBackground = Color(value: 0xFF2C_2C2E)
        /// The hairline between parts of a bar or alert, `#38383A`.
        public static let separator = Color(value: 0xFF38_383A)
        /// The system red for destructive actions, `#FF453A`.
        public static let systemRed = Color(value: 0xFFFF_453A)
    }
}

/// The Apple system colours and text style that Cupertino widgets use on macOS (E20-S1, theme part of S3).
///
/// The defaults are the light appearance. `CupertinoTheme.dark()` gives the dark one. With no `CupertinoTheme` above a
/// widget, `context.cupertinoTheme` follows the system appearance from `MediaQuery`.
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
    /// The track of a switch that is on.
    public var switchOnTrack: Color
    /// The track of a switch that is off.
    public var switchOffTrack: Color
    /// The background of an alert.
    public var alertBackground: Color
    /// The hairline between parts of a bar or alert.
    public var separator: Color
    /// The colour of destructive actions.
    public var destructive: Color
    /// Whether this is the light or the dark set.
    public var brightness: Brightness
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a Cupertino theme. The defaults are the light system colours.
    public init(
        key: Key? = nil,
        primary: Color = CupertinoColors.systemBlue,
        background: Color = CupertinoColors.systemGroupedBackground,
        label: Color = CupertinoColors.labelColor,
        body: TextStyle = TextStyle(fontSize: 17, color: CupertinoColors.labelColor),
        switchOnTrack: Color = CupertinoColors.systemGreen,
        switchOffTrack: Color = CupertinoColors.switchOffTrack,
        alertBackground: Color = CupertinoColors.alertBackground,
        separator: Color = CupertinoColors.separator,
        destructive: Color = CupertinoColors.systemRed,
        brightness: Brightness = .light,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.primary = primary
        self.background = background
        self.label = label
        self.body = body
        self.switchOnTrack = switchOnTrack
        self.switchOffTrack = switchOffTrack
        self.alertBackground = alertBackground
        self.separator = separator
        self.destructive = destructive
        self.brightness = brightness
        self.child = child
    }

    /// The dark appearance: the dark system colours, white text on a black background.
    public static func dark(key: Key? = nil, child: (any Widget)? = nil) -> CupertinoTheme {
        CupertinoTheme(
            key: key,
            primary: CupertinoColors.Dark.systemBlue,
            background: CupertinoColors.Dark.background,
            label: CupertinoColors.Dark.label,
            body: TextStyle(fontSize: 17, color: CupertinoColors.Dark.label),
            switchOnTrack: CupertinoColors.Dark.systemGreen,
            switchOffTrack: CupertinoColors.Dark.switchOffTrack,
            alertBackground: CupertinoColors.Dark.alertBackground,
            separator: CupertinoColors.Dark.separator,
            destructive: CupertinoColors.Dark.systemRed,
            brightness: .dark,
            child: child)
    }

    /// The set for `brightness`.
    public static func system(_ brightness: Brightness, child: (any Widget)? = nil) -> CupertinoTheme {
        var theme = brightness == .dark ? CupertinoTheme.dark() : CupertinoTheme()
        theme.child = child
        return theme
    }

    /// Rebuilds the widgets that read the theme when any value changes.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        guard let old = oldWidget as? CupertinoTheme else { return true }
        return old.primary != primary || old.background != background || old.label != label || old.body != body
            || old.switchOnTrack != switchOnTrack || old.switchOffTrack != switchOffTrack
            || old.alertBackground != alertBackground || old.separator != separator
            || old.destructive != destructive || old.brightness != brightness
    }
}

@MainActor
extension BuildContext {
    /// The nearest `CupertinoTheme`. With none above, the light or dark set that matches the system appearance. Registers
    /// the caller as a dependent.
    public var cupertinoTheme: CupertinoTheme {
        if let theme = dependOnInheritedWidget(of: CupertinoTheme.self) {
            return theme
        }
        return CupertinoTheme.system(mediaQuery?.platformBrightness ?? .light)
    }
}
