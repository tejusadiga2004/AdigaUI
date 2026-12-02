import AdigaFoundation
import AdigaGraphics

/// The decoration of a `Container`: fill, rounded corners, border and shadow (Flutter's BoxDecoration, M1 subset).
/// Gradients, images and per-side borders are not supported.
public struct BoxDecoration: Hashable, Sendable {
    /// Fill color, or nil for none.
    public var color: Color?
    /// Corner radius in logical points.
    public var cornerRadius: Double
    /// Border width in logical points. Zero draws no border.
    public var borderWidth: Double
    /// Border color.
    public var borderColor: Color
    /// Drop shadow cast by the box's rectangle, or nil for none.
    public var shadow: Shadow?
    /// The radius of each corner, or nil to use `cornerRadius` on every corner.
    public var cornerRadii: CornerRadii?
    /// The four edges of the border, or nil to use `borderWidth` and `borderColor` as one stroke.
    public var sides: BorderSides?
    /// A gradient that replaces the fill color, or nil for a solid fill.
    public var gradient: LinearGradient?
    /// A radial gradient, used when `gradient` is nil.
    public var radialGradient: RadialGradient?
    /// A sweep gradient, used when `gradient` and `radialGradient` are nil.
    public var sweepGradient: SweepGradient?

    /// Creates a decoration.
    public init(
        color: Color? = nil,
        cornerRadius: Double = 0,
        borderWidth: Double = 0,
        borderColor: Color = .black,
        shadow: Shadow? = nil,
        cornerRadii: CornerRadii? = nil,
        sides: BorderSides? = nil,
        gradient: LinearGradient? = nil,
        radialGradient: RadialGradient? = nil,
        sweepGradient: SweepGradient? = nil
    ) {
        self.color = color
        self.cornerRadius = cornerRadius
        self.borderWidth = borderWidth
        self.borderColor = borderColor
        self.shadow = shadow
        self.cornerRadii = cornerRadii
        self.sides = sides
        self.gradient = gradient
        self.radialGradient = radialGradient
        self.sweepGradient = sweepGradient
    }

    /// The decoration as a `DecoratedBox` around `child`, painted under the child or, with `foreground`, over it.
    @MainActor
    func decorating(_ child: (any Widget)?, foreground: Bool = false) -> DecoratedBox {
        DecoratedBox(
            color: color, cornerRadius: cornerRadius, borderWidth: borderWidth, borderColor: borderColor,
            shadow: shadow, cornerRadii: cornerRadii, sides: sides, gradient: gradient,
            radialGradient: radialGradient, sweepGradient: sweepGradient, paintsForeground: foreground, child: child)
    }
}

/// A convenience box that composes `Align`, `Padding`, `DecoratedBox` (or `ColoredBox`), `ConstrainedBox`, `Padding` and
/// `Transform`, as Flutter's Container does.
///
/// Wrapping order, inside out: the child, then `alignment` (`Align`), then `padding`, then `decoration` or `color`, then
/// the size from `width`, `height` and `constraints`, then `margin` outside the box, then `transform` outside everything.
/// So the fill covers the padded area, the margin sits outside the fill, and the transform moves the whole box.
///
/// A child-less container with no bounded size expands to the largest size its parent allows, as Flutter's does. A
/// child-less container with a bounded size takes that size. With no child, size or fill, it is empty space.
public struct Container: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Where the child sits inside the box, or nil for no alignment.
    public var alignment: Alignment?
    /// Insets between the fill and the child, or nil for none.
    public var padding: EdgeInsets?
    /// Fill color, or nil for none. Use `decoration` for a border or rounded corners. Do not set both.
    public var color: Color?
    /// Fill, rounded corners, border and shadow, or nil for none. Do not set `decoration.color` together with `color`.
    public var decoration: BoxDecoration?
    /// A decoration painted over the child, or nil for none. Use it for an overlay such as a tint or a border on top.
    public var foregroundDecoration: BoxDecoration?
    /// Width, or nil to leave it to the parent.
    public var width: Double?
    /// Height, or nil to leave it to the parent.
    public var height: Double?
    /// Extra limits on the size. `width` and `height` override the matching limit.
    public var constraints: BoxConstraints?
    /// Space outside the box, which the fill does not cover, or nil for none.
    public var margin: EdgeInsets?
    /// A matrix applied to the whole box when it is painted, or nil for none. Layout is unchanged.
    public var transform: Matrix4?
    /// The point the transform turns or scales about, as an alignment in the box.
    public var transformAlignment: Alignment
    /// The child, or nil for an empty box.
    public var child: (any Widget)?

    /// Creates a container.
    public init(
        key: Key? = nil,
        alignment: Alignment? = nil,
        padding: EdgeInsets? = nil,
        color: Color? = nil,
        decoration: BoxDecoration? = nil,
        foregroundDecoration: BoxDecoration? = nil,
        width: Double? = nil,
        height: Double? = nil,
        constraints: BoxConstraints? = nil,
        margin: EdgeInsets? = nil,
        transform: Matrix4? = nil,
        transformAlignment: Alignment = .center,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.alignment = alignment
        self.padding = padding
        self.color = color
        self.decoration = decoration
        self.foregroundDecoration = foregroundDecoration
        self.width = width
        self.height = height
        self.constraints = constraints
        self.margin = margin
        self.transform = transform
        self.transformAlignment = transformAlignment
        self.child = child
    }

    /// Returns the composed subtree.
    public func build(context: any BuildContext) -> any Widget {
        precondition(color == nil || decoration?.color == nil, "Container takes color or decoration.color, not both")

        // The size limits: `constraints`, with `width` and `height` pinned inside them.
        var bounds = constraints
        if width != nil || height != nil {
            var pinned = constraints ?? BoxConstraints()
            if let width {
                let value = Swift.min(Swift.max(width, pinned.minWidth), pinned.maxWidth)
                pinned.minWidth = value
                pinned.maxWidth = value
            }
            if let height {
                let value = Swift.min(Swift.max(height, pinned.minHeight), pinned.maxHeight)
                pinned.minHeight = value
                pinned.maxHeight = value
            }
            bounds = pinned
        }

        var current: (any Widget)? = child
        let isBounded = bounds.map { $0.hasBoundedWidth && $0.hasBoundedHeight } ?? false
        if current == nil, !isBounded {
            // Expand to the largest size allowed. LimitedBox keeps an unbounded parent from giving an infinite size.
            current = LimitedBox(
                maxWidth: 0, maxHeight: 0,
                child: ConstrainedBox(constraints: BoxConstraints(minWidth: .infinity, minHeight: .infinity)))
        }
        if let alignment {
            current = Align(alignment: alignment, child: current)
        }
        if let padding {
            current = Padding(padding: padding, child: current)
        }
        if let decoration {
            current = decoration.decorating(current)
        } else if let color {
            current = ColoredBox(color: color, child: current)
        }
        if let foregroundDecoration {
            current = foregroundDecoration.decorating(current, foreground: true)
        }
        if let bounds {
            current = ConstrainedBox(constraints: bounds, child: current)
        }
        if let margin {
            current = Padding(padding: margin, child: current)
        }
        if let transform {
            current = Transform(matrix: transform, pivot: transformAlignment, child: current)
        }
        if let current {
            return current
        }
        return SizedBox()
    }
}
