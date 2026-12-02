import AdigaFoundation
import AdigaGraphics

/// Named text styles for a subtree (Flutter's TextTheme, reduced to five roles).
public struct TextTheme: Hashable, Sendable {
    /// The largest heading.
    public var headline: TextStyle
    /// A section title.
    public var title: TextStyle
    /// Running text. The default for text with no style of its own.
    public var body: TextStyle
    /// Text on buttons and controls.
    public var label: TextStyle
    /// Small supporting text.
    public var caption: TextStyle

    /// Creates a text theme. Each style defaults to the one in `TextTheme.standard(color:)`.
    public init(
        headline: TextStyle, title: TextStyle, body: TextStyle, label: TextStyle, caption: TextStyle
    ) {
        self.headline = headline
        self.title = title
        self.body = body
        self.label = label
        self.caption = caption
    }

    /// The standard sizes and weights (28, 20, 14, 14 medium, 12 points) in `color`.
    public static func standard(color: Color) -> TextTheme {
        TextTheme(
            headline: TextStyle(fontSize: 28, weight: .bold, color: color),
            title: TextStyle(fontSize: 20, weight: .semibold, color: color),
            body: TextStyle(fontSize: 14, color: color),
            label: TextStyle(fontSize: 14, weight: .medium, color: color),
            caption: TextStyle(fontSize: 12, color: color.withOpacity(0.6)))
    }
}

/// Inherited colors and text styles for a subtree. Read with `context.theme` (Flutter's Theme).
///
/// Only `accent` is required. The other colors and the text styles default to a light or dark set from `brightness`.
/// A widget that reads the theme rebuilds when any of these change.
public struct Theme: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The accent color.
    public var accent: Color
    /// Whether the colors are for a light or a dark appearance.
    public var brightness: Brightness
    /// The color behind the whole screen.
    public var background: Color
    /// The color of cards, sheets and other raised areas.
    public var surface: Color
    /// The color of text and icons on `background` and `surface`.
    public var onSurface: Color
    /// The color for errors.
    public var error: Color
    /// The color of dividers and outlines.
    public var divider: Color
    /// The named text styles.
    public var textTheme: TextTheme
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a theme. Colors and text styles left out come from `brightness`.
    public init(
        key: Key? = nil,
        accent: Color,
        brightness: Brightness = .light,
        background: Color? = nil,
        surface: Color? = nil,
        onSurface: Color? = nil,
        error: Color? = nil,
        divider: Color? = nil,
        textTheme: TextTheme? = nil,
        child: (any Widget)? = nil
    ) {
        let dark = brightness == .dark
        let text = onSurface ?? (dark ? Color(value: 0xFFFF_FFFF) : Color(value: 0xFF1C_1B1F))
        self.key = key
        self.accent = accent
        self.brightness = brightness
        self.background = background ?? (dark ? Color(value: 0xFF12_1212) : Color(value: 0xFFFA_FAFA))
        self.surface = surface ?? (dark ? Color(value: 0xFF1E_1E1E) : Color(value: 0xFFFF_FFFF))
        self.onSurface = text
        self.error = error ?? (dark ? Color(value: 0xFFCF_6679) : Color(value: 0xFFB0_0020))
        self.divider = divider ?? text.withOpacity(0.12)
        self.textTheme = textTheme ?? .standard(color: text)
        self.child = child
    }

    /// Rebuilds dependents when any theme value changes.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        guard let old = oldWidget as? Theme else { return true }
        return old.accent != accent || old.brightness != brightness || old.background != background
            || old.surface != surface || old.onSurface != onSurface || old.error != error
            || old.divider != divider || old.textTheme != textTheme
    }
}

/// Whether colors are for a light or a dark appearance.
public enum Brightness: Hashable, Sendable {
    case light
    case dark
}

/// Facts about the window and display, for a subtree (Flutter's MediaQueryData, M1 subset).
public struct MediaQueryData: Hashable, Sendable {
    /// Size of the window in logical points.
    public var size: Size
    /// Device pixels per logical point.
    public var devicePixelRatio: Double
    /// Whether the system uses a dark appearance.
    public var isDarkMode: Bool

    /// The space the system takes at each edge, such as a notch or a title bar, in logical points. Zero on hosts that
    /// do not report it.
    public var safeAreaInsets: EdgeInsets
    /// How much larger than normal the user wants text. 1 is normal. Hosts that do not report it use 1.
    public var textScaleFactor: Double

    /// The system appearance as a `Brightness`.
    public var platformBrightness: Brightness { isDarkMode ? .dark : .light }

    /// Creates media data. `safeAreaInsets` and `textScaleFactor` default to no insets and normal text.
    public init(
        size: Size, devicePixelRatio: Double, isDarkMode: Bool, safeAreaInsets: EdgeInsets = .zero,
        textScaleFactor: Double = 1
    ) {
        self.size = size
        self.devicePixelRatio = devicePixelRatio
        self.isDarkMode = isDarkMode
        self.safeAreaInsets = safeAreaInsets
        self.textScaleFactor = textScaleFactor
    }
}

/// Provides `MediaQueryData` to a subtree. `runApp` puts one above the app, with the size, scale and dark mode the
/// runtime knows. Place another where a subtree needs different data (Flutter's MediaQuery, M1 subset). Read with
/// `context.mediaQuery`.
public struct MediaQuery: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The data for the subtree.
    public var data: MediaQueryData
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a media query.
    public init(key: Key? = nil, data: MediaQueryData, child: (any Widget)? = nil) {
        self.key = key
        self.data = data
        self.child = child
    }

    /// Rebuilds dependents when the data changes.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        (oldWidget as? MediaQuery)?.data != data
    }
}

@MainActor
extension BuildContext {
    /// The nearest `Theme` above this context, registering it as a dependency.
    public var theme: Theme? {
        dependOnInheritedWidget(of: Theme.self)
    }

    /// The nearest `MediaQuery` above this context, registering it as a dependency.
    public var mediaQuery: MediaQueryData? {
        dependOnInheritedWidget(of: MediaQuery.self)?.data
    }
}
