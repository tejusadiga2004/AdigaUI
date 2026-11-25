/// How a scroll view responds to a requested offset (Flutter's ScrollPhysics, clamping only).
///
/// v1 has no fling, spring or overscroll: an offset is clamped to `0...maxScrollExtent`. Animation physics come with
/// the animation layer.
public struct ScrollPhysics: Hashable, Sendable {
    /// Creates clamping physics.
    public init() {}

    /// Returns `offset` limited to the scrollable range, `0...maxScrollExtent`. A negative maximum counts as zero.
    public func clamp(_ offset: Double, maxScrollExtent: Double) -> Double {
        Swift.min(Swift.max(offset, 0), Swift.max(maxScrollExtent, 0))
    }
}
