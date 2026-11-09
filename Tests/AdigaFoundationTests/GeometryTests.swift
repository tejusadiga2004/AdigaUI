import Testing
@testable import AdigaFoundation

@Suite struct RectTests {
    @Test func intersectAndUnion() {
        let a = Rect.fromLTWH(0, 0, 10, 10)
        let b = Rect.fromLTWH(5, 5, 10, 10)
        #expect(a.intersect(b) == Rect.fromLTWH(5, 5, 5, 5))
        #expect(a.union(b) == Rect.fromLTWH(0, 0, 15, 15))
        #expect(a.intersect(Rect.fromLTWH(100, 100, 1, 1)).isEmpty)
    }

    @Test func containsIsHalfOpen() {
        let r = Rect.fromLTWH(0, 0, 10, 10)
        #expect(r.contains(Offset(dx: 0, dy: 0)))
        #expect(r.contains(Offset(dx: 9.99, dy: 9.99)))
        #expect(!r.contains(Offset(dx: 10, dy: 5)))
        #expect(!r.contains(Offset(dx: 5, dy: 10)))
    }
}

@Suite struct RRectTests {
    @Test func scalesRadiiToFit() {
        // Left-side radii (40 + 40) exceed the 50pt height, so every radius scales by 50/80.
        let rr = RRect(rect: .fromLTWH(0, 0, 100, 50), radius: 40).scaledToFit
        #expect(rr.topLeft == Radius.circular(25))
        #expect(rr.bottomLeft == Radius.circular(25))
    }

    @Test func containsRoundedCorner() {
        let rr = RRect(rect: .fromLTWH(0, 0, 100, 100), radius: 20)
        #expect(!rr.contains(Offset(dx: 1, dy: 1)), "corner lies outside the arc")
        #expect(rr.contains(Offset(dx: 10, dy: 10)), "inside the arc")
        #expect(rr.contains(Offset(dx: 50, dy: 50)))
    }
}

@Suite struct AlignmentAndInsetsTests {
    @Test func centerInscribes() {
        let r = Alignment.center.inscribe(Size(width: 20, height: 10), in: .fromLTWH(0, 0, 100, 100))
        #expect(r == .fromLTWH(40, 45, 20, 10))
        #expect(Alignment.bottomRight.inscribe(Size(width: 20, height: 10), in: .fromLTWH(0, 0, 100, 100))
            == .fromLTWH(80, 90, 20, 10))
    }

    @Test func edgeInsetsDeflate() {
        let inner = EdgeInsets(top: 1, left: 2, bottom: 3, right: 4).deflate(.fromLTWH(0, 0, 100, 50))
        #expect(inner == Rect(left: 2, top: 1, right: 96, bottom: 47))
    }
}

@Suite struct Matrix4Tests {
    private func near(_ a: Offset, _ b: Offset, _ tol: Double = 1e-9) -> Bool {
        abs(a.dx - b.dx) < tol && abs(a.dy - b.dy) < tol
    }

    @Test func translationThenScale() {
        let m = Matrix4.translation(10, 20) * Matrix4.scale(2, 3)
        #expect(near(m.transformPoint(Offset(dx: 1, dy: 1)), Offset(dx: 12, dy: 23)))
    }

    @Test func inverseRoundTrip() throws {
        let m = Matrix4.translation(10, 20) * Matrix4.scale(2, 3) * Matrix4.rotationZ(0.3)
        let inv = try #require(m.inverted())
        let p = Offset(dx: 4, dy: 5)
        #expect(near(inv.transformPoint(m.transformPoint(p)), p))
    }

    @Test func singularHasNoInverse() {
        #expect(Matrix4.scale(0, 1).inverted() == nil)
    }

    @Test func transformRectBoundingBox() {
        #expect(Matrix4.scale(2, 2).transformRect(.fromLTWH(0, 0, 10, 10)) == .fromLTWH(0, 0, 20, 20))
    }
}

@Suite struct ColorTests {
    @Test func hexParsing() {
        #expect(Color(hex: "#FF0000") == Color(value: 0xFFFF_0000))
        #expect(Color(hex: "80FF0000") == Color(value: 0x80FF_0000))
        #expect(Color(hex: "#12") == nil)
        #expect(Color(hex: "#GG0000") == nil)
    }

    @Test func components() {
        let c = Color(alpha: 0x80, red: 1, green: 2, blue: 3)
        #expect(c.alpha == 0x80)
        #expect(c.red == 1)
        #expect(c.green == 2)
        #expect(c.blue == 3)
    }

    @Test func withOpacityRounds() {
        #expect(Color.black.withOpacity(0.5).alpha == 128)
        #expect(Color.black.withOpacity(2).alpha == 255)
    }
}
