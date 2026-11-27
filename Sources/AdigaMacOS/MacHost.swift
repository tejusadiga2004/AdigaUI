#if canImport(AppKit)
import AppKit
import AdigaFoundation
import AdigaPlatform
import AdigaRenderer
import AdigaSkia
import Metal
import QuartzCore
import Synchronization

/// Vsync from the window's display link. Callbacks run on the main thread, once per display refresh.
final class MacVsync: VsyncSource, Sendable {
    /// Most ticks kept for diagnostics. At 60 Hz this is about five and a half minutes.
    static let tickHistoryLimit = 20_000

    private let pending = Mutex<[@Sendable (Duration) -> Void]>([])
    private let ticks = Mutex<[Duration]>([])

    func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void) {
        pending.withLock { $0.append(callback) }
    }

    /// Times of the most recent display-link ticks, oldest first. Recorded whether or not a frame was requested.
    var recentTicks: [Duration] { ticks.withLock { $0 } }

    /// Records the tick, then runs and clears the pending callbacks with the refresh time `time`.
    func fire(_ time: Duration) {
        ticks.withLock { list in
            list.append(time)
            if list.count > Self.tickHistoryLimit {
                list.removeFirst(list.count - Self.tickHistoryLimit)
            }
        }
        let callbacks = pending.withLock { state -> [@Sendable (Duration) -> Void] in
            let taken = state
            state = []
            return taken
        }
        for callback in callbacks {
            callback(time)
        }
    }
}

/// Run loop on the main dispatch queue, which the AppKit run loop drains.
final class MacRunLoop: AdigaFoundation.RunLoop, Sendable {
    func post(_ work: @escaping @Sendable () -> Void) {
        DispatchQueue.main.async(execute: work)
    }

    func postAfter(_ delay: Duration, _ work: @escaping @Sendable () -> Void) {
        let parts = delay.components
        let nanoseconds = Int(parts.seconds) * 1_000_000_000 + Int(parts.attoseconds / 1_000_000_000)
        DispatchQueue.main.asyncAfter(deadline: .now() + .nanoseconds(nanoseconds), execute: work)
    }
}

/// Content view. It is flipped, so its origin is the top-left corner, as the framework expects.
/// It turns mouse and resize callbacks into `PlatformEvent`s and forwards display-link ticks.
@MainActor
final class MacView: NSView {
    var inputContinuation: AsyncStream<PlatformEvent>.Continuation?
    var onFrame: ((Duration) -> Void)?
    /// The accessibility tree the framework published. VoiceOver's children of this view come from it.
    var accessibilityRoot: AccessibilityNode?
    /// Receives the id of a node that VoiceOver pressed.
    var onAccessibilityPress: (@MainActor (Int) -> Void)?

    /// VoiceOver's elements for the published tree, one per node below the root.
    override func accessibilityChildren() -> [Any]? {
        accessibilityRoot?.children.map { accessibilityElement(for: $0, parent: self) }
    }
    /// Regions with their own cursor, set through `MacHost.setCursorRegions`.
    var cursorRegions: [CursorRegion] = []
    /// Holds the size of a live resize until the next display refresh or the end of the drag.
    private var resizeCoalescer = ResizeCoalescer()

    /// Declares one cursor rectangle per region, so AppKit keeps each shape while the pointer is inside it.
    override func resetCursorRects() {
        for region in cursorRegions {
            let rect = NSRect(
                x: region.rect.left, y: region.rect.top,
                width: region.rect.right - region.rect.left, height: region.rect.bottom - region.rect.top)
            addCursorRect(rect, cursor: MacHost.nsCursor(for: region.shape))
        }
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        emitPointer(.down, event)
    }

    override func mouseUp(with event: NSEvent) {
        emitPointer(.up, event)
    }

    override func mouseDragged(with event: NSEvent) {
        emitPointer(.move, event)
    }

    /// Pointer movement with no button down, for hover. Needs `acceptsMouseMovedEvents` on the window (set below).
    override func mouseMoved(with event: NSEvent) {
        emitPointer(.hover, event)
    }

    override func mouseExited(with event: NSEvent) {
        inputContinuation?.yield(.pointer(PointerEvent(phase: .exit, position: Offset(dx: 0, dy: 0))))
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.acceptsMouseMovedEvents = true
    }

    /// Points per wheel line. Trackpads report points already; a classic wheel reports lines. The factor is an
    /// assumption (AppKit does not define it) and should be tuned by hand.
    static let pointsPerWheelLine = 10.0

    /// Wheel and trackpad scrolling, in logical points, with AppKit's sign. Whether a positive `dy` moves content up
    /// or down depends on the user's natural-scrolling setting; check it by hand before wiring a scroll view.
    override func scrollWheel(with event: NSEvent) {
        let scale = event.hasPreciseScrollingDeltas ? 1 : Self.pointsPerWheelLine
        let delta = Offset(dx: event.scrollingDeltaX * scale, dy: event.scrollingDeltaY * scale)
        emitPointer(.scroll, event, delta: delta)
    }

    /// Key presses. Repeats arrive as further key downs; `KeyEvent` has no repeat flag. Not passed to `super`,
    /// so the system does not beep.
    override func keyDown(with event: NSEvent) {
        emitKey(event, isDown: true)
    }

    override func keyUp(with event: NSEvent) {
        emitKey(event, isDown: false)
    }

    /// Modifier keys report only the change, so the down or up state comes from the event's modifier flags.
    override func flagsChanged(with event: NSEvent) {
        guard MacKeyMapping.isModifier(keyCode: event.keyCode), let name = MacKeyMapping.name(forKeyCode: event.keyCode)
        else { return }
        let flag = Self.modifierFlag(named: name)
        inputContinuation?.yield(.key(KeyEvent(key: name, isDown: event.modifierFlags.contains(flag))))
    }

    /// The modifier flag for a modifier key name from `MacKeyMapping`.
    private static func modifierFlag(named name: String) -> NSEvent.ModifierFlags {
        switch name {
        case "Shift": return .shift
        case "Control": return .control
        case "Option": return .option
        case "Command": return .command
        case "CapsLock": return .capsLock
        default: return .function
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        reportSize()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        reportSize()
    }

    /// Converts the event location to logical points, origin at the top left.
    private func emitPointer(
        _ phase: PointerPhase, _ event: NSEvent, delta: Offset = .zero, magnification: Double = 0
    ) {
        let point = convert(event.locationInWindow, from: nil)
        let position = Offset(dx: point.x, dy: point.y)
        inputContinuation?.yield(
            .pointer(PointerEvent(phase: phase, position: position, scrollDelta: delta, magnification: magnification)))
    }

    /// Trackpad pinch. `magnification` is the change in scale for this step, so it is reported as is.
    override func magnify(with event: NSEvent) {
        emitPointer(.magnify, event, magnification: event.magnification)
    }

    /// Sends a key press or release. Named keys use the table in `MacKeyMapping`. Other keys use the characters
    /// with the Shift, Option and Control modifiers ignored. Keys with no name are dropped.
    private func emitKey(_ event: NSEvent, isDown: Bool) {
        let name =
            MacKeyMapping.name(forKeyCode: event.keyCode)
            ?? event.charactersIgnoringModifiers.flatMap { $0.isEmpty ? nil : $0 }
        guard let name else { return }
        let typed = isDown ? event.characters : nil
        inputContinuation?.yield(.key(KeyEvent(key: name, isDown: isDown, characters: typed)))
    }

    /// Sends the size in device pixels with the backing scale. During a live resize the size is held and sent once
    /// per display refresh, and again when the drag ends, so a fast drag does not flood the framework with resizes.
    private func reportSize() {
        let scale = Double(window?.backingScaleFactor ?? 1)
        let width = Int((bounds.width * scale).rounded())
        let height = Int((bounds.height * scale).rounded())
        let size = SurfaceSize(width: width, height: height, scale: scale)
        if inLiveResize {
            resizeCoalescer.submit(size)
        } else {
            _ = resizeCoalescer.take()
            yieldResize(size)
        }
    }

    /// Sends the held live-resize size, if one is waiting.
    private func flushPendingResize() {
        guard let size = resizeCoalescer.take() else { return }
        yieldResize(size)
    }

    private func yieldResize(_ size: SurfaceSize) {
        inputContinuation?.yield(.resized(width: size.width, height: size.height, scale: size.scale))
    }

    /// Sends the final size of a live resize, so the framework ends on the size the window has.
    override func viewDidEndLiveResize() {
        super.viewDidEndLiveResize()
        flushPendingResize()
    }

    /// Reports appearance changes (light or dark) and locale changes as `.systemInfoChanged`.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        reportSystemInfo()
    }

    /// Starts reporting locale changes. Called once by `MacHost` after the input stream exists.
    func observeSystemChanges() {
        _ = NotificationCenter.default.addObserver(
            forName: NSLocale.currentLocaleDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.reportSystemInfo()
                return
            }
        }
    }

    /// Sends the current appearance, backing scale and locale.
    private func reportSystemInfo() {
        let info = MacHost.currentSystemInfo(scale: Double(window?.backingScaleFactor ?? 1))
        inputContinuation?.yield(.systemInfoChanged(info))
    }

    /// Called by the display link once per refresh.
    @objc func displayLinkTick(_ link: CADisplayLink) {
        flushPendingResize()
        onFrame?(Duration.seconds(link.timestamp))
    }
}

/// Keeps the app running while its window is open, and quits when the last window closes.
@MainActor
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

/// A `RenderSurface` that shows each frame in a `CALayer` as a CPU-rasterized image.
///
/// `present(_:)` must run on the main thread. `AppRuntime` calls it from the main actor.
/// `descriptor` is the size at creation. Later sizes arrive as `.resized` events.
public final class MacSurface: RenderSurface, @unchecked Sendable {
    public let descriptor: NativeSurfaceDescriptor
    nonisolated(unsafe) let layer: CALayer

    init(layer: CALayer, descriptor: NativeSurfaceDescriptor) {
        self.layer = layer
        self.descriptor = descriptor
    }

    public func present(_ framebuffer: Framebuffer) {
        guard let image = Self.makeImage(framebuffer) else { return }
        layer.contents = image
    }

    /// Copies the straight-alpha RGBA bytes into a `CGImage`.
    static func makeImage(_ framebuffer: Framebuffer) -> CGImage? {
        guard framebuffer.width > 0, framebuffer.height > 0 else { return nil }
        guard let provider = CGDataProvider(data: Data(framebuffer.pixels) as CFData) else { return nil }
        return CGImage(
            width: framebuffer.width,
            height: framebuffer.height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: framebuffer.width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}

/// How the host presents frames. `.cpu` rasterizes into a `CALayer` (`MacSurface`). `.metal` draws pictures on
/// the GPU into a `CAMetalLayer` (`MetalSurface`).
public enum MacPresentation: Sendable {
    case cpu
    case metal
}

/// The macOS embedder: one window, one content view, the display-link vsync, and mouse and resize input.
///
/// Create it on the main actor, call `runApp(_:host:surface:backend:)` with `surface`, then call `run()`.
/// Keyboard input (E11-S1-T6), the clipboard and cursor shapes (E11-S1-T8), live-resize throttling (E11-S1-T9), the
/// menu bar and activation or termination events (E11-S1-T10) are in place.
@MainActor
public final class MacHost: PlatformHost, CursorSetting, AccessibilitySink {
    /// The window that shows the app.
    public let window: NSWindow
    /// The surface that `runApp` presents frames to: `MacSurface` for `.cpu`, `MetalSurface` for `.metal`.
    public let surface: any RenderSurface

    public let inputEvents: AsyncStream<PlatformEvent>
    public let runLoop: any AdigaFoundation.RunLoop
    public let vsync: any VsyncSource
    /// The system text clipboard. It is not on `PlatformHost` yet; see `Clipboard`.
    public let clipboard: any Clipboard

    private let view: MacView
    private let appDelegate: MacAppDelegate
    private let vsyncSource: MacVsync
    private var displayLink: CADisplayLink?

    /// Creates the window and makes it key. Call before `runApp`.
    /// - Parameters:
    ///   - config: Title and content size in logical points.
    ///   - presentation: `.metal` (default) renders pictures on the GPU and fails with `preconditionFailure` when no
    ///     Metal device exists. `.cpu` presents CPU-rasterized frames and is the optional fallback.
    public init(config: WindowConfig, presentation: MacPresentation = .metal) {
        let application = NSApplication.shared
        appDelegate = MacAppDelegate()
        application.delegate = appDelegate
        application.setActivationPolicy(.regular)
        application.mainMenu = MacMenu.makeMainMenu()

        let contentRect = NSRect(x: 0, y: 0, width: config.width, height: config.height)
        window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = config.title
        window.isReleasedWhenClosed = false

        view = MacView(frame: contentRect)
        let scale = Double(window.backingScaleFactor)
        let pixelWidth = Int((Double(config.width) * scale).rounded())
        let pixelHeight = Int((Double(config.height) * scale).rounded())

        switch presentation {
        case .cpu:
            view.wantsLayer = true
            window.contentView = view
            guard let layer = view.layer else {
                preconditionFailure("A layer-backed NSView must have a layer")
            }
            layer.contentsScale = window.backingScaleFactor
            layer.contentsGravity = .resize
            surface = MacSurface(
                layer: layer,
                descriptor: NativeSurfaceDescriptor(
                    kind: .caLayer,
                    width: pixelWidth,
                    height: pixelHeight,
                    scale: scale
                )
            )
        case .metal:
            guard let device = MTLCreateSystemDefaultDevice() else {
                preconditionFailure("Metal presentation needs a system default Metal device")
            }
            let metalLayer = CAMetalLayer()
            metalLayer.device = device
            metalLayer.pixelFormat = .bgra8Unorm
            metalLayer.framebufferOnly = true
            metalLayer.contentsScale = window.backingScaleFactor
            // AppKit takes the view's layer only if it is set before `wantsLayer` turns layer backing on.
            // Setting `view.layer` after `wantsLayer = true` would replace the layer AppKit already created.
            view.layer = metalLayer
            view.wantsLayer = true
            window.contentView = view
            guard let queue = device.makeCommandQueue() else {
                preconditionFailure("Metal presentation needs a command queue")
            }
            guard let renderer = SkiaMetalRenderer(device: device, queue: queue) else {
                preconditionFailure("Skia could not create a Metal renderer")
            }
            surface = MetalSurface(
                layer: metalLayer,
                queue: queue,
                renderer: renderer,
                descriptor: NativeSurfaceDescriptor(
                    kind: .metalLayer,
                    width: pixelWidth,
                    height: pixelHeight,
                    scale: scale
                )
            )
        }

        let (stream, continuation) = AsyncStream<PlatformEvent>.makeStream()
        inputEvents = stream
        clipboard = MacClipboard()
        view.inputContinuation = continuation
        view.observeSystemChanges()
        MacHost.observeLifecycle(continuation)

        let vsyncSource = MacVsync()
        self.vsyncSource = vsyncSource
        vsync = vsyncSource
        view.onFrame = { time in vsyncSource.fire(time) }
        runLoop = MacRunLoop()

        let link = view.displayLink(target: view, selector: #selector(MacView.displayLinkTick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link

        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
        application.activate()
    }

    /// Times of the most recent display-link ticks, oldest first. For diagnostics: compare their spacing with the
    /// frame interval to tell a steady vsync from late or dropped frames.
    public var recentTicks: [Duration] { vsyncSource.recentTicks }

    /// The current appearance and the window's backing scale.
    public var systemInfo: SystemInfo {
        Self.currentSystemInfo(scale: Double(window.backingScaleFactor))
    }

    /// Reads the app's appearance and the locale, with the given backing scale. Main thread only.
    static func currentSystemInfo(scale: Double) -> SystemInfo {
        let isDark = NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return SystemInfo(devicePixelRatio: scale, isDarkMode: isDark, locale: Locale.current.identifier)
    }

    /// Reports activation, deactivation and termination as `.lifecycleChanged`.
    private static func observeLifecycle(_ continuation: AsyncStream<PlatformEvent>.Continuation) {
        let changes: [(Notification.Name, AppLifecycleState)] = [
            (NSApplication.didBecomeActiveNotification, .active),
            (NSApplication.didResignActiveNotification, .inactive),
            (NSApplication.willTerminateNotification, .terminating),
        ]
        for (name, state) in changes {
            _ = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                continuation.yield(.lifecycleChanged(state))
            }
        }
    }

    /// Shows `shape` as the cursor. It stays until another shape is set or AppKit resets it, for example when the
    /// pointer moves over a cursor rectangle. Main thread only.
    public func setCursor(_ shape: CursorShape) {
        Self.nsCursor(for: shape).set()
    }

    /// Publishes the framework's accessibility tree to VoiceOver. The view reports its children from it.
    public func setAccessibilityTree(_ root: AccessibilityNode?) {
        view.accessibilityRoot = root
        NSAccessibility.post(element: view, notification: .layoutChanged)
    }

    /// Called with the id of a node that VoiceOver pressed.
    public var onAccessibilityPress: (@MainActor (Int) -> Void)? {
        get { view.onAccessibilityPress }
        set { view.onAccessibilityPress = newValue }
    }

    /// Replaces the cursor regions. AppKit keeps each shape while the pointer is inside its region, so this holds
    /// across pointer movement, unlike `setCursor`. Regions are in logical points, origin at the top left.
    public func setCursorRegions(_ regions: [CursorRegion]) {
        view.cursorRegions = regions
        window.invalidateCursorRects(for: view)
    }

    /// The system cursor for each shape.
    static func nsCursor(for shape: CursorShape) -> NSCursor {
        switch shape {
        case .arrow: return .arrow
        case .pointingHand: return .pointingHand
        case .iBeam: return .iBeam
        case .crosshair: return .crosshair
        case .resizeHorizontal: return .resizeLeftRight
        case .resizeVertical: return .resizeUpDown
        case .notAllowed: return .operationNotAllowed
        }
    }

    /// Runs the AppKit event loop until the app quits. Never returns normally.
    public func run() {
        NSApplication.shared.run()
    }
}
#endif
