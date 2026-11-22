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

/// A keyed component whose build returns its child, so the child is its only element child.
@MainActor
private struct Holder: ComponentWidget {
    var key: Key? = nil
    var child: any Widget

    func build(context: any BuildContext) -> any Widget {
        child
    }
}

/// Chooses between a keyed leaf and a sized box. Flipping it changes the child on the next rebuild.
@MainActor
private final class LeafSwitch {
    var showsLeaf = false
}

@MainActor
private struct LeafOrBox: ComponentWidget {
    var key: Key? = nil
    let probe: LeafSwitch
    let leafKey: Key

    func build(context: any BuildContext) -> any Widget {
        probe.showsLeaf ? LeafWidget(key: leafKey, tag: 1) : SizedBox(width: 1, height: 1)
    }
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

    @Test func globalKeyNestedUnderADroppedGlobalKeyAncestorKeepsItsElement() {
        let owner = makeOwner()
        let outerKey = Key.global()
        let innerKey = Key.global()
        let root = RowWidget(children: [
            RowWidget(key: outerKey, children: [LeafWidget(key: innerKey, tag: 1)]),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(root)[0])[0]

        // The keyed outer row is dropped. Its keyed descendant must be deactivated with it, so the same build
        // scope can reinsert that element instead of creating a new one.
        root.update(RowWidget(children: [LeafWidget(tag: 2), RowWidget(children: [])]))
        #expect(leaf.deactivated)

        let reinserted = RowWidget(children: [LeafWidget(key: innerKey, tag: 1)])
        root.update(RowWidget(children: [LeafWidget(tag: 2), reinserted]))
        owner.buildScope()

        #expect(children(children(root)[1]).first === leaf)
        #expect(leaf.mounted)
        #expect(!leaf.deactivated)
        #expect(owner.element(for: innerKey) === leaf)
    }

    @Test func globalKeyTwoLevelsUnderADroppedGlobalKeyAncestorKeepsItsElement() {
        let owner = makeOwner()
        let outerKey = Key.global()
        let middleKey = Key.global()
        let innerKey = Key.global()
        let innerRow = RowWidget(key: middleKey, children: [LeafWidget(key: innerKey, tag: 1)])
        let root = RowWidget(children: [
            RowWidget(key: outerKey, children: [innerRow]),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(children(root)[0])[0])[0]

        // Both global ancestors are dropped. The innermost global key must be deactivated, not unregistered.
        root.update(RowWidget(children: [LeafWidget(tag: 2), RowWidget(children: [])]))
        #expect(leaf.deactivated)

        let reinserted = RowWidget(children: [LeafWidget(key: innerKey, tag: 1)])
        root.update(RowWidget(children: [LeafWidget(tag: 2), reinserted]))
        owner.buildScope()

        #expect(children(children(root)[1]).first === leaf)
        #expect(leaf.mounted)
        #expect(!leaf.deactivated)
        #expect(owner.element(for: innerKey) === leaf)
    }

    @Test func globalKeyNestedUnderAStolenGlobalKeyKeepsItsElement() {
        let owner = makeOwner()
        let stolenKey = Key.global()
        let innerKey = Key.global()
        let root = RowWidget(children: [
            RowWidget(children: []),
            RowWidget(children: [RowWidget(key: stolenKey, children: [LeafWidget(key: innerKey, tag: 1)])]),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(children(children(root)[1])[0])[0]

        // The first row takes the stolen global key from the second row, then reinserts its nested key in the same scope.
        let stolenRow = RowWidget(key: stolenKey, children: [LeafWidget(key: innerKey, tag: 1)])
        let stealingRow = RowWidget(children: [stolenRow])
        root.update(RowWidget(children: [stealingRow, RowWidget(children: [])]))
        owner.buildScope()

        #expect(children(children(children(root)[0])[0]).first === leaf)
        #expect(leaf.mounted)
        #expect(!leaf.deactivated)
        #expect(owner.element(for: innerKey) === leaf)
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

    @Test func globalKeyStolenFromAProxyParentKeepsItsElement() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            Passthrough(child: LeafWidget(key: key, tag: 1)),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = (children(root)[0] as? ProxyElement)?.child

        root.update(
            RowWidget(children: [
                RowWidget(children: [LeafWidget(key: key, tag: 1)]),
                Passthrough(child: nil),
            ]))
        owner.buildScope()

        #expect(leaf != nil)
        #expect(children(children(root)[0]).first === leaf)
        #expect(leaf?.mounted == true)
        #expect(leaf?.deactivated == false)
        #expect(owner.element(for: key) === leaf)
    }

    @Test func globalKeyStolenFromAComponentParentKeepsItsElement() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            Holder(child: LeafWidget(key: key, tag: 1)),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = (children(root)[0] as? ComponentElement)?.child

        root.update(
            RowWidget(children: [
                RowWidget(children: [LeafWidget(key: key, tag: 1)]),
                Holder(child: SizedBox(width: 1, height: 1)),
            ]))
        owner.buildScope()

        #expect(leaf != nil)
        #expect(children(children(root)[0]).first === leaf)
        #expect(leaf?.mounted == true)
        #expect(leaf?.deactivated == false)
        #expect(owner.element(for: key) === leaf)
    }

    @Test func globalKeyStolenFromASingleChildParentKeepsItsElement() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            SizedBox(width: 10, height: 10, child: LeafWidget(key: key, tag: 1)),
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = (children(root)[0] as? SingleChildRenderObjectElement)?.child

        root.update(
            RowWidget(children: [
                RowWidget(children: [LeafWidget(key: key, tag: 1)]),
                SizedBox(width: 10, height: 10),
            ]))
        owner.buildScope()

        #expect(leaf != nil)
        #expect(children(children(root)[0]).first === leaf)
        #expect(leaf?.mounted == true)
        #expect(leaf?.deactivated == false)
        #expect(owner.element(for: key) === leaf)
    }

    @Test func globalKeyStolenFromALayoutBuilderParentKeepsItsElement() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            LayoutBuilder { _, _ in LeafWidget(key: key, tag: 1) },
            RowWidget(children: []),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let builder = children(root)[0]
        guard let box = (builder as? RenderObjectElement)?.renderObject as? RenderLayoutBuilder else {
            Issue.record("root must be a RenderLayoutBuilder")
            return
        }
        // The builder only builds its child after it is laid out with constraints.
        box.layout(.tight(Size(width: 100, height: 50)))
        owner.buildScope()
        var leaf: Element?
        builder.visitChildren { leaf = $0 }
        #expect(leaf != nil)

        root.update(
            RowWidget(children: [
                RowWidget(children: [LeafWidget(key: key, tag: 1)]),
                RowWidget(children: []),
            ]))
        owner.buildScope()

        #expect(children(children(root)[0]).first === leaf)
        #expect(leaf?.mounted == true)
        #expect(leaf?.deactivated == false)
        #expect(owner.element(for: key) === leaf)
    }

    @Test func reactivatedRenderObjectTakesItsPositionAmongSiblings() {
        let owner = makeOwner()
        let leafKey = Key.global()
        let first = LeafSwitch()
        first.showsLeaf = true
        let second = LeafSwitch()
        let root = RowWidget(children: [
            LeafWidget(tag: 9),
            LeafOrBox(probe: first, leafKey: leafKey),
            LeafOrBox(probe: second, leafKey: leafKey),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let firstComponent = children(root)[1]
        let secondComponent = children(root)[2]
        let leafObject = testRenderObject(of: (firstComponent as? ComponentElement)?.child)

        // The first component drops the leaf and the second takes it. Only the two components rebuild.
        first.showsLeaf = false
        second.showsLeaf = true
        firstComponent.markNeedsBuild()
        secondComponent.markNeedsBuild()
        owner.buildScope()

        let order = (root as? RenderObjectElement)?.renderObject?.renderChildren ?? []
        let firstChild = (firstComponent as? ComponentElement)?.child as? RenderObjectElement
        #expect(order.count == 3)
        #expect(order.first === testRenderObject(of: children(root)[0]))
        #expect(order.count == 3 && order[1] === firstChild?.renderObject)
        #expect(order.count == 3 && order[2] === leafObject)
    }

    @Test func reactivatedRenderObjectCountsRenderSiblingsNotElementSiblings() {
        let owner = makeOwner()
        let leafKey = Key.global()
        let first = LeafSwitch()
        first.showsLeaf = true
        let second = LeafSwitch()
        // The first child produces no render object, so element positions and render positions differ.
        let root = RowWidget(children: [
            Passthrough(child: nil),
            LeafOrBox(probe: first, leafKey: leafKey),
            LeafOrBox(probe: second, leafKey: leafKey),
            LeafWidget(tag: 9),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let firstComponent = children(root)[1]
        let secondComponent = children(root)[2]
        let leafObject = testRenderObject(of: (firstComponent as? ComponentElement)?.child)
        let trailing = testRenderObject(of: children(root)[3])

        first.showsLeaf = false
        second.showsLeaf = true
        firstComponent.markNeedsBuild()
        secondComponent.markNeedsBuild()
        owner.buildScope()

        // The leaf goes between the first component's box and the trailing sibling. Its element position (2) would put
        // it after the trailing sibling, so only the render position (1) gives this order.
        let order = (root as? RenderObjectElement)?.renderObject?.renderChildren ?? []
        let firstChild = (firstComponent as? ComponentElement)?.child as? RenderObjectElement
        #expect(order.count == 3)
        #expect(order.count == 3 && order[0] === firstChild?.renderObject)
        #expect(order.count == 3 && order[1] === leafObject)
        #expect(order.count == 3 && order[2] === trailing)
    }

    @Test func reactivatedRenderObjectUnderAPassthroughCountsEarlierRenderSiblings() {
        let owner = makeOwner()
        let leafKey = Key.global()
        let first = LeafSwitch()
        first.showsLeaf = true
        let second = LeafSwitch()
        // Regression guard for the nil-slot path, not for the slot change. Each Passthrough passes no slot down, so the
        // leaf finds its index by walking up to the row, and that walk already counts render objects before and after
        // the fix. The case that fails before the fix is reactivatedRenderObjectCountsRenderSiblingsNotElementSiblings.
        let root = RowWidget(children: [
            Passthrough(child: nil),
            LeafWidget(tag: 9),
            Passthrough(child: LeafOrBox(probe: first, leafKey: leafKey)),
            Passthrough(child: LeafOrBox(probe: second, leafKey: leafKey)),
            LeafWidget(tag: 8),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let nine = testRenderObject(of: children(root)[1])
        let firstComponent = (children(root)[2] as? ProxyElement)?.child
        let secondComponent = (children(root)[3] as? ProxyElement)?.child
        let leafObject = testRenderObject(of: (firstComponent as? ComponentElement)?.child)
        let trailing = testRenderObject(of: children(root)[4])

        first.showsLeaf = false
        second.showsLeaf = true
        firstComponent?.markNeedsBuild()
        secondComponent?.markNeedsBuild()
        owner.buildScope()

        let order = (root as? RenderObjectElement)?.renderObject?.renderChildren ?? []
        let firstBox = (firstComponent as? ComponentElement)?.child as? RenderObjectElement
        #expect(order.count == 4)
        #expect(order.count == 4 && order[0] === nine)
        #expect(order.count == 4 && order[1] === firstBox?.renderObject)
        #expect(order.count == 4 && order[2] === leafObject)
        #expect(order.count == 4 && order[3] === trailing)
    }

    @Test func leafMovedIntoANewWrapperAheadOfItsSiblingsKeepsRenderOrder() {
        let owner = makeOwner()
        let key = Key.global()
        let root = RowWidget(children: [
            LeafWidget(tag: 9),
            LeafWidget(key: key, tag: 1),
        ]).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let leaf = children(root)[1]

        // The new wrapper is not yet listed in the row while its child takes the leaf, so the index falls back to the start.
        root.update(
            RowWidget(children: [
                Passthrough(child: LeafWidget(key: key, tag: 1)),
                LeafWidget(tag: 9),
            ]))
        owner.buildScope()

        let order = (root as? RenderObjectElement)?.renderObject?.renderChildren ?? []
        #expect(order.count == 2)
        #expect(order.count == 2 && order[0] === testRenderObject(of: leaf))
        #expect(order.count == 2 && order[1] === testRenderObject(of: children(root)[1]))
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
