import AdigaFoundation

/// Gives the subtree its `NavigationController`, so `context.navigator` can push and pop.
public struct NavigatorScope: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller for the nearest `Navigator`.
    public var controller: NavigationController
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a scope for `child`.
    public init(key: Key? = nil, controller: NavigationController, child: (any Widget)? = nil) {
        self.key = key
        self.controller = controller
        self.child = child
    }

    /// Dependents rebuild only when the controller changes. Routes changing does not go through here.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        (oldWidget as? NavigatorScope)?.controller !== controller
    }
}

@MainActor
extension BuildContext {
    /// The controller of the nearest `Navigator` above this context, or nil. Reading it does not rebuild anything.
    public var navigator: NavigationController? {
        dependOnInheritedWidget(of: NavigatorScope.self)?.controller
    }
}

/// Shows the top route of a `NavigationController` over the whole space it is given (Flutter's Navigator, M2 subset).
///
/// Push a route with `controller.push` or `context.navigator`, and pop it with `pop()`. Routes are built fresh each
/// time they appear. A route that is not on top is not built.
public struct Navigator: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Holds the routes. Keep it to push and pop from outside the tree.
    public var controller: NavigationController

    /// Creates a navigator for `controller`.
    public init(key: Key? = nil, controller: NavigationController) {
        self.key = key
        self.controller = controller
    }

    /// Builds the top route, sized to fill the navigator, and rebuilds when the routes change.
    public func build(context: any BuildContext) -> any Widget {
        let controller = controller
        return NavigatorScope(
            controller: controller,
            child: ListenableBuilder(listenable: controller) { ctx in
                var children: [any Widget] = []
                if let route = controller.top {
                    children.append(
                        Positioned(
                            key: .value(route.id), left: 0, top: 0, right: 0, bottom: 0,
                            child: route.builder(ctx)))
                }
                return Stack(children: children)
            })
    }
}
