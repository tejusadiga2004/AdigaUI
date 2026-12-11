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
    /// Draws the new size at once during a live resize (see `PlatformHost.setLiveSizeHandler`), so the frame, the
    /// hole it cuts and the native layers all change in the same pass as AppKit's own layout.
    var liveSizeHandler: (@MainActor @Sendable (Int, Int, Double) -> Void)?
    /// Called after the view's size changed, so the window can re-place native layers that depend on the height.
    var onSizeChange: (@MainActor () -> Void)?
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

    /// The right button. Its drags are not reported: no widget handles a secondary drag yet.
    override func rightMouseDown(with event: NSEvent) {
        emitPointer(.down, event, button: .secondary)
    }

    override func rightMouseUp(with event: NSEvent) {
        emitPointer(.up, event, button: .secondary)
    }

    /// The middle button (button number 2). Other extra buttons (back and forward) are not reported.
    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2 else { return }
        emitPointer(.down, event, button: .middle)
    }

    override func otherMouseUp(with event: NSEvent) {
        guard event.buttonNumber == 2 else { return }
        emitPointer(.up, event, button: .middle)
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
        onSizeChange?()
        if inLiveResize, let handler = liveSizeHandler {
            let size = currentSurfaceSize()
            if size.width > 0, size.height > 0 {
                handler(size.width, size.height, size.scale)
            }
        }
        reportSize()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        reportSize()
    }

    /// Converts the event location to logical points, origin at the top left.
    private func emitPointer(
        _ phase: PointerPhase, _ event: NSEvent, delta: Offset = .zero, magnification: Double = 0,
        button: PointerButton = .primary
    ) {
        let point = convert(event.locationInWindow, from: nil)
        let position = Offset(dx: point.x, dy: point.y)
        inputContinuation?.yield(
            .pointer(
                PointerEvent(
                    phase: phase, position: position, scrollDelta: delta, magnification: magnification,
                    button: button)))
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
    private func currentSurfaceSize() -> SurfaceSize {
        let scale = Double(window?.backingScaleFactor ?? 1)
        let width = Int((bounds.width * scale).rounded())
        let height = Int((bounds.height * scale).rounded())
        return SurfaceSize(width: width, height: height, scale: scale)
    }

    private func reportSize() {
        let size = currentSurfaceSize()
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

/// The macOS embedder: the application and its first window (E22-S1). Other windows come from `openWindow`.
///
/// Create it on the main actor, call `runApp(_:host:surface:backend:)` with `surface`, then call `run()`. Members that
/// belong to the first window forward to `primary`. Keyboard input (E11-S1-T6), the clipboard and cursor shapes
/// (E11-S1-T8), live-resize throttling (E11-S1-T9), the menu bar and activation or termination events (E11-S1-T10)
/// are in place.
@MainActor
public final class MacHost: PlatformHost, CursorSetting, AccessibilitySink {
    /// The first window, which `runApp` runs with `surface`.
    public let primary: MacWindow
    /// Held here because `NSApplication.delegate` is weak.
    private let appDelegate: MacAppDelegate

    /// Sets up the application and creates the first window, shown and key. Call before `runApp`.
    /// - Parameters:
    ///   - config: Title and content size of the first window, in logical points.
    ///   - presentation: `.metal` (default) or `.cpu`, as for `MacWindow`.
    public init(config: WindowConfig, presentation: MacPresentation = .metal) {
        let application = NSApplication.shared
        appDelegate = MacAppDelegate()
        application.delegate = appDelegate
        application.setActivationPolicy(.regular)
        application.mainMenu = MacMenu.makeMainMenu()

        primary = MacWindow(config: config, presentation: presentation)
        primary.show()
        application.activate()
    }

    /// Opens another window and shows it. Run its widget with `runApp(_:host:surface:backend:)`, passing the returned
    /// window as the host. Closing a window leaves the others open; the app quits when the last one closes.
    public func openWindow(config: WindowConfig, presentation: MacPresentation = .metal) -> MacWindow {
        let window = MacWindow(config: config, presentation: presentation)
        window.show()
        return window
    }

    /// The first window's AppKit window.
    public var window: NSWindow { primary.window }
    /// The first window's surface, which `runApp` presents to.
    public var surface: any RenderSurface { primary.surface }
    public var inputEvents: AsyncStream<PlatformEvent> { primary.inputEvents }
    public var runLoop: any AdigaFoundation.RunLoop { primary.runLoop }
    public var vsync: any VsyncSource { primary.vsync }
    /// The system text clipboard. It is not on `PlatformHost` yet; see `Clipboard`.
    public var clipboard: any Clipboard { primary.clipboard }

    /// Times of the first window's most recent display-link ticks, oldest first. See `MacWindow.recentTicks`.
    public var recentTicks: [Duration] { primary.recentTicks }

    /// The current appearance and the first window's backing scale.
    public var systemInfo: SystemInfo { primary.systemInfo }

    /// Reads the app's appearance and the locale, with the given backing scale. Main thread only.
    static func currentSystemInfo(scale: Double) -> SystemInfo {
        let isDark = NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return SystemInfo(devicePixelRatio: scale, isDarkMode: isDark, locale: Locale.current.identifier)
    }

    /// Shows `shape` as the cursor. See `MacWindow.setCursor`.
    public func setCursor(_ shape: CursorShape) {
        primary.setCursor(shape)
    }

    /// Publishes the framework's accessibility tree to VoiceOver, through the first window.
    public func setAccessibilityTree(_ root: AccessibilityNode?) {
        primary.setAccessibilityTree(root)
    }

    /// Called with the id of a node that VoiceOver pressed, in the first window.
    public var onAccessibilityPress: (@MainActor (Int) -> Void)? {
        get { primary.onAccessibilityPress }
        set { primary.onAccessibilityPress = newValue }
    }

    /// Attaches a native layer beneath the first window's framework layer. See `MacWindow.attachNativeLayer`.
    @discardableResult
    public func attachNativeLayer(_ layer: CALayer, id: String) -> Bool {
        primary.attachNativeLayer(layer, id: id)
    }

    /// Removes a native layer from the first window.
    public func detachNativeLayer(id: String) {
        primary.detachNativeLayer(id: id)
    }

    /// Sets the handler that draws each size during a live resize. See `MacWindow.setLiveSizeHandler`.
    public func setLiveSizeHandler(_ handler: @escaping @MainActor @Sendable (Int, Int, Double) -> Void) {
        primary.setLiveSizeHandler(handler)
    }

    /// Places the first window's native layers. See `MacWindow.setNativeLayers`.
    public func setNativeLayers(_ layers: [NativeLayerDescriptor]) {
        primary.setNativeLayers(layers)
    }

    /// Replaces the first window's cursor regions. See `MacWindow.setCursorRegions`.
    public func setCursorRegions(_ regions: [CursorRegion]) {
        primary.setCursorRegions(regions)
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
