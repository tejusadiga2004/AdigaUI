import AdigaFoundation

public struct WindowConfig: Hashable, Sendable {
    public var title: String
    public var width: Int
    public var height: Int

    public init(title: String, width: Int, height: Int) {
        self.title = title
        self.width = width
        self.height = height
    }
}

public enum PointerPhase: Hashable, Sendable {
    case down
    case up
    case move
    case scroll
}

public struct PointerEvent: Hashable, Sendable {
    public var phase: PointerPhase
    /// Position in logical points, origin at the top left of the surface. The embedder divides device pixels by the
    /// surface scale before creating the event.
    public var position: Offset
    /// Scroll delta in logical pixels; zero for non-scroll phases.
    public var scrollDelta: Offset

    public init(phase: PointerPhase, position: Offset, scrollDelta: Offset = .zero) {
        self.phase = phase
        self.position = position
        self.scrollDelta = scrollDelta
    }
}

public struct KeyEvent: Hashable, Sendable {
    public var key: String
    public var isDown: Bool

    public init(key: String, isDown: Bool) {
        self.key = key
        self.isDown = isDown
    }
}

public enum PlatformEvent: Hashable, Sendable {
    case pointer(PointerEvent)
    case key(KeyEvent)
    case resized(width: Int, height: Int, scale: Double)
    /// The appearance (light or dark), the backing scale or the locale changed. Carries the new values.
    case systemInfoChanged(SystemInfo)
    /// The app became active, went inactive, or is about to terminate.
    case lifecycleChanged(AppLifecycleState)
}

/// Whether the app is frontmost, in the background, or quitting.
public enum AppLifecycleState: Hashable, Sendable {
    case active
    case inactive
    case terminating
}

/// Source of frame callbacks. Embedders call back once per display refresh (CVDisplayLink, DXGI vblank, frame clock).
public protocol VsyncSource: Sendable {
    func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void)
}

public struct SystemInfo: Hashable, Sendable {
    public var devicePixelRatio: Double
    public var isDarkMode: Bool
    public var locale: String

    public init(devicePixelRatio: Double, isDarkMode: Bool, locale: String) {
        self.devicePixelRatio = devicePixelRatio
        self.isDarkMode = isDarkMode
        self.locale = locale
    }
}

/// What the framework needs from an embedder. Window creation, clipboard, IME and accessibility
/// are added with the milestones that consume them (E11+, E18).
@MainActor
public protocol PlatformHost: AnyObject {
    var vsync: VsyncSource { get }
    var inputEvents: AsyncStream<PlatformEvent> { get }
    var runLoop: RunLoop { get }
    var systemInfo: SystemInfo { get }
}
