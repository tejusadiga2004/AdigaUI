/// Carries main-actor work through a `@Sendable` run-loop closure. The run loop only calls it on the UI thread.
final class MainWork: @unchecked Sendable {
    let run: @MainActor () -> Void

    init(_ run: @escaping @MainActor () -> Void) {
        self.run = run
    }
}
