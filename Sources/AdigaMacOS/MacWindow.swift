#if canImport(AppKit)
import AppKit
import AdigaFoundation
import AdigaPlatform
import AdigaRenderer
import AdigaSkia
import Metal
import QuartzCore
import Synchronization

/// One window of the macOS app (E22-S1): its content view, presentation surface, input, vsync and clipboard. Open
/// windows with `MacHost` (the first window is `MacHost.primary`, and `openWindow` makes more). Run each window's
/// widget with its own `runApp(_:host:surface:backend:)`, passing this window as the host.
///
/// Closing the window stops its vsync and input. The app quits when the last window closes.
@MainActor
public final class MacWindow: PlatformHost, CursorSetting, AccessibilitySink {
    /// The AppKit window.
    public let window: NSWindow
    /// The surface that `runApp` presents frames to: `MacSurface` for `.cpu`, `MetalSurface` for `.metal`.
    public let surface: any RenderSurface
    public let inputEvents: AsyncStream<PlatformEvent>
    public let runLoop: any AdigaFoundation.RunLoop
    public let vsync: any VsyncSource
    /// The system text clipboard. It is not on `PlatformHost` yet; see `Clipboard`.
    public let clipboard: any Clipboard

    private let view: MacView
    /// The view beneath the framework's view that holds native layers, or nil for `.cpu` presentation.
    private var nativeUnderlay: NSView?
    /// The content view that holds the underlay and the framework's view. Its height places layers from the top.
    private var nativeContainer: NSView?
    /// The last placement the framework sent, kept so a window resize can place the layers again.
    private var nativeDescriptors: [NativeLayerDescriptor] = []
    /// The native layers external renderers attached, by `NativeWidget` id.
    private var nativeLayers: [String: CALayer] = [:]
    /// One clipping layer per native layer. It limits the layer to the part of its rectangle the framework shows.
    private var nativeClippers: [String: CALayer] = [:]
    private let vsyncSource: MacVsync
    private let continuation: AsyncStream<PlatformEvent>.Continuation
    private var displayLink: CADisplayLink?
    /// Held here because `NSWindow.delegate` is weak.
    private let closeDelegate: MacWindowDelegate

    /// Creates the window without showing it. Call `show()` to make it visible.
    /// - Parameters:
    ///   - config: Title and content size in logical points.
    ///   - presentation: `.metal` (default) renders pictures on the GPU and fails with `preconditionFailure` when no
    ///     Metal device exists. `.cpu` presents CPU-rasterized frames and is the optional fallback.
    public init(config: WindowConfig, presentation: MacPresentation = .metal) {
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
            // Transparent where the framework cuts a hole (`NativeWidget`), so the underlay below shows through.
            metalLayer.isOpaque = false
            // AppKit takes the view's layer only if it is set before `wantsLayer` turns layer backing on.
            // Setting `view.layer` after `wantsLayer = true` would replace the layer AppKit already created.
            view.layer = metalLayer
            view.wantsLayer = true
            // The content view holds two siblings: an underlay for native layers, and the framework's view above it.
            // The framework's view stays on top, so it receives every event; the underlay never does.
            let container = NSView(frame: contentRect)
            let underlay = NSView(frame: contentRect)
            underlay.wantsLayer = true
            underlay.autoresizingMask = [.width, .height]
            view.autoresizingMask = [.width, .height]
            container.addSubview(underlay)
            container.addSubview(view)
            window.contentView = container
            nativeUnderlay = underlay
            nativeContainer = container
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
        self.continuation = continuation
        clipboard = MacClipboard()
        view.inputContinuation = continuation
        view.observeSystemChanges()
        Self.observeLifecycle(continuation)

        let vsyncSource = MacVsync()
        self.vsyncSource = vsyncSource
        vsync = vsyncSource
        view.onFrame = { time in vsyncSource.fire(time) }
        runLoop = MacRunLoop()

        let link = view.displayLink(target: view, selector: #selector(MacView.displayLinkTick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link

        closeDelegate = MacWindowDelegate()
        window.delegate = closeDelegate
        closeDelegate.onClose = { [weak self] in
            self?.stop()
        }
        // After every stored property is set, so the closure may capture `self`.
        view.onSizeChange = { [weak self] in self?.placeNativeLayers() }
    }

    /// Puts `layer` in the underlay, beneath the framework's pixels, and keys it by `id`. The `NativeWidget` with the
    /// same id then decides where it is and how big. Returns false with `.cpu` presentation, which has no underlay.
    /// The layer's own renderer (a `CAMetalLayer`, say) draws into it. Replaces any layer already under `id`.
    @discardableResult
    public func attachNativeLayer(_ layer: CALayer, id: String) -> Bool {
        guard let underlay = nativeUnderlay, let host = underlay.layer else { return false }
        detachNativeLayer(id: id)
        layer.contentsScale = window.backingScaleFactor
        // No implicit animation when the layer moves or resizes: it must land in the same frame as the hole.
        let noAnimation = ["position": NSNull(), "bounds": NSNull(), "frame": NSNull(), "hidden": NSNull()]
        layer.actions = (layer.actions ?? [:]).merging(noAnimation) { _, new in new }
        // The clipper shows only the visible part of the layer, so a clip above the widget cuts the native content.
        let clipper = CALayer()
        clipper.masksToBounds = true
        clipper.isHidden = true
        clipper.actions = noAnimation
        clipper.addSublayer(layer)
        host.addSublayer(clipper)
        nativeLayers[id] = layer
        nativeClippers[id] = clipper
        // Layer changes and the next frame must reach the screen together, or one shows a frame before the other.
        (surface as? MetalSurface)?.synchronizesWithLayerChanges = true
        return true
    }

    /// Removes the layer attached under `id`, if any.
    public func detachNativeLayer(id: String) {
        nativeLayers.removeValue(forKey: id)?.removeFromSuperlayer()
        nativeClippers.removeValue(forKey: id)?.removeFromSuperlayer()
    }

    /// Moves each attached layer to its `NativeWidget`'s rectangle, and hides the ones with no widget. Runs before the
    /// frame is presented, in one transaction without animation, so the layer follows the hole. The rectangles are
    /// kept, and placed again when the window changes size.
    public func setNativeLayers(_ layers: [NativeLayerDescriptor]) {
        nativeDescriptors = layers
        placeNativeLayers()
    }

    /// Places the layers from `nativeDescriptors`, measured from the top of the window.
    private func placeNativeLayers() {
        guard let container = nativeContainer else { return }
        // The underlay's layer has its origin at the bottom left, so a top offset depends on the current height.
        // That is why a resize has to place the layers again, even when no rectangle changed.
        let height = Double(container.bounds.height)
        var placed = Set<String>()
        // No explicit transaction here: the changes join the one that the frame's present waits for.
        for descriptor in nativeDescriptors {
            guard let layer = nativeLayers[descriptor.id], let clipper = nativeClippers[descriptor.id],
                let visible = descriptor.visibleRect
            else { continue }
            let rect = descriptor.rect
            // Window coordinates have the origin at the top left. The layers' have it at the bottom left.
            clipper.frame = CGRect(
                x: visible.left, y: height - visible.bottom, width: visible.width, height: visible.height)
            // The layer sits inside the clipper, so its position is relative to the visible part's corner.
            layer.frame = CGRect(
                x: rect.left - visible.left, y: visible.bottom - rect.bottom, width: rect.width, height: rect.height)
            clipper.isHidden = false
            placed.insert(descriptor.id)
        }
        for (id, clipper) in nativeClippers where !placed.contains(id) {
            clipper.isHidden = true
        }
    }

    /// Gives the framework a handler that draws each new size during a live resize, in the same pass as AppKit's layout.
    public func setLiveSizeHandler(_ handler: @escaping @MainActor @Sendable (Int, Int, Double) -> Void) {
        view.liveSizeHandler = handler
    }

    /// Makes the window visible and key, with its view as the first responder.
    public func show() {
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
    }

    /// Stops this window's vsync and input. Called when the window closes; a closed window delivers no more frames.
    private func stop() {
        displayLink?.invalidate()
        displayLink = nil
        continuation.finish()
    }

    /// Times of the most recent display-link ticks, oldest first. For diagnostics: compare their spacing with the
    /// frame interval to tell a steady vsync from late or dropped frames.
    public var recentTicks: [Duration] { vsyncSource.recentTicks }

    /// The current appearance and this window's backing scale.
    public var systemInfo: SystemInfo {
        MacHost.currentSystemInfo(scale: Double(window.backingScaleFactor))
    }

    /// Shows `shape` as the cursor. It stays until another shape is set or AppKit resets it, for example when the
    /// pointer moves over a cursor rectangle. Main thread only.
    public func setCursor(_ shape: CursorShape) {
        MacHost.nsCursor(for: shape).set()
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
}

/// Tells a window that it closed, so the window can stop its vsync and input (E22-S1).
@MainActor
final class MacWindowDelegate: NSObject, NSWindowDelegate {
    /// Runs when the window is about to close.
    var onClose: (@MainActor () -> Void)?

    func windowWillClose(_ notification: Notification) {
        onClose?()
    }
}
#endif
