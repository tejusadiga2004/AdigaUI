import AdigaFoundation

/// Where an embedder should put one native layer (a `CALayer`, a DirectComposition visual, a Wayland subsurface) that
/// sits beneath the framework's own layer. A `NativeWidget` produces one each frame.
public struct NativeLayerDescriptor: Hashable, Sendable {
    /// The widget's id. The embedder keys the native layer it was given for this id by it.
    public var id: String
    /// Position and size in logical points, origin at the top left of the window.
    public var rect: Rect
    /// The part of the window the layer may show, in the same coordinates, or nil for no limit. It comes from the clip
    /// boxes above the widget (`clipped()` and friends). A transform above the widget turns `rect` and `clip` into their
    /// bounding boxes, so a rotated widget's layer is not rotated.
    public var clip: Rect?

    public init(id: String, rect: Rect, clip: Rect? = nil) {
        self.id = id
        self.rect = rect
        self.clip = clip
    }

    /// `rect` limited by `clip`, or nil when nothing of the layer is visible.
    public var visibleRect: Rect? {
        guard let clip else { return rect }
        let left = Swift.max(rect.left, clip.left)
        let top = Swift.max(rect.top, clip.top)
        let right = Swift.min(rect.right, clip.right)
        let bottom = Swift.min(rect.bottom, clip.bottom)
        guard right > left, bottom > top else { return nil }
        return Rect(left: left, top: top, right: right, bottom: bottom)
    }
}
