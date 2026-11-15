import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// Fixed 10x10 render box that paints one rect in `color`.
final class TestPaintBox: RenderBox {
    let color: Color

    init(color: Color) {
        self.color = color
        super.init()
    }

    override func performLayout(constraints: BoxConstraints) -> Size {
        constraints.constrain(Size(width: 10, height: 10))
    }

    override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.drawRect(Rect.fromOriginSize(offset, size), Paint(color: color))
    }
}

/// Leaf widget that creates a `TestPaintBox`.
struct TestPaintLeaf: LeafRenderObjectWidget {
    var key: Key? = nil
    var color: Color

    func createRenderObject(context: any BuildContext) -> RenderObject {
        TestPaintBox(color: color)
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// Single-child widget that creates a `RenderColoredBox`.
struct TestColoredBoxWidget: SingleChildRenderObjectWidget {
    var key: Key? = nil
    var color: Color
    var child: (any Widget)? = nil

    func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderColoredBox(color: color)
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// Multi-child widget that creates a horizontal `RenderFlex`.
struct TestFlexWidget: MultiChildRenderObjectWidget {
    var key: Key? = nil
    var children: [any Widget] = []

    func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(direction: .horizontal)
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// Render object of a render-object element, if mounted.
@MainActor
private func renderOf(_ element: Element?) -> RenderObject? {
    (element as? RenderObjectElement)?.renderObject
}

/// Lays `root` out at up to 100x100 and returns the rects of every `drawRect` in its picture.
@MainActor
private func paintedRects(_ root: RenderObject) -> [Rect] {
    guard let box = root as? RenderBox else { return [] }
    box.layout(BoxConstraints(maxWidth: 100, maxHeight: 100), parentUsesSize: false)
    var canvas = Canvas()
    box.paint(into: &canvas, offset: .zero)
    let picture = canvas.finish()
    return picture.commands.compactMap { command in
        if case .drawRect(let rect, _) = command { return rect }
        return nil
    }
}

@MainActor
@Suite struct ElementRenderTreeTests {
    @Test func singleChildMountAttachesChildAndPaintsIt() throws {
        let root = mountRoot(
            TestColoredBoxWidget(color: .black, child: TestPaintLeaf(color: .white)))
        let box = try #require(renderOf(root) as? RenderProxyBox)
        let childObject = try #require(renderOf((root as? SingleChildRenderObjectElement)?.child))

        #expect(box.child === childObject)
        #expect(childObject.parent === box)

        let rects = paintedRects(box)
        #expect(rects.count == 2)
    }

    @Test func multiChildMountInsertsChildrenInOrderAndPaintsThem() throws {
        let root = mountRoot(
            TestFlexWidget(children: [
                TestPaintLeaf(color: .black),
                TestPaintLeaf(color: .white),
                TestPaintLeaf(color: .black),
            ]))
        let flex = try #require(renderOf(root) as? RenderFlex)
        let elements = try #require(root as? MultiChildRenderObjectElement).children

        #expect(flex.children.count == 3)
        for (index, element) in elements.enumerated() {
            #expect(flex.children[index] === renderOf(element))
            #expect(flex.children[index].parent === flex)
        }

        let rects = paintedRects(flex)
        #expect(rects.map(\.left) == [0, 10, 20])
    }

    @Test func keyedUpdateReordersAndRemovesRenderChildren() throws {
        let root = mountRoot(
            TestFlexWidget(children: [
                TestPaintLeaf(key: .value("a"), color: .black),
                TestPaintLeaf(key: .value("b"), color: .white),
                TestPaintLeaf(key: .value("c"), color: .black),
            ]))
        let flex = try #require(renderOf(root) as? RenderFlex)
        let before = try #require(root as? MultiChildRenderObjectElement).children
        let objectA = try #require(renderOf(before[0]))
        let objectB = try #require(renderOf(before[1]))
        let objectC = try #require(renderOf(before[2]))

        root.update(
            TestFlexWidget(children: [
                TestPaintLeaf(key: .value("c"), color: .black),
                TestPaintLeaf(key: .value("a"), color: .black),
            ]))

        #expect(flex.children.count == 2)
        #expect(flex.children[0] === objectC)
        #expect(flex.children[1] === objectA)
        #expect(objectB.parent == nil)
        #expect(objectA.parent === flex)
        #expect(paintedRects(flex).map(\.left) == [0, 10])
    }

    @Test func unmountDetachesRenderChildFromContainer() throws {
        let root = mountRoot(
            TestColoredBoxWidget(color: .black, child: TestPaintLeaf(color: .white)))
        let box = try #require(renderOf(root) as? RenderProxyBox)
        let childObject = try #require(box.child)

        root.unmount()

        #expect(box.child == nil)
        #expect(childObject.parent == nil)
    }
}
