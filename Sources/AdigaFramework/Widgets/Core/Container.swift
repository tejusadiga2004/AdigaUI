import AdigaFoundation

/// A convenience box that composes `Padding`, `ColoredBox` and `SizedBox` (Flutter's Container, M1 subset).
///
/// Wrapping order, outside in: size (`SizedBox`), then color (`ColoredBox`), then padding (`Padding`), then the
/// child. So the color fills the padded area, and the size bounds both. With no decoration the child is returned as is.
///
/// Not yet: `alignment`, `margin`, `decoration`, `transform`, and a child-less Container that expands to the
/// largest size allowed.
public struct Container: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Insets between the color and the child, or nil for none.
    public var padding: EdgeInsets?
    /// Fill color, or nil for none.
    public var color: Color?
    /// Width, or nil to leave it to the parent.
    public var width: Double?
    /// Height, or nil to leave it to the parent.
    public var height: Double?
    /// The child, or nil for an empty box.
    public var child: (any Widget)?

    /// Creates a container.
    public init(
        key: Key? = nil,
        padding: EdgeInsets? = nil,
        color: Color? = nil,
        width: Double? = nil,
        height: Double? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.padding = padding
        self.color = color
        self.width = width
        self.height = height
        self.child = child
    }

    /// Returns the composed subtree: `SizedBox` around `ColoredBox` around `Padding` around the child.
    public func build(context: any BuildContext) -> any Widget {
        var current: (any Widget)? = child
        if let padding {
            current = Padding(padding: padding, child: current)
        }
        if let color {
            current = ColoredBox(color: color, child: current)
        }
        if width != nil || height != nil {
            return SizedBox(width: width, height: height, child: current)
        }
        if let current {
            return current
        }
        return SizedBox()
    }
}
