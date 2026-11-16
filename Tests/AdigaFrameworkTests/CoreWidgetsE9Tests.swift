import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import Testing

@testable import AdigaFramework

@MainActor
private func makeOwner() -> BuildOwner {
    BuildOwner(scheduler: FrameScheduler(vsync: SchedulingFakeVsync(), runLoop: ManualRunLoop(), clock: FakeClock()))
}

/// The render object of a mounted root, laid out later by the test.
@MainActor
private func rootBox(_ element: Element) -> RenderBox {
    guard let box = (element as? RenderObjectElement)?.renderObject as? RenderBox else {
        preconditionFailure("root must be a render box")
    }
    return box
}

@MainActor
private func boxChildren(_ element: Element) -> [Element] {
    (element as? MultiChildRenderObjectElement)?.children ?? []
}

/// The render object under a parent-data or single-child element, or the element's own render object.
@MainActor
private func renderBox(_ element: Element) -> RenderBox? {
    if let renderElement = element as? RenderObjectElement {
        return renderElement.renderObject as? RenderBox
    }
    if let proxy = element as? ProxyElement, let child = proxy.child {
        return renderBox(child)
    }
    if let component = element as? ComponentElement, let child = component.child {
        return renderBox(child)
    }
    return nil
}

/// Counts how many times a `ListenableBuilder` built.
@MainActor
private final class BuildCount {
    var value = 0
}

/// Reads the `Theme` accent during build, and records it.
@MainActor
private struct AccentReader: ComponentWidget {
    let probe: BuildCount

    func build(context: any BuildContext) -> any Widget {
        probe.value += 1
        return LeafWidget(tag: context.theme?.accent == Color.black ? 1 : 0)
    }
}

private let red = Color(value: 0xFFFF_0000)
private let green = Color(value: 0xFF00_FF00)

/// Counts how many times a `CountingParentData` wrote its data.
@MainActor
private final class WriteCounter {
    var writes = 0
}

/// Parent data that counts its writes. Every instance counts as the same parent data.
@MainActor
private struct CountingParentData: ParentDataWidget {
    var key: Key? = nil
    let counter: WriteCounter
    let child: (any Widget)?

    func applyParentData(_ renderObject: RenderObject) {
        counter.writes += 1
    }

    func hasSameParentData(as other: any ParentDataWidget) -> Bool {
        other is CountingParentData
    }
}

/// Parent data that counts its writes and does not provide its own comparison, so every update writes.
@MainActor
private struct UncomparedParentData: ParentDataWidget {
    var key: Key? = nil
    let counter: WriteCounter
    let child: (any Widget)?

    func applyParentData(_ renderObject: RenderObject) {
        counter.writes += 1
    }
}

/// Changes its width on each build, so the render object type stays the same.
@MainActor
private final class SizeProbe {
    var width = 10.0
    var builds = 0
}

@MainActor
private struct SizedChild: ComponentWidget {
    let probe: SizeProbe

    func build(context: any BuildContext) -> any Widget {
        probe.builds += 1
        return SizedBox(width: probe.width, height: 10)
    }
}

/// Switches its child between a sized box and a leaf, so its render object changes type on rebuild.
@MainActor
private final class SwitchProbe {
    var useLeaf = false
}

@MainActor
private struct SwitchingChild: ComponentWidget {
    let probe: SwitchProbe

    func build(context: any BuildContext) -> any Widget {
        probe.useLeaf ? LeafWidget(tag: 1) : SizedBox(width: 10, height: 10)
    }
}

@MainActor
@Suite struct CoreWidgetsE9Tests {
    // MARK: E9-S1 layout

    @Test func expandedChildrenShareSpaceByFlex() {
        let root = Row(children: [
            Expanded(child: LeafWidget(tag: 1)),
            Expanded(flex: 3, child: LeafWidget(tag: 2)),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootBox(root)

        box.layout(.tight(Size(width: 400, height: 50)))

        let kids = boxChildren(root)
        #expect(renderBox(kids[0])?.size.width == 100)
        #expect(renderBox(kids[1])?.size.width == 300)
        #expect((renderBox(kids[1])?.parentData as? BoxParentData)?.offset.dx == 100)
        #expect((renderBox(kids[0])?.parentData as? FlexParentData)?.fit == .tight)
    }

    @Test func flexibleDefaultsToLooseFit() {
        let root = Row(children: [Flexible(child: LeafWidget(tag: 1))]).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        rootBox(root).layout(.tight(Size(width: 100, height: 20)))

        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.fit == .loose)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 1)
    }

    @Test func spacerTakesTheRemainingWidth() {
        let root = Row(children: [
            SizedBox(width: 50, child: LeafWidget(tag: 1)),
            Spacer(),
            SizedBox(width: 30, child: LeafWidget(tag: 2)),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        rootBox(root).layout(.tight(Size(width: 200, height: 40)))

        #expect(renderBox(boxChildren(root)[1])?.size.width == 120)
    }

    @Test func stackSizesToItsUnpositionedChildAndPlacesPositionedOnes() {
        let root = Stack(children: [
            SizedBox(width: 50, height: 50, child: LeafWidget(tag: 1)),
            Positioned(left: 10, top: 20, width: 30, height: 40, child: LeafWidget(tag: 2)),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        rootBox(root).layout(BoxConstraints(minWidth: 0, maxWidth: 200, minHeight: 0, maxHeight: 200))

        #expect(rootBox(root).size == Size(width: 50, height: 50))
        let positioned = renderBox(boxChildren(root)[1])
        #expect(positioned?.size == Size(width: 30, height: 40))
        #expect((positioned?.parentData as? BoxParentData)?.offset == Offset(dx: 10, dy: 20))
    }

    @Test func positionedFromRightAndBottomEdges() {
        let root = Stack(children: [
            Positioned(right: 10, bottom: 10, width: 30, height: 30, child: LeafWidget(tag: 1))
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        rootBox(root).layout(.tight(Size(width: 100, height: 100)))

        let child = renderBox(boxChildren(root)[0])
        #expect((child?.parentData as? BoxParentData)?.offset == Offset(dx: 60, dy: 60))
    }

    @Test func aspectRatioSizesToWidthAndRatio() {
        let root = AspectRatio(aspectRatio: 2, child: LeafWidget(tag: 1)).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        rootBox(root).layout(BoxConstraints(minWidth: 0, maxWidth: 100, minHeight: 0, maxHeight: 200))

        #expect(rootBox(root).size == Size(width: 100, height: 50))
    }

    @Test func fittedBoxContainScalesAndCenters() {
        let root = FittedBox(
            fit: .contain,
            child: SizedBox(width: 50, height: 25, child: ColoredBox(color: red))
        ).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootBox(root)
        box.layout(.tight(Size(width: 100, height: 100)))

        // Scale 2 keeps the 50 x 25 child at 100 x 50, centered vertically at y = 25.
        var inside = HitTestResult()
        #expect(box.hitTest(&inside, position: Offset(dx: 50, dy: 50)))
        var above = HitTestResult()
        #expect(!box.hitTest(&above, position: Offset(dx: 50, dy: 10)))
    }

    @Test func expandedKeepsItsFlexAfterItsChildChangesRenderType() {
        let probe = SwitchProbe()
        let owner = makeOwner()
        let root = Row(children: [Expanded(flex: 3, child: SwitchingChild(probe: probe))]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 3)

        // The component under Expanded rebuilds into a leaf, which is a different render object type. A fresh render
        // object starts with flex 0, so only a reapplied Expanded keeps flex 3.
        probe.useLeaf = true
        let component = (boxChildren(root)[0] as? ProxyElement)?.child
        component?.markNeedsBuild()
        owner.buildScope()

        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 3)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.fit == .tight)
    }

    @Test func positionedKeepsItsEdgesAfterItsChildChangesRenderType() {
        let probe = SwitchProbe()
        let owner = makeOwner()
        let root = Stack(children: [
            Positioned(left: 10, top: 10, child: SwitchingChild(probe: probe))
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? StackParentData)?.left == 10)

        probe.useLeaf = true
        let component = (boxChildren(root)[0] as? ProxyElement)?.child
        component?.markNeedsBuild()
        owner.buildScope()

        #expect((renderBox(boxChildren(root)[0])?.parentData as? StackParentData)?.left == 10)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? StackParentData)?.top == 10)
    }

    @Test func keyedChildMovedOutOfExpandedDoesNotKeepItsFlex() {
        let key = Key.global()
        let owner = makeOwner()
        let root = Column(children: [
            Expanded(child: LeafWidget(key: key, tag: 1)),
            SizedBox(width: 10, height: 10),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 1)

        // The same keyed leaf now sits directly in the column, without the Expanded wrapper.
        root.update(
            Column(children: [
                LeafWidget(key: key, tag: 1),
                SizedBox(width: 10, height: 10),
            ]))
        owner.buildScope()

        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 0)
    }

    @Test func keyedChildMovedIntoExpandedTakesItsFlex() {
        let key = Key.global()
        let owner = makeOwner()
        let root = Column(children: [
            LeafWidget(key: key, tag: 1),
            SizedBox(width: 10, height: 10),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = boxChildren(root)[0]

        root.update(
            Column(children: [
                SizedBox(width: 10, height: 10),
                Expanded(flex: 3, child: LeafWidget(key: key, tag: 1)),
            ]))
        owner.buildScope()

        #expect((boxChildren(root)[1] as? ProxyElement)?.child === leaf)
        let data = (leaf as? RenderObjectElement)?.renderObject?.parentData as? FlexParentData
        #expect(data?.flex == 3)
        #expect(data?.fit == .tight)
    }

    @Test func parentDataWriteIsSkippedWhenOnlyTheChildComponentRebuilds() {
        let writes = WriteCounter()
        let probe = SizeProbe()
        let owner = makeOwner()
        let root = Row(children: [CountingParentData(counter: writes, child: SizedChild(probe: probe))]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect(writes.writes == 1)

        probe.width = 20
        (boxChildren(root)[0] as? ProxyElement)?.child?.markNeedsBuild()
        owner.buildScope()

        #expect(probe.builds == 2)
        #expect(writes.writes == 1)
    }

    @Test func parentDataWriteIsSkippedWhenAnUpdateKeepsTheSameParentData() {
        let writes = WriteCounter()
        let owner = makeOwner()
        let root = Row(children: [CountingParentData(counter: writes, child: LeafWidget(tag: 1))]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect(writes.writes == 1)

        root.update(Row(children: [CountingParentData(counter: writes, child: LeafWidget(tag: 1))]))
        #expect(writes.writes == 1)
    }

    @Test func expandedFlexChangeReachesTheRenderObjectOnUpdate() {
        let owner = makeOwner()
        let root = Row(children: [Expanded(flex: 1, child: SizedBox(width: 10, height: 10))]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 1)

        root.update(Row(children: [Expanded(flex: 3, child: SizedBox(width: 10, height: 10))]))
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 3)
    }

    @Test func flexibleFitChangeReachesTheRenderObjectOnUpdate() {
        let owner = makeOwner()
        let root = Row(children: [Flexible(child: SizedBox(width: 10, height: 10))]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.fit == .loose)

        root.update(Row(children: [Flexible(fit: .tight, child: SizedBox(width: 10, height: 10))]))
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.fit == .tight)
    }

    @Test func spacerFlexChangeReachesTheChildRenderObjectOnUpdate() {
        let owner = makeOwner()
        let root = Row(children: [Spacer(flex: 1), SizedBox(width: 10, height: 10)]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 1)

        root.update(Row(children: [Spacer(flex: 2), SizedBox(width: 10, height: 10)]))
        #expect((renderBox(boxChildren(root)[0])?.parentData as? FlexParentData)?.flex == 2)
    }

    @Test func positionedEdgeChangeReachesTheRenderObjectOnUpdate() {
        let owner = makeOwner()
        let root = Stack(children: [
            Positioned(left: 10, top: 10, child: SizedBox(width: 10, height: 10))
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect((renderBox(boxChildren(root)[0])?.parentData as? StackParentData)?.left == 10)

        root.update(
            Stack(children: [
                Positioned(left: 30, top: 10, child: SizedBox(width: 10, height: 10))
            ]))
        #expect((renderBox(boxChildren(root)[0])?.parentData as? StackParentData)?.left == 30)
    }

    @Test func parentDataWithoutAComparisonIsWrittenOnEveryUpdate() {
        let writes = WriteCounter()
        let owner = makeOwner()
        let root = Row(children: [UncomparedParentData(counter: writes, child: LeafWidget(tag: 1))]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect(writes.writes == 1)

        root.update(Row(children: [UncomparedParentData(counter: writes, child: LeafWidget(tag: 1))]))
        #expect(writes.writes == 2)
    }

    // MARK: E9-S2 painting

    @Test func opacityRecordsALayerWithItsOpacity() {
        let root = Opacity(
            opacity: 0.5,
            child: SizedBox(width: 10, height: 10, child: ColoredBox(color: red))
        ).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootBox(root)
        box.layout(.tight(Size(width: 10, height: 10)))

        var canvas = Canvas()
        box.paint(into: &canvas, offset: .zero)
        let commands = canvas.finish().commands
        #expect(
            commands.contains { command in
                if case .saveLayer(let effects) = command { return effects.opacity == 0.5 }
                return false
            })
    }

    @Test func clipWidgetsEmitTheirClip() {
        let rect = ClipRect(child: SizedBox(width: 10, height: 10)).createElement()
        rect.mount(parent: nil, slot: nil, owner: makeOwner())
        rootBox(rect).layout(.tight(Size(width: 10, height: 10)))
        var rectCanvas = Canvas()
        rootBox(rect).paint(into: &rectCanvas, offset: .zero)
        #expect(
            rectCanvas.finish().commands.contains { command in
                if case .clipRect = command { return true }
                return false
            })

        let rounded = ClipRRect(radius: 4, child: SizedBox(width: 10, height: 10)).createElement()
        rounded.mount(parent: nil, slot: nil, owner: makeOwner())
        rootBox(rounded).layout(.tight(Size(width: 10, height: 10)))
        var roundedCanvas = Canvas()
        rootBox(rounded).paint(into: &roundedCanvas, offset: .zero)
        #expect(
            roundedCanvas.finish().commands.contains { command in
                if case .clipRRect = command { return true }
                return false
            })
    }

    @Test func transformHitTestUsesTheInverseMatrix() {
        let root = Transform(
            matrix: .translation(50, 0),
            child: SizedBox(width: 100, height: 100, child: ColoredBox(color: red))
        ).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootBox(root)
        box.layout(.tight(Size(width: 150, height: 100)))

        // The child is drawn 50 points to the right, so the point at x = 75 lands on the child's x = 25.
        var hit = HitTestResult()
        #expect(box.hitTest(&hit, position: Offset(dx: 75, dy: 50)))
        var miss = HitTestResult()
        #expect(!box.hitTest(&miss, position: Offset(dx: 10, dy: 50)))
    }

    @Test func decoratedBoxDrawsFillAndBorder() {
        let root = DecoratedBox(
            color: red,
            borderWidth: 2,
            borderColor: green,
            child: SizedBox(width: 20, height: 20)
        ).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootBox(root)
        box.layout(.tight(Size(width: 20, height: 20)))

        var canvas = Canvas()
        box.paint(into: &canvas, offset: .zero)
        let commands = canvas.finish().commands
        #expect(
            commands.contains { command in
                if case .drawRect(_, let paint) = command { return paint.color == red }
                return false
            })
        #expect(
            commands.contains { command in
                if case .drawRRect(_, let paint) = command { return paint.style == .stroke && paint.color == green }
                return false
            })
    }

    // MARK: E9-S3 inherited data and builders

    @Test func themeAccentReachesDescendantsAndChangesRebuildIt() {
        let probe = BuildCount()
        let owner = makeOwner()
        let root = Theme(accent: .black, child: AccentReader(probe: probe)).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect(probe.value == 1)
        #expect((renderBox(root.visitedChild) as? TestRenderObject)?.tag == 1)

        root.update(Theme(accent: red, child: AccentReader(probe: probe)))

        #expect(probe.value == 2)
        #expect((renderBox(root.visitedChild) as? TestRenderObject)?.tag == 0)
    }

    @Test func builderReadsContextAndMediaQueryIsProvided() {
        let data = MediaQueryData(size: Size(width: 100, height: 100), devicePixelRatio: 2, isDarkMode: false)
        let root = MediaQuery(
            data: data,
            child: Builder { context in
                LeafWidget(tag: Int(context.mediaQuery?.devicePixelRatio ?? 0))
            }
        ).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())

        #expect((renderBox(root.visitedChild) as? TestRenderObject)?.tag == 2)
    }

    @Test func listenableBuilderRebuildsOnNotifyAndUnsubscribesOnUnmount() {
        let count = BuildCount()
        let notifier = ChangeNotifier()
        let owner = makeOwner()
        let root = ListenableBuilder(listenable: notifier) { _ in
            count.value += 1
            return LeafWidget(tag: count.value)
        }.createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect(count.value == 1)
        #expect(notifier.hasListeners)

        notifier.notifyListeners()
        owner.buildScope()
        #expect(count.value == 2)

        root.unmount()
        #expect(!notifier.hasListeners)
        notifier.notifyListeners()
        #expect(count.value == 2)
    }
}

extension Element {
    /// The first child element, for tests that mount a single-child widget.
    @MainActor
    fileprivate var visitedChild: Element {
        var first: Element?
        visitChildren { child in
            if first == nil {
                first = child
            }
        }
        guard let first else { preconditionFailure("element has no child") }
        return first
    }
}
