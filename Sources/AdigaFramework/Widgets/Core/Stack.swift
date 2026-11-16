import AdigaFoundation

/// Lays its children over one another (Flutter's Stack, M1 subset). See `RenderStack`.
public struct Stack: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The children, in paint order. `Positioned` children are placed; others sit at the top left.
    public var children: [any Widget]

    /// Creates a stack.
    public init(key: Key? = nil, children: [any Widget] = []) {
        self.key = key
        self.children = children
    }

    /// Creates a stack whose children come from a result-builder block.
    public init(key: Key? = nil, @WidgetBuilder content: () -> [any Widget]) {
        self.key = key
        self.children = content()
    }

    /// Creates a `RenderStack`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderStack()
    }

    /// Nothing to update: a stack has no configuration of its own.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// Places its child in a `Stack` at the given edges or size (Flutter's Positioned). Parent data only.
public struct Positioned: ParentDataWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Distance from the left edge, or nil.
    public var left: Double?
    /// Distance from the top edge, or nil.
    public var top: Double?
    /// Distance from the right edge, or nil.
    public var right: Double?
    /// Distance from the bottom edge, or nil.
    public var bottom: Double?
    /// Fixed width, or nil.
    public var width: Double?
    /// Fixed height, or nil.
    public var height: Double?
    /// The positioned child.
    public var child: (any Widget)?

    /// Creates a positioned child. Give any of the edges or the size.
    public init(
        key: Key? = nil,
        left: Double? = nil,
        top: Double? = nil,
        right: Double? = nil,
        bottom: Double? = nil,
        width: Double? = nil,
        height: Double? = nil,
        child: any Widget
    ) {
        self.key = key
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
        self.width = width
        self.height = height
        self.child = child
    }

    /// Writes the position onto the child's `StackParentData` and asks the stack to lay out again.
    public func applyParentData(_ renderObject: RenderObject) {
        guard let data = renderObject.parentData as? StackParentData else { return }
        data.left = left
        data.top = top
        data.right = right
        data.bottom = bottom
        data.width = width
        data.height = height
        renderObject.parent?.markNeedsLayout()
    }

    public func hasSameParentData(as other: any ParentDataWidget) -> Bool {
        guard let other = other as? Positioned else { return false }
        return other.left == left && other.top == top && other.right == right && other.bottom == bottom
            && other.width == width && other.height == height
    }
}
