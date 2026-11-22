import AdigaFoundation

/// Result builder for lists of widgets (E4-S5). Supports blocks, `if`, `if`/`else`, `if let`, and `for` loops.
///
/// ```swift
/// Column {
///     ColoredBox(color: .black)
///     if showHint { SizedBox(height: 8) }
///     for row in rows { row }
/// }
/// ```
@MainActor
@resultBuilder
public enum WidgetBuilder {
    /// A single widget is one component.
    public static func buildExpression(_ widget: any Widget) -> [any Widget] {
        [widget]
    }

    /// Concatenates the components of a block in order.
    public static func buildBlock(_ components: [any Widget]...) -> [any Widget] {
        components.flatMap { $0 }
    }

    /// An `if` without `else` contributes nothing when it is false.
    public static func buildOptional(_ component: [any Widget]?) -> [any Widget] {
        component ?? []
    }

    /// The `if` branch of an `if`/`else`.
    public static func buildEither(first component: [any Widget]) -> [any Widget] {
        component
    }

    /// The `else` branch of an `if`/`else`.
    public static func buildEither(second component: [any Widget]) -> [any Widget] {
        component
    }

    /// The results of a `for` loop, in order.
    public static func buildArray(_ components: [[any Widget]]) -> [any Widget] {
        components.flatMap { $0 }
    }
}

extension Widget {
    /// Pads this widget on each side by `insets`.
    public func padding(_ insets: EdgeInsets) -> any Widget {
        Padding(padding: insets, child: self)
    }

    /// Gives this widget a fixed width, height, or both. A `nil` side keeps the child's size.
    public func sized(width: Double? = nil, height: Double? = nil) -> any Widget {
        SizedBox(width: width, height: height, child: self)
    }
}
