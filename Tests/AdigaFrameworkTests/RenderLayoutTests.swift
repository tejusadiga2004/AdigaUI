import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// Leaf box with a fixed desired size. Counts layouts and paints a rect with its color.
final class RenderTestBox: RenderBox {
    let desired: Size
    let color: Color
    var layoutCount = 0

    init(width: Double, height: Double, color: Color = .black) {
        desired = Size(width: width, height: height)
        self.color = color
        super.init()
    }

    override func performLayout(constraints: BoxConstraints) -> Size {
        layoutCount += 1
        return desired
    }

    override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.drawRect(Rect.fromOriginSize(offset, size), Paint(color: color))
    }

    override func hitTestSelf(_ position: Offset) -> Bool {
        true
    }
}

/// Proxy box that counts its layouts.
final class RenderTestProxy: RenderProxyBox {
    var layoutCount = 0

    override func performLayout(constraints: BoxConstraints) -> Size {
        layoutCount += 1
        return super.performLayout(constraints: constraints)
    }
}

/// Sets up an owner with `root` under `constraints` and runs layout. Keep the returned owner alive: `RenderObject.owner`
/// is weak, so once the owner is released, later layout and paint requests on the tree are dropped silently.
func layoutRoot(_ root: RenderBox, _ constraints: BoxConstraints) -> PipelineOwner {
    let owner = PipelineOwner()
    owner.setRootNode(root)
    owner.setRootConstraints(constraints)
    owner.flushLayout()
    return owner
}

func renderNear(_ a: Double, _ b: Double) -> Bool {
    abs(a - b) < 1e-9
}

@Suite struct RenderLayoutTests {
    @Test func tightConstraintsForceSize() {
        let root = RenderTestBox(width: 500, height: 500)
        let owner = layoutRoot(root, .tight(Size(width: 100, height: 100)))
        #expect(root.size == Size(width: 100, height: 100))
        _ = owner
    }

    @Test func looseConstraintsAllowChildSize() {
        let root = RenderTestBox(width: 40, height: 30)
        let owner = layoutRoot(root, BoxConstraints(maxWidth: 300, maxHeight: 300))
        #expect(root.size == Size(width: 40, height: 30))
        let clamped = RenderTestBox(width: 40, height: 30)
        let owner2 = layoutRoot(clamped, BoxConstraints(maxWidth: 20, maxHeight: 300))
        #expect(clamped.size == Size(width: 20, height: 30))
        _ = (owner, owner2)
    }

    @Test func coloredBoxWithoutChildTakesSmallestSize() {
        let box = RenderColoredBox(color: .white)
        let owner = layoutRoot(box, .tight(Size(width: 100, height: 50)))
        #expect(box.size == Size(width: 100, height: 50))
        _ = owner
    }

    @Test func paddingAddsInsets() {
        let child = RenderTestBox(width: 10, height: 10)
        let padding = RenderPadding(padding: EdgeInsets(top: 1, left: 2, bottom: 3, right: 4), child: child)
        let owner = layoutRoot(padding, BoxConstraints(maxWidth: 100, maxHeight: 100))
        #expect(padding.size == Size(width: 16, height: 14))
        #expect(padding.boxOffset(of: child) == Offset(dx: 2, dy: 1))
        _ = owner
    }

    @Test func paddingUnderTightConstraintsGivesInsetsToChild() {
        let child = RenderTestBox(width: 10, height: 10)
        let padding = RenderPadding(padding: EdgeInsets(top: 1, left: 2, bottom: 3, right: 4), child: child)
        let owner = layoutRoot(padding, .tight(Size(width: 100, height: 100)))
        #expect(padding.size == Size(width: 100, height: 100))
        #expect(child.size == Size(width: 94, height: 96))
        _ = owner
    }

    @Test func flexDistributesRemainingSpace() {
        let fixed = RenderTestBox(width: 50, height: 20)
        let flexOne = RenderColoredBox(color: .white)
        let flexTwo = RenderColoredBox(color: .black)
        let row = RenderFlex(direction: .horizontal)
        row.setChildren([fixed, flexOne, flexTwo])
        row.setFlex(1, for: flexOne)
        row.setFlex(2, for: flexTwo)
        let owner = layoutRoot(row, BoxConstraints(maxWidth: 300, maxHeight: 50))

        #expect(row.size == Size(width: 300, height: 20))
        #expect(renderNear(flexOne.size.width, 250.0 / 3))
        #expect(renderNear(flexTwo.size.width, 500.0 / 3))
        #expect(row.boxOffset(of: fixed) == Offset(dx: 0, dy: 0))
        #expect(renderNear(row.boxOffset(of: flexOne).dx, 50))
        #expect(renderNear(row.boxOffset(of: flexTwo).dx, 50 + 250.0 / 3))
        _ = owner
    }

    @Test func columnTakesTheFullHeightByDefault() {
        let top = RenderTestBox(width: 40, height: 20)
        let bottom = RenderTestBox(width: 40, height: 30)
        let column = RenderFlex(direction: .vertical)
        column.setChildren([top, bottom])
        _ = layoutRoot(column, BoxConstraints(maxWidth: 100, maxHeight: 300))

        #expect(column.size == Size(width: 40, height: 300))
    }

    @Test func columnWithMinimumMainAxisSizeTakesOnlyItsContentHeight() {
        let top = RenderTestBox(width: 40, height: 20)
        let bottom = RenderTestBox(width: 40, height: 30)
        let column = RenderFlex(direction: .vertical, mainAxisSize: .min)
        column.setChildren([top, bottom])
        _ = layoutRoot(column, BoxConstraints(maxWidth: 100, maxHeight: 300))

        #expect(column.size == Size(width: 40, height: 50))
        #expect(column.boxOffset(of: bottom) == Offset(dx: 0, dy: 20))
    }

    @Test func markNeedsLayoutReRunsOnlyTheBoundarySubtree() {
        let leaf = RenderTestBox(width: 10, height: 10)
        let proxy = RenderTestProxy()
        proxy.child = leaf
        // Tight constraints make every node a relayout boundary.
        let root = RenderPadding(padding: .zero, child: proxy)
        let owner = layoutRoot(root, .tight(Size(width: 100, height: 100)))
        #expect(leaf.layoutCount == 1)
        #expect(proxy.layoutCount == 1)

        leaf.markNeedsLayout()
        owner.flushLayout()
        #expect(leaf.layoutCount == 2)
        #expect(proxy.layoutCount == 1)
    }

    @Test func markNeedsLayoutInLooseTreeReRunsAncestorsUpToRoot() {
        let leaf = RenderTestBox(width: 10, height: 10)
        let proxy = RenderTestProxy()
        proxy.child = leaf
        let root = RenderPadding(padding: .zero, child: proxy)
        let owner = layoutRoot(root, BoxConstraints(maxWidth: 100, maxHeight: 100))
        let proxyBefore = proxy.layoutCount

        leaf.markNeedsLayout()
        owner.flushLayout()
        #expect(proxy.layoutCount == proxyBefore + 1)
        #expect(leaf.layoutCount == 2)
    }

    @Test func flushWithNothingDirtyDoesNoWork() {
        let leaf = RenderTestBox(width: 10, height: 10)
        let owner = layoutRoot(leaf, BoxConstraints(maxWidth: 100, maxHeight: 100))
        owner.flushLayout()
        owner.flushLayout()
        #expect(leaf.layoutCount == 1)
    }
}
