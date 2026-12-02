/// Element for a `ComponentWidget`. Holds the single child produced by `build(context:)` (Design §4.3, E4-S3-T1).
///
/// Stateful widgets keep their `@State` values and `ObservableModel` subscriptions here (E5-S2, E5-S3).
///
/// Not yet: `InheritedElement` and `ProxyElement` (E4-S3-T2, E4-S3-T3).
@MainActor
open class ComponentElement: Element {
    /// The element for the subtree built by the most recent build, or `nil` before the first build.
    public private(set) var child: Element?

    /// Persistent `@State` storage and model subscriptions for this element's widget.
    private let dynamicProperties = DynamicPropertyStore()

    /// The `@State` boxes of this element's widget, in declaration order, for saving state.
    var stateBoxes: [any DynamicBox] { dynamicProperties.boxes }

    public override func visitChildren(_ visitor: (Element) -> Void) {
        if let child {
            visitor(child)
        }
    }

    public override func performMount() {
        dynamicProperties.adopt(widget, owner: self)
        (widget as? any ComponentWidget)?.initState(context: self)
        performRebuild()
    }

    public override func performUpdate(oldWidget: any Widget) {
        dynamicProperties.adopt(widget, owner: self)
        performRebuild()
    }

    /// Calls `build(context:)` and reconciles the result with the current child.
    public override func performRebuild() {
        let built = buildWidget()
        child = updateChild(child, built, slot: slot)
        reapplyParentDataAbove()
    }

    /// Produces the widget for the child subtree. Subclasses may override this.
    open func buildWidget() -> any Widget {
        guard let component = widget as? any ComponentWidget else {
            preconditionFailure("ComponentElement requires a ComponentWidget")
        }
        return component.build(context: self)
    }

    public override func performSlotChanged() {
        child?.updateSlot(slot)
    }

    override func forgetChild(_ removed: Element) {
        if child === removed {
            child = nil
        }
    }

    public override func performUnmount() {
        (widget as? any ComponentWidget)?.dispose(context: self)
        dynamicProperties.release()
        child = nil
    }
}
