import Testing
@testable import AdigaGraphics
import AdigaFoundation

@Suite struct PathTests {
    @Test func addRectFlattensToClosedQuad() {
        var path = Path()
        path.addRect(.fromLTWH(0, 0, 10, 5))
        let lines = path.flattened()
        #expect(lines.count == 1)
        #expect(lines.first?.isClosed == true)
        #expect(lines.first?.points.count == 4)
    }

    @Test func quadraticCurveFlattensToSegments() {
        var path = Path()
        path.moveTo(Offset(dx: 0, dy: 0))
        path.quadraticTo(control: Offset(dx: 5, dy: 10), to: Offset(dx: 10, dy: 0))
        let points = path.flattened()[0].points
        #expect(points.count == 1 + Path.segmentsPerCurve)
        #expect(points.last == Offset(dx: 10, dy: 0))
    }

    @Test func controlBoundsIncludeControlPoints() {
        var path = Path()
        path.moveTo(Offset(dx: 0, dy: 0))
        path.cubicTo(control1: Offset(dx: 0, dy: 50), control2: Offset(dx: 10, dy: 50), to: Offset(dx: 10, dy: 0))
        #expect(path.controlBounds == .fromLTWH(0, 0, 10, 50))
    }

    @Test func closeReturnsToSubpathStart() {
        var path = Path()
        path.moveTo(Offset(dx: 1, dy: 1))
        path.lineTo(Offset(dx: 5, dy: 1))
        path.close()
        path.lineTo(Offset(dx: 5, dy: 5))
        let lines = path.flattened()
        #expect(lines.count == 2)
        #expect(lines.count == 2 && lines[1].points.first == Offset(dx: 1, dy: 1))
    }
}

@Suite struct CanvasTests {
    @Test func finishClosesUnbalancedSaves() {
        var canvas = Canvas()
        canvas.save()
        canvas.save()
        let picture = canvas.finish()
        #expect(picture.commands.filter { $0 == .save }.count == 2)
        #expect(picture.commands.filter { $0 == .restore }.count == 2)
    }

    @Test func restoreWithoutSaveIsIgnored() {
        var canvas = Canvas()
        canvas.restore()
        #expect(canvas.finish().isEmpty)
    }
}

@Suite struct LayerTests {
    @Test func offsetAndClipFlattenInOrder() {
        let red = Picture(commands: [.drawRect(.fromLTWH(0, 0, 5, 5), Paint(color: .black))])
        let layer = Layer.offset(Offset(dx: 10, dy: 20), [
            .clip(.fromLTWH(0, 0, 50, 50), [.picture(red)]),
        ])
        #expect(layer.flatten().commands == [
            .save,
            .translate(Offset(dx: 10, dy: 20)),
            .save,
            .clipRect(.fromLTWH(0, 0, 50, 50)),
            .drawRect(.fromLTWH(0, 0, 5, 5), Paint(color: .black)),
            .restore,
            .restore,
        ])
    }
}
