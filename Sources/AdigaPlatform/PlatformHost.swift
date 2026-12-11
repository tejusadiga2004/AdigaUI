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
    /// A trackpad pinch step. The change in scale is in `PointerEvent.magnification`.
    case magnify
    /// The pointer moved with no button down. Used for hover.
    case hover
    /// The pointer left the window. Ends every hover.
    case exit
}

/// The mouse button of a `.down` or `.up` event. Other phases carry `.primary`.
public enum PointerButton: Hashable, Sendable {
    /// The left button (or the only button of a trackpad or a touch).
    case primary
    /// The right button: opens context menus through `Listener.onSecondaryTap`.
    case secondary
    /// The middle button (or the wheel press). Reported to the embedder's clients; no widget handles it yet.
    case middle
}

public struct PointerEvent: Hashable, Sendable {
    public var phase: PointerPhase
    /// Position in logical points, origin at the top left of the surface. The embedder divides device pixels by the
    /// surface scale before creating the event.
    public var position: Offset
    /// Scroll delta in logical pixels; zero for non-scroll phases.
    public var scrollDelta: Offset
    /// Change in scale for a `.magnify` phase, as a fraction: 0.1 means the content grew by 10 percent. Zero otherwise.
    public var magnification: Double
    /// The button that went down or up. Only `.primary` starts gestures; the others are for secondary handlers.
    public var button: PointerButton

    public init(
        phase: PointerPhase, position: Offset, scrollDelta: Offset = .zero, magnification: Double = 0,
        button: PointerButton = .primary
    ) {
        self.phase = phase
        self.position = position
        self.scrollDelta = scrollDelta
        self.magnification = magnification
        self.button = button
    }
}

public struct KeyEvent: Hashable, Sendable {
    public var key: String
    public var isDown: Bool
    /// The text the key types on a key down, with Shift applied but Command and Control not. Nil for keys that type
    /// nothing and for key releases. Text fields insert it.
    public var characters: String?

    public init(key: String, isDown: Bool, characters: String? = nil) {
        self.key = key
        self.isDown = isDown
        self.characters = characters
    }
}

public enum PlatformEvent: Hashable, Sendable {
    case pointer(PointerEvent)
    case key(KeyEvent)
    /// The text an input method is composing, shown inline until it is committed. Nil when composition ends.
    case composition(String?)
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
    /// The space the system takes at each edge of the window, in logical points. Hosts that do not know it leave zero.
    public var safeAreaInsets: EdgeInsets
    /// The user's text size preference as a multiple of normal. Hosts that do not know it leave 1.
    public var textScaleFactor: Double

    public init(
        devicePixelRatio: Double, isDarkMode: Bool, locale: String, safeAreaInsets: EdgeInsets = .zero,
        textScaleFactor: Double = 1
    ) {
        self.devicePixelRatio = devicePixelRatio
        self.isDarkMode = isDarkMode
        self.locale = locale
        self.safeAreaInsets = safeAreaInsets
        self.textScaleFactor = textScaleFactor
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
    /// Tells the host where the text caret is, in logical points within the window, so an input method can place its
    /// candidate window beside it. Hosts that do not use it keep the default, which does nothing.
    func setTextInputRect(_ rect: Rect)
    /// Gives the host a handler for each new window size during a drag, called on the host's UI thread. The handler
    /// draws the new size at once, so the old frame is not stretched while the window follows the mouse. Hosts that do
    /// not drag live keep the default, which does nothing.
    func setLiveSizeHandler(_ handler: @escaping @MainActor @Sendable (Int, Int, Double) -> Void)
    /// Tells the host where each `NativeWidget`'s native layer belongs, once per frame and before that frame is
    /// presented, so the layer moves with the hole the frame cuts for it. Hosts without native layers keep the
    /// default, which does nothing.
    func setNativeLayers(_ layers: [NativeLayerDescriptor])
}

extension PlatformHost {
    public func setTextInputRect(_ rect: Rect) {}
    public func setLiveSizeHandler(_ handler: @escaping @MainActor @Sendable (Int, Int, Double) -> Void) {}
    public func setNativeLayers(_ layers: [NativeLayerDescriptor]) {}
}
