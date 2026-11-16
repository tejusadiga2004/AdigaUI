import AdigaFoundation
import AdigaPlatform
import Testing

@testable import AdigaFramework

/// Owner whose frames never run. Tests call `buildScope()` themselves.
@MainActor
private func makeOwner() -> BuildOwner {
    BuildOwner(scheduler: FrameScheduler(vsync: SchedulingFakeVsync(), runLoop: ManualRunLoop(), clock: FakeClock()))
}

@MainActor
private func children(_ element: Element) -> [Element] {
    (element as? MultiChildRenderObjectElement)?.children ?? []
}

/// Value read by `Reader` through the nearest `TestTheme`, with the count of its builds.
@MainActor
private final class ReadProbe {
    var builds = 0
    var seen: Int?
}

/// Inherited data: `value` is what descendants read.
@MainActor
private struct TestTheme: InheritedWidget {
    var key: Key? = nil
    var value: Int
    var child: (any Widget)?

    func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        (oldWidget as? TestTheme)?.value != value
    }
}

/// Reads `TestTheme` during build and records what it saw.
@MainActor
private struct Reader: ComponentWidget {
    let probe: ReadProbe

    func build(context: any BuildContext) -> any Widget {
        probe.builds += 1
        let theme = context.dependOnInheritedWidget(of: TestTheme.self)
        probe.seen = theme?.value
        return LeafWidget(tag: theme?.value ?? -1)
    }
}

/// Non-inherited proxy: passes its child through unchanged.
@MainActor
private struct Passthrough: ProxyWidget {
    var key: Key? = nil
    var child: (any Widget)?
}

/// A keyed component whose child is a single render leaf. Used to test moves of non-render elements.
@MainActor
private struct KeyedWrapper: ComponentWidget {
    var key: Key?
    var tag: Int

    func build(context: any BuildContext) -> any Widget {
        LeafWidget(tag: tag)
    }
}

@MainActor
@Suite struct ElementCoreTests {
    // MARK: E4-S1 keys

    @Test func keyKindsAreDistinct() {
        #expect(Key.value("a") == Key.value("a"))
        #expect(Key.unique() != Key.unique())
        #expect(Key.global().isGlobal)
        #expect(!Key.unique().isGlobal)
        #expect(!Key.value("a").isGlobal)
    }

    @Test func globalKeyLookupFindsTheMountedElement() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [LeafWidget(key: key, tag: 1)]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)

        #expect(owner.element(for: key) === children(root).first)
    }

    // MARK: E4-S2 lifecycle, slots, global-key reinsertion

    @Test func globalKeyMovesItsElementAndRenderObjectToAnotherParent() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            RowWidget(children: [LeafWidget(key: key, tag: 1)]),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(root)[0])[0]
        let leafObject = testRenderObject(of: leaf)

        root.update(
            RowWidget(children: [
                RowWidget(children: []),
                RowWidget(children: [LeafWidget(key: key, tag: 1)]),
            ]))

        let target = children(root)[1]
        #expect(children(target).first === leaf)
        #expect(leaf.mounted)
        #expect(!leaf.deactivated)
        #expect(leafObject?.parent === testRenderObject(of: target))
        #expect(owner.element(for: key) === leaf)
    }

    @Test func unreinsertedGlobalKeyElementIsUnmountedAtEndOfBuildScope() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [RowWidget(children: [LeafWidget(key: key, tag: 1)])]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(root)[0])[0]
        let leafObject = testRenderObject(of: leaf)

        root.update(RowWidget(children: [RowWidget(children: [])]))
        #expect(leaf.deactivated)
        #expect(leaf.mounted)
        #expect(leafObject?.parent == nil)

        owner.buildScope()

        #expect(!leaf.mounted)
        #expect(owner.element(for: key) == nil)
    }

    @Test func deactivatedSubtreeKeysAreUnregisteredAndRestoredOnReinsertion() {
        let owner = makeOwner()
        let rowKey = Key.global()
        let leafKey = Key.global()
        let root = RowWidget(children: [
            RowWidget(key: rowKey, children: [LeafWidget(key: leafKey, tag: 1)])
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(root)[0])[0]

        // The keyed row is dropped. Its keyed leaf is inside the deactivated subtree, so it is not live.
        root.update(RowWidget(children: [LeafWidget(tag: 2)]))
        #expect(owner.element(for: rowKey) == nil)
        #expect(owner.element(for: leafKey) == nil)
        #expect(leaf.mounted)

        // The row comes back under its key, and the leaf with it.
        let row = RowWidget(key: rowKey, children: [LeafWidget(key: leafKey, tag: 1)])
        root.update(RowWidget(children: [LeafWidget(tag: 2), row]))
        #expect(owner.element(for: leafKey) === leaf)
        #expect(children(children(root)[1]).first === leaf)
    }

    @Test func globalKeyUnderARemovedAncestorIsReinsertedWithItsState() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            RowWidget(children: [LeafWidget(key: key, tag: 1)]),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(root)[0])[0]

        // The keyed leaf sits under a keyless row that is dropped. It is deactivated, not unmounted.
        root.update(RowWidget(children: [LeafWidget(tag: 2), RowWidget(children: [])]))
        #expect(leaf.deactivated)
        #expect(leaf.mounted)

        // A later update in the same build scope puts the same key under another row.
        root.update(RowWidget(children: [LeafWidget(tag: 2), RowWidget(children: [LeafWidget(key: key, tag: 1)])]))
        owner.buildScope()

        let target = children(root)[1]
        #expect(children(target).first === leaf)
        #expect(leaf.mounted)
        #expect(!leaf.deactivated)
        #expect(owner.element(for: key) === leaf)
    }

    @Test func globalKeyUnderARemovedAncestorIsUnmountedIfNotReinserted() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            RowWidget(children: [LeafWidget(key: key, tag: 1)]),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(root)[0])[0]

        root.update(RowWidget(children: [LeafWidget(tag: 2), RowWidget(children: [])]))
        #expect(leaf.deactivated)

        owner.buildScope()

        #expect(!leaf.mounted)
        #expect(owner.element(for: key) == nil)
    }

    @Test func keyedComponentMovedBetweenRowsKeepsItsRenderObjectUnderTheNewRow() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            RowWidget(children: [KeyedWrapper(key: key, tag: 1)]),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let wrapper = children(children(root)[0])[0]
        let leafObject = testRenderObject(of: (wrapper as? ComponentElement)?.child)

        root.update(
            RowWidget(children: [
                RowWidget(children: []),
                RowWidget(children: [KeyedWrapper(key: key, tag: 1)]),
            ]))
        owner.buildScope()

        let target = children(root)[1]
        #expect(children(target).first === wrapper)
        #expect(leafObject?.parent === (target as? RenderObjectElement)?.renderObject)
    }

    @Test func globalKeyMovedToAnEarlierSiblingKeepsItsElement() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            RowWidget(children: []),
            RowWidget(children: [LeafWidget(key: key, tag: 1)]),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(root)[1])[0]

        root.update(
            RowWidget(children: [
                RowWidget(children: [LeafWidget(key: key, tag: 1)]),
                RowWidget(children: []),
            ]))
        owner.buildScope()

        #expect(children(children(root)[0]).first === leaf)
        #expect(leaf.mounted)
        #expect(!leaf.deactivated)
        #expect(owner.element(for: key) === leaf)
    }

    @Test func ordinaryElementIsUnmountedImmediately() {
        let owner = makeOwner()
        let root = RowWidget(children: [LeafWidget(key: .value("a"), tag: 1)]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(root)[0]

        root.update(RowWidget(children: []))

        #expect(!leaf.mounted)
        #expect(!leaf.deactivated)
    }

    @Test func findAncestorElementReturnsNearestMatch() {
        let root = RowWidget(children: [RowWidget(children: [LeafWidget(tag: 1)])]).createElement()
        root.mount(parent: nil, slot: nil)
        let leaf = children(children(root)[0])[0]

        let nearest = leaf.findAncestorElement(where: { $0 is MultiChildRenderObjectElement })
        #expect(nearest === children(root)[0])
        #expect(leaf.findAncestorElement(where: { $0 is ProxyElement }) == nil)
    }

    // MARK: E4-S3 inherited data and proxies

    @Test func readerSeesInheritedValueAndRebuildsOnChange() {
        let probe = ReadProbe()
        let root = TestTheme(value: 1, child: Reader(probe: probe)).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        #expect(probe.seen == 1)
        #expect(probe.builds == 1)

        root.update(TestTheme(value: 2, child: Reader(probe: probe)))

        #expect(probe.seen == 2)
        #expect(probe.builds == 2)
    }

    @Test func dependOnInheritedWidgetReturnsNilWithoutAncestor() {
        let probe = ReadProbe()
        let root = Reader(probe: probe).createElement()
        root.mount(parent: nil, slot: nil)

        #expect(probe.seen == nil)
        #expect(probe.builds == 1)
    }

    @Test func proxyElementPassesRenderParentThrough() {
        let root = RowWidget(children: [Passthrough(child: LeafWidget(tag: 7))]).createElement()
        root.mount(parent: nil, slot: nil)
        let proxy = children(root)[0]

        #expect(proxy is ProxyElement)
        #expect(testRenderObject(of: (proxy as? ProxyElement)?.child)?.tag == 7)
        #expect(
            testRenderObject(of: (proxy as? ProxyElement)?.child)?.parent
                === (root as? RenderObjectElement)?.renderObject)
    }

    // MARK: E4-S4 reconciliation

    @Test func prefixAndSuffixSyncKeepsMatchingElements() {
        let root = RowWidget(children: [
            LeafWidget(key: .value("a"), tag: 1),
            LeafWidget(key: .value("b"), tag: 2),
            LeafWidget(key: .value("c"), tag: 3),
            LeafWidget(key: .value("d"), tag: 4),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        let before = children(root)

        root.update(
            RowWidget(children: [
                LeafWidget(key: .value("a"), tag: 1),
                LeafWidget(key: .value("x"), tag: 9),
                LeafWidget(key: .value("c"), tag: 3),
                LeafWidget(key: .value("d"), tag: 4),
            ]))

        let after = children(root)
        #expect(after.count == 4)
        #expect(after[0] === before[0])
        #expect(after[2] === before[2])
        #expect(after[3] === before[3])
        #expect(!before[1].mounted)
        #expect(after.map(\.slot) == [0, 1, 2, 3])
        #expect(testRenderObject(of: after[1])?.tag == 9)
    }

    // MARK: E4-S5 builder DSL

    @Test func resultBuilderHandlesBlocksConditionalsAndLoops() {
        let showExtra = true
        let column = Column {
            LeafWidget(tag: 1)
            if showExtra {
                LeafWidget(tag: 2)
            }
            if !showExtra {
                LeafWidget(tag: 9)
            }
            if showExtra {
                LeafWidget(tag: 3)
            } else {
                LeafWidget(tag: 8)
            }
            for index in 0..<2 {
                LeafWidget(tag: 10 + index)
            }
        }

        let tags = column.children.compactMap { ($0 as? LeafWidget)?.tag }
        #expect(tags == [1, 2, 3, 10, 11])
    }

    @Test func modifiersWrapTheWidget() {
        let padded = LeafWidget(tag: 4).padding(EdgeInsets(top: 1, left: 2, bottom: 3, right: 4))
        let sized = LeafWidget(tag: 5).sized(width: 10)

        #expect(padded is Padding)
        #expect(sized is SizedBox)
    }
}
