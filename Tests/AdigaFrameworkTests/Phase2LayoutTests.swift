import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// Stack fit and alignment, Wrap run and cross alignment, FittedBox alignment and scaleDown, and AspectRatio ordering
/// (core widget plan, Phase 2: P2-1 to P2-4).
@MainActor
@Suite struct Phase2LayoutTests {
    /// Adds `children` to `parent` in order.
    private func attach(_ parent: RenderObject, _ children: [RenderBox]) {
        for (index, child) in children.enumerated() {
            parent.insertChild(child, at: index)
        }
    }

    private func fixed(_ width: Double, _ height: Double) -> RenderConstrainedBox {
        RenderConstrainedBox(additionalConstraints: .tightFor(width: width, height: height))
    }

    // MARK: Stack (P2-1)

    @Test func stackAlignsSmallerChildrenWithinTheStackSize() {
        let small = fixed(10, 10)
        let big = fixed(40, 20)
        let stack = RenderStack(alignment: .bottomRight)
        attach(stack, [small, big])
        let owner = layoutRoot(stack, BoxConstraints(maxWidth: 100, maxHeight: 100))

        #expect(stack.size == Size(width: 40, height: 20))
        #expect(stack.boxOffset(of: big) == Offset(dx: 0, dy: 0))
        #expect(stack.boxOffset(of: small) == Offset(dx: 30, dy: 10))
        _ = owner
    }

    @Test func stackExpandForcesUnpositionedChildrenToTheBiggestSize() {
        let child = fixed(10, 10)
        let stack = RenderStack(fit: .expand)
        attach(stack, [child])
        let owner = layoutRoot(stack, BoxConstraints(maxWidth: 100, maxHeight: 80))

        #expect(stack.size == Size(width: 100, height: 80))
        #expect(child.size == Size(width: 100, height: 80))
        _ = owner
    }

    @Test func stackPassthroughGivesChildrenTheStackConstraints() {
        // A child-less ColoredBox takes the smallest size its constraints allow, so its minimum shows the fit.
        let loose = RenderColoredBox(color: .black)
        let stackLoose = RenderStack(fit: .loose)
        attach(stackLoose, [loose])
        _ = layoutRoot(stackLoose, BoxConstraints(minWidth: 50, maxWidth: 100, maxHeight: 80))
        #expect(loose.size.width == 0)

        let passed = RenderColoredBox(color: .black)
        let stackPassthrough = RenderStack(fit: .passthrough)
        attach(stackPassthrough, [passed])
        _ = layoutRoot(stackPassthrough, BoxConstraints(minWidth: 50, maxWidth: 100, maxHeight: 80))
        #expect(passed.size.width == 50)
    }

    // MARK: Wrap (P2-2)

    @Test func wrapCenterAlignsEachRunWithinTheLongestRun() {
        let a = fixed(60, 10)
        let b = fixed(60, 10)
        let c = fixed(20, 10)
        let wrap = RenderWrap(alignment: .center)
        attach(wrap, [a, b, c])
        let owner = layoutRoot(wrap, BoxConstraints(maxWidth: 100, maxHeight: 100))

        // Runs: [a] and [b, c] (80 wide). The first run has 20 spare, so it is centred at 10.
        #expect(wrap.size == Size(width: 80, height: 20))
        #expect(wrap.boxOffset(of: a) == Offset(dx: 10, dy: 0))
        #expect(wrap.boxOffset(of: b) == Offset(dx: 0, dy: 10))
        _ = owner
    }

    @Test func wrapRunAlignmentEndPushesRunsToTheFarSide() {
        let a = fixed(20, 10)
        let wrap = RenderWrap(runAlignment: .end)
        attach(wrap, [a])
        let owner = layoutRoot(wrap, BoxConstraints(maxWidth: 100, minHeight: 50, maxHeight: 50))

        #expect(wrap.size.height == 50)
        #expect(wrap.boxOffset(of: a) == Offset(dx: 0, dy: 40))
        _ = owner
    }

    @Test func wrapCrossAlignmentEndPutsShorterChildrenAtTheRunEnd() {
        let short = fixed(20, 10)
        let tall = fixed(20, 30)
        let wrap = RenderWrap(crossAlignment: .end)
        attach(wrap, [short, tall])
        let owner = layoutRoot(wrap, BoxConstraints(maxWidth: 100, maxHeight: 100))

        #expect(wrap.boxOffset(of: short) == Offset(dx: 0, dy: 20))
        #expect(wrap.boxOffset(of: tall) == Offset(dx: 20, dy: 0))
        _ = owner
    }

    // MARK: FittedBox (P2-3)

    @Test func fittedBoxAlignsTheScaledChildWithItsAlignment() {
        let child = fixed(50, 20)
        let box = RenderFittedBox(fit: .none, alignment: .bottomLeft, child: child)
        let owner = layoutRoot(box, BoxConstraints(maxWidth: 100, maxHeight: 100))
        let place = box.placement()

        #expect(place.scaleX == 1)
        #expect(place.dx == 0)
        #expect(place.dy == 80)
        _ = owner
    }

    @Test func scaleDownNeverEnlargesASmallChild() {
        let child = fixed(50, 20)
        let box = RenderFittedBox(fit: .scaleDown, child: child)
        let owner = layoutRoot(box, BoxConstraints(maxWidth: 100, maxHeight: 100))
        let place = box.placement()

        #expect(place.scaleX == 1)
        #expect(place.scaleY == 1)
        #expect(place.dx == 25)
        #expect(place.dy == 40)
        _ = owner
    }

    @Test func scaleDownShrinksALargeChildLikeContain() {
        let child = fixed(200, 100)
        let box = RenderFittedBox(fit: .scaleDown, child: child)
        let owner = layoutRoot(box, BoxConstraints(maxWidth: 100, maxHeight: 100))
        let place = box.placement()

        #expect(place.scaleX == 0.5)
        #expect(place.dy == 25)
        _ = owner
    }

    // MARK: AspectRatio (P2-4)

    @Test func aspectRatioKeepsTheRatioWhenTheMinimumHeightAllowsIt() {
        let box = RenderAspectRatio(aspectRatio: 2)
        let owner = layoutRoot(box, BoxConstraints(minHeight: 30))

        #expect(box.size == Size(width: 60, height: 30))
        _ = owner
    }

    @Test func aspectRatioPrefersTheLargestWidthInsideBothLimits() {
        let box = RenderAspectRatio(aspectRatio: 2)
        let owner = layoutRoot(box, BoxConstraints(maxWidth: 100, minHeight: 20))

        #expect(box.size == Size(width: 100, height: 50))
        _ = owner
    }
}
