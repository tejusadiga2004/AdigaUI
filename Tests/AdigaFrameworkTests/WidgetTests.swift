import Testing

@testable import AdigaFramework

/// Render object used by the widget tests. Records a tag so updates are observable.
/// It is a `RenderBox` because the tests mount it under proxy boxes, which accept only boxes.
@MainActor
final class TestRenderObject: RenderBox {
    var tag: Int

    init(tag: Int) {
        self.tag = tag
        super.init()
    }
}

/// Leaf render-object widget that carries a tag and a key.
struct LeafWidget: LeafRenderObjectWidget {
    var key: Key? = nil
    var tag: Int

    func createRenderObject(context: any BuildContext) -> RenderObject {
        TestRenderObject(tag: tag)
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? TestRenderObject)?.tag = tag
    }
}

/// Single-child render-object widget.
struct BoxWidget: SingleChildRenderObjectWidget {
    var key: Key? = nil
    var child: (any Widget)? = nil

    func createRenderObject(context: any BuildContext) -> RenderObject {
        TestRenderObject(tag: -1)
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// Multi-child render-object widget.
struct RowWidget: MultiChildRenderObjectWidget {
    var key: Key? = nil
    var children: [any Widget] = []

    func createRenderObject(context: any BuildContext) -> RenderObject {
        TestRenderObject(tag: -2)
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// Counts how many times a component has been built.
@MainActor
final class BuildCounter {
    var count = 0
}

/// Component widget that builds `inner` and records each build.
struct CountingWidget: ComponentWidget {
    var key: Key? = nil
    var counter = BuildCounter()
    var inner: any Widget

    func build(context: any BuildContext) -> any Widget {
        counter.count += 1
        return inner
    }
}

/// Creates and mounts a root element for `widget`.
@MainActor
func mountRoot(_ widget: any Widget) -> Element {
    let element = widget.createElement()
    element.mount(parent: nil, slot: nil)
    return element
}

/// The test render object owned by a render-object element, if any.
@MainActor
func testRenderObject(of element: Element?) -> TestRenderObject? {
    (element as? RenderObjectElement)?.renderObject as? TestRenderObject
}

@MainActor
@Suite struct WidgetTests {
    @Test func keysCompareByValueAndUniqueness() {
        #expect(Key.value(1) == Key.value(1))
        #expect(Key.value(1) != Key.value(2))
        #expect(Key.value(1) != Key.value("1"))
        #expect(Key.unique() != Key.unique())
    }

    @Test func canUpdateNeedsSameTypeAndKey() {
        #expect(canUpdate(LeafWidget(tag: 1), LeafWidget(tag: 2)))
        #expect(!canUpdate(LeafWidget(key: .value(1), tag: 1), LeafWidget(key: .value(2), tag: 1)))
        #expect(!canUpdate(LeafWidget(key: .value(1), tag: 1), LeafWidget(tag: 1)))
        #expect(!canUpdate(LeafWidget(tag: 1), BoxWidget()))
    }

    @Test func createElementMatchesWidgetShape() {
        #expect(LeafWidget(tag: 1).createElement() is LeafRenderObjectElement)
        #expect(BoxWidget().createElement() is SingleChildRenderObjectElement)
        #expect(RowWidget().createElement() is MultiChildRenderObjectElement)
        #expect(CountingWidget(inner: LeafWidget(tag: 1)).createElement() is ComponentElement)
    }
}
