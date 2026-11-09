import Testing
@testable import AdigaFoundation

@MainActor
@Suite struct ListenableTests {
    @Test func valueNotifierNotifiesOnlyOnChange() {
        let notifier = ValueNotifier(1)
        var calls = 0
        notifier.addListener { calls += 1 }

        notifier.value = 1
        #expect(calls == 0, "same value must not notify")

        notifier.value = 2
        #expect(calls == 1)
    }

    @Test func removedListenerIsNotCalled() {
        let notifier = ChangeNotifier()
        var calls = 0
        let id = notifier.addListener { calls += 1 }
        notifier.notifyListeners()
        notifier.removeListener(id)
        notifier.notifyListeners()
        #expect(calls == 1)
        #expect(!notifier.hasListeners)
    }
}

@Suite struct ClockTests {
    @Test func fakeClockOnlyMovesWhenAdvanced() {
        let clock = FakeClock()
        #expect(clock.now() == .zero)
        clock.advance(by: .milliseconds(16))
        clock.advance(by: .milliseconds(16))
        #expect(clock.now() == .milliseconds(32))
    }

    @Test func systemClockIsMonotonic() {
        let clock = SystemClock()
        let a = clock.now()
        let b = clock.now()
        #expect(b >= a)
    }
}

@Suite struct DiagnosticsTests {
    @Test func treeDump() {
        let tree = DiagnosticsNode(
            name: "Root",
            properties: [DiagnosticsProperty(name: "size", value: "10x10")],
            children: [DiagnosticsNode(name: "Child")]
        )
        #expect(tree.render() == "Root(size: 10x10)\n  Child")
    }
}

@Suite struct LoggerTests {
    @Test func filtersBelowMinimumLevelAndStampsTime() {
        nonisolated(unsafe) var records: [LogRecord] = []
        let logger = Logger(category: "t", minimumLevel: .warning, sink: { records.append($0) })
        logger.log(.info, "dropped")
        logger.log(.error, "kept")
        #expect(records.count == 1)
        #expect(records.first?.message == "kept")
        #expect(records.first?.timestamp != nil)
    }
}
