import Testing

@testable import AdigaFramework

@MainActor
@Suite struct ElementTests {
    @Test func mountCreatesElementTree() throws {
        let root = mountRoot(
            RowWidget(children: [LeafWidget(tag: 1), BoxWidget(child: LeafWidget(tag: 2))]))

        let row = try #require(root as? MultiChildRenderObjectElement)
        #expect(root.mounted)
        #expect(row.children.count == 2)
        #expect(row.children[0] is LeafRenderObjectElement)
        #expect(row.children[0].slot == 0)
        #expect(row.children[1].slot == 1)

        let box = try #require(row.children[1] as? SingleChildRenderObjectElement)
        let boxChild = try #require(box.child)
        #expect(boxChild is LeafRenderObjectElement)
        #expect(boxChild.mounted)
        #expect(boxChild.parent === box)
        #expect(boxChild.findAncestorRenderObject() === box.renderObject)
    }

    @Test func renderObjectWidgetAttachesToRenderParent() throws {
        let root = mountRoot(RowWidget(children: [LeafWidget(tag: 1)]))
        let rowObject = try #require(testRenderObject(of: root))
        let leafObject = try #require(testRenderObject(of: (root as? MultiChildRenderObjectElement)?.children.first))

        #expect(rowObject.parent == nil)
        #expect(leafObject.parent === rowObject)
        #expect(leafObject.tag == 1)
    }

    @Test func componentWidgetPassesRenderParentThroughToLeaf() throws {
        let root = mountRoot(RowWidget(children: [CountingWidget(inner: LeafWidget(tag: 3))]))
        let rowObject = try #require(testRenderObject(of: root))
        let leafObject = try #require(
            testRenderObject(
                of: (root as? MultiChildRenderObjectElement)?.children.first.flatMap {
                    ($0 as? ComponentElement)?.child
                }))

        #expect(leafObject.parent === rowObject)
    }

    @Test func componentBuildsChildAndRebuilds() throws {
        let counter = BuildCounter()
        let root = mountRoot(CountingWidget(counter: counter, inner: LeafWidget(tag: 7)))
        let component = try #require(root as? ComponentElement)
        let child = try #require(component.child)

        #expect(counter.count == 1)
        #expect(testRenderObject(of: child)?.tag == 7)

        component.rebuild()
        #expect(counter.count == 2)
        #expect(component.child === child)
    }

    @Test func updateWithNewWidgetRebuildsComponent() throws {
        let counter = BuildCounter()
        let root = mountRoot(CountingWidget(counter: counter, inner: LeafWidget(tag: 1)))
        let component = try #require(root as? ComponentElement)
        let child = try #require(component.child)

        root.update(CountingWidget(counter: counter, inner: LeafWidget(tag: 2)))

        #expect(counter.count == 2)
        #expect(component.child === child)
        #expect(testRenderObject(of: child)?.tag == 2)
    }

    @Test func unmountRemovesRenderChild() throws {
        let root = mountRoot(RowWidget(children: [LeafWidget(tag: 1), LeafWidget(tag: 2)]))
        let row = try #require(root as? MultiChildRenderObjectElement)
        let rowObject = try #require(testRenderObject(of: root))
        let leafElement = row.children[0]
        let leafObject = try #require(testRenderObject(of: leafElement))
        #expect(leafObject.parent === rowObject)

        root.unmount()

        #expect(!root.mounted)
        #expect(!leafElement.mounted)
        #expect(leafObject.parent == nil)
        #expect(row.children.isEmpty)
    }

    @Test func sameTypeAndKeyUpdatesInPlace() throws {
        let root = mountRoot(BoxWidget(child: LeafWidget(tag: 1)))
        let box = try #require(root as? SingleChildRenderObjectElement)
        let child = try #require(box.child)
        let leafObject = try #require(testRenderObject(of: child))

        root.update(BoxWidget(child: LeafWidget(tag: 2)))

        #expect(box.child === child)
        #expect(child.mounted)
        #expect(leafObject.tag == 2)
        #expect(testRenderObject(of: box.child) === leafObject)
    }

    @Test func changedTypeReplacesElement() throws {
        let root = mountRoot(BoxWidget(child: LeafWidget(tag: 1)))
        let box = try #require(root as? SingleChildRenderObjectElement)
        let oldChild = try #require(box.child)
        let oldObject = try #require(testRenderObject(of: oldChild))

        root.update(BoxWidget(child: RowWidget()))

        let newChild = try #require(box.child)
        #expect(newChild !== oldChild)
        #expect(newChild is MultiChildRenderObjectElement)
        #expect(!oldChild.mounted)
        #expect(oldObject.parent == nil)
    }

    @Test func changedKeyReplacesElement() throws {
        let root = mountRoot(BoxWidget(child: LeafWidget(key: .value(1), tag: 1)))
        let box = try #require(root as? SingleChildRenderObjectElement)
        let oldChild = try #require(box.child)

        root.update(BoxWidget(child: LeafWidget(key: .value(2), tag: 1)))

        #expect(box.child !== oldChild)
        #expect(!oldChild.mounted)
    }
}
