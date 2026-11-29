import Adiga

/// The Material 3 type scale (E20-S1-T2). Sizes and weights follow the Material 3 scale; colour is not part of it, so
/// each style uses the colour of the role it sits on (the widget sets it).
///
/// Line height is not set: `TextStyle` has no line-height field yet, so text uses the platform's default leading.
public struct Typography: Hashable, Sendable {
    public var displayLarge: TextStyle
    public var displayMedium: TextStyle
    public var displaySmall: TextStyle
    public var headlineLarge: TextStyle
    public var headlineMedium: TextStyle
    public var headlineSmall: TextStyle
    public var titleLarge: TextStyle
    public var titleMedium: TextStyle
    public var titleSmall: TextStyle
    public var bodyLarge: TextStyle
    public var bodyMedium: TextStyle
    public var bodySmall: TextStyle
    public var labelLarge: TextStyle
    public var labelMedium: TextStyle
    public var labelSmall: TextStyle

    public init(
        displayLarge: TextStyle, displayMedium: TextStyle, displaySmall: TextStyle,
        headlineLarge: TextStyle, headlineMedium: TextStyle, headlineSmall: TextStyle,
        titleLarge: TextStyle, titleMedium: TextStyle, titleSmall: TextStyle,
        bodyLarge: TextStyle, bodyMedium: TextStyle, bodySmall: TextStyle,
        labelLarge: TextStyle, labelMedium: TextStyle, labelSmall: TextStyle
    ) {
        self.displayLarge = displayLarge
        self.displayMedium = displayMedium
        self.displaySmall = displaySmall
        self.headlineLarge = headlineLarge
        self.headlineMedium = headlineMedium
        self.headlineSmall = headlineSmall
        self.titleLarge = titleLarge
        self.titleMedium = titleMedium
        self.titleSmall = titleSmall
        self.bodyLarge = bodyLarge
        self.bodyMedium = bodyMedium
        self.bodySmall = bodySmall
        self.labelLarge = labelLarge
        self.labelMedium = labelMedium
        self.labelSmall = labelSmall
    }

    /// The Material 3 type scale on the system font. Text colour is black here; widgets override it.
    public static let standard = Typography(
        displayLarge: style(57, .normal), displayMedium: style(45, .normal), displaySmall: style(36, .normal),
        headlineLarge: style(32, .normal), headlineMedium: style(28, .normal), headlineSmall: style(24, .normal),
        titleLarge: style(22, .normal), titleMedium: style(16, .medium), titleSmall: style(14, .medium),
        bodyLarge: style(16, .normal), bodyMedium: style(14, .normal), bodySmall: style(12, .normal),
        labelLarge: style(14, .medium), labelMedium: style(12, .medium), labelSmall: style(11, .medium)
    )

    private static func style(_ size: Double, _ weight: FontWeight) -> TextStyle {
        TextStyle(fontSize: size, weight: weight, color: Color(value: 0xFF00_0000))
    }
}
