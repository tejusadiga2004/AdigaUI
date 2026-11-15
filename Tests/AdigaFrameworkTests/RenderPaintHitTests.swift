import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// Repaint boundary that counts its paints.
final class RenderTestBoundary: RenderProxyBox {
    var paintCount = 0

    override var isRepaintBoundary: Bool { true }

    override func paint(into canvas: inout Canvas, offset: Offset) {
        paintCount += 1
        super.paint(into: &canvas, offset: offset)
    }
}

/// Stacks renderChildren at the same origin. Later children are painted on top and hit first.
final class RenderTestOverlap: RenderBox {
    override func performLayout(constraints: BoxConstraints) -> Size {
        var largest = Size.zero
        for case let child as RenderBox in renderChildren {
            child.layout(constraints.loosened, parentUsesSize: true)
            setBoxOffset(.zero, for: child)
            largest = Size(
                width: Swift.max(largest.width, child.size.width), height: Swift.max(largest.height, child.size.height))
        }
        return constraints.constrain(largest)
    }

    override func paint(into canvas: inout Canvas, offset: Offset) {
        for child in renderChildren {
            child.paintNode(into: &canvas, offset: offset + boxOffset(of: child))
        }
    }

    override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        for child in renderChildren.reversed() {
            if child.hitTest(&result, position: position - boxOffset(of: child)) {
                return true
            }
        }
        return false
    }
}

@Suite struct RenderPaintHitTests {
    @Test func paintProducesTranslatedDrawCommands() {
        let red = Color(value: 0xFFFF0000)
        let leaf = RenderColoredBox(color: red)
        let constrained = RenderConstrainedBox(additionalConstraints: .tightFor(width: 20, height: 10), child: leaf)
        let root = RenderPadding(padding: EdgeInsets(top: 4, left: 3, bottom: 0, right: 0), child: constrained)
        let owner = PipelineOwner()
        owner.setRootNode(root)
        owner.setRootConstraints(BoxConstraints(maxWidth: 200, maxHeight: 200))

        let picture = owner.drawFrame()
        #expect(picture?.commands.contains(.drawRect(Rect.fromLTWH(3, 4, 20, 10), Paint(color: red))) == true)
        #expect(root.size == Size(width: 23, height: 14))
    }

    @Test func repaintBoundaryReusesCachedPicture() {
        let leaf = RenderTestBox(width: 10, height: 10, color: .black)
        let boundary = RenderTestBoundary()
        boundary.child = leaf
        let root = RenderPadding(padding: .zero, child: boundary)
        let owner = PipelineOwner()
        owner.setRootNode(root)
        owner.setRootConstraints(BoxConstraints(maxWidth: 100, maxHeight: 100))

        _ = owner.drawFrame()
        #expect(boundary.paintCount == 1)
        _ = owner.drawFrame()
        #expect(boundary.paintCount == 1)

        leaf.markNeedsPaint()
        let picture = owner.drawFrame()
        #expect(boundary.paintCount == 2)
        #expect(picture?.commands.contains(.drawRect(Rect.fromLTWH(0, 0, 10, 10), Paint(color: .black))) == true)
    }

    @Test func hitTestReturnsTopmostChild() {
        let lower = RenderTestBox(width: 50, height: 50, color: Color(value: 0xFFFF0000))
        let upper = RenderTestBox(width: 50, height: 50, color: Color(value: 0xFF0000FF))
        let stack = RenderTestOverlap()
        stack.insertChild(lower, at: 0)
        stack.insertChild(upper, at: 1)
        let owner = PipelineOwner()
        owner.setRootNode(stack)
        owner.setRootConstraints(BoxConstraints(maxWidth: 200, maxHeight: 200))
        owner.flushLayout()

        var result = HitTestResult()
        #expect(stack.hitTest(&result, position: Offset(dx: 10, dy: 10)))
        #expect(result.topmost === upper)
        #expect(result.path.count == 2)
        #expect(result.path[1].target === stack)
        #expect(stack.hitTest(Offset(dx: 60, dy: 60)) == false)
    }

    @Test func insertMoveAndRemoveKeepChildListInSync() {
        let first = RenderTestBox(width: 50, height: 50)
        let second = RenderTestBox(width: 50, height: 50)
        let stack = RenderTestOverlap()
        stack.insertChild(first, at: 0)
        stack.insertChild(second, at: 1)
        #expect(stack.renderChildren.count == 2)

        // Moving the topmost child to the bottom changes which child is hit first.
        stack.moveChild(second, to: 0)
        #expect(
            stack.renderChildren.map { ObjectIdentifier($0) } == [ObjectIdentifier(second), ObjectIdentifier(first)])

        // A duplicate insert of an existing child is a move, not a second entry.
        stack.insertChild(first, at: 0)
        #expect(stack.renderChildren.count == 2)
        #expect(stack.renderChildren.first === first)

        let owner = PipelineOwner()
        owner.setRootNode(stack)
        owner.setRootConstraints(BoxConstraints(maxWidth: 200, maxHeight: 200))
        owner.flushLayout()
        #expect(stack.hitTest(Offset(dx: 10, dy: 10)))

        stack.removeChild(first)
        stack.removeChild(second)
        #expect(first.parent == nil)
        #expect(stack.renderChildren.isEmpty)
        #expect(stack.hitTest(Offset(dx: 10, dy: 10)) == false)
        _ = owner
    }
}
