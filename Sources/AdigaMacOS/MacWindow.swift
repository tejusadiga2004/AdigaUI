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
