import AdigaFoundation

/// One screen the navigator can show. `id` is unique within its navigator and keys the route's widget.
@MainActor
public struct Route {
    /// Unique among the routes of one `NavigationController`.
    public let id: Int
    /// Builds the screen.
    public let builder: @MainActor (any BuildContext) -> any Widget
}

/// The stack of routes a `Navigator` shows (Flutter's NavigatorState, push and pop only). The bottom route is the
/// home route. Only the top route is built, so a route's state is lost when it is popped (E15-S1).
@MainActor
public final class NavigationController: ChangeNotifier {
    /// The routes from bottom to top. The last one is on screen.
    public private(set) var routes: [Route] = []
    private var nextID = 0

    /// Creates a navigator whose home route is `home`.
    public init(home: @escaping @MainActor (any BuildContext) -> any Widget) {
        super.init()
        routes = [makeRoute(home)]
    }

    /// The route on screen, or nil if there are none.
    public var top: Route? { routes.last }

    /// True when a pop would leave a route on screen.
    public var canPop: Bool { routes.count > 1 }

    /// Shows a new route on top of the stack.
    public func push(_ builder: @escaping @MainActor (any BuildContext) -> any Widget) {
        routes.append(makeRoute(builder))
        notifyListeners()
    }

    /// Removes the top route. Returns false, and changes nothing, when only the home route is left.
    @discardableResult
    public func pop() -> Bool {
        guard canPop else { return false }
        routes.removeLast()
        notifyListeners()
        return true
    }

    private func makeRoute(_ builder: @escaping @MainActor (any BuildContext) -> any Widget) -> Route {
        defer { nextID += 1 }
        return Route(id: nextID, builder: builder)
    }
}
