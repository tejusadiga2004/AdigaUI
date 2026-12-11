import AdigaFoundation
import Testing

@testable import AdigaFramework

/// Main-axis and cross-axis alignment, stretch and the directional insets (core widget gaps P1-1, P1-2, P1-3, P1-7).
@MainActor
@Suite struct FlexAlignmentTests {
    /// A child with a fixed size, which keeps it at that size in a loose parent.
    private func fixed(_ width: Double, _ height: Double) -> RenderConstrainedBox {
        RenderConstrainedBox(additionalConstraints: .tightFor(width: width, height: height))
    }

    // MARK: Main axis (P1-2)

    @Test func mainAxisStartIsTheDefault() {
        let a = fixed(10, 10)
        let b = fixed(10, 10)
        let column = RenderFlex(direction: .vertical)
        column.setChildren([a, b])
        _ = layoutRoot(column, BoxConstraints(maxWidth: 100, maxHeight: 100))

        #expect(column.boxOffset(of: a) == Offset(dx: 0, dy: 0))
        #expect(column.boxOffset(of: b) == Offset(dx: 0, dy: 10))
    }

    @Test func mainAxisEndAndCenterPlaceChildrenAtTheFarSideOrMiddle() {
        let a = fixed(10, 10)
        let b = fixed(10, 10)
        let end = RenderFlex(direction: .vertical, mainAxisAlignment: .end)
        end.setChildren([a, b])
        _ = layoutRoot(end, BoxConstraints(maxWidth: 100, maxHeight: 100))
        #expect(end.boxOffset(of: a) == Offset(dx: 0, dy: 80))
        #expect(end.boxOffset(of: b) == Offset(dx: 0, dy: 90))

        let c = fixed(10, 10)
        let d = fixed(10, 10)
        let center = RenderFlex(direction: .vertical, mainAxisAlignment: .center)
        center.setChildren([c, d])
        _ = layoutRoot(center, BoxConstraints(maxWidth: 100, maxHeight: 100))
        #expect(center.boxOffset(of: c) == Offset(dx: 0, dy: 40))
    }

    @Test func spaceBetweenPutsGapsOnlyBetweenChildren() {
        let a = fixed(10, 10)
        let b = fixed(10, 10)
        let c = fixed(10, 10)
        let row = RenderFlex(direction: .horizontal, mainAxisAlignment: .spaceBetween)
        row.setChildren([a, b, c])
        _ = layoutRoot(row, BoxConstraints(maxWidth: 100, maxHeight: 20))

        #expect(row.boxOffset(of: a).dx == 0)
        #expect(row.boxOffset(of: b).dx == 45)
        #expect(row.boxOffset(of: c).dx == 90)
    }

    @Test func spacingAddsAFixedGapBetweenNeighbours() {
        let a = fixed(10, 10)
        let b = fixed(10, 10)
        let c = fixed(10, 10)
        let column = RenderFlex(direction: .vertical, mainAxisSize: .min, spacing: 5)
        column.setChildren([a, b, c])
        _ = layoutRoot(column, BoxConstraints(maxWidth: 100, maxHeight: 100))

        #expect(column.boxOffset(of: a).dy == 0)
        #expect(column.boxOffset(of: b).dy == 15)
        #expect(column.boxOffset(of: c).dy == 30)
        #expect(column.size.height == 40)
    }

    @Test func spacingIsReservedBeforeFlexChildrenShareTheRest() {
        let a = fixed(10, 10)
        let grow = RenderConstrainedBox(additionalConstraints: BoxConstraints())
        let row = RenderFlex(direction: .horizontal, spacing: 10)
        row.setChildren([a, grow])
        row.setFlex(1, for: grow)
        _ = layoutRoot(row, BoxConstraints(maxWidth: 100, maxHeight: 20))

        #expect(row.boxOffset(of: grow).dx == 20)
        #expect(grow.size.width == 80)
    }

    @Test func spaceBetweenWithOneChildSitsAtTheStart() {
        let a = fixed(10, 10)
        let row = RenderFlex(direction: .horizontal, mainAxisAlignment: .spaceBetween)
        row.setChildren([a])
        _ = layoutRoot(row, BoxConstraints(maxWidth: 100, maxHeight: 20))

        #expect(row.boxOffset(of: a).dx == 0)
    }

    @Test func spaceAroundAndSpaceEvenlyShareTheSpare() {
        let a = fixed(10, 10)
        let b = fixed(10, 10)
        let around = RenderFlex(direction: .horizontal, mainAxisAlignment: .spaceAround)
        around.setChildren([a, b])
        _ = layoutRoot(around, BoxConstraints(maxWidth: 100, maxHeight: 20))
        // Spare 80, two gaps of 40 each, half a gap (20) at each edge.
        #expect(around.boxOffset(of: a).dx == 20)
        #expect(around.boxOffset(of: b).dx == 70)

        let c = fixed(10, 10)
        let d = fixed(10, 10)
        let evenly = RenderFlex(direction: .horizontal, mainAxisAlignment: .spaceEvenly)
        evenly.setChildren([c, d])
        _ = layoutRoot(evenly, BoxConstraints(maxWidth: 100, maxHeight: 20))
        // Spare 80 over three gaps of about 26.67.
        #expect(renderNear(evenly.boxOffset(of: c).dx, 80.0 / 3))
        #expect(renderNear(evenly.boxOffset(of: d).dx, 80.0 / 3 * 2 + 10))
    }

    @Test func mainAxisAlignmentHasNoEffectWithoutSpare() {
        let a = fixed(50, 10)
        let b = fixed(50, 10)
        let row = RenderFlex(direction: .horizontal, mainAxisSize: .min, mainAxisAlignment: .end)
        row.setChildren([a, b])
        _ = layoutRoot(row, BoxConstraints(maxWidth: 100, maxHeight: 20))

        #expect(row.size.width == 100)
        #expect(row.boxOffset(of: a).dx == 0)
    }

    // MARK: Cross axis (P1-1)

    @Test func crossAxisEndAndCenterPlaceChildrenAcrossTheRow() {
        let short = fixed(10, 20)
        let end = RenderFlex(direction: .horizontal, crossAxisAlignment: .end)
        end.setChildren([short])
        _ = layoutRoot(end, BoxConstraints(maxWidth: 100, maxHeight: 60))
        // Crossing size is the largest child (20), so the end is at the bottom of that box.
        #expect(end.size.height == 20)
        #expect(end.boxOffset(of: short).dy == 0)

        let tall = fixed(10, 40)
        let center = RenderFlex(direction: .horizontal, crossAxisAlignment: .center)
        center.setChildren([tall, fixed(10, 20)])
        _ = layoutRoot(center, BoxConstraints(maxWidth: 100, maxHeight: 60))
        #expect(center.size.height == 40)
        #expect(center.boxOffset(of: center.children[1]).dy == 10)
    }

    @Test func crossAxisCenterUsesTheTightHeightTheParentGives() {
        // A row in a tight 64-point height: the child must be centred in 64, not in its own 20.
        let child = fixed(10, 20)
        let row = RenderFlex(direction: .horizontal, crossAxisAlignment: .center)
        row.setChildren([child])
        _ = layoutRoot(row, BoxConstraints(minWidth: 0, maxWidth: 100, minHeight: 64, maxHeight: 64))
        #expect(row.size.height == 64)
        #expect(row.boxOffset(of: child).dy == 22)
    }

    @Test func stretchGivesChildrenTheFullBoundedCrossSize() {
        // A child-less ColoredBox under a column that stretches takes the column's full width.
        let box = RenderColoredBox(color: .black)
        let column = RenderFlex(direction: .vertical, crossAxisAlignment: .stretch)
        column.setChildren([box, fixed(40, 20)])
        _ = layoutRoot(column, BoxConstraints(maxWidth: 120, maxHeight: 200))

        #expect(column.size.width == 120)
        #expect(box.size.width == 120)
        #expect(box.size.height == 0)
    }

    @Test func stretchIntoAnUnboundedCrossAxisUsesTheLargestChild() {
        let wide = fixed(90, 10)
        let box = RenderColoredBox(color: .black)
        let column = RenderFlex(direction: .vertical, crossAxisAlignment: .stretch)
        column.setChildren([wide, box])
        _ = layoutRoot(column, BoxConstraints(maxHeight: 200))

        #expect(column.size.width == 90)
        #expect(box.size.width == 90)
    }

    @Test func stretchedRowFillsTheBoundedHeight() {
        let box = RenderColoredBox(color: .black)
        let row = RenderFlex(direction: .horizontal, crossAxisAlignment: .stretch)
        row.setChildren([fixed(30, 10), box])
        _ = layoutRoot(row, BoxConstraints(maxWidth: 200, maxHeight: 50))

        #expect(row.size.height == 50)
        #expect(box.size.height == 50)
        #expect(box.size.width == 0)
    }

    // MARK: SizedBox shorthands (P1-3)

    @Test func sizedBoxExpandTakesTheWholeParent() {
        let box = RenderConstrainedBox(additionalConstraints: SizedBox.expand().additionalConstraints)
        _ = layoutRoot(box, BoxConstraints(maxWidth: 80, maxHeight: 60))

        #expect(box.size == Size(width: 80, height: 60))
    }

    @Test func sizedBoxShrinkTakesNoSpace() {
        let box = RenderConstrainedBox(additionalConstraints: SizedBox.shrink().additionalConstraints)
        _ = layoutRoot(box, BoxConstraints(maxWidth: 80, maxHeight: 60))

        #expect(box.size == Size(width: 0, height: 0))
    }

    // MARK: Directional insets (P1-7)

    @Test func directionalInsetsResolveByReadingOrder() {
        let insets = EdgeInsetsDirectional(top: 1, start: 2, bottom: 3, end: 4)

        #expect(insets.resolve(.ltr) == EdgeInsets(top: 1, left: 2, bottom: 3, right: 4))
        #expect(insets.resolve(.rtl) == EdgeInsets(top: 1, left: 4, bottom: 3, right: 2))
    }
}

// MARK: Container and Align (P1-5, P1-6)

/// The render object at the top of a mounted widget, found through the component elements above it.
@MainActor
private func topRender(_ element: Element) -> RenderObject? {
    if let object = coreRenderObject(of: element) {
        return object
    }
    if let component = element as? ComponentElement, let child = component.child {
        return topRender(child)
    }
    return nil
}

@MainActor
@Suite struct ContainerLayoutTests {
    @Test func childlessColorExpandsToTheParentSize() throws {
        let root = mountRoot(Container(color: .white))
        let box = try #require(topRender(root) as? RenderBox)
        let owner = coreFrame(box, BoxConstraints(maxWidth: 80, maxHeight: 60)).0

        #expect(box.size == Size(width: 80, height: 60))
        _ = owner
    }

    @Test func childlessColorInUnboundedSpaceIsEmptyNotInfinite() throws {
        let root = mountRoot(Container(color: .white))
        let box = try #require(topRender(root) as? RenderBox)
        let owner = coreFrame(box, BoxConstraints()).0

        #expect(box.size == Size(width: 0, height: 0))
        _ = owner
    }

    @Test func childlessColorWithWidthAndHeightTakesThatSize() throws {
        let root = mountRoot(Container(color: .white, width: 120, height: 40))
        let box = try #require(topRender(root) as? RenderBox)
        let owner = coreFrame(box, BoxConstraints(maxWidth: 300, maxHeight: 300)).0

        #expect(box.size == Size(width: 120, height: 40))
        _ = owner
    }

    @Test func marginSitsOutsideTheFill() throws {
        let root = mountRoot(Container(color: .white, width: 20, height: 10, margin: .all(5)))
        let outer = try #require(topRender(root) as? RenderPadding)
        let owner = coreFrame(outer, BoxConstraints(maxWidth: 300, maxHeight: 300)).0

        #expect(outer.size == Size(width: 30, height: 20))
        let fill = try #require(outer.child)
        #expect(fill.size == Size(width: 20, height: 10))
        _ = owner
    }

    @Test func alignmentPlacesTheChildAtTheCorner() throws {
        let child = RenderConstrainedBox(additionalConstraints: .tightFor(width: 10, height: 10))
        let align = RenderAlign(alignment: .bottomRight, child: child)
        let owner = layoutRoot(align, BoxConstraints(maxWidth: 100, maxHeight: 50))

        #expect(align.size == Size(width: 100, height: 50))
        #expect(align.boxOffset(of: child) == Offset(dx: 90, dy: 40))
        _ = owner
    }

    @Test func childlessAlignTakesTheParentSizeWhenBounded() {
        let align = RenderAlign(alignment: .center)
        _ = layoutRoot(align, BoxConstraints(maxWidth: 100, maxHeight: 50))

        #expect(align.size == Size(width: 100, height: 50))
    }

    @Test func childlessAlignInUnboundedSpaceIsEmpty() {
        let align = RenderAlign(alignment: .center)
        _ = layoutRoot(align, BoxConstraints())

        #expect(align.size == Size(width: 0, height: 0))
    }
}
