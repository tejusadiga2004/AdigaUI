/// A gesture that competes in a `GestureArena` (Flutter's GestureArenaMember).
@MainActor
public protocol GestureArenaMember: AnyObject {
    /// The arena picked this member as the winner.
    func acceptGesture()
    /// The arena dropped this member.
    func rejectGesture()
}

/// Decides which gesture wins one pointer's sequence of events (Flutter's GestureArena, one pointer per arena).
///
/// Members join with `add`. A member that has recognised its gesture calls `accept`, which wins and rejects the rest.
/// A member that gives up calls `reject`; when only one member is left, it wins. `sweep` runs at pointer-up: if no
/// one has won, the oldest member wins.
///
/// Scope: `AppRuntime` makes one arena per pointer and every listener under the pointer joins it, innermost first, so
/// nested gestures compete. A listener used on its own makes a private arena instead.
@MainActor
public final class GestureArena {
    private var members: [any GestureArenaMember] = []
    private var resolved = false

    /// The winning member, once decided.
    public private(set) var winner: (any GestureArenaMember)?

    /// Creates an empty, unresolved arena.
    public init() {}

    /// Adds `member` to the competition. Ignored once the arena has been decided.
    public func add(_ member: any GestureArenaMember) {
        guard !resolved else { return }
        members.append(member)
    }

    /// Makes `member` the winner: the other members are rejected and `member` is accepted. Returns `false` when
    /// `member` is not competing or the arena is already decided.
    @discardableResult
    public func accept(_ member: any GestureArenaMember) -> Bool {
        guard !resolved, members.contains(where: { $0 === member }) else { return false }
        resolved = true
        winner = member
        let losers = members.filter { $0 !== member }
        members = []
        for loser in losers {
            loser.rejectGesture()
        }
        member.acceptGesture()
        return true
    }

    /// Drops `member`. If that leaves exactly one member and no winner, that member wins.
    public func reject(_ member: any GestureArenaMember) {
        guard !resolved, let index = members.firstIndex(where: { $0 === member }) else { return }
        members.remove(at: index)
        member.rejectGesture()
        if members.isEmpty {
            resolved = true
        } else if members.count == 1, let last = members.first {
            accept(last)
        }
    }

    /// At pointer-up: if no one has won, the oldest remaining member wins.
    public func sweep() {
        guard !resolved, let oldest = members.first else { return }
        accept(oldest)
    }
}
