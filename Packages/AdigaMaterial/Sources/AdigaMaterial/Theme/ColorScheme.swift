import Adiga

/// The Material 3 colour roles (E20-S1-T2). Each role has a colour for content placed on it (the `on` roles).
///
/// `light` and `dark` are the Material 3 baseline scheme. Check the values against the current Material 3 specification
/// before a public release; they are copied from the baseline palette, not generated from a seed colour.
public struct ColorScheme: Hashable, Sendable {
    public var primary: Color
    public var onPrimary: Color
    public var primaryContainer: Color
    public var onPrimaryContainer: Color
    public var secondary: Color
    public var onSecondary: Color
    public var secondaryContainer: Color
    public var onSecondaryContainer: Color
    public var tertiary: Color
    public var onTertiary: Color
    public var surface: Color
    public var onSurface: Color
    public var surfaceVariant: Color
    public var onSurfaceVariant: Color
    public var outline: Color
    public var outlineVariant: Color
    public var error: Color
    public var onError: Color
    public var errorContainer: Color
    public var onErrorContainer: Color

    public init(
        primary: Color, onPrimary: Color, primaryContainer: Color, onPrimaryContainer: Color,
        secondary: Color, onSecondary: Color, secondaryContainer: Color, onSecondaryContainer: Color,
        tertiary: Color, onTertiary: Color,
        surface: Color, onSurface: Color, surfaceVariant: Color, onSurfaceVariant: Color,
        outline: Color, outlineVariant: Color,
        error: Color, onError: Color, errorContainer: Color, onErrorContainer: Color
    ) {
        self.primary = primary
        self.onPrimary = onPrimary
        self.primaryContainer = primaryContainer
        self.onPrimaryContainer = onPrimaryContainer
        self.secondary = secondary
        self.onSecondary = onSecondary
        self.secondaryContainer = secondaryContainer
        self.onSecondaryContainer = onSecondaryContainer
        self.tertiary = tertiary
        self.onTertiary = onTertiary
        self.surface = surface
        self.onSurface = onSurface
        self.surfaceVariant = surfaceVariant
        self.onSurfaceVariant = onSurfaceVariant
        self.outline = outline
        self.outlineVariant = outlineVariant
        self.error = error
        self.onError = onError
        self.errorContainer = errorContainer
        self.onErrorContainer = onErrorContainer
    }

    /// The Material 3 baseline light scheme.
    public static let light = ColorScheme(
        primary: Color(value: 0xFF67_50A4), onPrimary: Color(value: 0xFFFF_FFFF),
        primaryContainer: Color(value: 0xFFEA_DDFF), onPrimaryContainer: Color(value: 0xFF21_005D),
        secondary: Color(value: 0xFF62_5B71), onSecondary: Color(value: 0xFFFF_FFFF),
        secondaryContainer: Color(value: 0xFFE8_DEF8), onSecondaryContainer: Color(value: 0xFF1D_192B),
        tertiary: Color(value: 0xFF7D_5260), onTertiary: Color(value: 0xFFFF_FFFF),
        surface: Color(value: 0xFFFF_FBFE), onSurface: Color(value: 0xFF1C_1B1F),
        surfaceVariant: Color(value: 0xFFE7_E0EC), onSurfaceVariant: Color(value: 0xFF49_454F),
        outline: Color(value: 0xFF79_747E), outlineVariant: Color(value: 0xFFCA_C4D0),
        error: Color(value: 0xFFB3_261E), onError: Color(value: 0xFFFF_FFFF),
        errorContainer: Color(value: 0xFFF9_DEDC), onErrorContainer: Color(value: 0xFF41_0E0B)
    )

    /// The Material 3 baseline dark scheme.
    public static let dark = ColorScheme(
        primary: Color(value: 0xFFD0_BCFF), onPrimary: Color(value: 0xFF38_1E72),
        primaryContainer: Color(value: 0xFF4F_378B), onPrimaryContainer: Color(value: 0xFFEA_DDFF),
        secondary: Color(value: 0xFFCC_C2DC), onSecondary: Color(value: 0xFF33_2D41),
        secondaryContainer: Color(value: 0xFF4A_4458), onSecondaryContainer: Color(value: 0xFFE8_DEF8),
        tertiary: Color(value: 0xFFEF_B8C8), onTertiary: Color(value: 0xFF49_2532),
        surface: Color(value: 0xFF1C_1B1F), onSurface: Color(value: 0xFFE6_E1E5),
        surfaceVariant: Color(value: 0xFF49_454F), onSurfaceVariant: Color(value: 0xFFCA_C4D0),
        outline: Color(value: 0xFF93_8F99), outlineVariant: Color(value: 0xFF49_454F),
        error: Color(value: 0xFFF2_B8B5), onError: Color(value: 0xFF60_1410),
        errorContainer: Color(value: 0xFF8C_1D18), onErrorContainer: Color(value: 0xFFF9_DEDC)
    )

    /// The light or dark baseline scheme.
    public static func baseline(isDark: Bool) -> ColorScheme {
        isDark ? .dark : .light
    }

    /// The baseline scheme with a blue primary: blue primary and container roles, and the other roles unchanged.
    public static func blue(isDark: Bool = false) -> ColorScheme {
        var scheme = baseline(isDark: isDark)
        if isDark {
            scheme.primary = Color(value: 0xFF90_CAF9)
            scheme.onPrimary = Color(value: 0xFF0D_47A1)
            scheme.primaryContainer = Color(value: 0xFF1565C0)
            scheme.onPrimaryContainer = Color(value: 0xFFE3_F2FD)
        } else {
            scheme.primary = Color(value: 0xFF15_65C0)
            scheme.onPrimary = Color(value: 0xFFFF_FFFF)
            scheme.primaryContainer = Color(value: 0xFFD6_E7FF)
            scheme.onPrimaryContainer = Color(value: 0xFF00_2A5C)
        }
        return scheme
    }
}
