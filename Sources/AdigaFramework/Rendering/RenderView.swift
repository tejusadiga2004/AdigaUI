import AdigaFoundation

/// The root of the render tree (Flutter's RenderView). It fills the viewport: it is laid out with tight
/// constraints equal to `viewportSize`, and it passes those constraints to its single child.
///
/// `AppRuntime` keeps `viewportSize` equal to the surface size in logical points and sets the same
/// constraints on the `PipelineOwner`. Changing `viewportSize` schedules layout of the view.
///
/// Not yet: device-pixel-ratio handling in the view (the runtime scales the picture instead), several
/// views, and hit-test transforms.
public final class RenderView: RenderProxyBox {
    /// The viewport in logical points. Layout uses tight constraints equal to this size.
    public var viewportSize: Size {
        didSet {
            if oldValue != viewportSize {
                markNeedsLayout()
            }
        }
    }

    /// Creates a view with an empty viewport and no child.
    public override init() {
        viewportSize = .zero
        super.init()
    }

    /// Lays out the child with tight constraints equal to `viewportSize`, whatever constraints the view receives.
    public override func performLayout(constraints: BoxConstraints) -> Size {
        super.performLayout(constraints: BoxConstraints.tight(viewportSize))
    }
}
