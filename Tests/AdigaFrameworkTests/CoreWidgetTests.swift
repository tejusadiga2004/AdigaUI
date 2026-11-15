import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// The render object a render-object element owns, if any.
@MainActor
func coreRenderObject(of element: Element?) -> RenderObject? {
    (element as? RenderObjectElement)?.renderObject
}

// Tests that lay out or paint a tree keep the returned `PipelineOwner` alive with `_ = owner` at the end.
// `RenderObject.owner` is weak, so a released owner silently drops later layout requests.

/// Runs a frame with `root` under `constraints` and returns the recorded picture.
@MainActor
func coreFrame(_ root: RenderBox, _ constraints: BoxConstraints) -> (PipelineOwner, Picture?) {
    let owner = PipelineOwner()
    owner.setRootNode(root)
    owner.setRootConstraints(constraints)
    let picture = owner.drawFrame()
    return (owner, picture)
}

@MainActor
@Suite struct CoreWidgetTests {
    // MARK: Padding

    @Test func paddingWidgetCreatesAndUpdatesRenderPadding() throws {
        let root = mountRoot(Padding(padding: .all(3), child: LeafWidget(tag: 1)))
        let padding = try #require(coreRenderObject(of: root) as? RenderPadding)
        #expect(padding.padding == .all(3))

        root.update(Padding(padding: EdgeInsets(top: 1, left: 2, bottom: 3, right: 4), child: LeafWidget(tag: 1)))
        #expect(padding.padding == EdgeInsets(top: 1, left: 2, bottom: 3, right: 4))
    }

    @Test func paddingLaysOutChildWithInsets() throws {
        let root = mountRoot(
            Padding(padding: EdgeInsets(top: 1, left: 2, bottom: 3, right: 4), child: LeafWidget(tag: 1)))
        let padding = try #require(coreRenderObject(of: root) as? RenderPadding)
        let child = RenderTestBox(width: 10, height: 10)
        padding.child = child

        let owner = layoutRoot(padding, BoxConstraints(maxWidth: 100, maxHeight: 100))
        #expect(padding.size == Size(width: 16, height: 14))
        #expect(padding.boxOffset(of: child) == Offset(dx: 2, dy: 1))
        _ = owner
    }

    @Test func paddingPaintsChildAtInsetOffset() throws {
        let padding = RenderPadding(padding: EdgeInsets(top: 1, left: 2, bottom: 3, right: 4))
        padding.child = RenderTestBox(width: 10, height: 10, color: .black)
        let (owner, picture) = coreFrame(padding, BoxConstraints(maxWidth: 100, maxHeight: 100))
        #expect(picture?.commands.contains(.drawRect(Rect.fromLTWH(2, 1, 10, 10), Paint(color: .black))) == true)
        _ = owner
    }

    // MARK: SizedBox and ConstrainedBox

    @Test func tightSizedBoxForcesSize() throws {
        let root = mountRoot(SizedBox(width: 50, height: 20))
        let box = try #require(coreRenderObject(of: root) as? RenderConstrainedBox)
        let child = RenderTestBox(width: 500, height: 500)
        box.child = child

        let owner = layoutRoot(box, BoxConstraints(maxWidth: 300, maxHeight: 300))
        #expect(box.size == Size(width: 50, height: 20))
        #expect(child.size == Size(width: 50, height: 20))
        _ = owner
    }

    @Test func tightSizedBoxWithoutChildTakesItsSize() throws {
        let box = try #require(
            coreRenderObject(of: mountRoot(SizedBox(width: 40, height: 30))) as? RenderConstrainedBox)
        let owner = layoutRoot(box, BoxConstraints(maxWidth: 300, maxHeight: 300))
        #expect(box.size == Size(width: 40, height: 30))
        _ = owner
    }

    @Test func looseSizedBoxAllowsSmallerChild() throws {
        let root = mountRoot(SizedBox.loose(width: 50, height: 20))
        let box = try #require(coreRenderObject(of: root) as? RenderConstrainedBox)
        let child = RenderTestBox(width: 10, height: 10)
        box.child = child

        let owner = layoutRoot(box, BoxConstraints(maxWidth: 300, maxHeight: 300))
        #expect(box.size == Size(width: 10, height: 10))
        #expect(child.size == Size(width: 10, height: 10))
        _ = owner
    }

    @Test func sizedBoxNilDimensionDefersToParent() throws {
        let root = mountRoot(SizedBox(width: 50, child: nil))
        let box = try #require(coreRenderObject(of: root) as? RenderConstrainedBox)
        let owner = layoutRoot(box, BoxConstraints(maxWidth: 300, maxHeight: 200))
        #expect(box.size == Size(width: 50, height: 0))
        _ = owner
    }

    @Test func sizedBoxUpdateChangesConstraints() throws {
        let root = mountRoot(SizedBox(width: 50, height: 20))
        let box = try #require(coreRenderObject(of: root) as? RenderConstrainedBox)
        root.update(SizedBox(width: 70, height: 60))
        #expect(box.additionalConstraints == BoxConstraints.tightFor(width: 70, height: 60))
    }

    @Test func constrainedBoxAppliesConstraintsClampedToParent() throws {
        let root = mountRoot(ConstrainedBox(constraints: BoxConstraints(maxWidth: 30, maxHeight: 500)))
        let box = try #require(coreRenderObject(of: root) as? RenderConstrainedBox)
        let child = RenderTestBox(width: 400, height: 400)
        box.child = child
        let owner = layoutRoot(box, BoxConstraints(maxWidth: 300, maxHeight: 300))
        #expect(box.size == Size(width: 30, height: 300))
        _ = owner
    }

    // MARK: ColoredBox

    @Test func coloredBoxPaintsChildOnTop() throws {
        let root = mountRoot(ColoredBox(color: .white, child: LeafWidget(tag: 1)))
        let colored = try #require(coreRenderObject(of: root) as? RenderColoredBox)
        #expect(colored.color == .white)

        root.update(ColoredBox(color: .black, child: LeafWidget(tag: 1)))
        #expect(colored.color == .black)

        let child = RenderTestBox(width: 10, height: 10, color: .white)
        colored.child = child
        let (owner, picture) = coreFrame(colored, .tight(Size(width: 30, height: 30)))
        let commands = try #require(picture?.commands)
        #expect(commands.contains(.drawRect(Rect.fromLTWH(0, 0, 30, 30), Paint(color: .black))))
        // The child is clamped to the tight 30x30 constraints, so it covers the box. It must paint after the fill.
        let fill = commands.firstIndex(of: .drawRect(Rect.fromLTWH(0, 0, 30, 30), Paint(color: .black)))
        let childPaint = commands.firstIndex(of: .drawRect(Rect.fromLTWH(0, 0, 30, 30), Paint(color: .white)))
        #expect(fill != nil && childPaint != nil && childPaint! > fill!)
        _ = owner
    }

    // MARK: Align and Center

    @Test func centerPlacesChildInMiddle() throws {
        let root = mountRoot(Center(child: LeafWidget(tag: 1)))
        let center = try #require(coreRenderObject(of: root) as? RenderAlign)
        #expect(center.alignment == .center)

        let child = RenderTestBox(width: 20, height: 10)
        center.child = child
        let owner = layoutRoot(center, .tight(Size(width: 100, height: 50)))
        #expect(center.size == Size(width: 100, height: 50))
        #expect(center.boxOffset(of: child) == Offset(dx: 40, dy: 20))
        _ = owner
    }

    @Test func centerShrinkWrapsUnboundedConstraints() throws {
        let center = RenderAlign(alignment: .center)
        let child = RenderTestBox(width: 20, height: 10)
        center.child = child
        let owner = layoutRoot(center, BoxConstraints())
        #expect(center.size == Size(width: 20, height: 10))
        #expect(center.boxOffset(of: child) == .zero)
        _ = owner
    }

    @Test func alignWidgetUsesFactorsAndAlignment() throws {
        let root = mountRoot(Align(alignment: .topLeft, widthFactor: 2, child: LeafWidget(tag: 1)))
        let align = try #require(coreRenderObject(of: root) as? RenderAlign)
        #expect(align.widthFactor == 2)
        #expect(align.heightFactor == nil)

        root.update(Align(alignment: .bottomRight, heightFactor: 3, child: LeafWidget(tag: 1)))
        #expect(align.alignment == .bottomRight)
        #expect(align.widthFactor == nil)
        #expect(align.heightFactor == 3)

        let child = RenderTestBox(width: 20, height: 10)
        align.child = child
        let owner = layoutRoot(align, BoxConstraints(maxWidth: 100, maxHeight: 100))
        // Height is 3 x child height (30), width is the parent max (100) because no width factor is set.
        #expect(align.size == Size(width: 100, height: 30))
        #expect(align.boxOffset(of: child) == Offset(dx: 80, dy: 20))
        _ = owner
    }

    @Test func alignPaintsChild() throws {
        let align = RenderAlign(alignment: .center)
        align.child = RenderTestBox(width: 20, height: 10, color: .black)
        let (owner, picture) = coreFrame(align, .tight(Size(width: 100, height: 50)))
        #expect(picture?.commands.contains(.drawRect(Rect.fromLTWH(40, 20, 20, 10), Paint(color: .black))) == true)
        _ = owner
    }

    // MARK: Row and Column

    @Test func rowAndColumnCreateFlexOnTheirAxis() throws {
        let row = try #require(coreRenderObject(of: mountRoot(Row(children: [LeafWidget(tag: 1)]))) as? RenderFlex)
        let column = try #require(
            coreRenderObject(of: mountRoot(Column(children: [LeafWidget(tag: 2)]))) as? RenderFlex)
        #expect(row.direction == .horizontal)
        #expect(column.direction == .vertical)
    }

    @Test func reorderChildrenPutsFlexChildrenInOrderAndDropsOmittedOnes() throws {
        let flex = RenderFlex(direction: .horizontal)
        let a = RenderTestBox(width: 10, height: 10)
        let b = RenderTestBox(width: 10, height: 10)
        let c = RenderTestBox(width: 10, height: 10)
        flex.setChildren([a, b, c])

        flex.reorderChildren([c, a, b])
        #expect(flex.children.map { ObjectIdentifier($0) } == [c, a, b].map { ObjectIdentifier($0) })

        // A child missing from the ordered list is dropped; the rest keep their order.
        flex.reorderChildren([b, c])
        #expect(flex.children.map { ObjectIdentifier($0) } == [b, c].map { ObjectIdentifier($0) })
        #expect(a.parent == nil)
    }

    @Test func genericAndFlexReorderGiveTheSameChildren() {
        // The base implementation (a generic container) and the RenderFlex override share one contract: afterwards
        // the children are exactly the ordered list, and omitted children are removed. Returns the indices of the
        // remaining children, in order.
        func order(after container: RenderBox) -> [Int] {
            let boxes = (0..<3).map { _ in RenderTestBox(width: 10, height: 10) }
            for (index, box) in boxes.enumerated() {
                container.insertChild(box, at: index)
            }
            container.reorderChildren([boxes[2], boxes[0]])
            var result: [Int] = []
            container.visitChildren { child in
                if let index = boxes.firstIndex(where: { $0 === child }) {
                    result.append(index)
                }
            }
            return result
        }
        #expect(order(after: RenderTestBox(width: 0, height: 0)) == [2, 0])
        #expect(order(after: RenderFlex(direction: .horizontal)) == [2, 0])
    }

    @Test func flexWidgetUpdatesDirection() throws {
        let root = mountRoot(Flex(direction: .horizontal))
        let flex = try #require(coreRenderObject(of: root) as? RenderFlex)
        root.update(Flex(direction: .vertical))
        #expect(flex.direction == .vertical)
    }

    @Test func rowLaysChildrenAlongTheXAxis() throws {
        let first = RenderTestBox(width: 30, height: 10)
        let second = RenderTestBox(width: 20, height: 40, color: .black)
        let row = RenderFlex(direction: .horizontal)
        row.setChildren([first, second])
        let owner = layoutRoot(row, BoxConstraints(maxWidth: 300, maxHeight: 100))
        #expect(row.size == Size(width: 300, height: 40))
        #expect(row.boxOffset(of: first) == Offset(dx: 0, dy: 0))
        #expect(row.boxOffset(of: second) == Offset(dx: 30, dy: 0))
        _ = owner
    }

    @Test func columnLaysChildrenAlongTheYAxisAndPaintsThem() throws {
        let first = RenderTestBox(width: 30, height: 10)
        let second = RenderTestBox(width: 20, height: 40, color: .black)
        let column = RenderFlex(direction: .vertical)
        column.setChildren([first, second])
        let (owner, picture) = coreFrame(column, BoxConstraints(maxWidth: 100, maxHeight: 300))
        #expect(column.size == Size(width: 30, height: 300))
        #expect(column.boxOffset(of: second) == Offset(dx: 0, dy: 10))
        #expect(picture?.commands.contains(.drawRect(Rect.fromLTWH(0, 10, 20, 40), Paint(color: .black))) == true)
        _ = owner
    }

    // MARK: Container

    @Test func containerComposesSizedColoredPaddedChild() throws {
        let root = mountRoot(
            Container(padding: .all(4), color: .white, width: 50, height: 40, child: LeafWidget(tag: 9))
        )
        let component = try #require(root as? ComponentElement)
        let sized = try #require(component.child as? SingleChildRenderObjectElement)
        let constrained = try #require(sized.renderObject as? RenderConstrainedBox)
        let colored = try #require(sized.child.flatMap { coreRenderObject(of: $0) } as? RenderColoredBox)
        #expect(colored.color == .white)
        let paddingElement = try #require(
            (sized.child as? SingleChildRenderObjectElement)?.child
        )
        #expect(paddingElement is SingleChildRenderObjectElement)
        #expect(constrained.additionalConstraints == BoxConstraints.tightFor(width: 50, height: 40))

        let padding = try #require(coreRenderObject(of: paddingElement) as? RenderPadding)
        #expect(padding.padding == .all(4))
    }

    @Test func containerWithoutDecorationReturnsChild() throws {
        let root = mountRoot(Container(child: LeafWidget(tag: 5)))
        let leaf = try #require(root as? ComponentElement).child
        #expect(leaf is LeafRenderObjectElement)
    }

    @Test func containerLaysOutAndPaintsItsParts() throws {
        let constrained = RenderConstrainedBox(additionalConstraints: .tightFor(width: 50, height: 40))
        let colored = RenderColoredBox(color: .white)
        let padding = RenderPadding(padding: .all(4))
        let leaf = RenderTestBox(width: 10, height: 10, color: .black)
        constrained.child = colored
        colored.child = padding
        padding.child = leaf

        let (owner, picture) = coreFrame(constrained, BoxConstraints(maxWidth: 300, maxHeight: 300))
        #expect(constrained.size == Size(width: 50, height: 40))
        #expect(leaf.size == Size(width: 42, height: 32))
        let commands = try #require(picture?.commands)
        #expect(commands.contains(.drawRect(Rect.fromLTWH(0, 0, 50, 40), Paint(color: .white))))
        #expect(commands.contains(.drawRect(Rect.fromLTWH(4, 4, 42, 32), Paint(color: .black))))
        _ = owner
    }
}
