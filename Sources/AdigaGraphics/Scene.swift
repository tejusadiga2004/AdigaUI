import AdigaFoundation

/// A finished layer tree ready to be flattened and rendered.
public struct Scene: Sendable {
    public let root: Layer

    public init(root: Layer) {
        self.root = root
    }

    public func flatten() -> Picture {
        root.flatten()
    }
}

/// Builds a `Scene` with push/pop calls, mirroring Flutter's `SceneBuilder`.
/// Every `push*` must be matched by `pop()`; `build()` closes any left open.
public struct SceneBuilder: Sendable {
    private struct Frame: Sendable {
        let make: @Sendable ([Layer]) -> Layer
        var children: [Layer] = []
    }

    private var stack: [Frame] = [Frame(make: { .offset(.zero, $0) })]

    public init() {}

    public mutating func pushOffset(_ offset: Offset) {
        stack.append(Frame(make: { .offset(offset, $0) }))
    }

    public mutating func pushClipRect(_ rect: Rect) {
        stack.append(Frame(make: { .clip(rect, $0) }))
    }

    public mutating func pushClipRRect(_ rrect: RRect) {
        stack.append(Frame(make: { .clipRRect(rrect, $0) }))
    }

    public mutating func pushClipPath(_ path: Path) {
        stack.append(Frame(make: { .clipPath(path, $0) }))
    }

    public mutating func pushEffects(_ effects: LayerEffects) {
        stack.append(Frame(make: { .effects(effects, $0) }))
    }

    public mutating func pushTransform(_ matrix: Matrix4) {
        stack.append(Frame(make: { .transform(matrix, $0) }))
    }

    public mutating func pushOpacity(_ opacity: Double) {
        pushEffects(LayerEffects(opacity: opacity))
    }

    public mutating func addPicture(_ picture: Picture) {
        stack[stack.count - 1].children.append(.picture(picture))
    }

    /// Closes the innermost open layer. Ignored at the root.
    public mutating func pop() {
        guard stack.count > 1 else { return }
        let frame = stack.removeLast()
        stack[stack.count - 1].children.append(frame.make(frame.children))
    }

    public mutating func build() -> Scene {
        while stack.count > 1 { pop() }
        let root = stack[0]
        return Scene(root: root.make(root.children))
    }
}
