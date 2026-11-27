import AdigaFoundation

/// The todo list: its items and the operations on them. Listeners are told when items change.
@MainActor
public final class TodoModel: ChangeNotifier {
    /// One todo. `id` is unique within the model and does not change when the item is edited.
    public struct Item: Hashable, Sendable {
        public let id: Int
        public var title: String
        public var done: Bool
    }

    /// The items in the order they were added.
    public private(set) var items: [Item] = []
    private var nextID = 1

    /// Creates a model with one open item per title, in order.
    public init(titles: [String] = []) {
        super.init()
        for title in titles {
            _ = add(title)
        }
    }

    /// Adds an item with the trimmed `title`. Returns its id, or nil when the title is empty after trimming.
    @discardableResult
    public func add(_ title: String) -> Int? {
        let trimmed = title.trimmingWhitespace()
        guard !trimmed.isEmpty else { return nil }
        let id = nextID
        nextID += 1
        items.append(Item(id: id, title: trimmed, done: false))
        notifyListeners()
        return id
    }

    /// Flips the done state of the item with `id`. Does nothing for an unknown id.
    public func toggle(_ id: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].done.toggle()
        notifyListeners()
    }

    /// Removes the item with `id`. Does nothing for an unknown id.
    public func delete(_ id: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items.remove(at: index)
        notifyListeners()
    }

    /// The item with `id`, or nil if it was deleted.
    public func item(_ id: Int) -> Item? {
        items.first { $0.id == id }
    }
}

extension String {
    /// The string without leading and trailing spaces, tabs and newlines.
    fileprivate func trimmingWhitespace() -> String {
        var result = Substring(self)
        while let first = result.first, first.isWhitespace { result.removeFirst() }
        while let last = result.last, last.isWhitespace { result.removeLast() }
        return String(result)
    }
}
