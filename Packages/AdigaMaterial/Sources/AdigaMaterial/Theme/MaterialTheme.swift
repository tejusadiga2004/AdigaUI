import Adiga

/// Provides the Material colour scheme and type scale to a subtree (E20-S1-T2). Put one above the app, and the
/// Material widgets below it pick up their colours and text styles from it. Read it with `context.materialColors` and
/// `context.materialTypography`. With no `MaterialTheme` above, both fall back to the light baseline.
public struct MaterialTheme: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The colour roles.
    public var colorScheme: ColorScheme
    /// The type scale.
    public var typography: Typography
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a Material theme. The light baseline and the standard type scale are the defaults.
    public init(
        key: Key? = nil,
        colorScheme: ColorScheme = .light,
        typography: Typography = .standard,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.colorScheme = colorScheme
        self.typography = typography
        self.child = child
    }

    /// Rebuilds the widgets that read the theme when the scheme or the type scale changes.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        guard let old = oldWidget as? MaterialTheme else { return true }
        return old.colorScheme != colorScheme || old.typography != typography
    }
}

@MainActor
extension BuildContext {
    /// The colour scheme of the nearest `MaterialTheme`, or the light baseline. Registers the caller as a dependent.
    public var materialColors: ColorScheme {
        dependOnInheritedWidget(of: MaterialTheme.self)?.colorScheme ?? .light
    }

    /// The type scale of the nearest `MaterialTheme`, or the standard scale. Registers the caller as a dependent.
    public var materialTypography: Typography {
        dependOnInheritedWidget(of: MaterialTheme.self)?.typography ?? .standard
    }
}
