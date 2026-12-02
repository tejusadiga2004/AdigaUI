import AdigaFoundation

/// A reference cell that a widget keeps in `@State`. Reading or writing it does not rebuild anything.
@MainActor
final class LifecycleCell<Value> {
    var value: Value
    init(_ value: Value) { self.value = value }
}

/// Runs `onAppear` after the child mounts and `onDisappear` when it unmounts (SwiftUI's `onAppear` and
/// `onDisappear`). `onAppear` runs on the main actor right after the current build finishes, so it may change state.
struct LifecycleObserver: ComponentWidget {
    var key: Key?
    var onAppear: (@MainActor () -> Void)?
    var onDisappear: (@MainActor () -> Void)?
    var child: any Widget

    func initState(context: any BuildContext) {
        guard let onAppear else { return }
        Task { @MainActor in onAppear() }
    }

    func dispose(context: any BuildContext) {
        onDisappear?()
    }

    func build(context: any BuildContext) -> any Widget { child }
}

/// Runs `action(old, new)` after a build in which `value` differs from the previous build (SwiftUI's `onChange`). The
/// first build does not run it unless `initial` is true.
struct ChangeObserver<Value: Equatable>: ComponentWidget {
    var key: Key?
    var value: Value
    var initial: Bool
    var action: @MainActor (Value, Value) -> Void
    var child: any Widget
    @State private var last = LifecycleCell<Value?>(nil)

    func build(context: any BuildContext) -> any Widget {
        let cell = last
        let action = action
        let new = value
        if let old = cell.value {
            if old != new {
                cell.value = new
                Task { @MainActor in action(old, new) }
            }
        } else {
            cell.value = new
            if initial {
                Task { @MainActor in action(new, new) }
            }
        }
        return child
    }
}

/// Starts `work` when the child mounts and cancels it when the child unmounts (SwiftUI's `task`).
struct TaskObserver: ComponentWidget {
    var key: Key?
    var priority: TaskPriority?
    var work: @MainActor @Sendable () async -> Void
    var child: any Widget
    @State private var running = LifecycleCell<Task<Void, Never>?>(nil)

    func initState(context: any BuildContext) {
        let work = work
        running.value = Task(priority: priority) { @MainActor in await work() }
    }

    func dispose(context: any BuildContext) {
        running.value?.cancel()
        running.value = nil
    }

    func build(context: any BuildContext) -> any Widget { child }
}
