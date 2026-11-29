// E21-S1-T2: leak audit. A tree that is dropped should free its elements and render objects. Weak references
// show whether anything still holds them (a retain cycle or a stray strong reference).
import Adiga
import AdigaTesting
import Testing

/// Weak handles on what a mounted tree is made of. Each one becomes nil once that object is freed.
@MainActor
private final class WeakHandles {
    weak var rootElement: AnyObject?
    weak var textElement: AnyObject?
    weak var textRender: AnyObject?
}

/// A scene with a stateful counter, so state objects are part of what the audit checks.
@MainActor
private struct AuditScene: ComponentWidget {
    var key: Key? = nil
    @State var count = 0

    func build(context: any BuildContext) -> any Widget {
        Column(children: [
            GestureDetector(onTap: { [self] in count += 1 }, child: Text("Tick")),
            Text("Count \(count)"),
        ])
    }
}

@MainActor
@Suite struct MemoryLeakAuditTests {
    /// Mounts the scene, records weak handles, then lets the tester go out of scope.
    private func mountAndDrop(tapping taps: Int) -> WeakHandles {
        let handles = WeakHandles()
        let tester = WidgetTester(AuditScene())
        for _ in 0..<taps {
            if let tick = tester.find(text: "Tick").first {
                _ = tester.tap(tick)
            }
        }
        handles.rootElement = tester.runtime.rootElement
        if let text = tester.find(text: "Count \(taps)").first {
            handles.textElement = text
            handles.textRender = (text as? RenderObjectElement)?.renderObject
        }
        return handles
    }

    @Test func aDroppedTreeIsFreed() {
        let handles = mountAndDrop(tapping: 0)
        #expect(handles.rootElement == nil)
        #expect(handles.textElement == nil)
        #expect(handles.textRender == nil)
    }

    @Test func aTreeThatHasBeenTappedIsFreed() {
        let handles = mountAndDrop(tapping: 5)
        #expect(handles.rootElement == nil)
        #expect(handles.textElement == nil)
        #expect(handles.textRender == nil)
    }

    @Test func repeatedMountsDoNotAccumulate() {
        var survivors = 0
        for round in 0..<50 {
            let handles = mountAndDrop(tapping: round % 3)
            if handles.rootElement != nil || handles.textElement != nil || handles.textRender != nil {
                survivors += 1
            }
        }
        #expect(survivors == 0)
    }
}
