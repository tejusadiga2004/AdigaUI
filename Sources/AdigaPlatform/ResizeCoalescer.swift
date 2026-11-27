/// A surface size in device pixels with its backing scale.
public struct SurfaceSize: Equatable, Sendable {
    public var width: Int
    public var height: Int
    public var scale: Double

    public init(width: Int, height: Int, scale: Double) {
        self.width = width
        self.height = height
        self.scale = scale
    }
}

/// Keeps only the latest size until the embedder delivers it, so a burst of size changes becomes one resize event.
///
/// The macOS view and the Windows window use this during a live resize: sizes are submitted as the window is dragged
/// and taken once per display refresh, and at the end of the drag. Pure value type, so it is testable without a window.
public struct ResizeCoalescer: Sendable {
    private var pending: SurfaceSize?

    public init() {}

    /// True when a size is waiting to be taken.
    public var hasPending: Bool { pending != nil }

    /// Records `size` as the latest. It replaces any size not yet taken.
    public mutating func submit(_ size: SurfaceSize) {
        pending = size
    }

    /// Returns the latest size and clears it, or `nil` when nothing is pending.
    public mutating func take() -> SurfaceSize? {
        let value = pending
        pending = nil
        return value
    }
}
