import Foundation
import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer

/// Runs one app: owns the build owner, pipeline owner, frame scheduler, element tree and render tree,
/// and drives one frame per vsync when something is dirty (Design §4.5, §5.3, §6, §9, §10).
///
/// Lifecycle:
/// - `init` requests the first frame. The root element is mounted at the start of that frame, so the
///   app widget is built during the frame, not in `init`.
/// - Each frame runs in this order: mount the root (first frame only), rebuild dirty elements
///   (`BuildOwner`), then `PipelineOwner.drawFrame()` (layout and paint), then rasterize the picture with
///   the backend into a framebuffer the size of the surface, then `surface.present(_:)`.
/// - A frame runs only when requested. Element rebuilds (`@State` writes) and `resize` request one. An
///   idle app runs no frames.
///
/// Coordinates: layout and pointer positions use logical points. The surface size is in device pixels.
/// The picture is scaled by the surface scale when it is rasterized.
///
/// Input: the runtime reads `host.inputEvents` in a main-actor task. `.resized` calls `resize`,
/// `.pointer` calls `handlePointerEvent`, and `.key` is ignored for now. The task ends when the stream ends
/// or when `stop()` is called. Pointer-down events reach `RenderPointerListener`s in the hit path.
///
/// Headless: `pumpFrame()` runs one frame synchronously, without waiting for vsync. Tests use it with
/// `HeadlessPlatform`. Each pumped frame advances a fake frame clock by 16 ms.
///
/// Not yet: the real vsync loop per platform, gesture dispatch (E10), frame timing reports, a
/// paint-only frame path, and removal of the root on shutdown. A render-object change made outside a frame
/// (for example a `RenderObject` property set by the embedder) requests a frame through
/// `PipelineOwner.onNeedsFrame`. A change made during a frame is drawn by that frame and requests none.
@MainActor
public final class AppRuntime {
    /// The binding that holds the frame scheduler for this app.
    public let binding: AdigaBinding
    /// Rebuilds dirty elements in the build phase.
    public let buildOwner: BuildOwner
    /// Lays out and paints the render tree.
    public let pipelineOwner: PipelineOwner
    /// The root element, or `nil` until the first frame mounts it.
    public private(set) var rootElement: Element?
    /// The root render object, or `nil` until the first frame mounts the root.
    public private(set) var renderView: RenderView?
    /// The picture recorded by the most recent frame, before the surface scale is applied.
    public private(set) var lastPicture: Picture?
    /// The hit path of the most recent pointer event, or `nil` if none has arrived.
    public private(set) var lastPointerHit: HitTestResult?

    /// The listeners that received the current pointer-down. Its moves and up go to these until the pointer lifts.
    private var pointerTargets: [RenderPointerListener] = []
    /// The arena that the listeners under the current pointer share. Nil between pointers.
    private var pointerArena: GestureArena?

    /// The boxes the pointer is over, for hover. Updated by `.hover` and `.exit` events.
    private var hoveredListeners: [RenderPointerListener] = []
    /// Where the pointer last hovered, or nil when it left the window. After each frame the hover is checked again at
    /// this point, so content that moves under a still pointer still gets enter and exit.
    private var lastHoverPosition: Offset?
    /// The file that saved `@State` is written to after each frame, or nil when state is not saved.
    private var stateFile: String?
    /// The bytes last written to `stateFile`, so an unchanged state is not written again.
    private var lastSavedState: Data?

    /// The host, if it can set the cursor. Hosts that cannot set it leave this nil.
    private let cursorHost: (any CursorSetting)?
    /// The host's screen reader API, or nil. Each new semantics tree is published here.
    private let accessibilityHost: (any AccessibilitySink)?
    /// The press actions of the published tree, by node id.
    private var pressActions: [Int: @MainActor () -> Void] = [:]
    /// The cursor last sent to the host.
    private var lastCursor: CursorShape = .arrow
    /// The host, for the caret rectangle an input method needs.
    private let platformHost: any PlatformHost
    /// The caret rectangle last sent to the host.
    private var lastTextInputRect: Rect?
    private var lastNativeLayers: [NativeLayerDescriptor] = []
    /// The native widget that a press started on, until that button lifts, and the button that started it.
    private var nativeCapture: (widget: RenderNativeWidget, button: PointerButton)?
    /// The native widget the pointer is over, for hover and exit events.
    private weak var nativeHovered: RenderNativeWidget?
    /// Number of frames presented to the surface.
    public private(set) var presentCount = 0

    /// `true` while a frame is waiting for its vsync.
    public var hasScheduledFrame: Bool { binding.hasScheduledFrame }

    /// The host's latest system values: appearance, backing scale and locale. Updated by `.systemInfoChanged`.
    /// Widgets do not read this yet; `MediaQuery` is not inserted by the runtime.
    public private(set) var systemInfo: SystemInfo

    /// Whether the app is active, inactive or terminating, from the host's `.lifecycleChanged` events. Starts as
    /// `.active`, since a host shows its window when the app starts; the first event from the host replaces it.
    public private(set) var lifecycle: AppLifecycleState = .active

    private let rootWidget: RootWidget
    /// The root `MediaQuery`'s data. Updated when the size, scale or system info changes.
    private let mediaQuery: ValueNotifier<MediaQueryData>
    private let surface: any RenderSurface
    private let backend: any RenderBackend
    private let background: Color
    private let vsync: FrameVsync
    private let runLoop: FrameRunLoop
    private var pixelWidth: Int
    private var pixelHeight: Int
    private var pixelScale: Double
    private var pumpTime: Duration = .zero
    private var lastFramebuffer: Framebuffer?
    private var inputTask: Task<Void, Never>?
    /// `true` from the begin-frame phase until `drawFrame()` returns. Render changes in this window need no extra frame.
    private var inFrame = false

    /// Creates the runtime for `widget` and requests the first frame.
    /// - Parameters:
    ///   - widget: The app widget. It becomes the child of a `RootWidget`.
    ///   - host: Source of vsync, the run loop and input events.
    ///   - surface: Where frames are presented. Its descriptor gives the initial size and scale.
    ///   - backend: Rasterizes each picture into a framebuffer.
    ///   - background: The color the framebuffer is cleared to before each frame.
    public init(
        widget: any Widget,
        host: any PlatformHost,
        surface: any RenderSurface,
        backend: any RenderBackend,
        background: Color = .white
    ) {
        let vsync = FrameVsync(forward: host.vsync)
        let runLoop = FrameRunLoop(forward: host.runLoop)
        let clock = SystemClock()
        let binding = AdigaBinding(scheduler: FrameScheduler(vsync: vsync, runLoop: runLoop, clock: clock))
        self.binding = binding
        self.buildOwner = BuildOwner(scheduler: binding.scheduler)
        let owner = PipelineOwner()
        owner.focusManager = FocusManager()
        owner.textLayout = backend.textLayout
        owner.timers = FrameTimers(
            after: { delay, work in runLoop.postAfter(delay, work) },
            now: { clock.now() })
        self.pipelineOwner = owner
        let descriptor = surface.descriptor
        let media = ValueNotifier(
            MediaQueryData(
                size: Size(
                    width: Double(descriptor.width) / descriptor.scale,
                    height: Double(descriptor.height) / descriptor.scale),
                devicePixelRatio: descriptor.scale,
                isDarkMode: host.systemInfo.isDarkMode, safeAreaInsets: host.systemInfo.safeAreaInsets,
                textScaleFactor: host.systemInfo.textScaleFactor))
        self.mediaQuery = media
        let tickers = FrameTickers(scheduler: binding.scheduler)
        // Under `adiga watch` the state of the last run is read back, and written again whenever it changes.
        if let path = ProcessInfo.processInfo.environment[StateRestoration.environmentKey], !path.isEmpty {
            self.stateFile = path
            if let data = FileManager.default.contents(atPath: path) {
                self.buildOwner.restoration = StateRestoration.decode(data)
            }
        }
        // The app sits under a MediaQuery that the runtime keeps current. Only widgets that read
        // `context.mediaQuery` depend on it, so a resize rebuilds only those widgets.
        self.rootWidget = RootWidget(
            child: ListenableBuilder(listenable: media) { _ in
                TickerScope(scheduler: tickers, child: MediaQuery(data: media.value, child: widget))
            })
        self.surface = surface
        self.backend = backend
        self.background = background
        self.cursorHost = host as? CursorSetting
        self.platformHost = host
        self.accessibilityHost = host as? AccessibilitySink
        self.vsync = vsync
        self.runLoop = runLoop
        self.systemInfo = host.systemInfo
        self.pixelWidth = descriptor.width
        self.pixelHeight = descriptor.height
        self.pixelScale = descriptor.scale

        // Begin-frame callbacks run before the persistent ones, so the root is mounted before BuildOwner builds.
        binding.scheduler.addBeginFrameCallback { [weak self] _ in
            self?.inFrame = true
            self?.attachRootIfNeeded()
        }
        binding.scheduler.addPersistentFrameCallback { [weak self] _ in
            self?.drawFrame()
        }
        // A render change outside a frame requests one. Inside a frame, the frame draws it.
        // Timed gestures run their timers on the same run loop as frames.
        pipelineOwner.scheduleGestureWork = { delay, work in
            let box = MainWork(work)
            runLoop.postAfter(delay) {
                MainActor.assumeIsolated { box.run() }
            }
        }
        pipelineOwner.onNeedsFrame = { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.inFrame else { return }
                self.binding.scheduleFrame()
            }
        }
        pipelineOwner.onSemanticsChanged = { [weak self] in
            MainActor.assumeIsolated {
                self?.publishSemantics()
            }
        }
        accessibilityHost?.onAccessibilityPress = { [weak self] id in
            self?.pressActions[id]?()
        }

        let events = host.inputEvents
        inputTask = Task { @MainActor [weak self] in
            for await event in events {
                guard let self else { return }
                self.handleInput(event)
            }
        }

        // During a window drag the host passes each new size here, on its UI thread. The frame is drawn at once, so the
        // surface never shows the old frame stretched to the new window size.
        host.setLiveSizeHandler { [weak self] width, height, scale in
            guard let self else { return }
            self.resize(width: width, height: height, scale: scale)
            _ = self.pumpFrame()
        }

        binding.scheduleFrame()
    }

    /// Changes the surface size and requests a frame. Sizes are in device pixels; `scale` defaults to the current scale.
    /// Layout uses the surface size divided by the scale. Does nothing when nothing changed.
    public func resize(width: Int, height: Int, scale: Double? = nil) {
        precondition(width >= 0 && height >= 0, "Surface size must be non-negative")
        let newScale = scale ?? pixelScale
        precondition(newScale > 0, "Surface scale must be positive")
        guard width != pixelWidth || height != pixelHeight || newScale != pixelScale else { return }
        pixelWidth = width
        pixelHeight = height
        pixelScale = newScale
        applyViewport()
        binding.scheduleFrame()
    }

    /// Runs one frame now, without waiting for vsync. Returns the presented framebuffer, or `nil` if the frame presented nothing.
    /// For a `PictureSurface` the frame is presented as a picture, so this returns `nil` even though the frame ran.
    @discardableResult
    public func pumpFrame() -> Framebuffer? {
        let before = presentCount
        binding.scheduleFrame()
        pumpTime += .milliseconds(16)
        let time = pumpTime
        runLoop.runSynchronously {
            vsync.fire(time)
        }
        return presentCount > before ? lastFramebuffer : nil
    }

    /// The render path under `position` (logical points), topmost first, as of the last laid-out frame.
    /// The path is empty when nothing is hit or before the first frame.
    public func hitTest(_ position: Offset) -> HitTestResult {
        var result = HitTestResult()
        if let renderView {
            _ = renderView.hitTest(&result, position: position)
        }
        return result
    }

    /// Hit tests `event.position` and records the path in `lastPointerHit`. A pointer-down goes to every
    /// `RenderPointerListener` in the path, topmost first, and those listeners receive that pointer's moves and up
    /// until it lifts, wherever it goes. A scroll goes to the listeners in the path.
    @discardableResult
    public func handlePointerEvent(_ event: PointerEvent) -> HitTestResult {
        let result = hitTest(event.position)
        lastPointerHit = result
        forwardToNativeWidgets(event, result)
        switch event.phase {
        case .down where event.button != .primary:
            // Only the primary button starts gestures. A secondary or middle press waits for its release.
            break
        case .up where event.button == .secondary:
            // A secondary tap goes to the innermost listener under the pointer that has `onSecondaryTap`. It does not
            // touch the primary arena, so a left drag in progress is unaffected.
            let target = result.path.lazy.compactMap { $0.target as? RenderPointerListener }
                .first { $0.onSecondaryTap != nil || $0.onSecondaryTapAt != nil }
            target?.onSecondaryTap?()
            target?.onSecondaryTapAt?(event.position)
        case .up where event.button != .primary:
            // Middle release: nothing handles it yet.
            break
        case .down:
            // Every listener under the pointer joins one arena, innermost first, so nested gestures compete.
            let arena = GestureArena()
            pointerArena = arena
            pointerTargets = result.path.compactMap { $0.target as? RenderPointerListener }
            for entry in result.path {
                (entry.target as? RenderPointerListener)?.downLocalPosition = entry.localPosition
            }
            for listener in pointerTargets {
                listener.handle(event, arena: arena)
            }
            for entry in result.path {
                (entry.target as? LocalPointerDownHandler)?.pointerDown(atLocalPosition: entry.localPosition)
            }
        case .move, .up:
            let targets = pointerTargets
            if event.phase == .up {
                pointerTargets = []
            }
            for listener in targets {
                listener.handle(event, arena: nil)
            }
            if event.phase == .up {
                // Every listener has seen the up, so the tap and drag recognisers have had their say.
                pointerArena?.sweep()
                pointerArena = nil
            }
        case .scroll, .magnify:
            for entry in result.path {
                (entry.target as? RenderPointerListener)?.handle(event)
            }
        case .hover:
            lastHoverPosition = event.position
            updateHover(result.path.compactMap { $0.target as? RenderPointerListener }.filter { $0.hasHoverHandlers })
        case .exit:
            lastHoverPosition = nil
            updateHover([])
        }
        return result
    }

    /// Sends `event` to the `NativeWidget`s that take pointer events, in the widget's own coordinates. A press starts a
    /// capture, so its moves and release arrive even outside the widget. Gestures and listeners above and below still see
    /// the event as usual.
    private func forwardToNativeWidgets(_ event: PointerEvent, _ result: HitTestResult) {
        func topNative() -> (widget: RenderNativeWidget, local: Offset)? {
            for entry in result.path {
                if let widget = entry.target as? RenderNativeWidget, widget.onPointer != nil {
                    return (widget, entry.localPosition)
                }
            }
            return nil
        }
        func deliver(_ event: PointerEvent, to widget: RenderNativeWidget, at local: Offset) {
            var moved = event
            moved.position = local
            widget.onPointer?(moved)
        }
        switch event.phase {
        case .down:
            // A new press replaces a capture whose release was lost, for example when the window lost focus.
            nativeCapture = nil
            guard let hit = topNative() else { return }
            nativeCapture = (hit.widget, event.button)
            deliver(event, to: hit.widget, at: hit.local)
        case .move, .up:
            guard let capture = nativeCapture,
                let local = capture.widget.localPosition(ofWindow: event.position)
            else { return }
            if event.phase == .up && event.button != capture.button { return }
            deliver(event, to: capture.widget, at: local)
            if event.phase == .up { nativeCapture = nil }
        case .scroll, .magnify:
            if let hit = topNative() { deliver(event, to: hit.widget, at: hit.local) }
        case .hover:
            let hit = topNative()
            if let old = nativeHovered, old !== hit?.widget {
                var left = event
                left.phase = .exit
                deliver(left, to: old, at: old.localPosition(ofWindow: event.position) ?? .zero)
            }
            nativeHovered = hit?.widget
            if let hit { deliver(event, to: hit.widget, at: hit.local) }
        case .exit:
            if let old = nativeHovered {
                deliver(event, to: old, at: old.localPosition(ofWindow: event.position) ?? .zero)
            }
            nativeHovered = nil
        }
    }

    /// When true, Command-Shift-I prints `inspect()` to the console. Off by default; a debugging aid for apps that
    /// turn it on.
    public var inspectorShortcutEnabled = false

    /// Text dumps of the element tree and the render tree, for the inspector (E19-S3).
    public func inspect() -> String {
        let elements = Inspector.elementTree(rootElement)?.render() ?? "(no element tree)"
        let renders = Inspector.renderTree(pipelineOwner.rootNode)?.render() ?? "(no render tree)"
        return "Elements\n" + elements + "\n\nRender\n" + renders
    }

    /// The semantics tree of the last frame, for tests and embedders that read it directly.
    public var semanticsTree: SemanticsNode? {
        pipelineOwner.semanticsRoot
    }

    /// Converts the semantics tree to the platform's accessibility tree and publishes it. Press actions are kept by
    /// node id, so a screen reader press can reach the tap of its node.
    private func publishSemantics() {
        guard let accessibilityHost else { return }
        var actions: [Int: @MainActor () -> Void] = [:]
        var nextID = 0
        func convert(_ node: SemanticsNode) -> AccessibilityNode {
            let id = nextID
            nextID += 1
            if let tap = node.performTap {
                actions[id] = tap
            }
            let role: AccessibilityNode.Role
            switch node.role {
            case .none: role = .group
            case .text: role = .staticText
            case .button: role = .button
            case .checkbox: role = .checkBox
            case .radio: role = .radioButton
            case .toggle: role = .switchControl
            case .slider: role = .slider
            }
            return AccessibilityNode(
                id: id, role: role, label: node.label, frame: node.rect,
                children: node.children.map(convert), isPressable: node.isTappable, hint: node.hint,
                value: node.value, isOn: node.isToggled)
        }
        let root = pipelineOwner.semanticsRoot.map(convert)
        pressActions = actions
        accessibilityHost.setAccessibilityTree(root)
    }

    /// Hover enter and exit: a box is hovered while the pointer is over it. Boxes that are no longer under the pointer
    /// get `exitHover()`, and new ones get `enterHover()`.
    private func updateHover(_ current: [RenderPointerListener]) {
        let previous = hoveredListeners
        hoveredListeners = current
        for listener in previous where !current.contains(where: { $0 === listener }) {
            listener.exitHover()
        }
        for listener in current where !previous.contains(where: { $0 === listener }) {
            listener.enterHover()
        }
        updateCursor(current)
    }

    /// Shows the innermost hovered box's cursor, or the arrow when none sets one. Only a change is sent to the host.
    private func updateCursor(_ current: [RenderPointerListener]) {
        guard let cursorHost else { return }
        let shape = current.first(where: { $0.hoverCursor != nil })?.hoverCursor ?? .arrow
        guard shape != lastCursor else { return }
        lastCursor = shape
        cursorHost.setCursor(shape)
    }

    /// Routes a key press or release to the focused node, or to its shortcuts. Returns whether a handler used it.
    @discardableResult
    public func handleKeyEvent(_ event: KeyEvent) -> Bool {
        if inspectorShortcutEnabled, event.isDown, event.key.lowercased() == "i",
            let manager = pipelineOwner.focusManager,
            manager.isModifierHeld(Shortcut.command), manager.isModifierHeld(Shortcut.shift)
        {
            print(inspect())
            return true
        }
        return pipelineOwner.focusManager?.handleKey(event) ?? false
    }

    /// Cancels the input task. The runtime keeps its last frame and stops reacting to host input.
    public func stop() {
        inputTask?.cancel()
        inputTask = nil
    }

    // MARK: Frame phases

    /// Logical size of the surface: device pixels divided by the scale.
    private var logicalSize: Size {
        Size(width: Double(pixelWidth) / pixelScale, height: Double(pixelHeight) / pixelScale)
    }

    /// Mounts the root element and attaches its render view to the pipeline. Runs once, in the first frame.
    private func attachRootIfNeeded() {
        guard rootElement == nil else { return }
        let element = rootWidget.createElement()
        element.mount(parent: nil, slot: nil, owner: buildOwner)
        rootElement = element
        guard let view = (element as? RenderObjectElement)?.renderObject as? RenderView else {
            preconditionFailure("RootWidget must create a RenderView")
        }
        renderView = view
        pipelineOwner.setRootNode(view)
        applyViewport()
    }

    /// Sets the view's viewport and the pipeline's root constraints to the current surface size.
    private func applyViewport() {
        let size = logicalSize
        renderView?.viewportSize = size
        pipelineOwner.setRootConstraints(BoxConstraints.tight(size))
        updateMediaQuery()
    }

    /// Publishes the current size, scale and system values to the root `MediaQuery`.
    private func updateMediaQuery() {
        mediaQuery.value = MediaQueryData(
            size: logicalSize, devicePixelRatio: pixelScale, isDarkMode: systemInfo.isDarkMode,
            safeAreaInsets: systemInfo.safeAreaInsets, textScaleFactor: systemInfo.textScaleFactor)
    }

    /// The `@State` values of the running tree that can be saved, by path. See `StateRestoration`.
    public func stateSnapshot() -> [String: Data] {
        StateRestoration.snapshot(of: rootElement)
    }

    /// Writes the savable state to `stateFile` when it differs from what was last written.
    private func saveState() {
        guard let stateFile, let data = StateRestoration.encode(stateSnapshot()), data != lastSavedState else { return }
        lastSavedState = data
        let url = URL(fileURLWithPath: stateFile)
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    /// Hit tests again at the last hover position and sends enter and exit to the boxes that changed, for content that
    /// moved under a pointer that did not. Does nothing when the hovered boxes are the same.
    private func refreshHover() {
        guard let position = lastHoverPosition else { return }
        let current = hitTest(position).path.compactMap { $0.target as? RenderPointerListener }
            .filter { $0.hasHoverHandlers }
        let same = current.count == hoveredListeners.count
            && zip(current, hoveredListeners).allSatisfy { $0 === $1 }
        if !same {
            updateHover(current)
        }
    }

    /// Lays out and paints the tree, then rasterizes and presents. Runs in the persistent phase, after builds.
    private func drawFrame() {
        defer {
            inFrame = false
            refreshHover()
            saveState()
        }
        guard let picture = pipelineOwner.drawFrame() else { return }
        lastPicture = picture
        updateNativeLayers()
        var canvas = Canvas()
        canvas.save()
        canvas.transform(Matrix4.scale(pixelScale, pixelScale))
        canvas.draw(picture)
        canvas.restore()
        if let pictureSurface = surface as? any PictureSurface {
            pictureSurface.present(
                picture: canvas.finish(), width: pixelWidth, height: pixelHeight, background: background)
            lastFramebuffer = nil
            presentCount += 1
            return
        }
        var framebuffer = Framebuffer(width: pixelWidth, height: pixelHeight, fill: background)
        backend.render(canvas.finish(), into: &framebuffer)
        surface.present(framebuffer)
        lastFramebuffer = framebuffer
        presentCount += 1
        updateTextInputRect()
    }

    /// Sends the native layers' rectangles to the host when they changed. Runs before the frame is presented, so a
    /// native layer moves with the hole that the same frame cuts for it.
    private func updateNativeLayers() {
        let layers = pipelineOwner.nativeLayers
        guard layers != lastNativeLayers else { return }
        lastNativeLayers = layers
        platformHost.setNativeLayers(layers)
    }

    /// Sends the focused field's caret rectangle to the host when it moved, so the input method's window follows it.
    private func updateTextInputRect() {
        guard let rect = pipelineOwner.textInputRect, rect != lastTextInputRect else { return }
        lastTextInputRect = rect
        platformHost.setTextInputRect(rect)
    }

    private func handleInput(_ event: PlatformEvent) {
        switch event {
        case .resized(let width, let height, let scale):
            resize(width: width, height: height, scale: scale)
        case .pointer(let pointer):
            handlePointerEvent(pointer)
        case .composition(let text):
            _ = pipelineOwner.focusManager?.handleComposition(text)
        case .key(let key):
            handleKeyEvent(key)
        case .systemInfoChanged(let info):
            systemInfo = info
            updateMediaQuery()
        case .lifecycleChanged(let state):
            lifecycle = state
        }
    }
}

/// Drives animations from the frame scheduler's transient phase.
@MainActor
final class FrameTickers: TickerScheduler {
    private let scheduler: FrameScheduler

    init(scheduler: FrameScheduler) {
        self.scheduler = scheduler
    }

    func scheduleTick(_ callback: @escaping @MainActor (Duration) -> Void) {
        scheduler.addTransientFrameCallback { timing in callback(timing.vsyncTime) }
    }
}
