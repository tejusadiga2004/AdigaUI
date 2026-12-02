import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// Corner radii, per-side borders, gradients and foreground decorations (core widget plan, Phase 3: P3-1, P3-2, P3-3,
/// P3-6). Each check reads the recorded picture, so it tests what is drawn, not only the render object's fields.
@MainActor
@Suite struct Phase3PaintTests {
    private func commands(_ box: RenderBox, _ size: BoxConstraints) -> [DrawCommand] {
        let (owner, picture) = coreFrame(box, size)
        _ = owner
        return picture?.commands ?? []
    }

    // MARK: Corner radii (P3-1)

    @Test func cornerRadiiRoundOnlyTheNamedCorners() {
        let box = RenderDecoratedBox(color: Colors.red, cornerRadii: CornerRadii(topLeft: 10))
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        let rounded = drawn.compactMap { command -> RRect? in
            if case .drawRRect(let rrect, _) = command { return rrect }
            return nil
        }
        #expect(rounded.count == 1)
        #expect(rounded.first?.topLeft == Radius.circular(10))
        #expect(rounded.first?.bottomRight == Radius.circular(0))
    }

    @Test func uniformRadiusStillRoundsEveryCorner() {
        let box = RenderDecoratedBox(color: Colors.red, cornerRadius: 6)
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        let rounded = drawn.compactMap { command -> RRect? in
            if case .drawRRect(let rrect, _) = command { return rrect }
            return nil
        }
        #expect(rounded.first?.bottomLeft == Radius.circular(6))
        #expect(rounded.first?.topRight == Radius.circular(6))
    }

    // MARK: Per-side borders (P3-2)

    @Test func differentEdgesAreFilledBandsAlongEachSide() {
        let box = RenderDecoratedBox(
            sides: BorderSides(
                top: BorderSide(width: 2, color: Colors.blue),
                left: BorderSide(width: 4, color: Colors.green)))
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        #expect(drawn.contains(.drawRect(Rect.fromLTWH(0, 0, 50, 2), Paint(color: Colors.blue))))
        #expect(drawn.contains(.drawRect(Rect.fromLTWH(0, 0, 4, 30), Paint(color: Colors.green))))
        // The right and bottom edges have no width, so they draw nothing.
        #expect(drawn.count == 2)
    }

    @Test func uniformEdgesUseTheSingleStrokeAsBefore() {
        let box = RenderDecoratedBox(sides: .all(BorderSide(width: 2, color: Colors.black)))
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        let strokes = drawn.filter { command in
            if case .drawRRect(_, let paint) = command { return paint.style == .stroke }
            return false
        }
        #expect(strokes.count == 1)
        #expect(strokes.first.map { command -> Double? in
            if case .drawRRect(_, let paint) = command { return paint.strokeWidth }
            return nil
        } == 2)
    }

    // MARK: Gradients (P3-3)

    @Test func gradientReplacesTheSolidFill() {
        let gradient = LinearGradient(begin: .topLeft, end: .bottomRight, colors: [Colors.red, Colors.blue])
        let box = RenderDecoratedBox(gradient: gradient)
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        let expected = Paint(
            color: .black,
            shader: .linearGradient(
                from: Offset(dx: 0, dy: 0), to: Offset(dx: 50, dy: 30),
                colors: [Colors.red, Colors.blue], stops: [0, 1], tileMode: .clamp))
        #expect(drawn.contains(.drawRect(Rect.fromLTWH(0, 0, 50, 30), expected)))
    }

    @Test func gradientStopsCanBeGiven() {
        let gradient = LinearGradient(
            begin: .centerLeft, end: .centerRight, colors: [Colors.red, Colors.blue, Colors.green],
            stops: [0, 0.25, 1])
        let shader = gradient.shader(in: Rect.fromLTWH(0, 0, 100, 10))

        #expect(
            shader
                == .linearGradient(
                    from: Offset(dx: 0, dy: 5), to: Offset(dx: 100, dy: 5),
                    colors: [Colors.red, Colors.blue, Colors.green], stops: [0, 0.25, 1], tileMode: .clamp))
    }

    @Test func radialGradientCentresOnTheAlignmentWithTheShorterSideAsRadius() {
        let gradient = RadialGradient(colors: [Colors.red, Colors.blue])
        let box = RenderDecoratedBox(radialGradient: gradient)
        let drawn = commands(box, .tightFor(width: 60, height: 40))

        let expected = Paint(
            color: .black,
            shader: .radialGradient(
                center: Offset(dx: 30, dy: 20), radius: 20, colors: [Colors.red, Colors.blue], stops: [0, 1],
                tileMode: .clamp))
        #expect(drawn.contains(.drawRect(Rect.fromLTWH(0, 0, 60, 40), expected)))
    }

    @Test func sweepGradientKeepsItsAnglesAndCentre() {
        let gradient = SweepGradient(
            center: .topLeft, startAngle: 0, endAngle: Double.pi / 2, colors: [Colors.red, Colors.blue])
        let shader = gradient.shader(in: Rect.fromLTWH(10, 20, 100, 50))

        #expect(
            shader
                == .sweepGradient(
                    center: Offset(dx: 10, dy: 20), startAngle: 0, endAngle: Double.pi / 2,
                    colors: [Colors.red, Colors.blue], stops: [0, 1]))
    }

    @Test func linearGradientTakesPrecedenceOverRadialAndSweep() {
        let box = RenderDecoratedBox(
            gradient: LinearGradient(colors: [Colors.red, Colors.blue]),
            radialGradient: RadialGradient(colors: [Colors.green, Colors.blue]),
            sweepGradient: SweepGradient(colors: [Colors.green, Colors.blue]))
        let drawn = commands(box, .tightFor(width: 20, height: 20))

        let shaders = drawn.compactMap { command -> Shader? in
            if case .drawRect(_, let paint) = command { return paint.shader }
            return nil
        }
        #expect(shaders.count == 1)
        if case .linearGradient = shaders.first {} else {
            Issue.record("the linear gradient should be the only fill")
        }
    }

    // MARK: Foreground decorations (P3-6)

    @Test func backgroundDecorationIsPaintedUnderTheChild() {
        let box = RenderDecoratedBox(color: Colors.red, child: RenderColoredBox(color: Colors.blue))
        let drawn = commands(box, .tightFor(width: 20, height: 20))

        let red = drawn.firstIndex(of: .drawRect(Rect.fromLTWH(0, 0, 20, 20), Paint(color: Colors.red)))
        let blue = drawn.firstIndex(of: .drawRect(Rect.fromLTWH(0, 0, 20, 20), Paint(color: Colors.blue)))
        #expect(red != nil && blue != nil && red! < blue!)
    }

    @Test func foregroundDecorationIsPaintedOverTheChild() {
        let box = RenderDecoratedBox(
            color: Colors.red, paintsForeground: true, child: RenderColoredBox(color: Colors.blue))
        let drawn = commands(box, .tightFor(width: 20, height: 20))

        let red = drawn.firstIndex(of: .drawRect(Rect.fromLTWH(0, 0, 20, 20), Paint(color: Colors.red)))
        let blue = drawn.firstIndex(of: .drawRect(Rect.fromLTWH(0, 0, 20, 20), Paint(color: Colors.blue)))
        #expect(red != nil && blue != nil && blue! < red!)
    }
}
