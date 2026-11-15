import AdigaFoundation

/// Min/max width and height a render object may take (Flutter's BoxConstraints).
///
/// Constraints go down the tree and sizes come up. A box with `isTight` constraints has no choice of size.
/// An unbounded maximum is `Double.infinity`.
///
/// CONTRACT: the initializers and fields are stable; members may be added.
public struct BoxConstraints: Hashable, Sendable {
    /// Smallest allowed width.
    public var minWidth: Double
    /// Largest allowed width (`.infinity` when unbounded).
    public var maxWidth: Double
    /// Smallest allowed height.
    public var minHeight: Double
    /// Largest allowed height (`.infinity` when unbounded).
    public var maxHeight: Double

    /// Creates constraints. The defaults are unbounded above and zero below.
    public init(
        minWidth: Double = 0, maxWidth: Double = .infinity, minHeight: Double = 0, maxHeight: Double = .infinity
    ) {
        self.minWidth = minWidth
        self.maxWidth = maxWidth
        self.minHeight = minHeight
        self.maxHeight = maxHeight
    }

    /// Constraints that allow exactly one size.
    public static func tight(_ size: Size) -> BoxConstraints {
        BoxConstraints(minWidth: size.width, maxWidth: size.width, minHeight: size.height, maxHeight: size.height)
    }

    /// Constraints that allow exactly `width` by `height`.
    public static func tightFor(width: Double, height: Double) -> BoxConstraints {
        BoxConstraints(minWidth: width, maxWidth: width, minHeight: height, maxHeight: height)
    }

    /// Constraints from zero up to `size`.
    public static func loose(_ size: Size) -> BoxConstraints {
        BoxConstraints(minWidth: 0, maxWidth: size.width, minHeight: 0, maxHeight: size.height)
    }

    /// True when the width has only one allowed value.
    public var hasTightWidth: Bool { minWidth == maxWidth }

    /// True when the height has only one allowed value.
    public var hasTightHeight: Bool { minHeight == maxHeight }

    /// True when both dimensions have only one allowed value.
    public var isTight: Bool { hasTightWidth && hasTightHeight }

    /// True when `maxWidth` is finite.
    public var hasBoundedWidth: Bool { maxWidth.isFinite }

    /// True when `maxHeight` is finite.
    public var hasBoundedHeight: Bool { maxHeight.isFinite }

    /// The smallest size these constraints allow.
    public var smallest: Size { Size(width: minWidth, height: minHeight) }

    /// The largest size these constraints allow. Infinite when unbounded.
    public var biggest: Size { Size(width: maxWidth, height: maxHeight) }

    /// Clamps `size` into these constraints.
    public func constrain(_ size: Size) -> Size {
        Size(
            width: Swift.min(Swift.max(size.width, minWidth), maxWidth),
            height: Swift.min(Swift.max(size.height, minHeight), maxHeight)
        )
    }

    /// The same constraints with the minimum dropped to zero.
    public var loosened: BoxConstraints {
        BoxConstraints(minWidth: 0, maxWidth: maxWidth, minHeight: 0, maxHeight: maxHeight)
    }

    /// Shrinks the bounds by `insets`. Minimums and finite maximums are clamped at zero.
    public func deflate(_ insets: EdgeInsets) -> BoxConstraints {
        let horizontal = insets.horizontal
        let vertical = insets.vertical
        return BoxConstraints(
            minWidth: Swift.max(0, minWidth - horizontal),
            maxWidth: Swift.max(0, maxWidth - horizontal),
            minHeight: Swift.max(0, minHeight - vertical),
            maxHeight: Swift.max(0, maxHeight - vertical)
        )
    }

    /// These constraints with each bound clamped into `other`. Used to apply extra constraints to a parent's.
    public func enforce(_ other: BoxConstraints) -> BoxConstraints {
        BoxConstraints(
            minWidth: Swift.min(Swift.max(minWidth, other.minWidth), other.maxWidth),
            maxWidth: Swift.min(Swift.max(maxWidth, other.minWidth), other.maxWidth),
            minHeight: Swift.min(Swift.max(minHeight, other.minHeight), other.maxHeight),
            maxHeight: Swift.min(Swift.max(maxHeight, other.minHeight), other.maxHeight)
        )
    }
}
