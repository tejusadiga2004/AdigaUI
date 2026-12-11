// Win32 embedder (E16-S1, M1 subset): one window, mouse and resize input, DPI scaling, a DwmFlush-based vsync
// source, and presentation with Direct3D 12 (default) or CPU StretchDIBits. Windows only. The module is empty elsewhere.
//
// Threads:
// - Main thread: runs `dispatchMain()`, so Swift's main actor, the app runtime and `DispatchQueue.main` work.
// - UI thread: creates the window and runs the Win32 message loop. It only touches Sendable state.
// - Vsync thread: waits on `DwmFlush` and hands callbacks to the main queue.
//
// Not yet: keyboard events, clipboard and cursors, and live-resize throttling.

#if os(Windows)
import AdigaFoundation
import AdigaPlatform
import AdigaRenderer
import AdigaSkia
import Dispatch
import Synchronization
import CWin32UIA
import WinSDK

/// Monotonic time since an arbitrary start, from QueryPerformanceCounter.
private func clockNow() -> Duration {
    var counter = LARGE_INTEGER()
    var frequency = LARGE_INTEGER()
    QueryPerformanceCounter(&counter)
    QueryPerformanceFrequency(&frequency)
    return .seconds(Double(counter.QuadPart) / Double(frequency.QuadPart))
}

private final class ThreadBox: Sendable {
    let body: @Sendable () -> Void

    init(body: @escaping @Sendable () -> Void) {
        self.body = body
    }
}

/// Runs a closure on a new OS thread. The thread ends when the closure returns.
private func startThread(_ body: @escaping @Sendable () -> Void) {
    let box = Unmanaged.passRetained(ThreadBox(body: body)).toOpaque()
    guard
        let thread = CreateThread(
            nil, 0,
            { arg in
                let box = Unmanaged<ThreadBox>.fromOpaque(arg!).takeRetainedValue()
                box.body()
                return 0
            }, box, 0, nil)
    else {
        Unmanaged<ThreadBox>.fromOpaque(box).release()
        fatalError("Win32Host: CreateThread failed with \(GetLastError())")
    }
    CloseHandle(thread)
}

/// Vsync from `DwmFlush`, which returns once per desktop composition. Callbacks run on the main queue, the same
/// thread as the rest of the app, like the macOS display link.
final class Win32Vsync: VsyncSource, Sendable {
    private let pending = Mutex<[@Sendable (Duration) -> Void]>([])

    func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void) {
        pending.withLock { $0.append(callback) }
    }

    /// Starts the thread that waits for compositions. Call once.
    func start() {
        startThread { [self] in self.waitForCompositions() }
    }

    private func waitForCompositions() {
        while true {
            // DwmFlush blocks until the next composition. If composition is off it returns at once, so pause.
            if DwmFlush() < 0 {
                Sleep(16)
            }
            guard pending.withLock({ !$0.isEmpty }) else { continue }
            DispatchQueue.main.async { [self] in
                let time = clockNow()
                for callback in self.takePending() {
                    callback(time)
                }
            }
        }
    }

    private func takePending() -> [@Sendable (Duration) -> Void] {
        pending.withLock { list in
            let taken = list
            list = []
            return taken
        }
    }
}

/// Runs work on the main queue, like the macOS run loop.
final class Win32RunLoop: AdigaFoundation.RunLoop, Sendable {
    func post(_ work: @escaping @Sendable () -> Void) {
        DispatchQueue.main.async(execute: work)
    }

    func postAfter(_ delay: Duration, _ work: @escaping @Sendable () -> Void) {
        let parts = delay.components
        let nanoseconds = Int(parts.seconds) * 1_000_000_000 + Int(parts.attoseconds / 1_000_000_000)
        DispatchQueue.main.asyncAfter(deadline: .now() + .nanoseconds(nanoseconds), execute: work)
    }
}

/// BGRA bytes in top-down order, as `StretchDIBits` expects. Alpha is opaque because the window has no per-pixel
/// alpha.
struct BGRAFrame: Sendable {
    let width: Int
    let height: Int
    let pixels: [UInt8]

    init(_ framebuffer: Framebuffer) {
        width = framebuffer.width
        height = framebuffer.height
        var bgra = [UInt8](repeating: 255, count: framebuffer.pixels.count)
        framebuffer.pixels.withUnsafeBufferPointer { source in
            bgra.withUnsafeMutableBufferPointer { target in
                for i in stride(from: 0, to: source.count, by: 4) {
                    target[i] = source[i + 2]
                    target[i + 1] = source[i + 1]
                    target[i + 2] = source[i]
                }
            }
        }
        pixels = bgra
    }
}

/// A `RenderSurface` that copies each framebuffer into the window. `present(_:)` stores the frame and asks the
/// window to repaint; the UI thread draws it in WM_PAINT. The window handle is stored as an integer so the
/// surface stays Sendable.
public final class Win32Surface: RenderSurface, @unchecked Sendable {
    public let descriptor: NativeSurfaceDescriptor
    private let window = Mutex<Int>(0)
    private let lastFrame = Mutex<BGRAFrame?>(nil)

    init(descriptor: NativeSurfaceDescriptor, window handle: HWND) {
        self.descriptor = descriptor
        window.withLock { $0 = Int(bitPattern: handle) }
    }

    public func present(_ framebuffer: Framebuffer) {
        lastFrame.withLock { $0 = BGRAFrame(framebuffer) }
        if let handle = Win32Surface.handle(window.withLock { $0 }) {
            InvalidateRect(handle, nil, false)
        }
    }

    /// Draws the last presented frame. Runs on the UI thread, from WM_PAINT.
    func repaint(into hdc: HDC?, handle: HWND) {
        guard let frame = lastFrame.withLock({ $0 }) else { return }
        var clientRect = RECT()
        GetClientRect(handle, &clientRect)
        var info = BITMAPINFO()
        info.bmiHeader.biSize = DWORD(MemoryLayout<BITMAPINFOHEADER>.size)
        info.bmiHeader.biWidth = LONG(frame.width)
        // A negative height makes the bitmap top-down, matching the framebuffer's origin.
        info.bmiHeader.biHeight = LONG(-frame.height)
        info.bmiHeader.biPlanes = 1
        info.bmiHeader.biBitCount = 32
        info.bmiHeader.biCompression = DWORD(BI_RGB)
        frame.pixels.withUnsafeBytes { bytes in
            _ = StretchDIBits(
                hdc,
                0, 0, clientRect.right - clientRect.left, clientRect.bottom - clientRect.top,
                0, 0, LONG(frame.width), LONG(frame.height),
                bytes.baseAddress, &info, UINT(DIB_RGB_COLORS), DWORD(SRCCOPY))
        }
    }

    private static func handle(_ bits: Int) -> HWND? {
        UnsafeMutablePointer<HWND__>(bitPattern: bits)
    }
}

/// State shared by every window of the app: the vsync source, the UI thread that owns the windows, and the open count.
final class Win32Shared: Sendable {
    let vsync = Win32Vsync()
    let uiThread = Win32UIThread()
    private let openCount = Mutex<Int>(0)
    /// Keeps every window alive while the window procedure may still call it. Closed windows stay here.
    private let windows = Mutex<[Win32WindowCore]>([])

    /// Counts a window that opened, and keeps it.
    func register(_ window: Win32WindowCore) {
        windows.withLock { $0.append(window) }
        openCount.withLock { $0 += 1 }
    }

    /// Counts a window that closed. Returns true when no window is left open, so the app should end.
    func windowClosed() -> Bool {
        openCount.withLock { count in
            count -= 1
            return count == 0
        }
    }
}

/// A piece of work for the UI thread, and the signal that it has finished.
private final class UIWork: @unchecked Sendable {
    let body: @Sendable () -> Void
    let done = DispatchSemaphore(value: 0)

    init(body: @escaping @Sendable () -> Void) {
        self.body = body
    }
}

/// The one thread that owns every window. Windows belong to the thread that creates them, so the window code runs
/// here: `run(_:)` creates a window (or does any other window work) on this thread and waits for it.
final class Win32UIThread: Sendable {
    /// The thread message that asks for work. Above WM_APP, so it does not clash with the system.
    static let workMessage = UINT(0x8002)
    private let threadID = Mutex<DWORD>(0)

    /// Starts the thread and returns once its message queue exists. Call once.
    func start() {
        let ready = DispatchSemaphore(value: 0)
        startThread { [self] in self.loop(ready: ready) }
        ready.wait()
    }

    /// Runs `work` on the UI thread and waits until it returns.
    func run(_ work: @escaping @Sendable () -> Void) {
        let request = UIWork(body: work)
        let pointer = Unmanaged.passRetained(request).toOpaque()
        let target = threadID.withLock { $0 }
        guard PostThreadMessageW(target, Self.workMessage, 0, LPARAM(Int(bitPattern: pointer))) else {
            Unmanaged<UIWork>.fromOpaque(pointer).release()
            fatalError("Win32UIThread: PostThreadMessageW failed with \(GetLastError())")
        }
        request.done.wait()
    }

    private func loop(ready: DispatchSemaphore) {
        // UI Automation calls arrive on this thread, so it is a single-threaded COM apartment.
        adiga_uia_initialize_thread()
        // Asking for a message creates the thread's queue, so a posted message is never lost.
        var message = MSG()
        PeekMessageW(&message, nil, 0, 0, 0)
        threadID.withLock { $0 = GetCurrentThreadId() }
        Win32UIThread.registerWindowClass()
        ready.signal()

        while GetMessageW(&message, nil, 0, 0) {
            if message.hwnd == nil, message.message == Self.workMessage {
                guard let raw = UnsafeRawPointer(bitPattern: Int(message.lParam)) else { continue }
                let request = Unmanaged<UIWork>.fromOpaque(raw).takeRetainedValue()
                request.body()
                request.done.signal()
                continue
            }
            TranslateMessage(&message)
            DispatchMessageW(&message)
        }
    }

    /// Runs `work` on the main thread and waits for it. While it waits, this thread keeps serving its work queue, so
    /// the main thread can call back into this thread (for example, `run` above). Called during a window drag, when the
    /// modal loop does not return to the queue by itself.
    static func runOnMainWhileServingWork(_ work: @escaping @MainActor @Sendable () -> Void) {
        let finished = DispatchSemaphore(value: 0)
        DispatchQueue.main.async {
            MainActor.assumeIsolated { work() }
            finished.signal()
        }
        var message = MSG()
        while finished.wait(timeout: .now()) == .timedOut {
            while PeekMessageW(&message, nil, workMessage, workMessage, UINT(PM_REMOVE)) {
                guard let raw = UnsafeRawPointer(bitPattern: Int(message.lParam)) else { continue }
                let request = Unmanaged<UIWork>.fromOpaque(raw).takeRetainedValue()
                request.body()
                request.done.signal()
            }
            Sleep(1)
        }
    }

    /// Registers the window class once, on the UI thread.
    private static func registerWindowClass() {
        let instance = GetModuleHandleW(nil)
        let className = "AdigaWindow"
        // IDC_ARROW is the resource id 32512, passed as an integer resource pointer.
        let cursor = LoadCursorW(nil, UnsafePointer<WCHAR>(bitPattern: 32512))
        className.withCString(encodedAs: UTF16.self) { name in
            var windowClass = WNDCLASSEXW()
            windowClass.cbSize = UINT(MemoryLayout<WNDCLASSEXW>.size)
            windowClass.style = UINT(CS_HREDRAW | CS_VREDRAW)
            windowClass.lpfnWndProc = windowProcedure
            windowClass.hInstance = instance
            windowClass.hCursor = cursor
            windowClass.lpszClassName = name
            RegisterClassExW(&windowClass)
        }
    }
}

/// One window's view of the shared vsync. It stops delivering frames once its window closes, as macOS does for a
/// closed window (`MacWindow.stop`).
final class Win32WindowVsync: VsyncSource, Sendable {
    private let source: Win32Vsync
    private let closed = Mutex(false)

    init(source: Win32Vsync) {
        self.source = source
    }

    func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void) {
        guard !closed.withLock({ $0 }) else { return }
        source.requestCallback(callback)
    }

    /// The window closed: no more frames.
    func close() {
        closed.withLock { $0 = true }
    }
}

/// The app's press handler, boxed so it can sit in a Sendable class. Only the main actor calls it.
final class AccessibilityPressBox: @unchecked Sendable {
    let handler: @MainActor (Int) -> Void

    init(handler: @escaping @MainActor (Int) -> Void) {
        self.handler = handler
    }
}

/// The UI Automation provider calls this on the UI thread when a client presses a node. `context` is the window's core.
private let accessibilityPressCallback: @convention(c) (Int32, UnsafeMutableRawPointer?) -> Void = { id, context in
    guard let context else { return }
    Unmanaged<Win32WindowCore>.fromOpaque(context).takeUnretainedValue().acceptPress(Int(id))
}

/// The window's Win32 state and message handling. The window procedure reaches it through the window's user data. It
/// runs on the UI thread, so it holds only Sendable state and never touches the main actor. The app uses the
/// main-actor `Win32Window` in front of it.
final class Win32WindowCore: Sendable {
    private let input: AsyncStream<PlatformEvent>.Continuation
    private let shared: Win32Shared
    /// This window's frames. Requests for live-resize flushes go here too.
    let windowVsync: Win32WindowVsync
    private let handle = Mutex<Int>(0)
    /// The surface the app presents to (`Win32D3DSurface` or `Win32Surface`).
    private let presented = Mutex<(any RenderSurface)?>(nil)
    /// The CPU surface, when there is one, so WM_PAINT can repaint the last frame.
    private let cpuSurface = Mutex<Win32Surface?>(nil)
    /// The UI Automation provider for this window (`CWin32UIA`), created on the UI thread.
    private let uia = Mutex<Int>(0)
    /// The app's press handler for accessibility, if one is set.
    private let pressHandler = Mutex<AccessibilityPressBox?>(nil)
    private let leaveTracker = Mutex(MouseLeaveTracker())
    private let liveResize = Mutex(LiveResizeState())
    /// Called with each size during a live drag, on the main thread (see `setLiveSizeHandler`).
    private let liveSizeHandler = Mutex<(@MainActor @Sendable (Int, Int, Double) -> Void)?>(nil)

    init(input: AsyncStream<PlatformEvent>.Continuation, shared: Win32Shared) {
        self.input = input
        self.shared = shared
        windowVsync = Win32WindowVsync(source: shared.vsync)
    }

    /// Creates the Win32 window. Call on the UI thread (`Win32UIThread.run`).
    func createHandle(config: WindowConfig) {
        let instance = GetModuleHandleW(nil)
        let className = "AdigaWindow"

        // The config size is in logical points. Scale it by the system DPI so the client area has that size on
        // screen, and size the frame for that DPI.
        let dpi = GetDpiForSystem()
        let scale = Double(dpi) / 96
        let style = DWORD(WS_OVERLAPPEDWINDOW)
        var rect = RECT(
            left: 0, top: 0,
            right: LONG((Double(config.width) * scale).rounded()),
            bottom: LONG((Double(config.height) * scale).rounded()))
        AdjustWindowRectExForDpi(&rect, style, false, 0, dpi)

        let created = className.withCString(encodedAs: UTF16.self) { name in
            config.title.withCString(encodedAs: UTF16.self) { title in
                CreateWindowExW(
                    0, name, title, style,
                    CW_USEDEFAULT, CW_USEDEFAULT, rect.right - rect.left, rect.bottom - rect.top,
                    nil, nil, instance, nil)
            }
        }
        guard let created else {
            fatalError("Win32Host: CreateWindowExW failed with \(GetLastError())")
        }
        SetWindowLongPtrW(created, GWLP_USERDATA, LONG_PTR(Int(bitPattern: Unmanaged.passUnretained(self).toOpaque())))
        handle.withLock { $0 = Int(bitPattern: created) }
        // The UI Automation provider answers WM_GETOBJECT for this window. Created on the UI thread.
        let provider = adiga_uia_create(
            UnsafeMutableRawPointer(created), accessibilityPressCallback,
            Unmanaged.passUnretained(self).toOpaque())
        uia.withLock { $0 = Int(bitPattern: provider) }
        // The size above used the system DPI. Windows can place the window on a monitor with another DPI, so size it
        // again for the window's own DPI. Otherwise the client area and the surface scale disagree.
        let windowDPI = GetDpiForWindow(created)
        lastWindowDPI.withLock { $0 = windowDPI }
        if windowDPI != dpi, windowDPI > 0 {
            var fitted = RECT(
                left: 0, top: 0,
                right: LONG((Double(config.width) * Double(windowDPI) / 96).rounded()),
                bottom: LONG((Double(config.height) * Double(windowDPI) / 96).rounded()))
            AdjustWindowRectExForDpi(&fitted, style, false, 0, windowDPI)
            SetWindowPos(
                created, nil, 0, 0, fitted.right - fitted.left, fitted.bottom - fitted.top,
                UINT(SWP_NOMOVE) | UINT(SWP_NOZORDER) | UINT(SWP_NOACTIVATE))
        }
        ShowWindow(created, SW_SHOWDEFAULT)
        UpdateWindow(created)
    }

    var windowHandle: HWND? {
        UnsafeMutablePointer<HWND__>(bitPattern: handle.withLock { $0 })
    }

    private let cursorShape = Mutex<CursorShape>(.arrow)
    private let cursorRegions = Mutex<[CursorRegion]>([])
    private let textInput = Mutex<TextInputRules>(TextInputRules())
    private let textInputRect = Mutex<Rect?>(nil)
    /// The DPI the window's size was last set for. A DPI change keeps the logical size from this value.
    private let lastWindowDPI = Mutex<UInt32>(0)

    /// Sets the default cursor shape and applies it on the UI thread.
    func setCursorShape(_ shape: CursorShape) {
        cursorShape.withLock { $0 = shape }
        postCursorUpdate()
    }

    /// Replaces the cursor regions and applies the shape under the pointer on the UI thread.
    /// Replaces the accessibility tree that UI Automation clients see. Main thread.
    func setAccessibilityTree(_ root: AccessibilityNode?) {
        guard let provider = OpaquePointer(bitPattern: uia.withLock({ $0 })) else { return }
        let buffers =
            root.map { Win32Accessibility.pack(Win32Accessibility.flatten($0)) }
            ?? Win32AccessibilityBuffers(nodes: [], text: [], children: [])
        buffers.nodes.withUnsafeBufferPointer { nodes in
            buffers.text.withUnsafeBufferPointer { text in
                buffers.children.withUnsafeBufferPointer { children in
                    adiga_uia_set_tree(
                        provider, nodes.baseAddress, Int32(nodes.count),
                        text.baseAddress, Int32(text.count), children.baseAddress, Int32(children.count))
                }
            }
        }
        adiga_uia_tree_changed(provider)
    }

    /// Sets the handler for presses from UI Automation clients. Main thread.
    func setPressHandler(_ handler: (@MainActor (Int) -> Void)?) {
        pressHandler.withLock { $0 = handler.map { AccessibilityPressBox(handler: $0) } }
    }

    /// The current press handler, if any.
    var pressHandlerValue: (@MainActor (Int) -> Void)? {
        pressHandler.withLock { $0?.handler }
    }

    /// Hands a press from the provider to the main actor. Called on the UI thread.
    func acceptPress(_ id: Int) {
        guard let box = pressHandler.withLock({ $0 }) else { return }
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                box.handler(id)
            }
        }
    }

    func setCursorRegions(_ regions: [CursorRegion]) {
        cursorRegions.withLock { $0 = regions }
        postCursorUpdate()
    }

    /// Asks the UI thread to reapply the cursor, because Windows sets it per thread.
    private func postCursorUpdate() {
        guard let window = windowHandle else { return }
        PostMessageW(window, Win32WindowCore.cursorUpdateMessage, 0, 0)
    }

    /// The cursor for the pointer position: the first region under it, else the default shape.
    private func cursorForPointer(_ window: HWND) -> HCURSOR? {
        var point = POINT()
        GetCursorPos(&point)
        ScreenToClient(window, &point)
        let scale = self.scale
        let x = Double(point.x) / scale
        let y = Double(point.y) / scale
        let region = cursorRegions.withLock { regions in
            regions.first { $0.rect.left <= x && x < $0.rect.right && $0.rect.top <= y && y < $0.rect.bottom }
        }
        return Win32WindowCore.systemCursor(for: region?.shape ?? cursorShape.withLock { $0 })
    }

    /// Private message the UI thread handles to reapply the cursor. Above WM_APP, so it does not clash with the system.
    static let cursorUpdateMessage = UINT(0x8001)
    /// Posted when the caret rectangle changes; the UI thread then places the input method's windows.
    static let textInputUpdateMessage = UINT(0x8002)

    /// Stores the handler that draws each size during a live drag. See `PlatformHost.setLiveSizeHandler`.
    func setLiveSizeHandler(_ handler: @escaping @MainActor @Sendable (Int, Int, Double) -> Void) {
        liveSizeHandler.withLock { $0 = handler }
    }

    /// Stores the caret rectangle (logical points) and asks the UI thread to place the input method's windows beside it.
    func setTextInputRect(_ rect: Rect) {
        textInputRect.withLock { $0 = rect }
        guard let window = windowHandle else { return }
        PostMessageW(window, Win32WindowCore.textInputUpdateMessage, 0, 0)
    }

    /// Puts the candidate list below the caret, outside the text, and the composition at the caret. Device pixels are
    /// the logical points times the scale. Runs on the UI thread.
    private func applyTextInputRect(_ window: HWND) {
        guard let rect = textInputRect.withLock({ $0 }), let context = ImmGetContext(window) else { return }
        defer { ImmReleaseContext(window, context) }
        let factor = scale
        let left = LONG((rect.left * factor).rounded())
        let top = LONG((rect.top * factor).rounded())
        let right = LONG((rect.right * factor).rounded())
        let bottom = LONG((rect.bottom * factor).rounded())
        var candidate = CANDIDATEFORM(
            dwIndex: 0, dwStyle: Self.candidateExcludeStyle, ptCurrentPos: POINT(x: left, y: bottom),
            rcArea: RECT(left: left, top: top, right: right, bottom: bottom))
        ImmSetCandidateWindow(context, &candidate)
        var composition = COMPOSITIONFORM(
            dwStyle: Self.compositionPointStyle, ptCurrentPos: POINT(x: left, y: top),
            rcArea: RECT(left: left, top: top, right: right, bottom: bottom))
        ImmSetCompositionWindow(context, &composition)
    }

    /// CFS_EXCLUDE: the candidate window is placed outside the rectangle it is given.
    private static let candidateExcludeStyle: DWORD = 0x0080
    /// CFS_POINT: the composition window is placed at the point it is given.
    private static let compositionPointStyle: DWORD = 0x0002

    /// The system cursor for each shape.
    static func systemCursor(for shape: CursorShape) -> HCURSOR? {
        let id: Int
        switch shape {
        case .arrow: id = 32512  // IDC_ARROW
        case .pointingHand: id = 32649  // IDC_HAND
        case .iBeam: id = 32513  // IDC_IBEAM
        case .crosshair: id = 32515  // IDC_CROSS
        case .resizeHorizontal: id = 32644  // IDC_SIZEWE
        case .resizeVertical: id = 32645  // IDC_SIZENS
        case .notAllowed: id = 32648  // IDC_NO
        }
        return LoadCursorW(nil, UnsafePointer<WCHAR>(bitPattern: id))
    }

    /// The surface the app presents to. Set once, on the main thread, after the window exists.
    var presentedSurface: any RenderSurface {
        guard let value = presented.withLock({ $0 }) else {
            fatalError("Win32Window: the surface is not attached")
        }
        return value
    }

    /// Creates the surface for `presentation` on the main thread, once the window exists.
    func attachSurface(presentation: Win32Presentation) {
        guard let handle = windowHandle else { fatalError("Win32Window: the window was not created") }
        var clientRect = RECT()
        GetClientRect(handle, &clientRect)
        let width = Int(clientRect.right - clientRect.left)
        let height = Int(clientRect.bottom - clientRect.top)
        let descriptor = NativeSurfaceDescriptor(kind: .win32Window, width: width, height: height, scale: scale)
        switch presentation {
        case .cpu:
            let windowSurface = Win32Surface(descriptor: descriptor, window: handle)
            cpuSurface.withLock { $0 = windowSurface }
            presented.withLock { $0 = windowSurface }
        case .d3d12, .d3d12Layered:
            // Layered presentation puts the frame in a DirectComposition tree, so native visuals can sit beneath it.
            var composition: SkiaD3DComposition?
            if presentation == .d3d12Layered {
                composition = SkiaD3DComposition(window: UnsafeMutableRawPointer(handle))
                if composition == nil {
                    fatalError("Win32Host: DirectComposition is unavailable; use .d3d12 or run with --cpu")
                }
            }
            guard
                let renderer = SkiaD3DRenderer(
                    window: UnsafeMutableRawPointer(handle), width: width, height: height, composition: composition)
            else {
                fatalError("Win32Host: Direct3D 12 presentation is unavailable; run with --cpu")
            }
            presented.withLock {
                $0 = Win32D3DSurface(renderer: renderer, descriptor: descriptor, composition: composition)
            }
        }
    }

    /// Scale and dark-mode settings, read on each access.
    var systemInfo: SystemInfo {
        Win32Host.currentSystemInfo(scale: scale)
    }

    /// Pixels per logical point for this window.
    var scale: Double {
        guard let windowHandle else { return 1 }
        return Double(GetDpiForWindow(windowHandle)) / 96
    }

    /// Handles one window message. Returns nil when the default window procedure should handle it.
    func handleMessage(_ window: HWND, _ message: UINT, _ wParam: WPARAM, _ lParam: LPARAM) -> LRESULT? {
        switch message {
        case UINT(WM_LBUTTONDOWN):
            SetCapture(window)
            emitPointer(.down, lParam: lParam)
            return 0
        case UINT(WM_LBUTTONUP):
            ReleaseCapture()
            emitPointer(.up, lParam: lParam)
            return 0
        case UINT(WM_RBUTTONDOWN):
            SetCapture(window)
            emitPointer(.down, lParam: lParam, button: .secondary)
            return 0
        case UINT(WM_RBUTTONUP):
            ReleaseCapture()
            emitPointer(.up, lParam: lParam, button: .secondary)
            return 0
        case UINT(WM_MBUTTONDOWN):
            SetCapture(window)
            emitPointer(.down, lParam: lParam, button: .middle)
            return 0
        case UINT(WM_MBUTTONUP):
            ReleaseCapture()
            emitPointer(.up, lParam: lParam, button: .middle)
            return 0
        case UINT(WM_MOUSEMOVE):
            // Left-button drags are moves. Right and middle drags are not reported (as on macOS). With no button
            // held this is a hover.
            let held = UInt(wParam)
            if (held & UInt(MK_LBUTTON)) != 0 {
                emitPointer(.move, lParam: lParam)
            } else if (held & (UInt(MK_RBUTTON) | UInt(MK_MBUTTON))) == 0 {
                emitPointer(.hover, lParam: lParam)
            }
            if leaveTracker.withLock({ $0.noteMove() }) {
                requestLeaveMessage(window)
            }
            return 0
        case UINT(WM_SETTINGCHANGE):
            // Windows broadcasts a setting's name in lParam: "ImmersiveColorSet" when the app theme changes, and "intl"
            // when the regional settings change. Either one sends the current system values, so widgets see the change.
            if let pointer = UnsafePointer<WCHAR>(bitPattern: Int(lParam)) {
                let name = String(decodingCString: pointer, as: UTF16.self)
                if name == "ImmersiveColorSet" || name == "intl" {
                    input.yield(.systemInfoChanged(Win32Host.currentSystemInfo(scale: scale)))
                }
            }
            return nil
        case UINT(WM_DPICHANGED):
            // The window moved to a monitor with another DPI. Windows suggests a rectangle (lParam points to it), but
            // scaling the old frame gives a client area a few pixels off. So the logical size is kept, converted to the
            // new DPI, and the window is sized again with its frame adjusted for that DPI.
            let newDPI = UInt32(wParam & 0xFFFF)
            let oldDPI = lastWindowDPI.withLock { $0 }
            if let suggested = UnsafePointer<RECT>(bitPattern: Int(lParam)) {
                let rect = suggested.pointee
                SetWindowPos(
                    window, nil, rect.left, rect.top, 0, 0,
                    UINT(SWP_NOSIZE) | UINT(SWP_NOZORDER) | UINT(SWP_NOACTIVATE))
            }
            if newDPI > 0, oldDPI > 0 {
                var client = RECT()
                GetClientRect(window, &client)
                let logicalWidth = Double(client.right - client.left) * 96 / Double(oldDPI)
                let logicalHeight = Double(client.bottom - client.top) * 96 / Double(oldDPI)
                var fitted = RECT(
                    left: 0, top: 0,
                    right: LONG((logicalWidth * Double(newDPI) / 96).rounded()),
                    bottom: LONG((logicalHeight * Double(newDPI) / 96).rounded()))
                AdjustWindowRectExForDpi(&fitted, DWORD(WS_OVERLAPPEDWINDOW), false, 0, newDPI)
                SetWindowPos(
                    window, nil, 0, 0, fitted.right - fitted.left, fitted.bottom - fitted.top,
                    UINT(SWP_NOMOVE) | UINT(SWP_NOZORDER) | UINT(SWP_NOACTIVATE))
            }
            lastWindowDPI.withLock { $0 = newDPI }
            if Win32DPIRules.scale(forDPIChangedWParam: UInt(wParam)) != nil {
                input.yield(.systemInfoChanged(Win32Host.currentSystemInfo(scale: scale)))
            }
            return 0
        case UINT(WM_GETOBJECT):
            // UI Automation asks for this window's provider. Other object requests keep the default handling.
            guard let provider = OpaquePointer(bitPattern: uia.withLock({ $0 })) else { return nil }
            let result = adiga_uia_return_object(provider, UInt64(wParam), Int64(lParam))
            return result == 0 ? nil : LRESULT(result)
        case UINT(WM_ACTIVATE):
            // The default procedure still handles activation (focus and the frame); the app only hears the state.
            if let state = Win32ActivationRules.lifecycleState(forActivateWParam: UInt(wParam)) {
                input.yield(.lifecycleChanged(state))
            }
            return nil
        case UINT(WM_MOUSELEAVE):
            leaveTracker.withLock { $0.noteLeave() }
            input.yield(.pointer(PointerEvent(phase: .exit, position: Offset(dx: 0, dy: 0))))
            return 0
        case UINT(WM_MOUSEWHEEL):
            emitScroll(window, wParam: wParam, lParam: lParam, horizontal: false)
            return 0
        case UINT(WM_MOUSEHWHEEL):
            emitScroll(window, wParam: wParam, lParam: lParam, horizontal: true)
            return 0
        case UINT(WM_ENTERSIZEMOVE):
            liveResize.withLock { $0.beginLive() }
            return nil
        case UINT(WM_EXITSIZEMOVE):
            // The drag has ended: deliver the last size so the framework ends on the size the window has.
            let last = liveResize.withLock { $0.endLive() }
            if let last { input.yield(.resized(width: last.width, height: last.height, scale: last.scale)) }
            return nil
        case UINT(WM_SIZE):
            let size = SurfaceSize(
                width: Int(lParam & 0xFFFF), height: Int((lParam >> 16) & 0xFFFF), scale: scale)
            // During a drag, draw the new size now (on the main thread) so the window is never stretched. Serving this
            // thread's queue while the main thread draws keeps the two from waiting on each other.
            if liveResize.withLock({ $0.isLive }), size.width > 0, size.height > 0,
               let handler = liveSizeHandler.withLock({ $0 }) {
                let width = size.width
                let height = size.height
                let drawScale = size.scale
                Win32UIThread.runOnMainWhileServingWork { handler(width, height, drawScale) }
            }
            switch liveResize.withLock({ $0.submit(size) }) {
            case .deliverNow:
                input.yield(.resized(width: size.width, height: size.height, scale: size.scale))
            case .scheduleFlush:
                windowVsync.requestCallback { [self] _ in self.flushLiveResize() }
            case .wait:
                break
            }
            return 0
        case UINT(WM_PAINT):
            var paint = PAINTSTRUCT()
            let hdc = BeginPaint(window, &paint)
            cpuSurface.withLock { $0 }?.repaint(into: hdc, handle: window)
            EndPaint(window, &paint)
            return 0
        case UINT(WM_ERASEBKGND):
            // Painting covers the whole client area, so skip the background erase to avoid flicker.
            return 1
        case UINT(WM_DESTROY):
            let old = uia.withLock { value -> Int in
                let previous = value
                value = 0
                return previous
            }
            if let provider = OpaquePointer(bitPattern: old) {
                adiga_uia_destroy(provider)
            }
            // This window is gone: it delivers no more frames or input. The app ends when its last window closes,
            // as on macOS.
            windowVsync.close()
            input.finish()
            if shared.windowClosed() {
                ExitProcess(0)
            }
            return 0
        case UINT(WM_SETCURSOR):
            // Only the client area gets the app's cursor; the frame keeps the system's.
            guard (Int(lParam) & 0xFFFF) == Int(HTCLIENT) else { return nil }
            SetCursor(cursorForPointer(window))
            return 1
        case Win32WindowCore.textInputUpdateMessage:
            applyTextInputRect(window)
            return 0
        case Win32WindowCore.cursorUpdateMessage:
            SetCursor(cursorForPointer(window))
            return 0
        case UINT(WM_CHAR):
            emitCharacter(wParam)
            return 0
        case UINT(WM_IME_COMPOSITION):
            // An input method committed text, or is composing it. The committed text ends the composition and is sent
            // as a key down. The composing text is shown inline. Skipping the default handling stops Windows drawing
            // its own composition window and sending the committed text again as WM_CHAR.
            if lParam & LPARAM(Self.imeResultStringFlag) != 0 {
                input.yield(.composition(nil))
                if let text = imeString(window, flag: Self.imeResultStringFlag) {
                    emitText(text)
                }
                return 0
            }
            if lParam & LPARAM(Self.imeCompositionStringFlag) != 0 {
                input.yield(.composition(imeString(window, flag: Self.imeCompositionStringFlag)))
                return 0
            }
            return nil
        case UINT(WM_IME_ENDCOMPOSITION):
            input.yield(.composition(nil))
            return nil
        case UINT(WM_KEYDOWN), UINT(WM_KEYUP):
            emitKey(wParam, isDown: message == UINT(WM_KEYDOWN))
            return 0
        case UINT(WM_SYSKEYDOWN), UINT(WM_SYSKEYUP):
            // System keys (Alt, F10) keep their default handling, so Alt+F4 still closes the window.
            emitKey(wParam, isDown: message == UINT(WM_SYSKEYDOWN))
            return nil
        default:
            return nil
        }
    }

    /// Delivers the size held during a live resize, at a composition. Runs on the main queue.
    private func flushLiveResize() {
        guard let size = liveResize.withLock({ $0.takeFlush() }) else { return }
        input.yield(.resized(width: size.width, height: size.height, scale: size.scale))
    }

    /// Reports a named key. Repeats arrive as further key downs, as on macOS.
    private func emitKey(_ wParam: WPARAM, isDown: Bool) {
        guard let name = Win32KeyMapping.name(forVirtualKey: UInt16(truncatingIfNeeded: wParam)) else { return }
        input.yield(.key(KeyEvent(key: name, isDown: isDown)))
    }

    /// Reports typed text from a WM_CHAR unit. It is a separate key down with an empty key name, so text fields insert
    /// the characters and shortcuts, which match on key names, do not see them.
    private func emitCharacter(_ wParam: WPARAM) {
        let unit = UInt16(truncatingIfNeeded: wParam)
        guard let text = textInput.withLock({ $0.text(forCharacterUnit: unit) }) else { return }
        emitText(text)
    }

    /// Sends typed or committed text as a key down with an empty key name (see `emitCharacter`).
    private func emitText(_ text: String) {
        input.yield(.key(KeyEvent(key: "", isDown: true, characters: text)))
    }

    /// One string of an input method in `window`'s input context: the committed text (`imeResultStringFlag`) or the text
    /// being composed (`imeCompositionStringFlag`). Control characters are removed. Nil when there is none.
    private func imeString(_ window: HWND, flag: UInt32) -> String? {
        guard let context = ImmGetContext(window) else { return nil }
        defer { ImmReleaseContext(window, context) }
        let byteCount = ImmGetCompositionStringW(context, DWORD(flag), nil, 0)
        guard byteCount > 0 else { return nil }
        var units = [UInt16](repeating: 0, count: Int(byteCount) / 2)
        let copied = units.withUnsafeMutableBytes { buffer in
            ImmGetCompositionStringW(context, DWORD(flag), buffer.baseAddress, DWORD(byteCount))
        }
        guard copied > 0 else { return nil }
        return TextInputRules.text(fromUTF16: units)
    }

    /// GCS_RESULTSTR: the flag for committed text in WM_IME_COMPOSITION and ImmGetCompositionStringW.
    private static let imeResultStringFlag: UInt32 = 0x0800
    /// GCS_COMPSTR: the flag for the text being composed.
    private static let imeCompositionStringFlag: UInt32 = 0x0008

    /// Client coordinates of the pointer in logical points (device pixels divided by the scale).
    private func emitPointer(_ phase: PointerPhase, lParam: LPARAM, button: PointerButton = .primary) {
        let x = Int(Int16(truncatingIfNeeded: lParam & 0xFFFF))
        let y = Int(Int16(truncatingIfNeeded: (lParam >> 16) & 0xFFFF))
        let position = Offset(dx: Double(x) / scale, dy: Double(y) / scale)
        input.yield(.pointer(PointerEvent(phase: phase, position: position, button: button)))
    }

    /// Asks Windows to post `WM_MOUSELEAVE` when the pointer leaves the window (`Win32PointerRules.swift`).
    private func requestLeaveMessage(_ window: HWND) {
        var request = TRACKMOUSEEVENT(
            cbSize: DWORD(MemoryLayout<TRACKMOUSEEVENT>.size),
            dwFlags: DWORD(0x0000_0002),  // TME_LEAVE
            hwndTrack: window,
            dwHoverTime: 0)
        _ = TrackMouseEvent(&request)
    }

    /// Wheel events carry screen coordinates; convert them to client coordinates first. The horizontal wheel reports
    /// positive for a tilt to the right.
    private func emitScroll(_ window: HWND, wParam: WPARAM, lParam: LPARAM, horizontal: Bool) {
        var point = POINT(
            x: LONG(Int16(truncatingIfNeeded: lParam & 0xFFFF)),
            y: LONG(Int16(truncatingIfNeeded: (lParam >> 16) & 0xFFFF)))
        ScreenToClient(window, &point)
        let position = Offset(dx: Double(point.x) / scale, dy: Double(point.y) / scale)
        let points = Win32WheelRules.points(forWheelDelta: Int16(truncatingIfNeeded: (wParam >> 16) & 0xFFFF))
        let delta = horizontal ? Offset(dx: points, dy: 0) : Offset(dx: 0, dy: points)
        input.yield(.pointer(PointerEvent(phase: .scroll, position: position, scrollDelta: delta)))
    }
}

/// The window procedure. It has no captures, so it finds the window through the window's user data.
private let windowProcedure: WNDPROC = { handle, message, wParam, lParam in
    guard let handle else { return DefWindowProcW(handle, message, wParam, lParam) }
    let raw = GetWindowLongPtrW(handle, GWLP_USERDATA)
    guard let pointer = UnsafeRawPointer(bitPattern: UInt(bitPattern: Int(raw))) else {
        return DefWindowProcW(handle, message, wParam, lParam)
    }
    let window = Unmanaged<Win32WindowCore>.fromOpaque(pointer).takeUnretainedValue()
    return window.handleMessage(handle, message, wParam, lParam) ?? DefWindowProcW(handle, message, wParam, lParam)
}

/// How the Win32 host presents frames. `.d3d12` renders pictures on the GPU into a DXGI swap chain (`Win32D3DSurface`).
/// `.cpu` rasterizes into the window with StretchDIBits (`Win32Surface`).
public enum Win32Presentation: Sendable {
    case d3d12
    /// Like `.d3d12`, but the frame is a premultiplied-alpha swap chain in a DirectComposition tree. Native visuals
    /// attached with `attachNativeVisual(_:id:)` sit beneath it and show through a `NativeWidget`'s hole. Run the app
    /// with a transparent background.
    case d3d12Layered
    case cpu
}

/// One window of the app, as the app sees it (E22-S1 on Windows). Pass it to `runApp(_:host:surface:backend:)` as the
/// host, with `surface`. Its Win32 state lives in `Win32WindowCore` on the UI thread. Main thread only.
@MainActor
public final class Win32Window: PlatformHost, CursorSetting, AccessibilitySink {
    /// The app's press handler: a screen reader pressed the node with this id.
    public var onAccessibilityPress: (@MainActor (Int) -> Void)? {
        get { core.pressHandlerValue }
        set { core.setPressHandler(newValue) }
    }

    /// Publishes the accessibility tree to UI Automation clients (Narrator and others). Nil clears it.
    public func setAccessibilityTree(_ root: AccessibilityNode?) {
        core.setAccessibilityTree(root)
    }

    /// The surface that `runApp` presents frames to.
    public var surface: any RenderSurface { core.presentedSurface }
    /// Input for this window, in arrival order. Finishes when the window closes.
    public let inputEvents: AsyncStream<PlatformEvent>
    public let runLoop: any AdigaFoundation.RunLoop
    /// This window's frames. They stop when the window closes.
    public let vsync: any VsyncSource

    let core: Win32WindowCore

    init(core: Win32WindowCore, inputEvents: AsyncStream<PlatformEvent>) {
        self.core = core
        self.inputEvents = inputEvents
        vsync = core.windowVsync
        runLoop = Win32RunLoop()
    }

    /// Scale and dark-mode settings, read on each access.
    public var systemInfo: SystemInfo { core.systemInfo }

    /// Shows `shape` as the cursor in this window until another shape is set.
    public func setCursor(_ shape: CursorShape) {
        core.setCursorShape(shape)
    }

    /// Replaces the cursor regions (logical points, origin at the top left). Each region shows its shape while the
    /// pointer is inside it.
    public func setCursorRegions(_ regions: [CursorRegion]) {
        core.setCursorRegions(regions)
    }
}

/// The Win32 embedder: the application, its first window and any others (E22-S1 on Windows). It owns the UI thread,
/// the shared vsync and the clipboard.
///
/// Create it on the main thread, call `runApp(_:host:surface:backend:)` with `primary`, then call `run()`, which runs
/// the main queue and does not return. Closing a window leaves the others open; the app ends when the last one closes.
@MainActor
public final class Win32Host: PlatformHost, CursorSetting, AccessibilitySink {
    /// The first window's press handler for accessibility.
    public var onAccessibilityPress: (@MainActor (Int) -> Void)? {
        get { primary.onAccessibilityPress }
        set { primary.onAccessibilityPress = newValue }
    }

    /// Publishes the first window's accessibility tree.
    public func setAccessibilityTree(_ root: AccessibilityNode?) {
        primary.setAccessibilityTree(root)
    }

    /// The first window, which `runApp` runs with its `surface`.
    public let primary: Win32Window
    /// The system text clipboard (plain text). Main thread only.
    public let clipboard: any Clipboard
    private let shared: Win32Shared

    /// The first window's surface.
    public var surface: any RenderSurface { primary.surface }
    public var inputEvents: AsyncStream<PlatformEvent> { primary.inputEvents }
    public var runLoop: any AdigaFoundation.RunLoop { primary.runLoop }
    public var vsync: any VsyncSource { primary.vsync }

    /// Creates the application and its first window, shown. Call before `runApp`.
    /// - Parameters:
    ///   - config: Title and client-area size in logical points.
    ///   - presentation: `.d3d12` (default) renders on the GPU and fails with `fatalError` when Direct3D 12 is not
    ///     available. `.cpu` presents CPU-rasterized frames.
    public init(config: WindowConfig, presentation: Win32Presentation = .d3d12) {
        // Per-monitor DPI awareness v2, so the client area is in device pixels and the DPI is reported correctly.
        _ = SetProcessDpiAwarenessContext(UnsafeMutablePointer<DPI_AWARENESS_CONTEXT__>(bitPattern: -4))

        let shared = Win32Shared()
        shared.uiThread.start()
        shared.vsync.start()
        self.shared = shared
        primary = Win32Host.makeWindow(config: config, presentation: presentation, shared: shared)
        clipboard = Win32Clipboard()
    }

    /// Opens another window and shows it. Run its widget with `runApp(_:host:surface:backend:)`, passing the returned
    /// window as the host. Closing a window leaves the others open; the app ends when the last one closes.
    public func openWindow(config: WindowConfig, presentation: Win32Presentation = .d3d12) -> Win32Window {
        Win32Host.makeWindow(config: config, presentation: presentation, shared: shared)
    }

    /// Creates a window: the Win32 window on the UI thread, then its surface on the main thread.
    private static func makeWindow(
        config: WindowConfig, presentation: Win32Presentation, shared: Win32Shared
    ) -> Win32Window {
        let (stream, continuation) = AsyncStream<PlatformEvent>.makeStream()
        let core = Win32WindowCore(input: continuation, shared: shared)
        // Registered before the window exists, so the window procedure always finds it alive.
        shared.register(core)
        shared.uiThread.run { core.createHandle(config: config) }
        core.attachSurface(presentation: presentation)
        return Win32Window(core: core, inputEvents: stream)
    }

    /// Shows `shape` as the cursor in the first window until another shape is set. Main thread only.
    public func setCursor(_ shape: CursorShape) {
        primary.setCursor(shape)
    }

    /// Replaces the first window's cursor regions (logical points, origin at the top left). Main thread only.
    public func setCursorRegions(_ regions: [CursorRegion]) {
        primary.setCursorRegions(regions)
    }

    /// The first window's scale and dark-mode settings, read on each access.
    public var systemInfo: SystemInfo { primary.systemInfo }

    /// The system info with the given scale. Also used when the DPI changes (`WM_DPICHANGED`). Main thread only.
    nonisolated static func currentSystemInfo(scale: Double) -> SystemInfo {
        SystemInfo(devicePixelRatio: scale, isDarkMode: appsUseDarkTheme(), locale: userLocale())
    }

    /// Runs the main queue, which drives the app. Does not return; the process ends when the window closes.
    public func run() -> Never {
        dispatchMain()
    }

    /// Reads the Windows app theme setting. Light is 1; dark is 0.
    nonisolated private static func appsUseDarkTheme() -> Bool {
        var value: DWORD = 1
        var size = DWORD(MemoryLayout<DWORD>.size)
        let status = "Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize".withCString(encodedAs: UTF16.self) {
            subKey in
            "AppsUseLightTheme".withCString(encodedAs: UTF16.self) { valueName in
                RegGetValueW(HKEY_CURRENT_USER, subKey, valueName, DWORD(RRF_RT_REG_DWORD), nil, &value, &size)
            }
        }
        return status == 0 && value == 0
    }

    /// The user's locale name, for example "en-US".
    nonisolated private static func userLocale() -> String {
        var buffer = [WCHAR](repeating: 0, count: 85)
        let length = GetUserDefaultLocaleName(&buffer, Int32(buffer.count))
        guard length > 1 else { return "" }
        return String(decodingCString: buffer, as: UTF16.self)
    }
}
extension Win32Window {
    /// Tells the window where the caret is, for the input method's candidate window (see `PlatformHost`).
    public func setTextInputRect(_ rect: Rect) {
        core.setTextInputRect(rect)
    }
}

extension Win32Host {
    /// Tells the first window where the caret is, for the input method's candidate window (see `PlatformHost`).
    public func setTextInputRect(_ rect: Rect) {
        primary.setTextInputRect(rect)
    }
}
extension Win32Window {
    /// Sets the handler that draws each size during a live drag (see `PlatformHost.setLiveSizeHandler`).
    public func setLiveSizeHandler(_ handler: @escaping @MainActor @Sendable (Int, Int, Double) -> Void) {
        core.setLiveSizeHandler(handler)
    }
}

extension Win32Host {
    /// Sets the handler for the first window (see `PlatformHost.setLiveSizeHandler`).
    public func setLiveSizeHandler(_ handler: @escaping @MainActor @Sendable (Int, Int, Double) -> Void) {
        primary.setLiveSizeHandler(handler)
    }
}

extension Win32Window {
    /// The Direct3D surface, or nil with CPU presentation.
    private var d3dSurface: Win32D3DSurface? { core.presentedSurface as? Win32D3DSurface }

    /// The `IDCompositionDevice` to create native visuals with, or nil unless the window uses `.d3d12Layered`. A visual
    /// belongs to the device that made it, so use this one. Not reference counted by the call.
    public var compositionDevice: UnsafeMutableRawPointer? { d3dSurface?.compositionDevice }

    /// Puts `visual` (an `IDCompositionVisual` made by `compositionDevice`) beneath the framework's pixels and keys it by
    /// `id`. The `NativeWidget` with the same id then decides where it is. Returns false unless the window uses
    /// `.d3d12Layered`. The visual's content (a swap chain, say) is the caller's: size it from `onNativeLayerPlaced`.
    @discardableResult
    public func attachNativeVisual(_ visual: UnsafeMutableRawPointer, id: String) -> Bool {
        d3dSurface?.attachNativeVisual(visual, id: id) ?? false
    }

    /// Removes the visual attached under `id`, if any.
    public func detachNativeVisual(id: String) {
        d3dSurface?.detachNativeVisual(id: id)
    }

    /// Called with a native widget's rectangle in device pixels each time it is placed, so its content can resize.
    public var onNativeLayerPlaced: (@MainActor (String, Rect) -> Void)? {
        get { d3dSurface?.onNativeLayerPlaced }
        set { d3dSurface?.onNativeLayerPlaced = newValue }
    }

    /// Places the native visuals. The framework calls it once per frame, before the frame is presented. The changes are
    /// committed right after that present.
    public func setNativeLayers(_ layers: [NativeLayerDescriptor]) {
        d3dSurface?.setNativeLayers(layers, scale: core.scale)
    }
}

extension Win32Host {
    /// The first window's `IDCompositionDevice`. See `Win32Window.compositionDevice`.
    public var compositionDevice: UnsafeMutableRawPointer? { primary.compositionDevice }

    /// Attaches a native visual to the first window. See `Win32Window.attachNativeVisual`.
    @discardableResult
    public func attachNativeVisual(_ visual: UnsafeMutableRawPointer, id: String) -> Bool {
        primary.attachNativeVisual(visual, id: id)
    }

    /// Removes a native visual from the first window.
    public func detachNativeVisual(id: String) {
        primary.detachNativeVisual(id: id)
    }

    /// The first window's placement callback. See `Win32Window.onNativeLayerPlaced`.
    public var onNativeLayerPlaced: (@MainActor (String, Rect) -> Void)? {
        get { primary.onNativeLayerPlaced }
        set { primary.onNativeLayerPlaced = newValue }
    }

    /// Places the first window's native visuals. See `Win32Window.setNativeLayers`.
    public func setNativeLayers(_ layers: [NativeLayerDescriptor]) {
        primary.setNativeLayers(layers)
    }
}

#endif
