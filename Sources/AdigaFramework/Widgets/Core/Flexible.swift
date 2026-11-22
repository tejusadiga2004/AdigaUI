/// Gives its child a share of the flex container's free main-axis space (Flutter's Flexible). Parent data only.
/// `fit` `.loose` lets the child be smaller than its share; `.tight` makes it fill the share.
public struct Flexible: ParentDataWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Share of the free space, relative to other flexible children. Must be positive.
    public var flex: Int
    /// How the child uses its share.
    public var fit: FlexFit
    /// The child.
    public var child: (any Widget)?

    /// Creates a flexible child. Its default fit is `.loose`.
    public init(key: Key? = nil, flex: Int = 1, fit: FlexFit = .loose, child: any Widget) {
        precondition(flex > 0, "flex must be positive")
        self.key = key
        self.flex = flex
        self.fit = fit
        self.child = child
    }

    /// Sets the flex factor and fit on the child's `FlexParentData` in its `RenderFlex`.
    public func applyParentData(_ renderObject: RenderObject) {
        guard let box = renderObject as? RenderBox, let container = box.parent as? RenderFlex else { return }
        container.setFlex(flex, fit: fit, for: box)
    }

    public func hasSameParentData(as other: any ParentDataWidget) -> Bool {
        guard let other = other as? Flexible else { return false }
        return other.flex == flex && other.fit == fit
    }
}

/// A `Flexible` child that must fill its share of the free space (Flutter's Expanded).
public struct Expanded: ParentDataWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Share of the free space, relative to other flexible children. Must be positive.
    public var flex: Int
    /// The child.
    public var child: (any Widget)?

    /// Creates an expanded child with a flex factor of `flex`.
    public init(key: Key? = nil, flex: Int = 1, child: any Widget) {
        precondition(flex > 0, "flex must be positive")
        self.key = key
        self.flex = flex
        self.child = child
    }

    /// Sets the flex factor with `FlexFit.tight` on the child's `FlexParentData`.
    public func applyParentData(_ renderObject: RenderObject) {
        guard let box = renderObject as? RenderBox, let container = box.parent as? RenderFlex else { return }
        container.setFlex(flex, fit: .tight, for: box)
    }

    public func hasSameParentData(as other: any ParentDataWidget) -> Bool {
        guard let other = other as? Expanded else { return false }
        return other.flex == flex
    }
}

/// An empty flexible space that takes its share of the free main-axis space (Flutter's Spacer).
public struct Spacer: ParentDataWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Share of the free space, relative to other flexible children. Must be positive.
    public var flex: Int

    /// Creates a spacer with a flex factor of `flex`.
    public init(key: Key? = nil, flex: Int = 1) {
        precondition(flex > 0, "flex must be positive")
        self.key = key
        self.flex = flex
    }

    /// An empty child: the spacer has no visible content.
    public var child: (any Widget)? { SizedBox() }

    /// Gives the spacer's child a tight share of the free space.
    public func applyParentData(_ renderObject: RenderObject) {
        guard let box = renderObject as? RenderBox, let container = box.parent as? RenderFlex else { return }
        container.setFlex(flex, fit: .tight, for: box)
    }

    public func hasSameParentData(as other: any ParentDataWidget) -> Bool {
        guard let other = other as? Spacer else { return false }
        return other.flex == flex
    }
}
