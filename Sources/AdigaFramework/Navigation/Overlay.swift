import AdigaFoundation

/// One widget shown above an `Overlay`'s child until it is removed.
@MainActor
public final class OverlayEntry {
    /// Unique among the entries of one `OverlayController`.
    let id: Int
    /// Builds the widget.
    let builder: @MainActor (any BuildContext) -> any Widget
    /// The controller the entry belongs to, or nil once removed.
    weak var controller: OverlayController?

    init(id: Int, builder: @escaping @MainActor (any BuildContext) -> any Widget) {
        self.id = id
        self.builder = builder
    }

    /// Takes the entry off its overlay. Removing it again does nothing.
    public func remove() {
        controller?.remove(self)
    }
}

/// The entries an `Overlay` shows (Flutter's OverlayState, M2 subset). Insert a widget to show it above the overlay's
/// child, and call `remove()` on the returned entry to hide it.
@MainActor
public final class OverlayController: ChangeNotifier {
    /// The entries, from the bottom of the paint order to the top.
    public private(set) var entries: [OverlayEntry] = []
    private var nextID = 0

    /// Creates an overlay controller with no entries.
    public override init() {
        super.init()
    }

    /// Shows `builder` above the overlay's child, filling the overlay, and returns the entry to remove it later.
    @discardableResult
    public func insert(_ builder: @escaping @MainActor (any BuildContext) -> any Widget) -> OverlayEntry {
        let entry = OverlayEntry(id: nextID, builder: builder)
        nextID += 1
        entry.controller = self
        entries.append(entry)
        notifyListeners()
        return entry
    }

    fileprivate func remove(_ entry: OverlayEntry) {
        guard let index = entries.firstIndex(where: { $0 === entry }) else { return }
        entries.remove(at: index)
        entry.controller = nil
        notifyListeners()
    }
}

/// Shows its child, with the entries of `controller` painted above it, each filling the overlay (Flutter's Overlay,
/// M2 subset). The overlay is as large as its child.
public struct Overlay: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The entries to show.
    public var controller: OverlayController
    /// The content under the entries.
    public var child: (any Widget)?

    /// Creates an overlay over `child`.
    public init(key: Key? = nil, controller: OverlayController, child: (any Widget)? = nil) {
        self.key = key
        self.controller = controller
        self.child = child
    }

    /// Stacks the child with each entry on top, and rebuilds when entries are added or removed.
    public func build(context: any BuildContext) -> any Widget {
        let controller = controller
        let child = child
        return ListenableBuilder(listenable: controller) { ctx in
            var children: [any Widget] = []
            if let child {
                children.append(child)
            }
            for entry in controller.entries {
                children.append(
                    Positioned(
                        key: .value(entry.id), left: 0, top: 0, right: 0, bottom: 0,
                        child: entry.builder(ctx)))
            }
            return Stack(children: children)
        }
    }
}
