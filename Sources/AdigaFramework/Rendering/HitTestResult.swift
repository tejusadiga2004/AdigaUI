import AdigaFoundation

/// One object hit by a hit test, with the test position in that object's local coordinates.
public struct HitTestEntry {
    /// The render object that was hit.
    public let target: RenderObject
    /// The hit position in `target`'s coordinates.
    public let localPosition: Offset

    /// Creates an entry.
    public init(target: RenderObject, localPosition: Offset) {
        self.target = target
        self.localPosition = localPosition
    }
}

/// The objects hit by one hit test. `path[0]` is the topmost hit. Children are added before their parents.
/// Not yet: transformed hit testing (RenderTransform), and hit-test behaviors other than bounds and self.
public struct HitTestResult {
    /// Entries in the order they were added, topmost first.
    public private(set) var path: [HitTestEntry] = []

    /// Creates an empty result.
    public init() {}

    /// Appends a hit.
    public mutating func add(_ entry: HitTestEntry) {
        path.append(entry)
    }

    /// The topmost object hit, or nil when nothing was hit.
    public var topmost: RenderObject? {
        path.first?.target
    }
}
