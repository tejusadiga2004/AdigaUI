import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// Surface that ignores presented frames.
private final class NavigationSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

/// Counts how often a builder ran.
@MainActor
private final class BuildCount {
    var value = 0
}

@Suite @MainActor struct NavigationControllerTests {
    @Test func homeIsTheOnlyRouteAtFirst() {
        let controller = NavigationController { _ in Text("home") }
        #expect(controller.routes.count == 1)
        #expect(!controller.canPop)
    }

    @Test func pushShowsANewTopRouteAndPopReturns() {
        let controller = NavigationController { _ in Text("home") }
        let home = controller.top?.id
        controller.push { _ in Text("detail") }
        #expect(controller.routes.count == 2)
        #expect(controller.canPop)
        #expect(controller.top?.id != home)
        #expect(controller.pop())
        #expect(controller.top?.id == home)
    }

    @Test func popAtHomeChangesNothing() {
        let controller = NavigationController { _ in Text("home") }
        #expect(!controller.pop())
        #expect(controller.routes.count == 1)
    }

    @Test func routesChangeNotifiesListeners() {
        let controller = NavigationController { _ in Text("home") }
        let count = BuildCount()
        _ = controller.addListener { count.value += 1 }
        controller.push { _ in Text("detail") }
        controller.pop()
        #expect(count.value == 2)
    }
}

@Suite @MainActor struct NavigatorWidgetTests {
    @Test func onlyTheTopRouteIsBuilt() {
        let home = BuildCount()
        let detail = BuildCount()
        let controller = NavigationController { _ in
            home.value += 1
            return Text("home")
        }
        let runtime = runApp(
            Navigator(controller: controller),
            host: HeadlessPlatform(),
            surface: NavigationSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        #expect(home.value == 1)

        controller.push { _ in
            detail.value += 1
            return Text("detail")
        }
        _ = runtime.pumpFrame()
        #expect(detail.value == 1)
        #expect(home.value == 1)

        controller.pop()
        _ = runtime.pumpFrame()
        #expect(home.value == 2)
    }

    @Test func aRouteCanReachTheNavigatorFromItsContext() {
        let controller = NavigationController { _ in Text("home") }
        let reached = BuildCount()
        controller.push { context in
            if context.navigator === controller {
                reached.value += 1
            }
            return Text("detail")
        }
        let runtime = runApp(
            Navigator(controller: controller),
            host: HeadlessPlatform(),
            surface: NavigationSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        #expect(reached.value == 1)
    }
}

@Suite @MainActor struct OverlayTests {
    @Test func insertedEntryIsBuiltAndRemovingItStopsIt() {
        let controller = OverlayController()
        let built = BuildCount()
        let runtime = runApp(
            Overlay(controller: controller, child: Text("under")),
            host: HeadlessPlatform(),
            surface: NavigationSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        let entry = controller.insert { _ in
            built.value += 1
            return Text("dialog")
        }
        _ = runtime.pumpFrame()
        #expect(built.value == 1)
        #expect(controller.entries.count == 1)

        entry.remove()
        entry.remove()
        #expect(controller.entries.isEmpty)
        _ = runtime.pumpFrame()
        #expect(built.value == 1)
    }

    @Test func entriesStackInInsertionOrder() {
        let controller = OverlayController()
        let first = controller.insert { _ in Text("a") }
        let second = controller.insert { _ in Text("b") }
        #expect(controller.entries.map(\.id) == [first.id, second.id])
    }
}
