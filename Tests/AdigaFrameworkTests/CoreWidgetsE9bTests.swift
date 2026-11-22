import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import Testing

@testable import AdigaFramework

@MainActor
private func makeOwner() -> BuildOwner {
    BuildOwner(scheduler: FrameScheduler(vsync: SchedulingFakeVsync(), runLoop: ManualRunLoop(), clock: FakeClock()))
}

@MainActor
private func rootRender(_ element: Element) -> RenderBox {
    guard let box = (element as? RenderObjectElement)?.renderObject as? RenderBox else {
        preconditionFailure("root must be a render box")
    }
    return box
}

/// The render box of a render-object element, such as a `SizedBox`.
@MainActor
private func boxOf(_ element: Element) -> RenderBox? {
    (element as? RenderObjectElement)?.renderObject as? RenderBox
}

@MainActor
private func childElements(_ element: Element) -> [Element] {
    var result: [Element] = []
    element.visitChildren { result.append($0) }
    return result
}

@MainActor
private func offset(of element: Element) -> Offset? {
    (boxOf(element)?.parentData as? BoxParentData)?.offset
}

private let red = Color(value: 0xFFFF_0000)

/// Fills its box with `red`.
private struct RedFill: CustomPainter {
    func paint(_ canvas: inout Canvas, size: Size) {
        canvas.drawRect(Rect.fromOriginSize(.zero, size), Paint(color: red))
    }
}

@MainActor
@Suite struct CoreWidgetsE9bTests {
    // MARK: E9-S1 Wrap

    @Test func wrapStartsANewRunWhenTheNextChildDoesNotFit() {
        let root = Wrap(children: [
            SizedBox(width: 40, height: 10, child: LeafWidget(tag: 1)),
            SizedBox(width: 40, height: 10, child: LeafWidget(tag: 2)),
            SizedBox(width: 40, height: 10, child: LeafWidget(tag: 3)),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootRender(root)
        box.layout(BoxConstraints(minWidth: 0, maxWidth: 100, minHeight: 0, maxHeight: 100))

        #expect(box.size == Size(width: 80, height: 20))
        let kids = childElements(root)
        #expect(offset(of: kids[0]) == Offset(dx: 0, dy: 0))
        #expect(offset(of: kids[1]) == Offset(dx: 40, dy: 0))
        #expect(offset(of: kids[2]) == Offset(dx: 0, dy: 10))
    }

    @Test func wrapWithUnboundedWidthNeverWraps() {
        let root = Wrap(children: [
            SizedBox(width: 60, height: 10, child: LeafWidget(tag: 1)),
            SizedBox(width: 60, height: 10, child: LeafWidget(tag: 2)),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootRender(root)
        box.layout(BoxConstraints(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity))

        #expect(box.size == Size(width: 120, height: 10))
        #expect(offset(of: childElements(root)[1]) == Offset(dx: 60, dy: 0))
    }

    // MARK: E9-S2 clips, backdrop, custom paint

    @Test func clipPathEmitsItsPath() {
        var path = Path()
        path.addRect(Rect.fromLTWH(0, 0, 5, 5))
        let root = ClipPath(path: path, child: SizedBox(width: 10, height: 10)).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootRender(root)
        box.layout(.tight(Size(width: 10, height: 10)))

        var canvas = Canvas()
        box.paint(into: &canvas, offset: .zero)
        #expect(
            canvas.finish().commands.contains { command in
                if case .clipPath = command { return true }
                return false
            })
    }

    @Test func backdropFilterRecordsItsFilterInTheLayer() {
        let root = BackdropFilter(
            filter: .blur(sigmaX: 2, sigmaY: 2),
            child: SizedBox(width: 10, height: 10)
        ).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootRender(root)
        box.layout(.tight(Size(width: 10, height: 10)))

        var canvas = Canvas()
        box.paint(into: &canvas, offset: .zero)
        #expect(
            canvas.finish().commands.contains { command in
                if case .saveLayer(let effects) = command {
                    return effects.backdropFilter == .blur(sigmaX: 2, sigmaY: 2)
                }
                return false
            })
    }

    @Test func customPaintDrawsItsPainterUnderTheChild() {
        let root = CustomPaint(painter: RedFill(), child: SizedBox(width: 10, height: 10)).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootRender(root)
        box.layout(.tight(Size(width: 10, height: 10)))

        var canvas = Canvas()
        box.paint(into: &canvas, offset: .zero)
        #expect(
            canvas.finish().commands.contains { command in
                if case .drawRect(_, let paint) = command { return paint.color == red }
                return false
            })
    }

    @Test func customPaintWithoutChildSizesToSmallestConstraints() {
        let root = CustomPaint(painter: RedFill()).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let box = rootRender(root)
        box.layout(BoxConstraints(minWidth: 0, maxWidth: 50, minHeight: 0, maxHeight: 50))

        #expect(box.size == Size(width: 0, height: 0))
    }

    // MARK: E9-S3 LayoutBuilder

    @Test func layoutBuilderBuildsItsChildFromTheConstraintsOfTheNextFrame() {
        let owner = makeOwner()
        let root = LayoutBuilder { _, constraints in
            LeafWidget(tag: Int(constraints.maxWidth))
        }.createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        guard let box = (root as? RenderObjectElement)?.renderObject as? RenderLayoutBuilder else {
            Issue.record("root must be a RenderLayoutBuilder")
            return
        }

        box.layout(.tight(Size(width: 100, height: 50)))
        #expect(box.child == nil)

        owner.buildScope()
        #expect((box.child as? TestRenderObject)?.tag == 100)

        box.layout(.tight(Size(width: 60, height: 50)))
        owner.buildScope()
        #expect((box.child as? TestRenderObject)?.tag == 60)
    }
}
