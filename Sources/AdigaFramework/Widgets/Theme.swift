import AdigaFoundation

/// Inherited colors for a subtree. Read with `context.theme` (Flutter's Theme, M1 subset).
/// Not yet: text styles and the full theme data.
public struct Theme: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The accent color.
    public var accent: Color
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a theme.
    public init(key: Key? = nil, accent: Color, child: (any Widget)? = nil) {
        self.key = key
        self.accent = accent
        self.child = child
    }

    /// Rebuilds dependents when the accent changes.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        (oldWidget as? Theme)?.accent != accent
    }
}

/// Facts about the window and display, for a subtree (Flutter's MediaQueryData, M1 subset).
public struct MediaQueryData: Hashable, Sendable {
    /// Size of the window in logical points.
    public var size: Size
    /// Device pixels per logical point.
    public var devicePixelRatio: Double
    /// Whether the system uses a dark appearance.
    public var isDarkMode: Bool

    /// Creates media data.
    public init(size: Size, devicePixelRatio: Double, isDarkMode: Bool) {
        self.size = size
        self.devicePixelRatio = devicePixelRatio
        self.isDarkMode = isDarkMode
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
