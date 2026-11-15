import Testing

@testable import AdigaFramework

@MainActor
private func rowChildren(_ element: Element) -> [Element] {
    (element as? MultiChildRenderObjectElement)?.children ?? []
}

@MainActor
@Suite struct ElementReconciliationTests {
    @Test func keyedReorderKeepsIdentityAndSlots() throws {
        let root = mountRoot(
            RowWidget(children: [
                LeafWidget(key: .value("a"), tag: 1),
                LeafWidget(key: .value("b"), tag: 2),
                LeafWidget(key: .value("c"), tag: 3),
            ]))
        let before = rowChildren(root)
        let objectsBefore = before.map { testRenderObject(of: $0) }

        root.update(
            RowWidget(children: [
                LeafWidget(key: .value("c"), tag: 30),
                LeafWidget(key: .value("a"), tag: 10),
                LeafWidget(key: .value("b"), tag: 20),
            ]))

        let after = rowChildren(root)
        #expect(after.count == 3)
        #expect(after[0] === before[2])
        #expect(after[1] === before[0])
        #expect(after[2] === before[1])
        #expect(testRenderObject(of: after[0]) === objectsBefore[2])
        #expect(testRenderObject(of: after[1])?.tag == 10)
        #expect(after.map(\.slot) == [0, 1, 2])
        #expect(after.allSatisfy { $0.mounted })
    }

    @Test func keyedInsertAndRemoveInMiddle() {
        let root = mountRoot(
            RowWidget(children: [
                LeafWidget(key: .value(1), tag: 1),
                LeafWidget(key: .value(2), tag: 2),
                LeafWidget(key: .value(3), tag: 3),
                LeafWidget(key: .value(4), tag: 4),
            ]))
        let before = rowChildren(root)

        root.update(
            RowWidget(children: [
                LeafWidget(key: .value(1), tag: 1),
                LeafWidget(key: .value(5), tag: 5),
                LeafWidget(key: .value(3), tag: 3),
            ]))

        let after = rowChildren(root)
        #expect(after.count == 3)
        #expect(after[0] === before[0])
        #expect(after[1] !== before[1])
        #expect(after[1].mounted)
        #expect(after[2] === before[2])
        #expect(!before[1].mounted)
        #expect(!before[3].mounted)
    }

    @Test func trailingRemovalUnmountsTail() throws {
        let root = mountRoot(
            RowWidget(children: [
                LeafWidget(tag: 1), LeafWidget(tag: 2), LeafWidget(tag: 3),
            ]))
        let before = rowChildren(root)
        let tailObject = try #require(testRenderObject(of: before[2]))

        root.update(RowWidget(children: [LeafWidget(tag: 1)]))

        let after = rowChildren(root)
        #expect(after.count == 1)
        #expect(after[0] === before[0])
        #expect(!before[1].mounted)
        #expect(!before[2].mounted)
        #expect(tailObject.parent == nil)
    }

    @Test func unkeyedChildrenMatchByPositionAndInsertAtEnd() {
        let root = mountRoot(RowWidget(children: [LeafWidget(tag: 1), LeafWidget(tag: 2)]))
        let before = rowChildren(root)

        root.update(RowWidget(children: [LeafWidget(tag: 5), LeafWidget(tag: 6), LeafWidget(tag: 7)]))

        let after = rowChildren(root)
        #expect(after.count == 3)
        #expect(after[0] === before[0])
        #expect(after[1] === before[1])
        #expect(after[0].slot == 0)
        #expect(after[2].slot == 2)
        #expect(after[2].mounted)
        #expect(testRenderObject(of: after[1])?.tag == 6)
    }

    @Test func unkeyedTypeMismatchInMiddleReplacesOnlyTheMismatch() {
        let root = mountRoot(RowWidget(children: [LeafWidget(tag: 1), BoxWidget()]))
        let before = rowChildren(root)

        root.update(RowWidget(children: [BoxWidget(), LeafWidget(tag: 2)]))

        let after = rowChildren(root)
        #expect(after.count == 2)
        #expect(after[0] === before[1])
        #expect(after[1] !== before[0])
        #expect(after[1] is LeafRenderObjectElement)
        #expect(!before[0].mounted)
    }
}
